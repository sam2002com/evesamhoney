import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../component/loading.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import 'booking_detail_screen.dart';

final HttpClient _defaultHttpClient = HttpClient();

/// The same seam every other screen goes through, so a test can stand in for
/// the network here as it does elsewhere.
HttpClient get _httpClient => Globals.httpClientOverride ?? _defaultHttpClient;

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

  ClientNotification copyWith({String? readAt}) => ClientNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        reservationId: reservationId,
        invoiceId: invoiceId,
        readAt: readAt ?? this.readAt,
        createdAt: createdAt,
      );

  Map<String, String> toMap() => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'reservationId': reservationId,
        'invoiceId': invoiceId,
        'readAt': readAt,
        'createdAt': createdAt,
      };

  factory ClientNotification.fromMap(Map map) => ClientNotification(
        id: "${map['id'] ?? ''}",
        type: "${map['type'] ?? ''}",
        title: "${map['title'] ?? ''}",
        body: "${map['body'] ?? ''}",
        reservationId: "${map['reservationId'] ?? ''}",
        invoiceId: "${map['invoiceId'] ?? ''}",
        readAt: "${map['readAt'] ?? ''}",
        createdAt: "${map['createdAt'] ?? ''}",
      );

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

/// The traveller's notifications, kept on the device.
///
/// They used to be fetched from the server every time the screen opened and
/// shown only if it answered, so a traveller with no signal was told the
/// server could not be reached where their messages should have been. The list
/// now lives here: the server is merged into it when it can be reached, and
/// anything the traveller clears stays cleared rather than returning on the
/// next refresh.
class NotificationStore {
  static const String _itemsKey = 'notifications_items';
  static const String _clearedKey = 'notifications_cleared';

  /// Enough to remember what was cleared without growing without bound. The
  /// server only returns recent notifications, so an id that falls off the end
  /// of this list is long past being re-sent.
  static const int _clearedCap = 300;

  static Future<List<ClientNotification>> read() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_itemsKey);
      if (raw == null || raw.trim().isEmpty) return [];
      final decoded = json.decode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => ClientNotification.fromMap(e))
          .toList();
    } catch (_) {
      // Unreadable storage is the same as none; the next sync rebuilds it.
      return [];
    }
  }

  static Future<void> write(List<ClientNotification> items) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
          _itemsKey, json.encode(items.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  static Future<Set<String>> cleared() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getStringList(_clearedKey);
      return (raw ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> remember(Iterable<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final kept = <String>[
        ...(prefs.getStringList(_clearedKey) ?? const <String>[]),
        ...ids,
      ];
      // Newest last, so trimming drops the oldest.
      final trimmed = kept.length > _clearedCap
          ? kept.sublist(kept.length - _clearedCap)
          : kept;
      await prefs.setStringList(_clearedKey, trimmed);
    } catch (_) {}
  }

  @visibleForTesting
  static Future<void> wipe() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_itemsKey);
    await prefs.remove(_clearedKey);
  }
}

/// Shared unread count so the bell badge and the list agree without each
/// screen keeping its own copy.
class NotificationCentre {
  static final NotificationCentre instance = NotificationCentre._();
  NotificationCentre._();

  final ValueNotifier<int> unread = ValueNotifier<int>(0);

  /// What the device already holds. No network, so it is what the screen
  /// shows first and what it keeps showing if the server cannot be reached.
  Future<List<ClientNotification>> cached() async {
    final items = await NotificationStore.read();
    unread.value = items.where((e) => e.isUnread).length;
    return items;
  }

  /// Merge whatever the server has into what the device holds.
  ///
  /// Never throws: a traveller out of signal keeps the notifications they
  /// already had. Anything cleared stays gone, and the badge is counted from
  /// the resident list so it cannot disagree with what is on screen.
  Future<List<ClientNotification>> sync({int limit = 30}) async {
    final resident = await NotificationStore.read();
    final cleared = await NotificationStore.cleared();

    List<ClientNotification> fromServer;
    try {
      fromServer = await load(limit: limit);
    } catch (_) {
      unread.value = resident.where((e) => e.isUnread).length;
      return resident;
    }

    // The server's copy wins on anything it still knows about - it holds the
    // authoritative read state - and resident-only entries are kept, because
    // the server returns just the most recent few.
    final merged = <String, ClientNotification>{
      for (final item in resident) item.id: item,
    };
    for (final item in fromServer) {
      merged[item.id] = item;
    }
    for (final id in cleared) {
      merged.remove(id);
    }

    final items = merged.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await NotificationStore.write(items);
    unread.value = items.where((e) => e.isUnread).length;
    return items;
  }

