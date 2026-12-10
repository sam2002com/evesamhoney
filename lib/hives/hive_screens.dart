import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api/api_client.dart';
import '../component/site_photo.dart';
import '../location/nearby.dart';
import '../config.dart';
import '../lifecycle/lifecycle_screens.dart';
import '../sync/outbox.dart';
import '../sync/sync_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';
import '../component/detail.dart';
import '../location/list_map.dart';
import 'package:latlong2/latlong.dart';

bool _can(String a) => ApiClient.instance.session?.can('hive.$a') ?? false;

void _snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class HiveListScreen extends StatefulWidget {
  final String? apiaryUuid;
  const HiveListScreen({Key? key, this.apiaryUuid}) : super(key: key);
  @override
  State<HiveListScreen> createState() => _HiveListScreenState();
}

class _HiveListScreenState extends State<HiveListScreen> {
  final _q = TextEditingController();
  List _rows = [];
  Map<String, int> _issues = {};
  final Map<String, LatLng> _apiaryPoints = {};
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
      _rows = (await ApiClient.instance.request("GET", "/v1/hives", query: {
        "per_page": "100",
        if (_q.text.trim().isNotEmpty) "q": _q.text.trim(),
        if (widget.apiaryUuid != null) "apiary_uuid": widget.apiaryUuid!,
      }))["data"] as List;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
    _loadMap();
  }

  /// Fills in the map's extras after the list is already showing.
  Future<void> _loadMap() async {
    final issues = await loadIssues(SiteKind.hive);
    if (_rows.any((r) => pointOf(r as Map) == null)) {
      try {
        final r = await ApiClient.instance.request("GET", "/v1/apiaries", query: {"per_page": "100"});
        for (final a in r["data"] as List) {
          final p = pointOf(a as Map);
          if (p != null) _apiaryPoints["${a['uuid']}"] = p;
        }
      } on ApiException catch (_) {}
    }
    if (mounted) setState(() => _issues = issues);
  }

  Future<void> _open(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Hives'),
        backgroundColor: Globals.swatchColor,
        actions: [
          IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _open(const HiveScanScreen())),
        ],
      ),
      floatingActionButton: widget.apiaryUuid != null && _can('create')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor2,
              onPressed: () => _open(HiveFormScreen(apiaryUuid: widget.apiaryUuid)),
              child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(hintText: 'Search number, apiary, farm or farmer', prefixIcon: Icon(Icons.search)),
          ),
        ),
        if (!_loading && _error == null)
          ListMap(
              kind: SiteKind.hive,
              rows: _rows,
              issues: _issues,
              apiaryPoints: _apiaryPoints,
              onOpen: (id) => _open(HiveDetailScreen(uuid: id))),
        Expanded(
          child: _loading
              ? const AppLoading()
              : _error != null
                  ? AppError(_error!, onRetry: _load)
                  : _rows.isEmpty
                      ? AppEmpty('No hives found')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _rows.length,
                            itemBuilder: (_, i) {
                              final h = _rows[i] as Map;
                              return AppTile(
                                leading: const Icon(Icons.hive),
                                title: Text("${h['number']} · ${h['type']?['name'] ?? ''}"),
                                subtitle: Text("${h['apiary']['name']} · ${h['farm']['name']}"),
                                trailing: issueOf(h, _issues) != null
                                    ? IssueBadge(issueOf(h, _issues)!)
                                    : h['status'] != 'active' ? Chip(label: Text("${h['status']}")) : null,
                                onTap: () => _open(HiveDetailScreen(uuid: "${h['uuid']}")),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

/// Scans a hive QR code and opens the hive if the signed-in user may see it.
class HiveScanScreen extends StatefulWidget {
  const HiveScanScreen({Key? key}) : super(key: key);
  @override
  State<HiveScanScreen> createState() => _HiveScanScreenState();
}

class _HiveScanScreenState extends State<HiveScanScreen> {
  bool _busy = false;

  Future<void> _onScan(BarcodeCapture cap) async {
    if (_busy) return;
    final raw = cap.barcodes.isEmpty ? null : cap.barcodes.first.rawValue;
    if (raw == null) return;
    const prefix = 'evesam:hive:';
    if (!raw.startsWith(prefix)) {
      _snack(context, 'Not an Evesam hive code');
      return;
    }
    _busy = true;
    try {
      final d = (await ApiClient.instance.request("GET", "/v1/hives/by-qr/${raw.substring(prefix.length)}"))["data"] as Map;
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => HiveDetailScreen(uuid: "${d['uuid']}")));
    } on ApiException catch (e) {
      if (e.status == 0) {
        final cached = await Outbox.instance.cachedHiveByQr(raw);
        if (cached != null && mounted) {
          await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => HiveActionScreen(hive: cached)));
          return;
        }
        if (mounted) _snack(context, 'Offline and this hive is not downloaded. Use "Download my hives" in Sync status while connected.');
      } else if (mounted) {
        _snack(context, e.status == 404 ? 'Hive not found or not assigned to you' : e.message);
      }
      await Future.delayed(const Duration(seconds: 2));
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Scan hive QR'), backgroundColor: Globals.swatchColor),
      body: MobileScanner(onDetect: _onScan),
    );
  }
}

