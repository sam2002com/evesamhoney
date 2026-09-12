import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../component/app_background.dart';
import '../../component/page_header.dart';
import '../../config.dart';
import '../../httpclient.dart';
import '../../localization/app_language_controller.dart';
import 'sightings_map.dart';

final HttpClient _httpClient = HttpClient();

Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
  body.addAll({
    "HTTP_USER_AGENT": "ANDROID",
    "act": "get_tourism",
    "imei": Globals.deviceid,
  });
  final response = await _httpClient.postPage(
      "${Globals.server}get_tourism.php",
      "rid=${jsonEncode(body)}",
      {"Content-Type": "application/x-www-form-urlencoded"});
  if (response.isEmpty) return null;
  return jsonDecode(response) as Map<String, dynamic>;
}

/// Something one guide found and told the others about.
/// Row: 0 id, 1 species, 2 notes, 3 lat, 4 lng, 5 park, 6 guide, 7 minutesAgo,
///      8 distanceKm, 9 mine, 10 photos[]
class Sighting {
  final String id;
  final String species;
  final String notes;
  final double latitude;
  final double longitude;
  final String park;
  final String guide;
  final int minutesAgo;
  final String distanceKm;
  final bool mine;
  final List<String> photos;

  /// What the guide wants the others to read first. Optional — where it is
  /// empty the species is the headline.
  final String title;

  Sighting({
    required this.id,
    required this.species,
    required this.notes,
    required this.latitude,
    required this.longitude,
    required this.park,
    required this.guide,
    required this.minutesAgo,
    required this.distanceKm,
    required this.mine,
    required this.photos,
    required this.title,
  });

  factory Sighting.fromArray(List d) => Sighting(
        id: "${d[0]}",
        species: "${d[1]}",
        notes: "${d[2]}",
        latitude: double.tryParse("${d[3]}") ?? 0,
        longitude: double.tryParse("${d[4]}") ?? 0,
        park: "${d[5]}",
        guide: "${d[6]}",
        minutesAgo: int.tryParse("${d[7]}") ?? 0,
        distanceKm: "${d[8]}",
        mine: "${d[9]}" == "1",
        photos: d.length > 10
            ? List.from(d[10]).map((e) => "$e").toList()
            : <String>[],
        title: d.length > 11 ? "${d[11]}" : "",
      );

  /// Half an hour is roughly how long a cat stays put. Past that the sighting
  /// is still worth showing — it says where to start looking — but it should
  /// not be presented as something still standing there.
  bool get isStale => minutesAgo >= 30;

  String get headline => title.trim().isEmpty ? species : title.trim();
}

/// The sighting board: what other guides have found in this park today.
class SightingsScreen extends StatefulWidget {
  const SightingsScreen({Key? key}) : super(key: key);

  @override
  State<SightingsScreen> createState() => _SightingsScreenState();
}

class _SightingsScreenState extends State<SightingsScreen> {
  List<Sighting> _sightings = [];
  bool _loading = true;
  String _error = "";
  Position? _here;

