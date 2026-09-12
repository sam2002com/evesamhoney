import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config.dart';
import '../../localization/app_language_controller.dart';
import 'sightings_screen.dart';

/// The sightings as pins, so a guide can see where everything is at once.
///
/// The list answers "what has been found"; this answers "where, relative to
/// me" — which is the question you have when deciding whether to drive to it.
/// Same OpenStreetMap tiles the package screen already uses, so there is no
/// map key to manage and no extra dependency.
class SightingsMap extends StatefulWidget {
  final List<Sighting> sightings;

  /// Where the guide is, when the phone has told us. The map centres here so
  /// the pins are read relative to the vehicle.
  final double? myLatitude;
  final double? myLongitude;

  /// Opens directions to a sighting; the list screen owns that behaviour.
  final void Function(Sighting) onRoute;

  const SightingsMap({
    Key? key,
    required this.sightings,
    required this.onRoute,
    this.myLatitude,
    this.myLongitude,
  }) : super(key: key);

  @override
  State<SightingsMap> createState() => _SightingsMapState();
}

class _SightingsMapState extends State<SightingsMap> {
  Sighting? _selected;

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  LatLng get _centre {
    if (widget.myLatitude != null && widget.myLongitude != null) {
      return LatLng(widget.myLatitude!, widget.myLongitude!);
    }
    if (widget.sightings.isNotEmpty) {
      return LatLng(widget.sightings.first.latitude,
          widget.sightings.first.longitude);
    }
    // Nothing to centre on. The middle of the Mara is a better guess than
    // the middle of the ocean, which is where 0,0 puts you.
    return const LatLng(-1.4967, 35.1233);
  }

  String _ago(Sighting s) {
    if (s.minutesAgo < 1) return _tr('just now');
    if (s.minutesAgo < 60) return "${s.minutesAgo} ${_tr('minutes ago')}";
    final hours = s.minutesAgo ~/ 60;
    return "$hours ${_tr(hours == 1 ? 'hour ago' : 'hours ago')}";
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: _centre,
            initialZoom: 11,
            // Tapping empty map closes the card, the way a map should behave.
            onTap: (_, __) => setState(() => _selected = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.laquetesafaris.safarisapp',
            ),
            MarkerLayer(
              markers: [
                if (widget.myLatitude != null && widget.myLongitude != null)
                  Marker(
                    point: LatLng(widget.myLatitude!, widget.myLongitude!),
                    width: 26,
                    height: 26,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ),
                ...widget.sightings.map(
                  (s) => Marker(
                    point: LatLng(s.latitude, s.longitude),
                    width: 40,
                    height: 40,
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = s),
                      child: Icon(
                        Icons.location_on,
                        size: 40,
                        // Grey once it is stale, so the map reads at a glance:
                        // green is worth driving to, grey is where to start.
                        color: s.isStale
                            ? Colors.grey.shade600
                            : const Color(0xFF0B7A4B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (_selected != null) _card(_selected!),
      ],
    );
  }

  Widget _card(Sighting s) => Positioned(
        left: 12,
        right: 12,
        bottom: 12,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.species,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    _ago(s),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: s.isStale
                          ? Colors.grey.shade700
                          : const Color(0xFF0B7A4B),
                    ),
                  ),
                ],
              ),
              if (s.notes.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(s.notes,
                      style: const TextStyle(fontSize: 13, height: 1.3)),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [
                    if (s.distanceKm.isNotEmpty)
                      "${s.distanceKm} ${_tr('km away')}",
                    if (s.park.trim().isNotEmpty) s.park,
                  ].where((v) => v.trim().isNotEmpty).join('  ·  '),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
              if (s.isStale)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    _tr('It may have moved on.'),
                    style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey.shade600),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => widget.onRoute(s),
                  icon: const Icon(Icons.directions_rounded, size: 18),
                  label: Text(_tr('Route to it')),
                  style:
                      TextButton.styleFrom(foregroundColor: Globals.swatchColor),
                ),
              ),
            ],
          ),
        ),
      );
}
