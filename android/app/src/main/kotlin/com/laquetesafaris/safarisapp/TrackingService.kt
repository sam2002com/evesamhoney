package com.laquetesafaris.safarisapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.IBinder
import org.json.JSONObject
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

/**
 * Reports the vehicle's position while a tour is running, with the app closed.
 *
 * Android will not give an app location in the background any other way: from
 * Oreo on it has to be a foreground service, which means a permanent
 * notification the guide can see. That visibility is the deal - the guide is
 * always able to tell that the vehicle is being tracked, and can stop it by
 * ending the tour or revoking the permission.
 *
 * It posts straight to the API rather than waking the Flutter engine. A service
 * that only needs to send a latitude and a longitude has no business starting a
 * whole UI toolkit every couple of minutes.
 *
 * Started and stopped from Dart when a booking becomes active or stops being
 * active - the service itself makes no decision about whether it should run.
 */
class TrackingService : Service() {

    companion object {
        const val CHANNEL_ID = "laquete_tracking"
        const val NOTIFICATION_ID = 4711

        const val EXTRA_SERVER = "server"
        const val EXTRA_DEVICE = "deviceid"

        /** Two minutes. A vehicle on a track does not need finer than that, and
         *  a tablet has to last the whole day. */
        const val INTERVAL_MS = 120_000L
        const val MIN_DISTANCE_M = 25f
    }

    private var server: String = ""
    private var deviceId: String = ""
    private var manager: LocationManager? = null

    private val listener = object : LocationListener {
        override fun onLocationChanged(location: Location) = post(location)

        // Required by the interface on older API levels; nothing to do.
        override fun onProviderEnabled(provider: String) {}
        override fun onProviderDisabled(provider: String) {}
        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        server = intent?.getStringExtra(EXTRA_SERVER) ?: server
        deviceId = intent?.getStringExtra(EXTRA_DEVICE) ?: deviceId

        startInForeground()
        requestUpdates()
        // Report immediately from the last known fix rather than waiting for a
        // fresh one. A stationary vehicle can otherwise take minutes to produce
        // its first update, which looks exactly like the service not running.
        postLastKnown()

        // Restarted with the last intent if Android kills it for memory, which
        // on a 2GB tablet running all day it will.
        return START_REDELIVER_INTENT
    }

    private fun startInForeground() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Tour tracking",
                // Low: it must be visible, but it should not make a sound every
                // time Android decides to remind the guide it exists.
                NotificationManager.IMPORTANCE_LOW
            )
            channel.description = "Shows while your vehicle's position is shared with the office."
            nm.createNotificationChannel(channel)
        }

        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )

        val notification: Notification = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("Tour in progress")
            .setContentText("Your vehicle's position is shared with the office.")
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentIntent(open)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun requestUpdates() {
        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        manager = lm
        try {
            // Network first: in a vehicle it fixes faster and costs far less
            // battery than GPS, and a map pin does not need metre accuracy.
            if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER, INTERVAL_MS, MIN_DISTANCE_M, listener
                )
            }
            if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER, INTERVAL_MS, MIN_DISTANCE_M, listener
                )
            }
        } catch (e: SecurityException) {
            // Permission was revoked while running. Stop rather than sit here
            // holding a notification that promises something untrue.
            stopSelf()
        }
    }

    private fun postLastKnown() {
        val lm = manager ?: return
        try {
            val providers = listOf(
                LocationManager.GPS_PROVIDER,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )
            var best: Location? = null
            for (provider in providers) {
                if (!lm.isProviderEnabled(provider)) continue
                val fix = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || fix.time > best!!.time) best = fix
            }
            if (best != null) post(best!!)
        } catch (_: SecurityException) {
        }
    }

    private fun post(location: Location) {
        if (server.isEmpty() || deviceId.isEmpty()) return

        thread(start = true) {
            try {
                val body = JSONObject()
                body.put("HTTP_USER_AGENT", "ANDROID")
                body.put("act", "get_tourism")
                body.put("do", "report_position")
                body.put("imei", deviceId)
                body.put("latitude", location.latitude)
                body.put("longitude", location.longitude)
                body.put("accuracy", location.accuracy.toDouble())

                val url = URL(server + "get_tourism.php")
                val conn = url.openConnection() as HttpURLConnection
                conn.requestMethod = "POST"
                conn.doOutput = true
                conn.connectTimeout = 15000
                conn.readTimeout = 15000
                conn.setRequestProperty(
                    "Content-Type", "application/x-www-form-urlencoded"
                )

                val payload = "rid=" + java.net.URLEncoder.encode(body.toString(), "UTF-8")
                OutputStreamWriter(conn.outputStream).use { it.write(payload) }
                conn.inputStream.use { it.readBytes() }
                conn.disconnect()
            } catch (_: Exception) {
                // A park with no signal is the normal case, not an error. The
                // next fix carries the current position anyway, so there is
                // nothing worth queueing.
            }
        }
    }

    override fun onDestroy() {
        try {
            manager?.removeUpdates(listener)
        } catch (_: SecurityException) {
        }
        super.onDestroy()
    }
}
