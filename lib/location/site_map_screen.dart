import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api/api_client.dart';
import '../component/app_tile.dart';
import '../config.dart';
import '../theme/app_theme.dart';
import 'nearby.dart';
import '../component/honeycomb.dart';

/// Hives, apiaries and farms on a map, nearest first.
class SiteMapScreen extends StatefulWidget {
  const SiteMapScreen({Key? key}) : super(key: key);

  @override
  State<SiteMapScreen> createState() => _SiteMapState();
}

class _SiteMapState extends State<SiteMapScreen> {
  final _map = MapController();
  List<Site>? _sites;
  LatLng? _here;
  String? _error;
  String? _locationError;
  SiteKind? _kind = SiteKind.hive;
  Site? _selected;

  @override
  void initState() {
    super.initState();
    _load();
    _locate();
  }

  Future<void> _load() async {
    try {
      final s = await loadSites();
      if (!mounted) return;
      setState(() {
        _sites = s;
        if (!s.any((e) => e.kind == _kind)) _kind = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _locate() async {
    try {
      final p = await currentLocation();
      if (!mounted) return;
      setState(() {
        _here = p;
        _locationError = null;
      });
      if (_sites != null) _map.move(p, 15);
    } on LocationUnavailable catch (e) {
      if (mounted) setState(() => _locationError = e.message);
    }
  }

  void _select(Site s) {
    setState(() => _selected = s);
    if (s.point != null) _map.move(s.point!, 16);
  }

  Color _colour(SiteKind k) => switch (k) {
        SiteKind.hive => AppColors.honey,
        SiteKind.apiary => AppColors.success,
        SiteKind.farm => const Color(0xFF6B4308),
      };

  Widget _pin(Site s) => GestureDetector(
        onTap: () => _select(s),
        child: Container(
          decoration: BoxDecoration(
            color: _colour(s.kind),
            shape: BoxShape.circle,
            border: Border.all(color: s == _selected ? AppColors.gold : Colors.white, width: s == _selected ? 4 : 2),
          ),
          child: Icon(s.kind.icon, size: 18, color: Colors.white),
        ),
      );

  Widget _mapView(List<Site> shown) {
    final located = [for (final s in shown) if (s.point != null) s];
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: _here ?? (located.isEmpty ? const LatLng(-1.2921, 36.8219) : located.first.point!),
        initialZoom: _here != null || located.isNotEmpty ? 14 : 6,
      ),
      children: [
        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'ke.co.evesam.honey'),
        MarkerLayer(markers: [
          for (final s in located) Marker(point: s.point!, width: 34, height: 34, child: _pin(s)),
          if (_here != null)
            Marker(
              point: _here!,
              width: 20,
              height: 20,
              child: Container(
                decoration: BoxDecoration(color: Colors.blue, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
              ),
            ),
        ]),
        const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
      ],
    );
  }

  Widget _row(Site s) {
    final away = s.point == null
        ? 'No GPS location'
        : _here == null
            ? ''
            : distanceLabel(metres(_here!, s.point!)) + (s.approximate ? ' (apiary position)' : '');
    return AppTile(
      leading: Icon(s.kind.icon, color: _colour(s.kind)),
      title: Text(s.title),
      subtitle: Text([s.detail, away].where((e) => e.isNotEmpty).join('\n')),
      isThreeLine: away.isNotEmpty && s.detail.isNotEmpty,
      onTap: () => _select(s),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (s.point != null)
          IconButton(tooltip: 'Directions', icon: const Icon(Icons.directions), onPressed: () => openDirections(context, s.point!)),
        IconButton(
            tooltip: 'Open',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => s.screen()))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sites = _sites;
    final shown = byDistance((sites ?? <Site>[]).where((s) => _kind == null || s.kind == _kind), _here);
    // The tapped site leads the list.
    final rows = [if (shown.contains(_selected)) _selected!, ...shown.where((s) => s != _selected)];
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Nearby map'),
        backgroundColor: Globals.swatchColor,
        actions: [IconButton(tooltip: 'My location', icon: const Icon(Icons.my_location), onPressed: _locate)],
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : sites == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  Expanded(child: _mapView(shown)),
                  if (_locationError != null)
                    MaterialBanner(
                        content: Text(_locationError!),
                        actions: [TextButton(onPressed: _locate, child: const Text('Retry'))]),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Wrap(spacing: 8, children: [
                      ChoiceChip(label: const Text('All'), selected: _kind == null, onSelected: (_) => setState(() => _kind = null)),
                      for (final k in SiteKind.values)
                        if (sites.any((s) => s.kind == k))
                          ChoiceChip(label: Text(k.label), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
                    ]),
                  ),
                  Expanded(
                    child: rows.isEmpty
                        ? const Center(child: Text('No sites to show'))
                        : ListView.builder(
                            padding: appListPadding(context, bottom: 12),
                            itemCount: rows.length,
                            itemBuilder: (_, i) => _row(rows[i])),
                  ),
                ]),
    );
  }
}