  /// The list says what was found; the map says where it is relative to the
  /// vehicle. Guides want both at different moments, so this is a toggle
  /// rather than two screens.
  bool _mapView = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  Future<Position?> _position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _refresh() async {
    if (mounted && _sightings.isEmpty) setState(() => _loading = true);

    final here = await _position();
    if (mounted) setState(() => _here = here);

    try {
      final decoded = await _post({
        "do": "load_sightings",
        "latitude": here?.latitude ?? 0,
        "longitude": here?.longitude ?? 0,
      });
      if (!mounted) return;
      if (decoded != null && decoded["status"] == "Ok") {
        setState(() {
          _sightings = List.from(decoded["data"] ?? [])
              .map((e) => Sighting.fromArray(List.from(e)))
              .toList();
          _error = here == null
              ? _tr('Turn on location to see how far away each sighting is.')
              : "";
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = _tr('Could not load the sightings.'));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  String _photoUrl(String path) =>
      "${Globals.server}${path.replaceFirst('../', '')}";

  Future<void> _route(Sighting s) async {
    // Directions rather than a dropped pin: a guide wants the track to it, not
    // a map of where it is.
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${s.latitude},${s.longitude}',
      'travelmode': 'driving',
    });
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_tr('Could not open the map.'))));
      }
    }
  }

  /// Adds another photograph to a sighting already on the board.
  Future<void> _addPhotoTo(Sighting s) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (picked == null) return;
      final error = await _httpClient.sightingPhotoUpload(
        "${Globals.server}send_sighting_photo.php",
        File(picked.path),
        s.id,
      );
      if (!mounted) return;
      if (error.isEmpty) {
        _refresh();
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_tr('Could not open the camera.'))));
      }
    }
  }

  Future<void> _delete(Sighting s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Remove this sighting?')),
        content: Text(_tr(
            'The other vehicles will stop seeing it. Its photos go with it.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(_tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(_tr('Remove'),
                  style: const TextStyle(color: Color(0xFFC0392B)))),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final decoded =
          await _post({"do": "delete_sighting", "sightingid": s.id});
      if (!mounted) return;
      if (decoded != null && decoded["status"] == "Ok") {
        setState(() => _sightings.remove(s));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("${decoded?["statusMessage"] ?? _tr('Could not remove that. Please try again.')}")));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_tr('Could not remove that. Please try again.'))));
      }
    }
  }

  Future<void> _announce() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      // The sheet takes the fix already in hand and resolves its own if
      // there is none - a guide looking at a leopard should not wait on GPS.
      builder: (context) => _AnnounceSheet(here: _here),
    );
    if (added == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;
    return AnimatedBuilder(
      animation: t,
      builder: (context, _) => Scaffold(
        backgroundColor: AppBackground.ground,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: _mapView ? _tr('Show the list') : _tr('Show the map'),
              icon: Icon(_mapView ? Icons.view_list_rounded : Icons.map_rounded),
              onPressed: () => setState(() => _mapView = !_mapView),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: "sightings_screen_1",
          backgroundColor: Globals.swatchColor,
          foregroundColor: Colors.white,
          onPressed: _announce,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(_tr('Announce')),
        ),
        body: AppBackground(
          child: _mapView
              ? SightingsMap(
                  sightings: _sightings,
                  myLatitude: _here?.latitude,
                  myLongitude: _here?.longitude,
                  onRoute: _route,
                )
              : RefreshIndicator(
            onRefresh: _refresh,
            child: _loading && _sightings.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    // Vertical only. The banner is meant to span the screen,
                    // and a horizontal inset on the list pushes it in from both
                    // edges on a tablet - the reading column goes on the
                    // content below it instead.
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      PageHeader(
                        title: _tr('Sightings today'),
                        subtitle: _tr('What other guides have found nearby'),
                        height: 165,
                      ),
                      Padding(
                        padding: appListPadding(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_error.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                                child: Text(_error,
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey.shade700)),
                              ),
                            const SizedBox(height: 12),
                            if (_sightings.isEmpty) _emptyState(),
                            ..._sightings.map(_card),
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

  Widget _emptyState() => Padding(
        padding: const EdgeInsets.fromLTRB(40, 40, 40, 40),
        child: Column(
          children: [
            Icon(Icons.visibility_outlined,
                size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              _tr('Nothing reported in this park today. Be the first.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.4),
            ),
          ],
        ),
      );

  String _ago(Sighting s) {
    if (s.minutesAgo < 1) return _tr('just now');
    if (s.minutesAgo < 60) return "${s.minutesAgo} ${_tr('minutes ago')}";
    final hours = s.minutesAgo ~/ 60;
    return "$hours ${_tr(hours == 1 ? 'hour ago' : 'hours ago')}";
  }

  Widget _card(Sighting s) {
    final stale = s.isStale;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: stale ? Colors.grey.shade300 : const Color(0xFF0B7A4B),
          width: stale ? 1 : 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.photos.isNotEmpty)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(13)),
              child: SizedBox(
                height: 170,
                child: PageView(
                  children: s.photos
                      .map((p) => Image.network(
                            _photoUrl(p),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: Colors.grey.shade200,
                              child: Icon(Icons.image_not_supported_rounded,
                                  color: Colors.grey.shade500),
                            ),
                          ))
                      .toList(),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.headline,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color:
                                  stale ? Colors.grey.shade600 : Colors.black87,
                            ),
                          ),
                          if (s.title.trim().isNotEmpty)
                            Text(
                              s.species,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade600),
                            ),
                        ],
                      ),
                    ),
                    // Age is the whole value of this board, so it is never
                    // more than a glance away.
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: stale
                            ? Colors.grey.shade200
                            : const Color(0xFF0B7A4B).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _ago(s),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: stale
                              ? Colors.grey.shade700
                              : const Color(0xFF0B7A4B),
                        ),
                      ),
                    ),
                  ],
                ),
                if (s.notes.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(s.notes,
                        style: const TextStyle(fontSize: 13.5, height: 1.3)),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    [
                      if (s.distanceKm.isNotEmpty)
                        "${s.distanceKm} ${_tr('km away')}",
                      if (s.park.trim().isNotEmpty) s.park,
                      s.mine ? _tr('you reported this') : s.guide,
                    ].where((v) => v.trim().isNotEmpty).join('  ·  '),
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
                if (stale)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _tr('It may have moved on.'),
                      style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade600),
                    ),
                  ),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _route(s),
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: Text(_tr('Route to it')),
                      style: TextButton.styleFrom(
                          foregroundColor: Globals.swatchColor),
                    ),
                    // Only on your own: a guide can add a better photograph as
                    // the animal moves, or take the sighting down when it has
                    // gone and the vehicles should stop coming.
                    if (s.mine) ...[
                      const Spacer(),
                      IconButton(
                        tooltip: _tr('Add a photo'),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                        onPressed: () => _addPhotoTo(s),
                      ),
                      IconButton(
                        tooltip: _tr('Remove'),
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 20, color: Color(0xFFC0392B)),
                        onPressed: () => _delete(s),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Announcing what you have just found: what it is, a note, and photographs.
class _AnnounceSheet extends StatefulWidget {
  final Position? here;
  const _AnnounceSheet({Key? key, this.here}) : super(key: key);

  @override
  State<_AnnounceSheet> createState() => _AnnounceSheetState();
}

class _AnnounceSheetState extends State<_AnnounceSheet> {
  final _species = TextEditingController();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final List<File> _photos = [];
  bool _sending = false;
  String _error = "";

  @override
  void dispose() {
    _species.dispose();
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (picked != null && mounted) {
        setState(() => _photos.add(File(picked.path)));
      }
    } catch (_) {
      if (mounted) setState(() => _error = _tr('Could not open the camera.'));
    }
  }

  Future<Position?> _resolvePosition() async {
    if (widget.here != null) return widget.here;
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _send() async {
    if (_species.text.trim().isEmpty) {
      setState(() => _error = _tr('Say what was seen'));
      return;
    }
    setState(() {
      _sending = true;
      _error = "";
    });

    final here = await _resolvePosition();
    if (here == null) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = _tr('No position yet. Wait a moment and try again.');
        });
      }
      return;
    }

    try {
      final decoded = await _post({
        "do": "announce_sighting",
        "species": _species.text.trim(),
        "title": _title.text.trim(),
        "notes": _notes.text.trim(),
        "latitude": here.latitude,
        "longitude": here.longitude,
      });

      if (decoded == null || decoded["status"] != "Ok") {
        if (mounted) {
          setState(() {
            _sending = false;
            _error = "${decoded?["statusMessage"] ?? _tr('Could not announce that.')}";
          });
        }
        return;
      }

      // The sighting is out; photographs follow it. A photo that fails to
      // upload must not take the announcement down with it.
      final id = "${List.from(decoded["data"])[0]}";
      for (final photo in _photos) {
        await _uploadPhoto(id, photo);
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = _tr('Could not announce that.');
        });
      }
    }
  }

  Future<void> _uploadPhoto(String sightingId, File photo) async {
    try {
      await _httpClient.sightingPhotoUpload(
        "${Globals.server}send_sighting_photo.php",
        photo,
        sightingId,
      );
    } catch (_) {
      // Left off the board rather than failing the sighting.
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(_tr('Announce a sighting'),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: _species,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _tr('What did you see?'),
                  hintText: _tr('Leopard, cheetah, rhino...'),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _tr('Title (optional)'),
                  hintText: _tr('Big male, very relaxed'),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notes,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _tr('Anything helpful?'),
                  hintText: _tr('In the fig tree, left of the track'),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (_photos.isNotEmpty)
                SizedBox(
                  height: 76,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _photos
                        .map((f) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(f,
                                    width: 76, height: 76, fit: BoxFit.cover),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sending
                          ? null
                          : () => _addPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(_tr('Camera')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sending
                          ? null
                          : () => _addPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: Text(_tr('Gallery')),
                    ),
                  ),
                ],
              ),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error,
                      style: const TextStyle(
                          color: Color(0xFFC0392B), fontSize: 12.5)),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: _sending ? null : _send,
                  child: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(_tr('Tell the other guides')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
