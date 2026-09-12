import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// An STK push that went out and was never confirmed.
///
/// M-Pesa settles out of band: Safaricom prompts the phone, the traveller enters
/// a PIN, and nothing tells the app what happened. If they close the app in
/// between - which is exactly when someone switches to their banking app or
/// simply puts the phone down - the payment is left in a state only the server
/// can resolve, and the invoice reads as unpaid to everyone.
///
/// So the push is written to the device. Reopening that invoice goes straight to
/// confirming it, and a restart can ask.
class MpesaPending {
  static const String _key = "mpesa_pending";

  /// Long enough for somebody to come back the next day, short enough that a
  /// forgotten push does not haunt the app forever.
  static const Duration _maxAge = Duration(hours: 48);

  final String invoiceId;
  final String invoiceNo;
  final String packageName;
  final String phone;
  final String amountKes;
  final DateTime sentAt;

  const MpesaPending({
    required this.invoiceId,
    required this.invoiceNo,
    required this.packageName,
    required this.phone,
    required this.amountKes,
    required this.sentAt,
  });

  Map<String, dynamic> _toMap() => {
        "invoiceId": invoiceId,
        "invoiceNo": invoiceNo,
        "packageName": packageName,
        "phone": phone,
        "amountKes": amountKes,
        "sentAt": sentAt.toIso8601String(),
      };

  static MpesaPending? _fromMap(Map<String, dynamic> m) {
    final id = "${m["invoiceId"] ?? ""}".trim();
    if (id.isEmpty) return null;
    return MpesaPending(
      invoiceId: id,
      invoiceNo: "${m["invoiceNo"] ?? ""}",
      packageName: "${m["packageName"] ?? ""}",
      phone: "${m["phone"] ?? ""}",
      amountKes: "${m["amountKes"] ?? ""}",
      sentAt: DateTime.tryParse("${m["sentAt"] ?? ""}") ?? DateTime.now(),
    );
  }

  /// One outstanding push at a time. A traveller paying a second invoice before
  /// confirming the first is not worth the complexity of a queue, and the newer
  /// push is the one they are looking at.
  static Future<void> save(MpesaPending pending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, json.encode(pending._toMap()));
    } catch (_) {
      // Held for this run even if it is not remembered.
    }
  }

  static Future<MpesaPending?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = (prefs.getString(_key) ?? "").trim();
      if (raw.isEmpty) return null;

      final decoded = json.decode(raw);
      if (decoded is! Map) return null;
      final pending = _fromMap(Map<String, dynamic>.from(decoded));
      if (pending == null) return null;

      if (DateTime.now().difference(pending.sentAt) > _maxAge) {
        await clear();
        return null;
      }
      return pending;
    } catch (_) {
      // Unreadable is the same as absent; never block the app on it.
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {
      // Nothing to undo.
    }
  }
}
