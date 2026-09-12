import 'package:flutter/foundation.dart';

/// Diagnostic logging that costs nothing, and reveals nothing, in a release.
///
/// The app used bare `print()` throughout, including for whole API responses.
/// `print` is not stripped from a release build, so a shipped handset was
/// writing complete booking payloads to logcat, where any app holding
/// READ_LOGS - or anyone with the phone and adb - could read them.
///
/// `kDebugMode` is a compile-time constant, so in a release build the tree
/// shaker removes both the call and the string that was being built for it.
/// That matters: the expensive part was often the interpolation, not the write.
void appLog(Object? message) {
  if (kDebugMode) {
    // debugPrint rather than print: it throttles, so a large response body is
    // not silently truncated by the platform log buffer.
    debugPrint(message?.toString());
  }
}
