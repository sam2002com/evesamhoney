import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api/api_client.dart';
import '../location/nearby.dart';
import '../apiaries/apiary_screens.dart';
import '../config.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';
import '../component/detail.dart';
import '../location/list_map.dart';

bool _can(String a) => ApiClient.instance.session?.can('farm.$a') ?? false;

Future<List> _list(String path, [Map<String, String>? q]) async =>
    (await ApiClient.instance.request("GET", path, query: q))["data"] as List;

class FarmListScreen extends StatefulWidget {
  /// When set, lists only this farmer's farms and offers to add one.
  final String? farmerUuid;
  const FarmListScreen({Key? key, this.farmerUuid}) : super(key: key);
  @override
  State<FarmListScreen> createState() => _FarmListScreenState();
}

class _FarmListScreenState extends State<FarmListScreen> {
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
      _rows = await _list("/v1/farms", {
        "per_page": "100",
        if (_q.text.trim().isNotEmpty) "q": _q.text.trim(),
        if (widget.farmerUuid != null) "farmer_uuid": widget.farmerUuid!,
      });
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
    _loadMap();
  }

  /// Fills in the map's extras after the list is already showing.
  Future<void> _loadMap() async {
    final issues = await loadIssues(SiteKind.farm);
    if (mounted) setState(() => _issues = issues);
  }

  Future<void> _open(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Farms'), backgroundColor: Globals.swatchColor),
      floatingActionButton: widget.farmerUuid != null && _can('create')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor2,
              onPressed: () => _open(FarmFormScreen(farmerUuid: widget.farmerUuid)),
              child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(
                hintText: 'Search farm, farmer or location', prefixIcon: Icon(Icons.search)),
          ),
        ),
        if (!_loading && _error == null)
          ListMap(
              kind: SiteKind.farm,
              rows: _rows,
              issues: _issues,
              onOpen: (id) => _open(FarmDetailScreen(uuid: id))),
        Expanded(
          child: _loading
              ? const AppLoading()
              : _error != null
                  ? AppError(_error!, onRetry: _load)
                  : _rows.isEmpty
                      ? AppEmpty('No farms found')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _rows.length,
                            itemBuilder: (_, i) {
                              final f = _rows[i] as Map;
                              return AppTile(
                                leading: const Icon(Icons.landscape),
                                title: Text("${f['name']}"),
                                subtitle: Text(
                                    "${f['farmer']['name']} · ${[f['county'], f['subcounty']].where((e) => e != null).join(', ')}"),
                                trailing: issueOf(f, _issues) != null
                                    ? IssueBadge(issueOf(f, _issues)!)
                                    : f['status'] == 'inactive' ? const Chip(label: Text('Inactive')) : null,
                                onTap: () => _open(FarmDetailScreen(uuid: "${f['uuid']}")),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

class FarmDetailScreen extends StatefulWidget {
  final String uuid;
  const FarmDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<FarmDetailScreen> createState() => _FarmDetailScreenState();
}

class _FarmDetailScreenState extends State<FarmDetailScreen> {
  Map? _f;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _f = (await ApiClient.instance.request("GET", "/v1/farms/${widget.uuid}"))["data"] as Map;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggle() async {
    final deactivate = _f!['status'] == 'active';
    try {
      await ApiClient.instance.request(
          "POST", "/v1/farms/${widget.uuid}/${deactivate ? 'deactivate' : 'reactivate'}");
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Farm'),
        backgroundColor: Globals.swatchColor,
        actions: [
          if (f != null && _can('update'))
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => FarmFormScreen(existing: f)));
                _load();
              },
            ),
        ],
      ),
      body: _error != null
          ? AppError(_error!, onRetry: _load)
          : f == null
              ? const AppLoading()
              : ListView(children: [
                  DetailHeader(icon: Icons.landscape, title: "${f['name']}", subtitle: "Farmer: ${f['farmer']['name']} (${f['farmer']['farmer_no']})", status: "${f['status']}"),
                  DetailGroup('Details', children: [
                  AppTile(
                      leading: const Icon(Icons.place),
                      title: Text([f['county'], f['subcounty'], f['ward']].where((e) => e != null).join(' › '))),
                  if (f['area'] != null)
                    AppTile(leading: const Icon(Icons.crop_square), title: Text("${f['area']} acres")),
                  if (f['latitude'] != null)
                    AppTile(
                        leading: const Icon(Icons.my_location),
                        title: Text("${f['latitude']}, ${f['longitude']}"),
                        subtitle: f['gps_accuracy_m'] != null ? Text("±${f['gps_accuracy_m']} m") : null),
                  if (pointOf(f) != null)
                    AppTile(
                        leading: const Icon(Icons.directions),
                        title: const Text('Directions'),
                        subtitle: const Text('Route to this farm'),
                        onTap: () => openDirections(context, pointOf(f)!)),
                  AppTile(
                      leading: const Icon(Icons.home_work),
                      title: Text("${f['apiary_count']} apiaries"),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ApiaryListScreen(farmUuid: widget.uuid)));
                        _load();
                      }),
                  ]),
                  if (_can('deactivate'))
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton(
                          onPressed: _toggle,
                          child: Text(f['status'] == 'active' ? 'Deactivate' : 'Reactivate')),
                    ),
                ]),
    );
  }
}