class HiveDetailScreen extends StatefulWidget {
  final String uuid;
  const HiveDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<HiveDetailScreen> createState() => _HiveDetailScreenState();
}

class _HiveDetailScreenState extends State<HiveDetailScreen> {
  Map? _h;
  List _history = [];
  String? _error;
  Uint8List? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _h = (await ApiClient.instance.request("GET", "/v1/hives/${widget.uuid}"))["data"] as Map;
      _history = (await ApiClient.instance.request("GET", "/v1/hives/${widget.uuid}/history"))["data"] as List;
      _error = null;
      if (_h!['has_image'] == true) {
        final b = await ApiClient.instance.bytes("/v1/hives/${widget.uuid}/image");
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
    if (await uploadPhoto(ScaffoldMessenger.of(context), "/v1/hives/${widget.uuid}", x) && mounted) _load();
  }

  Future<void> _post(String action) async {
    try {
      await ApiClient.instance.request("POST", "/v1/hives/${widget.uuid}/$action");
      _load();
    } on ApiException catch (e) {
      if (mounted) _snack(context, e.message);
    }
  }

  Future<void> _relocate() async {
    final h = _h!;
    List apiaries = [];
    try {
      apiaries = (await ApiClient.instance.request("GET", "/v1/apiaries", query: {"per_page": "100", "status": "active"}))["data"] as List;
    } on ApiException catch (e) {
      if (mounted) _snack(context, e.message);
      return;
    }
    apiaries = apiaries.where((a) => a['uuid'] != h['apiary']['uuid']).toList();
    if (!mounted) return;
    String? dest;
    final reason = TextEditingController();
    final key = ApiClient.newIdempotencyKey();
    String? error;
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Relocate hive'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Destination apiary'),
              items: [for (final a in apiaries) DropdownMenuItem(value: "${a['uuid']}", child: Text("${a['name']} (${a['farm']['name']})"))],
              onChanged: (v) => setD(() => dest = v),
            ),
            TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason')),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.request("POST", "/v1/hives/${widget.uuid}/relocate",
                      body: {"apiary_uuid": dest, "reason": reason.text.trim()}, idempotencyKey: key);
                  if (c.mounted) Navigator.pop(c);
                  _load();
                } on ApiException catch (e) {
                  setD(() => error = e.details is Map ? (e.details as Map).values.join(' ') : e.message);
                }
              },
              child: const Text('Move'),
            ),
          ],
        ),
      ),
    );
  }

  /// A hive without its own GPS is routed to its apiary.
  Future<void> _directions() async {
    var to = pointOf(_h!);
    if (to == null) {
      try {
        to = pointOf((await ApiClient.instance.request("GET", "/v1/apiaries/${_h!['apiary']['uuid']}"))["data"] as Map);
      } on ApiException catch (_) {}
    }
    if (!mounted) return;
    if (to == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No GPS location for this hive or its apiary')));
      return;
    }
    await openDirections(context, to);
  }

  Widget _row(IconData i, String t, [String? s]) =>
      AppTile(leading: Icon(i), title: Text(t), subtitle: s == null ? null : Text(s));

  @override
  Widget build(BuildContext context) {
    final h = _h;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Hive'),
        backgroundColor: Globals.swatchColor,
        actions: [
          if (h != null && _can('update')) ...[
            IconButton(icon: const Icon(Icons.photo_camera), onPressed: _photo),
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HiveFormScreen(existing: h)));
                _load();
              },
            ),
          ],
        ],
      ),
      body: _error != null
          ? AppError(_error!, onRetry: _load)
          : h == null
              ? const AppLoading()
              : ListView(children: [
                  DetailHeader(icon: Icons.hive, title: "Hive ${h['number']}", subtitle: "${h['type']?['name'] ?? ''}\n${h['apiary']['name']} · ${h['farm']['name']} · ${h['farmer']['name']}", status: "${h['status']}"),
                  if (_img != null) Image.memory(_img!, height: 180, fit: BoxFit.cover),
                  if (_can('update'))
                    AppTile(
                        leading: const Icon(Icons.photo_camera),
                        title: Text(_img == null ? 'Take photo' : 'Retake photo'),
                        subtitle: const Text('Photograph this hive'),
                        onTap: _photo),
                  AppTile(leading: const Icon(Icons.directions), title: const Text('Directions'), subtitle: const Text('Route to this hive'), onTap: _directions),
                  DetailGroup('Details', children: [
                  _row(Icons.event, "Installed ${h['installed_on']}"),
                  if (h['first_arrival_on'] != null) _row(Icons.flight_land, "First bee arrival ${h['first_arrival_on']}"),
                  if (h['settled_on'] != null) _row(Icons.home, "Settled ${h['settled_on']}"),
                  if (h['queen_excluder_on'] != null) _row(Icons.grid_on, "Queen excluder ${h['queen_excluder_on']}"),
                  if (h['honey_chamber_on'] != null) _row(Icons.opacity, "Honey chamber ${h['honey_chamber_on']}"),
                  if (h['latitude'] != null) _row(Icons.my_location, "${h['latitude']}, ${h['longitude']}"),
                  if (h['geofence_override_reason'] != null)
                    AppTile(
                        leading: const Icon(Icons.warning_amber, color: Colors.orange),
                        title: const Text('Point outside boundary (override)'),
                        subtitle: Text("${h['geofence_override_reason']}")),
                  if (ApiClient.instance.session?.can('lifecycle.read') ?? false)
                    AppTile(
                      leading: const Icon(Icons.timeline),
                      title: const Text('Lifecycle timeline'),
                      subtitle: const Text('State, next task, events and corrections'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HiveTimelineScreen(uuid: widget.uuid)));
                        _load();
                      },
                    ),
                  ]),
                  const Divider(),
                  Center(child: QrImageView(data: "${h['qr']}", size: 180, backgroundColor: Colors.white)),
                  Center(child: Text("${h['number']}", style: const TextStyle(fontWeight: FontWeight.bold))),
                  if (_can('regenerate_qr'))
                    TextButton(onPressed: () => _post('qr-regenerate'), child: const Text('Regenerate QR code')),
                  const Divider(),
                  const AppTile(title: Text('Relocation history', style: TextStyle(fontWeight: FontWeight.w700))),
                  if (_history.isEmpty) const AppTile(title: Text('Never moved')),
                  for (final r in _history)
                    AppTile(
                        leading: const Icon(Icons.swap_horiz),
                        title: Text("${r['from']['name']} → ${r['to']['name']}"),
                        subtitle: Text("${r['moved_on']} · ${r['reason']}")),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(spacing: 8, children: [
                      if ((ApiClient.instance.session?.can('inspection.create') ?? false) && h['status'] == 'active')
                        OutlinedButton(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InspectionFormScreen(hiveUuid: widget.uuid, hiveLabel: "${h['number']}"))),
                            child: const Text('Inspect')),
                      if ((ApiClient.instance.session?.can('harvest.create') ?? false) && h['status'] == 'active')
                        OutlinedButton(
                            onPressed: () async {
                              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HarvestFormScreen(hiveUuid: widget.uuid, hiveLabel: "${h['number']}")));
                              _load();
                            },
                            child: const Text('Harvest')),
                      if (_can('relocate') && h['status'] == 'active')
                        OutlinedButton(onPressed: _relocate, child: const Text('Relocate')),
                      if (_can('deactivate') && (h['status'] == 'active' || h['status'] == 'inactive'))
                        OutlinedButton(
                            onPressed: () => _post(h['status'] == 'active' ? 'deactivate' : 'reactivate'),
                            child: Text(h['status'] == 'active' ? 'Deactivate' : 'Reactivate')),
                    ]),
                  ),
                ]),
    );
  }
}

