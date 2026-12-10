import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../api/api_client.dart';
import '../component/site_photo.dart';
import '../location/nearby.dart';
import '../config.dart';
import '../hives/hive_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';
import '../component/detail.dart';
import '../location/list_map.dart';

bool _can(String a) => ApiClient.instance.session?.can('apiary.$a') ?? false;

List<LatLng> _toLatLng(dynamic poly) => poly == null
    ? <LatLng>[]
    : [for (final p in poly as List) LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble())];

List<Map<String, double>> _fromLatLng(List<LatLng> pts) =>
    [for (final p in pts) {"latitude": p.latitude, "longitude": p.longitude}];

Widget _tiles() => TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'ke.co.evesam.honey');

LatLng _center(List<LatLng> pts, LatLng? point) {
  if (pts.isNotEmpty) {
    return LatLng(pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length,
        pts.map((p) => p.longitude).reduce((a, b) => a + b) / pts.length);
  }
  return point ?? const LatLng(-1.2921, 36.8219);
}

class ApiaryListScreen extends StatefulWidget {
  final String? farmUuid;
  const ApiaryListScreen({Key? key, this.farmUuid}) : super(key: key);
  @override
  State<ApiaryListScreen> createState() => _ApiaryListScreenState();
}

class _ApiaryListScreenState extends State<ApiaryListScreen> {
  final _q = TextEditingController();
  List _rows = [];
  Map<String, int> _issues = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _rows = (await ApiClient.instance.request("GET", "/v1/apiaries", query: {
        "per_page": "100",
        if (_q.text.trim().isNotEmpty) "q": _q.text.trim(),
        if (widget.farmUuid != null) "farm_uuid": widget.farmUuid!,
      }))["data"] as List;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
    _loadMap();
  }

  /// Fills in the map's extras after the list is already showing.
  Future<void> _loadMap() async {
    final issues = await loadIssues(SiteKind.apiary);
    if (mounted) setState(() => _issues = issues);
  }

  Future<void> _open(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Apiaries'), backgroundColor: Globals.swatchColor),
      floatingActionButton: widget.farmUuid != null && _can('create')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor2,
              onPressed: () => _open(ApiaryFormScreen(farmUuid: widget.farmUuid)),
              child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(hintText: 'Search apiary, number or farm', prefixIcon: Icon(Icons.search)),
          ),
        ),
        if (!_loading && _error == null)
          ListMap(
              kind: SiteKind.apiary,
              rows: _rows,
              issues: _issues,
              onOpen: (id) => _open(ApiaryDetailScreen(uuid: id))),
        Expanded(
          child: _loading
              ? const AppLoading()
              : _error != null
                  ? AppError(_error!, onRetry: _load)
                  : _rows.isEmpty
                      ? AppEmpty('No apiaries found')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _rows.length,
                            itemBuilder: (_, i) {
                              final a = _rows[i] as Map;
                              return AppTile(
                                leading: const Icon(Icons.home_work),
                                title: Text("${a['name']}"),
                                subtitle: Text("${a['number']} · ${a['farm']['name']}"),
                                trailing: issueOf(a, _issues) != null
                                    ? IssueBadge(issueOf(a, _issues)!)
                                    : a['status'] == 'inactive' ? const Chip(label: Text('Inactive')) : null,
                                onTap: () => _open(ApiaryDetailScreen(uuid: "${a['uuid']}")),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

class ApiaryDetailScreen extends StatefulWidget {
  final String uuid;
  const ApiaryDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<ApiaryDetailScreen> createState() => _ApiaryDetailScreenState();
}

class _ApiaryDetailScreenState extends State<ApiaryDetailScreen> {
  Map? _a;
  String? _error;
  Uint8List? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _a = (await ApiClient.instance.request("GET", "/v1/apiaries/${widget.uuid}"))["data"] as Map;
      _error = null;
      if (_a!['has_image'] == true) {
        final b = await ApiClient.instance.bytes("/v1/apiaries/${widget.uuid}/image");
        _img = b == null ? null : Uint8List.fromList(b);
      } else {
        _img = null;
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _photo() async {
    final x = await takePhoto(context);
    if (x == null || !mounted) return;
    if (await uploadPhoto(ScaffoldMessenger.of(context), "/v1/apiaries/${widget.uuid}", x) && mounted) _load();
  }

  Future<void> _toggle() async {
    final off = _a!['status'] == 'active';
    try {
      await ApiClient.instance.request("POST", "/v1/apiaries/${widget.uuid}/${off ? 'deactivate' : 'reactivate'}");
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final poly = a == null ? <LatLng>[] : _toLatLng(a['polygon']);
    final point = a == null || a['latitude'] == null
        ? null
        : LatLng((a['latitude'] as num).toDouble(), (a['longitude'] as num).toDouble());
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Apiary'),
        backgroundColor: Globals.swatchColor,
        actions: [
          if (a != null && _can('update')) ...[
            IconButton(icon: const Icon(Icons.photo_camera), onPressed: _photo),
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ApiaryFormScreen(existing: a)));
                _load();
              },
            ),
          ],
        ],
      ),
      body: _error != null
          ? AppError(_error!, onRetry: _load)
          : a == null
              ? const AppLoading()
              : ListView(children: [
                  DetailHeader(icon: Icons.home_work, title: "${a['name']}", subtitle: "${a['number']} · ${a['farm']['name']} · ${a['farmer']['name']}", status: "${a['status']}"),
                  if (point != null || poly.isNotEmpty)
                    AppTile(
                        leading: const Icon(Icons.directions),
                        title: const Text('Directions'),
                        subtitle: const Text('Route to this apiary'),
                        onTap: () => openDirections(context, point ?? _center(poly, null))),
                  if (poly.isNotEmpty || point != null)
                    SizedBox(
                      height: 220,
                      child: FlutterMap(
                        options: MapOptions(initialCenter: _center(poly, point), initialZoom: 16),
                        children: [
                          _tiles(),
                          if (poly.isNotEmpty)
                            PolygonLayer(polygons: [
                              Polygon(points: poly, color: Colors.amber.withValues(alpha: 0.3), borderColor: Colors.amber.shade800, borderStrokeWidth: 3, isFilled: true)
                            ]),
                          if (point != null)
                            MarkerLayer(markers: [
                              Marker(point: point, width: 36, height: 36, child: const Icon(Icons.location_on, color: Colors.red, size: 36))
                            ]),
                        ],
                      ),
                    ),
                  if (_img != null) Image.memory(_img!, height: 180, fit: BoxFit.cover),
                  if (_can('update'))
                    AppTile(
                        leading: const Icon(Icons.photo_camera),
                        title: Text(_img == null ? 'Take photo' : 'Retake photo'),
                        subtitle: const Text('Photograph this apiary'),
                        onTap: _photo),
                  DetailGroup('Details', children: [
                  AppTile(
                      leading: const Icon(Icons.hive),
                      title: Text(a['capacity'] != null ? "${a['hive_count']} of ${a['capacity']} hives" : "${a['hive_count']} hives"),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => HiveListScreen(apiaryUuid: widget.uuid)));
                        _load();
                      }),
                  if (a['established_on'] != null) AppTile(leading: const Icon(Icons.event), title: Text("Established ${a['established_on']}")),
                  if (a['geofence_override_reason'] != null)
                    AppTile(
                        leading: const Icon(Icons.warning_amber, color: Colors.orange),
                        title: const Text('Point outside boundary (override)'),
                        subtitle: Text("${a['geofence_override_reason']}")),
                  ]),
                  if (_can('deactivate'))
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton(onPressed: _toggle, child: Text(a['status'] == 'active' ? 'Deactivate' : 'Reactivate')),
                    ),
                ]),
    );
  }
}

