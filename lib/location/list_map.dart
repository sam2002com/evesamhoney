import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api/api_client.dart';
import '../theme/app_theme.dart';
import 'nearby.dart';

/// Overdue hive tasks counted against the hive, apiary or farm. Empty when the
/// user may not see tasks or the server cannot be reached.
Future<Map<String, int>> loadIssues(SiteKind kind) async {
  final out = <String, int>{};
  if (!(ApiClient.instance.session?.can('lifecycle.read') ?? false)) return out;
  try {
    for (var page = 1; page <= 10; page++) {
      final rows = (await ApiClient.instance.request('GET', '/v1/tasks',
          query: {'status': 'overdue', 'per_page': '100', 'page': '$page'}))['data'] as List;
      for (final t in rows) {
        final id = '${t[kind.name]?['uuid']}';
        out[id] = (out[id] ?? 0) + 1;
      }
      if (rows.length < 100) break;
    }
  } on ApiException catch (_) {}
  return out;
}

/// Why a listed record needs attention, or null.
String? issueOf(Map row, Map<String, int> issues) {
  if (row['status'] == 'abandoned') return 'Abandoned';
  final n = issues['${row['uuid']}'] ?? 0;
  return n == 0 ? null : '$n overdue';
}

class IssueBadge extends StatelessWidget {
  final String label;
  const IssueBadge(this.label, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.warning_amber, size: 14, color: AppColors.danger),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.danger)),
        ]),
      );
}

/// The map above a list: framed to the listed GPS points, problems in red.
class ListMap extends StatelessWidget {
  final SiteKind kind;
  final List rows;
  final Map<String, int> issues;

  /// Used for hives that have no GPS of their own, keyed by apiary uuid.
  final Map<String, LatLng> apiaryPoints;
  final void Function(String uuid) onOpen;

  const ListMap(
      {Key? key, required this.kind, required this.rows, required this.issues, required this.onOpen, this.apiaryPoints = const {}})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final located = <MapEntry<Map, LatLng>>[];
    for (final r in rows.cast<Map>()) {
      final p = pointOf(r) ?? (kind == SiteKind.hive ? apiaryPoints['${r['apiary']?['uuid']}'] : null);
      if (p != null) located.add(MapEntry(r, p));
    }
    // Nothing to place, or the keyboard needs the room.
    if (located.isEmpty || MediaQuery.of(context).viewInsets.bottom > 0) return const SizedBox.shrink();
    // Problems last, so they are drawn on top.
    located.sort((a, b) => (issueOf(a.key, issues) == null ? 0 : 1) - (issueOf(b.key, issues) == null ? 0 : 1));
    final troubled = located.where((e) => issueOf(e.key, issues) != null).length;
    final points = [for (final e in located) e.value];
    final spread = points.any((p) => p != points.first);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 220,
        child: Stack(children: [
          FlutterMap(
            // A new set of points frames the map again.
            key: ValueKey(Object.hashAll(points)),
            options: MapOptions(
              initialCenter: points.first,
              initialZoom: 16,
              initialCameraFit: spread
                  ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: const EdgeInsets.fromLTRB(36, 52, 36, 52), maxZoom: 17)
                  : null,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'ke.co.evesam.honey'),
              MarkerLayer(markers: [for (final e in located) _marker(e.key, e.value)]),
              const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
            ],
          ),
          if (troubled > 0) Positioned(left: 8, top: 8, child: IssueBadge('$troubled need${troubled == 1 ? 's' : ''} attention')),
        ]),
      ),
    );
  }

  Marker _marker(Map row, LatLng point) {
    final bad = issueOf(row, issues) != null;
    final size = bad ? 40.0 : 32.0;
    return Marker(
      point: point,
      width: size,
      height: size,
      child: GestureDetector(
        onTap: () => onOpen('${row['uuid']}'),
        child: Container(
          decoration: BoxDecoration(
            color: bad ? AppColors.danger : AppColors.logoGreen,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: bad ? [BoxShadow(color: AppColors.danger.withValues(alpha: 0.55), blurRadius: 12, spreadRadius: 3)] : null,
          ),
          child: Icon(bad ? Icons.warning_amber : kind.icon, size: size * 0.55, color: Colors.white),
        ),
      ),
    );
  }
}
