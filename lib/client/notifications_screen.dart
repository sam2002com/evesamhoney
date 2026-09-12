import 'dart:convert';

import 'package:flutter/material.dart';

import '../component/loading.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import 'booking_detail_screen.dart';

final HttpClient _httpClient = HttpClient();

/// One entry in the tourist's notification centre.
/// Row: 0 id, 1 type, 2 title, 3 body, 4 reservationid, 5 invoiceid,
///      6 read_at, 7 created_at
class ClientNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final String reservationId;
  final String invoiceId;
  final String readAt;
  final String createdAt;

  ClientNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.reservationId,
    required this.invoiceId,
    required this.readAt,
    required this.createdAt,
  });

  bool get isUnread => readAt.trim().isEmpty;

  factory ClientNotification.fromArray(List data) {
    return ClientNotification(
      id: "${data[0]}",
      type: "${data[1]}",
      title: "${data[2]}",
      body: "${data[3]}",
      reservationId: data.length > 4 ? "${data[4]}" : "",
      invoiceId: data.length > 5 ? "${data[5]}" : "",
      readAt: data.length > 6 ? "${data[6]}" : "",
      createdAt: data.length > 7 ? "${data[7]}" : "",
    );
  }
}

/// Shared unread count so the bell badge and the list agree without each
/// screen keeping its own copy.
class NotificationCentre {
  static final NotificationCentre instance = NotificationCentre._();
  NotificationCentre._();

  final ValueNotifier<int> unread = ValueNotifier<int>(0);

  Future<List<ClientNotification>> load({int limit = 30}) async {
    final param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "do": "load_notifications",
      "imei": Globals.deviceid,
      "limit": limit,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};

    final response = await _httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);
    if (response.isEmpty) {
      return [];
    }
    final decoded = json.decode(response);
    if (decoded["status"] != "Ok") {
      return [];
    }
    unread.value = int.tryParse("${decoded["unread"] ?? 0}") ?? 0;
    return List.from(decoded["data"] ?? [])
        .map((e) => ClientNotification.fromArray(List.from(e)))
        .toList();
  }

  /// Refresh only the badge. Cheap enough to call whenever the home tab loads.
  Future<void> refreshUnread() async {
    try {
      await load(limit: 1);
    } catch (_) {
      // A failed badge refresh must not disturb the screen that asked for it.
    }
  }

  Future<void> markRead({String? id, bool all = false}) async {
    final param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "do": "mark_notification_read",
      "imei": Globals.deviceid,
      "notificationid": id ?? "",
      "all": all ? "1" : "0",
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    try {
      final response = await _httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);
      if (response.isEmpty) {
        return;
      }
      final decoded = json.decode(response);
      if (decoded["status"] == "Ok") {
        unread.value = int.tryParse("${decoded["unread"] ?? 0}") ?? 0;
      }
    } catch (_) {}
  }

  void clear() => unread.value = 0;
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<ClientNotification> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final items = await NotificationCentre.instance.load();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'invoice':
        return Icons.receipt_long_rounded;
      case 'payment':
        return Icons.payments_rounded;
      case 'booking':
        return Icons.event_available_rounded;
      case 'request':
        return Icons.forum_rounded;
      case 'itinerary':
        return Icons.map_rounded;
      case 'review':
        return Icons.star_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'invoice':
        return Colors.orange;
      case 'payment':
        return Colors.green;
      case 'booking':
        return Colors.teal;
      case 'request':
        return Colors.deepPurple;
      case 'itinerary':
        return Colors.blue;
      case 'review':
        return Colors.amber;
      default:
        return Globals.swatchColor;
    }
  }

  Future<void> _open(ClientNotification item) async {
    if (item.isUnread) {
      await NotificationCentre.instance.markRead(id: item.id);
      if (mounted) {
        setState(() {
          _items = _items
              .map((e) => e.id == item.id
                  ? ClientNotification(
                      id: e.id,
                      type: e.type,
                      title: e.title,
                      body: e.body,
                      reservationId: e.reservationId,
                      invoiceId: e.invoiceId,
                      readAt: "read",
                      createdAt: e.createdAt,
                    )
                  : e)
              .toList();
        });
      }
    }

    // Tapping a notification about a booking should land on that booking.
    if (item.reservationId.trim().isNotEmpty && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => BookingDetailScreen(bookingId: item.reservationId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFE6EAE6),
      appBar: AppBar(
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(appLanguage.translateDerivedText('notifications')),
        actions: [
          if (_items.any((e) => e.isUnread))
            TextButton(
              onPressed: () async {
                await NotificationCentre.instance.markRead(all: true);
                await _load();
              },
              child: Text(
                appLanguage.translateDerivedText('mark all read'),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? Center(child: LoadingAnimation(24))
            : _failed
                ? _message(Icons.wifi_off_rounded, Colors.red.shade400,
                    appLanguage.translateDerivedText(
                        'could not reach the server. pull down to try again'))
                : _items.isEmpty
                    ? _message(Icons.notifications_none_rounded, Colors.grey,
                        appLanguage.translateDerivedText(
                            'nothing here yet. updates about your bookings will appear here'))
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: appListPadding(context, top: 12, bottom: 12),
                        itemCount: _items.length,
                        itemBuilder: (context, i) => _card(_items[i]),
                      ),
      ),
    );
  }

  /// Empty and error states both need to stay scrollable, otherwise
  /// pull-to-refresh cannot be used to recover.
  Widget _message(IconData icon, Color color, String text) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 140),
        Icon(icon, size: 56, color: color),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _card(ClientNotification item) {
    final color = _colorFor(item.type);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        // Unread reads as a solid card; read fades back so the eye skips it.
        color: item.isUnread ? Colors.white : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: item.isUnread ? color.withValues(alpha: 0.30) : Colors.grey.shade200,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_iconFor(item.type), color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight:
                                    item.isUnread ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (item.isUnread)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.body,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.createdAt,
                        style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
