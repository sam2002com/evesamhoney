package com.laquetesafaris.safarisapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Audio routing for the van's public address and the guide's headset, and the
 * rugged tablet's physical push-to-talk key.
 *
 * **Audio.** A guide works with two paths: what they hear and speak into
 * privately (a headset), and what the vehicle hears (the PA). The lever is
 * AudioManager.setCommunicationDevice, added in API 31; below that there is no
 * equivalent and the channel says so rather than pretending. What no version
 * allows is recording from one Bluetooth device while playing to another - a
 * phone holds a single hands-free connection - so one of the two must be wired.
 *
 * **The PTT key.** Rugged tablets (Ulefone, Cat, Blackview) put a physical
 * talk button on the side. There is no standard keycode for it: vendors use
 * F1-F4, 0x11d, or something of their own. Rather than guess, every unhandled
 * key is forwarded to Dart, which lets the app show the code and let a guide
 * bind whichever button their tablet actually has.
 */
class MainActivity : FlutterActivity() {

    private var audioChannel: MethodChannel? = null
    private var keyChannel: MethodChannel? = null
    private var pttReceiver: BroadcastReceiver? = null

    /**
     * The key Dart has bound as push-to-talk, or null.
     *
     * Held here so the event can be swallowed rather than passed on. On these
     * tablets an unclaimed custom key still belongs to the firmware, which
     * opens its own key-settings screen on a long press - on top of the app,
     * in the middle of the guide talking.
     */
    private var pttKeyCode: Int? = null