/// Tap the map to add boundary points; returns the ring (null if cancelled).
class PolygonEditorScreen extends StatefulWidget {
  final List<LatLng> initial;
  final LatLng? around;
  const PolygonEditorScreen({Key? key, this.initial = const [], this.around}) : super(key: key);
  @override
  State<PolygonEditorScreen> createState() => _PolygonEditorScreenState();
}

class _PolygonEditorScreenState extends State<PolygonEditorScreen> {
  late final List<LatLng> _pts = [...widget.initial];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text('Boundary (${_pts.length} points)'),
        backgroundColor: Globals.swatchColor,
        actions: [
          IconButton(icon: const Icon(Icons.undo), onPressed: _pts.isEmpty ? null : () => setState(_pts.removeLast)),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: _pts.isEmpty ? null : () => setState(_pts.clear)),
          IconButton(icon: const Icon(Icons.check), onPressed: () => Navigator.of(context).pop(_pts)),
        ],
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: _center(_pts, widget.around),
          initialZoom: 16,
          onTap: (_, p) => setState(() => _pts.add(p)),
        ),
        children: [
          _tiles(),
          if (_pts.length >= 3)
            PolygonLayer(polygons: [
              Polygon(points: _pts, color: Colors.amber.withValues(alpha: 0.3), borderColor: Colors.amber.shade800, borderStrokeWidth: 3, isFilled: true)
            ]),
          MarkerLayer(markers: [
            for (final p in _pts) Marker(point: p, width: 18, height: 18, child: const Icon(Icons.circle, size: 14, color: Colors.red)),
          ]),
        ],
      ),
    );
  }
}

class ApiaryFormScreen extends StatefulWidget {
  final String? farmUuid;
  final Map? existing;
  const ApiaryFormScreen({Key? key, this.farmUuid, this.existing}) : super(key: key);
  @override
  State<ApiaryFormScreen> createState() => _ApiaryFormScreenState();
}