  /// Clear one, or all of them.
  ///
  /// Cleared on the device and remembered as cleared, so the next sync does
  /// not bring it back. The server is told it was read as a courtesy, so the
  /// two do not drift; failing to reach it does not undo the clear.
  Future<List<ClientNotification>> clearItems({String? id}) async {
    final resident = await NotificationStore.read();
    final going = id == null
        ? resident.map((e) => e.id).toList()
        : resident.where((e) => e.id == id).map((e) => e.id).toList();
    if (going.isEmpty) return resident;

    final keeping = resident.where((e) => !going.contains(e.id)).toList();
    await NotificationStore.write(keeping);
    await NotificationStore.remember(going);
    unread.value = keeping.where((e) => e.isUnread).length;

    if (resident.any((e) => going.contains(e.id) && e.isUnread)) {
      // Best effort only.
      if (id == null) {
        await markRead(all: true);
      } else {
        await markRead(id: id);
      }
      unread.value = keeping.where((e) => e.isUnread).length;
    }
    return keeping;
  }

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

  /// Refresh the badge, and the device's copy with it.
  ///
  /// This used to fetch a single notification purely for the count. Now that
  /// the list is resident it syncs properly instead - the same request - so
  /// opening the notification screen has something to show immediately.
  Future<void> refreshUnread() async {
    try {
      await sync();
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
        final resident = await NotificationStore.read();
        if (resident.isNotEmpty) {
          final updated = resident
              .map((e) => (all || e.id == id) ? e.copyWith(readAt: 'read') : e)
              .toList();
          await NotificationStore.write(updated);
          unread.value = updated.where((e) => e.isUnread).length;
        } else {
          unread.value = int.tryParse("${decoded["unread"] ?? 0}") ?? 0;
        }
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

  /// What the device already has, on screen straight away, then whatever the
  /// server can add. The spinner only appears when there is nothing to show
  /// yet - a traveller who has been here before should not watch it again.
  Future<void> _load() async {
    final cached = await NotificationCentre.instance.cached();
    if (!mounted) return;
    setState(() {
      _items = cached;
      _loading = cached.isEmpty;
      _failed = false;
    });

    final items = await NotificationCentre.instance.sync();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
      // Only an empty list with nothing resident counts as a failure worth
      // showing; otherwise the traveller reads what they already had.
      _failed = items.isEmpty && cached.isEmpty;
    });
  }

  Future<void> _clear({String? id}) async {
    final remaining = await NotificationCentre.instance.clearItems(id: id);
    if (!mounted) return;
    setState(() => _items = remaining);
  }

  Future<void> _confirmClearAll() async {
    final appLanguage = AppLanguageController.instance;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(appLanguage.translateDerivedText('Clear all notifications')),
        content: Text(appLanguage.translateDerivedText(
            'You are about to clear all notifications, do you want to continue? '
            'They will be removed from this device. Your bookings and invoices are not affected.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(appLanguage.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(appLanguage.translateDerivedText('Clear all'),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes == true) await _clear();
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
          if (_items.isNotEmpty)
            IconButton(
              tooltip: appLanguage.translateDerivedText('Clear all'),
              onPressed: _confirmClearAll,
              icon: const Icon(Icons.delete_sweep_outlined),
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
                        itemBuilder: (context, i) => _dismissible(_items[i]),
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

  /// Swipe a notification away. The card itself is unchanged; this only wraps
  /// it, so tapping still opens the booking it refers to.
  Widget _dismissible(ClientNotification item) {
    final appLanguage = AppLanguageController.instance;
    return Dismissible(
      key: ValueKey('notification-${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        _clear(id: item.id);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(appLanguage.translateDerivedText('Notification cleared')),
          duration: const Duration(seconds: 2),
        ));
      },
      child: _card(item),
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