class FarmFormScreen extends StatefulWidget {
  final String? farmerUuid;
  final Map? existing;
  const FarmFormScreen({Key? key, this.farmerUuid, this.existing}) : super(key: key);
  @override
  State<FarmFormScreen> createState() => _FarmFormScreenState();
}

class _FarmFormScreenState extends State<FarmFormScreen> {
  late final _name = TextEditingController(text: widget.existing?['name']);
  late final _area = TextEditingController(text: widget.existing?['area']?.toString());
  late final _subText = TextEditingController(text: widget.existing?['subcounty']);
  late final _wardText = TextEditingController(text: widget.existing?['ward']);
  final _key = ApiClient.newIdempotencyKey();
  final _uuid = ApiClient.newIdempotencyKey();
  List _counties = [], _subs = [], _wards = [];
  int? _county, _sub, _ward;
  double? _lat, _lng, _acc;
  Map _fieldErrors = {};
  String? _error, _gpsMsg;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _county = e['county_id'];
      _sub = e['subcounty_id'];
      _ward = e['ward_id'];
      _lat = (e['latitude'] as num?)?.toDouble();
      _lng = (e['longitude'] as num?)?.toDouble();
      _acc = (e['gps_accuracy_m'] as num?)?.toDouble();
    }
    _init();
  }

  Future<void> _init() async {
    try {
      _counties = await _list("/v1/locations/counties");
      if (_county != null) await _loadSubs();
      if (_sub != null) await _loadWards();
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadSubs() async => _subs = await _list("/v1/locations/counties/$_county/subcounties");
  Future<void> _loadWards() async => _wards = await _list("/v1/locations/subcounties/$_sub/wards");

  Future<void> _captureGps() async {
    setState(() => _gpsMsg = 'Locating…');
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        setState(() => _gpsMsg = 'Location permission denied');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best);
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
    });
    final body = <String, dynamic>{
      "name": _name.text.trim(),
      "area": _area.text.trim(),
      "county_id": _county,
      "subcounty_id": _sub,
      "ward_id": _ward,
      if (_subs.isEmpty) "subcounty": _subText.text.trim(),
      if (_wards.isEmpty) "ward": _wardText.text.trim(),
      "latitude": _lat,
      "longitude": _lng,
      "gps_accuracy_m": _acc,
    };
    try {
      if (widget.existing == null) {
        await ApiClient.instance.request("POST", "/v1/farms",
            body: {...body, "uuid": _uuid, "farmer_uuid": widget.farmerUuid},
            idempotencyKey: _key);
      } else {
        await ApiClient.instance.request("PATCH", "/v1/farms/${widget.existing!['uuid']}", body: body);
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      _error = e.message;
      if (e.details is Map) _fieldErrors = e.details;
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _drop(String label, List items, int? value, String errKey, void Function(int?) onChanged) =>
      DropdownButtonFormField<int>(
        value: items.any((e) => e['id'] == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, errorText: _fieldErrors[errKey]),
        items: [for (final i in items) DropdownMenuItem<int>(value: i['id'] as int, child: Text("${i['name']}"))],
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text(widget.existing == null ? 'New farm' : 'Edit farm'),
        backgroundColor: Globals.swatchColor,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: InputDecoration(labelText: 'Farm name', errorText: _fieldErrors['name'])),
        TextField(
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Area (acres, optional)', errorText: _fieldErrors['area'])),
        _drop('County', _counties, _county, 'county_id', (v) async {
          _county = v;
          _sub = _ward = null;
          _subs = _wards = [];
          if (v != null) await _loadSubs();
          if (mounted) setState(() {});
        }),
        if (_subs.isNotEmpty)
          _drop('Subcounty', _subs, _sub, 'subcounty_id', (v) async {
            _sub = v;
            _ward = null;
            _wards = [];
            if (v != null) await _loadWards();
            if (mounted) setState(() {});
          })
        else if (_county != null)
          TextField(controller: _subText, decoration: const InputDecoration(labelText: 'Subcounty')),
        if (_wards.isNotEmpty)
          _drop('Ward', _wards, _ward, 'ward_id', (v) => setState(() => _ward = v))
        else if (_county != null)
          TextField(controller: _wardText, decoration: const InputDecoration(labelText: 'Ward')),
        const SizedBox(height: 12),
        AppTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.my_location),
          title: Text(_lat == null ? 'No GPS captured' : "${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}"),
          subtitle: Text(_gpsMsg ?? _fieldErrors['latitude'] ?? (_acc != null ? "±${_acc!.toStringAsFixed(0)} m" : '')),
          trailing: TextButton(onPressed: _captureGps, child: const Text('Capture')),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save')),
      ]),
    );
  }
}