    companion object {
        /**
         * How rugged tablets announce their talk button.
         *
         * On plenty of them - Ulefone included - the PTT key never reaches the
         * app as a KeyEvent at all: the system consumes it and sends a
         * broadcast instead, so an app listening only for keys sees nothing and
         * looks broken. Which of these a given model uses is not documented and
         * differs between firmware builds, so we listen for all of them and let
         * the device pick.
         */
        val PTT_ACTIONS = listOf(
            "android.intent.action.PTT.down",
            "android.intent.action.PTT.up",
            "android.intent.action.PTT",
            "com.android.action.PTT_DOWN",
            "com.android.action.PTT_UP",
            "com.android.action.PTT"
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "laquete/tracking"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                // Started when a booking becomes active and stopped when it
                // stops being one. The service makes no such decision itself.
                "start" -> {
                    val intent = Intent(this, TrackingService::class.java)
                    intent.putExtra(TrackingService.EXTRA_SERVER, call.argument<String>("server"))
                    intent.putExtra(TrackingService.EXTRA_DEVICE, call.argument<String>("deviceid"))
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }
                "stop" -> {
                    stopService(Intent(this, TrackingService::class.java))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        keyChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "laquete/hardware_key"
        )

        keyChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                // Dart owns the binding; this is only told about it so the key
                // can be consumed while the app is in front.
                "setPttKey" -> {
                    pttKeyCode = (call.argument<Int>("code"))
                    result.success(true)
                }
                "clearPttKey" -> {
                    pttKeyCode = null
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        registerPttReceiver()

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "laquete/audio_route"
        )
        audioChannel = channel

        channel.setMethodCallHandler { call, result ->
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager

            when (call.method) {
                "isSupported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)

                "listDevices" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                        result.success(emptyList<Map<String, Any>>())
                        return@setMethodCallHandler
                    }
                    try {
                        val devices = audio.availableCommunicationDevices.map { device ->
                            mapOf(
                                "id" to device.id,
                                "name" to (device.productName?.toString() ?: ""),
                                "type" to describeType(device.type),
                                "selected" to (audio.communicationDevice?.id == device.id)
                            )
                        }
                        result.success(devices)
                    } catch (e: SecurityException) {
                        result.error("permission", e.message, null)
                    }
                }

                "setDevice" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val id = call.argument<Int>("id")
                    val target = audio.availableCommunicationDevices.firstOrNull { it.id == id }
                    if (target == null) {
                        result.success(false)
                    } else {
                        result.success(audio.setCommunicationDevice(target))
                    }
                }

                "clearDevice" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        audio.clearCommunicationDevice()
                    }
                    result.success(true)
                }

                "setSpeakerphone" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        if (on) {
                            val speaker = audio.availableCommunicationDevices
                                .firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
                            if (speaker != null) audio.setCommunicationDevice(speaker)
                        } else {
                            audio.clearCommunicationDevice()
                        }
                    } else {
                        @Suppress("DEPRECATION")
                        audio.isSpeakerphoneOn = on
                    }
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * Every key the system does not already own is offered to Dart.
     *
     * Volume, power and back are left alone - binding the PTT feature to them
     * would take a control away from the guide that they need for something
     * else. Anything else is fair game, because on these tablets the talk
     * button is the only thing that produces it.
     */
    /**
     * Listens for the broadcast form of the talk button.
     *
     * Nothing here needs binding by the guide: an intent that says PTT is
     * unambiguous in a way that a bare keycode is not, so it goes straight
     * through as a press.
     */
    private fun registerPttReceiver() {
        if (pttReceiver != null) return

        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val action = intent?.action ?: return
                val down = when {
                    action.endsWith(".down", true) || action.endsWith("_DOWN", true) -> true
                    action.endsWith(".up", true) || action.endsWith("_UP", true) -> false
                    // A single action for both edges carries the state in an
                    // extra, and no two firmwares agree on its name.
                    else -> readState(intent) ?: return
                }
                keyChannel?.invokeMethod(
                    "ptt",
                    mapOf("action" to if (down) "down" else "up", "source" to action)
                )
            }
        }

        val filter = IntentFilter()
        for (action in PTT_ACTIONS) filter.addAction(action)

        // These come from the system, so the receiver has to be exported on 13+.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, filter)
        }
        pttReceiver = receiver
    }

    /** The pressed state out of whichever extra this firmware happens to use. */
    private fun readState(intent: Intent): Boolean? {
        for (key in listOf("state", "key_state", "down", "keydown", "value")) {
            if (!intent.hasExtra(key)) continue
            when (val extra = intent.extras?.get(key)) {
                is Boolean -> return extra
                is Int -> return extra != 0
                is String -> return extra == "1" || extra.equals("down", true) ||
                    extra.equals("true", true)
            }
        }
        return null
    }

    override fun onDestroy() {
        pttReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
                // Never registered, or already gone with the activity.
            }
        }
        pttReceiver = null
        super.onDestroy()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val code = event.keyCode
        val reserved = code == KeyEvent.KEYCODE_VOLUME_UP ||
            code == KeyEvent.KEYCODE_VOLUME_DOWN ||
            code == KeyEvent.KEYCODE_POWER ||
            code == KeyEvent.KEYCODE_BACK ||
            code == KeyEvent.KEYCODE_HOME ||
            code == KeyEvent.KEYCODE_APP_SWITCH

        if (!reserved && event.repeatCount == 0) {
            val action = when (event.action) {
                KeyEvent.ACTION_DOWN -> "down"
                KeyEvent.ACTION_UP -> "up"
                else -> null
            }
            if (action != null) {
                keyChannel?.invokeMethod(
                    "key",
                    mapOf("code" to code, "action" to action)
                )
            }
        }

        // The talk button is ours while this app is in front, so it stops here.
        // Repeats included: a long press is exactly how the firmware's own
        // handler is triggered, and passing those on is what put its settings
        // screen over the app mid-transmission.
        if (!reserved && pttKeyCode != null && code == pttKeyCode) {
            return true
        }

        return super.dispatchKeyEvent(event)
    }

    private fun describeType(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "earpiece"
        AudioDeviceInfo.TYPE_WIRED_HEADSET -> "wired_headset"
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired_headphones"
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth"
        AudioDeviceInfo.TYPE_BLE_HEADSET -> "bluetooth_le"
        AudioDeviceInfo.TYPE_USB_HEADSET -> "usb"
        AudioDeviceInfo.TYPE_USB_DEVICE -> "usb"
        else -> "other"
    }
}