class _ApiaryFormScreenState extends State<ApiaryFormScreen> {
  XFile? _shot;

  late final _name = TextEditingController(text: widget.existing?['name']);
  late final _capacity = TextEditingController(text: widget.existing?['capacity']?.toString());
  late final _established = TextEditingController(text: widget.existing?['established_on']);
  final _reason = TextEditingController();
  final _key = ApiClient.newIdempotencyKey();
  final _uuid = ApiClient.newIdempotencyKey();
  late List<LatLng> _poly = _toLatLng(widget.existing?['polygon']);
  late double? _lat = (widget.existing?['latitude'] as num?)?.toDouble();
  late double? _lng = (widget.existing?['longitude'] as num?)?.toDouble();
  Map _fieldErrors = {};
  String? _error;
  bool _busy = false, _outside = false;

  bool get _canOverride => ApiClient.instance.session?.can('apiary.override_geofence') ?? false;

  Future<void> _editPoly() async {
    final r = await Navigator.of(context).push<List<LatLng>>(MaterialPageRoute(
        builder: (_) => PolygonEditorScreen(initial: _poly, around: _lat == null ? null : LatLng(_lat!, _lng!))));
    if (r != null) setState(() => _poly = r);
  }

  Future<void> _pickPoint() async {
    // Reuses the polygon editor: the last tapped point becomes the apiary's GPS point.
    final r = await Navigator.of(context).push<List<LatLng>>(MaterialPageRoute(
        builder: (_) => PolygonEditorScreen(initial: _lat == null ? [] : [LatLng(_lat!, _lng!)], around: _poly.isEmpty ? null : _center(_poly, null))));
    if (r != null && r.isNotEmpty) setState(() { _lat = r.last.latitude; _lng = r.last.longitude; });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
      _outside = false;
    });
    final body = <String, dynamic>{
      "name": _name.text.trim(),
      "capacity": _capacity.text.trim(),
      "established_on": _established.text.trim(),
      "latitude": _lat,
      "longitude": _lng,
      "polygon": _fromLatLng(_poly),
      if (_reason.text.trim().isNotEmpty) "override_reason": _reason.text.trim(),
    };
    try {
      if (widget.existing == null) {
        await ApiClient.instance.request("POST", "/v1/apiaries",
            body: {...body, "uuid": _uuid, "farm_uuid": widget.farmUuid}, idempotencyKey: _key);
      } else {
        await ApiClient.instance.request("PATCH", "/v1/apiaries/${widget.existing!['uuid']}", body: body);
      }
      if (_shot != null && mounted) {
        await uploadPhoto(ScaffoldMessenger.of(context), "/v1/apiaries/${widget.existing?['uuid'] ?? _uuid}", _shot!);
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      _error = e.message;
      _outside = e.code == 'outside_geofence';
      if (e.details is Map) _fieldErrors = e.details;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text(widget.existing == null ? 'New apiary' : 'Edit apiary'),
        backgroundColor: Globals.swatchColor,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: InputDecoration(labelText: 'Apiary name', errorText: _fieldErrors['name'])),
        TextField(
            controller: _capacity,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Capacity (hives, optional)', errorText: _fieldErrors['capacity'])),
        TextField(
            controller: _established,
            decoration: InputDecoration(labelText: 'Established (YYYY-MM-DD, optional)', errorText: _fieldErrors['established_on'])),
        const SizedBox(height: 8),
        AppTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.crop_free),
          title: Text(_poly.isEmpty ? 'No boundary drawn' : "Boundary: ${_poly.length} points"),
          subtitle: _fieldErrors['polygon'] != null ? Text("${_fieldErrors['polygon']}", style: const TextStyle(color: Colors.red)) : null,
          trailing: TextButton(onPressed: _editPoly, child: const Text('Draw')),
        ),
        AppTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.location_on),
          title: Text(_lat == null ? 'No apiary point' : "${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}"),
          trailing: TextButton(onPressed: _pickPoint, child: const Text('Set on map')),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        if (_outside && _canOverride)
          TextField(controller: _reason, decoration: InputDecoration(labelText: 'Override reason', errorText: _fieldErrors['override_reason'])),
        if (_outside && !_canOverride)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('Ask an administrator to approve this location.')),
        const SizedBox(height: 16),
        AppTile(
            leading: Icon(_shot == null ? Icons.photo_camera : Icons.check_circle),
            title: Text(_shot == null ? 'Take photo' : 'Photo ready (tap to retake)'),
            subtitle: const Text('Saved together with the apiary'),
            onTap: _busy
                ? null
                : () async {
                    final x = await takePhoto(context);
                    if (x != null && mounted) setState(() => _shot = x);
                  }),
        ElevatedButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_outside && _canOverride ? 'Save with override' : 'Save')),
      ]),
    );
  }
}