class HiveFormScreen extends StatefulWidget {
  final String? apiaryUuid;
  final Map? existing;
  const HiveFormScreen({Key? key, this.apiaryUuid, this.existing}) : super(key: key);
  @override
  State<HiveFormScreen> createState() => _HiveFormScreenState();
}

class _HiveFormScreenState extends State<HiveFormScreen> {
  XFile? _shot;

  final _key = ApiClient.newIdempotencyKey();
  final _uuid = ApiClient.newIdempotencyKey();
  final _reason = TextEditingController();
  List _types = [];
  int? _type;
  late final Map<String, TextEditingController> _dates = {
    for (final k in ['installed_on', 'first_arrival_on', 'settled_on', 'queen_excluder_on', 'honey_chamber_on'])
      k: TextEditingController(text: widget.existing?[k]),
  };
  static const _labels = {
    'installed_on': 'Installed',
    'first_arrival_on': 'First bee arrival',
    'settled_on': 'Settled',
    'queen_excluder_on': 'Queen excluder',
    'honey_chamber_on': 'Honey chamber',
  };
  double? _lat, _lng, _acc;
  Map _fieldErrors = {};
  String? _error, _gpsMsg;
  bool _busy = false, _outside = false;

  bool get _canOverride => _can('override_geofence');

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _type = e['type']?['id'];
      _lat = (e['latitude'] as num?)?.toDouble();
      _lng = (e['longitude'] as num?)?.toDouble();
      _acc = (e['gps_accuracy_m'] as num?)?.toDouble();
    }
    ApiClient.instance.request("GET", "/v1/hive-types").then((r) {
      if (mounted) setState(() => _types = r["data"] as List);
    }).catchError((_) {});
  }

  Future<void> _pickDate(String k) async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(_dates[k]!.text) ?? now,
        firstDate: DateTime(2000),
        lastDate: now);
    if (d != null) _dates[k]!.text = d.toIso8601String().substring(0, 10);
    setState(() {});
  }

  Future<void> _captureGps() async {
    setState(() => _gpsMsg = 'Locating…');
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        setState(() => _gpsMsg = 'Location permission denied');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _acc = pos.accuracy;
        _gpsMsg = null;
      });
    } catch (_) {
      setState(() => _gpsMsg = 'Could not get a GPS fix');
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
      _outside = false;
    });
    final body = <String, dynamic>{
      "type_id": _type,
      for (final e in _dates.entries) e.key: e.value.text.trim(),
      "latitude": _lat,
      "longitude": _lng,
      "gps_accuracy_m": _acc,
      if (_reason.text.trim().isNotEmpty) "override_reason": _reason.text.trim(),
    };
    try {
      if (widget.existing == null) {
        await ApiClient.instance.request("POST", "/v1/hives",
            body: {...body, "uuid": _uuid, "apiary_uuid": widget.apiaryUuid}, idempotencyKey: _key);
      } else {
        await ApiClient.instance.request("PATCH", "/v1/hives/${widget.existing!['uuid']}", body: body);
      }
      if (_shot != null && mounted) {
        await uploadPhoto(ScaffoldMessenger.of(context), "/v1/hives/${widget.existing?['uuid'] ?? _uuid}", _shot!);
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      _error = e.message;
      _outside = e.code == 'outside_geofence';
      if (e.code == 'apiary_full') _error = 'This apiary has reached its capacity.';
      if (e.details is Map) _fieldErrors = e.details;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text(widget.existing == null ? 'New hive' : 'Edit hive'),
        backgroundColor: Globals.swatchColor,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<int>(
          value: _types.any((t) => t['id'] == _type) ? _type : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'Hive type', errorText: _fieldErrors['type_id']),
          items: [for (final t in _types) DropdownMenuItem<int>(value: t['id'] as int, child: Text("${t['name']}"))],
          onChanged: (v) => setState(() => _type = v),
        ),
        for (final e in _dates.entries)
          TextField(
            controller: e.value,
            readOnly: true,
            onTap: () => _pickDate(e.key),
            decoration: InputDecoration(
              labelText: _labels[e.key]! + (e.key == 'installed_on' ? '' : ' (optional)'),
              errorText: _fieldErrors[e.key],
              suffixIcon: const Icon(Icons.calendar_today),
            ),
          ),
        const SizedBox(height: 12),
        AppTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.my_location),
          title: Text(_lat == null ? 'No GPS captured (optional)' : "${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}"),
          subtitle: Text(_gpsMsg ?? _fieldErrors['latitude'] ?? (_acc != null ? "±${_acc!.toStringAsFixed(0)} m" : '')),
          trailing: TextButton(onPressed: _captureGps, child: const Text('Capture')),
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
            subtitle: const Text('Saved together with the hive'),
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
