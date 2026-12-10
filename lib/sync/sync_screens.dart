import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../lifecycle/lifecycle_screens.dart';
import 'outbox.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

String _fmt(DateTime d) =>
    "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

bool _can(String p) => ApiClient.instance.session?.can(p) ?? false;

/// Shared bits of the inspection and harvest forms: date, photos, result handling.
mixin _FormBits<T extends StatefulWidget> on State<T> {
  final photos = <XFile>[];
  bool busy = false;
  String? error;
  Map fieldErrors = {};

  InputDecoration dec(String label, [String? field]) =>
      InputDecoration(labelText: label, errorText: fieldErrors[field]?.toString());

  Future<void> addPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
    if (x != null) setState(() => photos.add(x));
  }

  Widget photoRow() => Wrap(spacing: 8, children: [
        for (final x in photos) Chip(label: Text(x.name.length > 14 ? '…${x.name.substring(x.name.length - 12)}' : x.name), onDeleted: () => setState(() => photos.remove(x))),
        ActionChip(avatar: const Icon(Icons.photo_camera, size: 18), label: const Text('Add photo'), onPressed: photos.length >= 10 ? null : addPhoto),
      ]);

  /// Builds the parent operation plus one dependent op per photo, then submits them together.
  Future<void> send(String type, Map<String, dynamic> data, String label, String imageType) async {
    setState(() {
      busy = true;
      error = null;
      fieldErrors = {};
    });
    final parent = Outbox.op(type, data, label, opUuid: ApiClient.newIdempotencyKey());
    final ops = <Map<String, dynamic>>[parent];
    for (final x in photos) {
      final id = ApiClient.newIdempotencyKey();
      final kept = await Outbox.instance.keepPhoto(x.path, id);
      ops.add(Outbox.op(imageType, {'owner_uuid': data['uuid'], 'uuid': id, 'image_path': kept}, "$label photo", dependsOn: parent['op_uuid'] as String));
    }
    final r = await Outbox.instance.submit(ops);
    if (!mounted) return;
    if (r.saved || r.queued) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(r.saved ? 'Saved and confirmed by the server' : 'No connection: saved on this device, NOT yet confirmed. It will sync automatically.')));
      Navigator.pop(context, true);
    } else {
      for (final o in ops.skip(1)) {
        Outbox.instance.discardLocalPhoto("${(o['data'] as Map)['image_path']}");
      }
      setState(() {
        busy = false;
        error = r.message;
        fieldErrors = r.details ?? {};
      });
    }
  }
}

class InspectionFormScreen extends StatefulWidget {
  final String hiveUuid;
  final String hiveLabel;
  const InspectionFormScreen({Key? key, required this.hiveUuid, required this.hiveLabel}) : super(key: key);
  @override
  State<InspectionFormScreen> createState() => _InspectionFormState();
}

class _InspectionFormState extends State<InspectionFormScreen> with _FormBits {
  final _uuid = ApiClient.newIdempotencyKey();
  DateTime _on = DateTime.now();
  String _kind = 'scheduled';
  String _cond = 'good';
  String? _queen, _comb, _maturity;
  final _pests = TextEditingController(), _water = TextEditingController(), _hive = TextEditingController(), _action = TextEditingController();
  final _next = TextEditingController(), _notes = TextEditingController(), _manual = TextEditingController();
  double? _lat, _lng, _acc;
  DateTime? _gpsAt;
  bool _manualGps = false;
  final _latC = TextEditingController(), _lngC = TextEditingController();

  Future<void> _gps() async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        setState(() {
          _manualGps = true;
          error = 'Location permission denied. Enter the location manually with a reason, or allow it in settings.';
        });
        return;
      }
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _acc = pos.accuracy;
        _gpsAt = DateTime.now().toUtc();
        _manualGps = false;
        error = null;
      });
    } catch (_) {
      setState(() {
        _manualGps = true;
        error = 'Could not get a location fix. Enter it manually with a reason.';
      });
    }
  }

  String? _opt(String? v) => v == null || v.trim().isEmpty ? null : v.trim();

  Future<void> _save() async {
    final d = <String, dynamic>{
      'uuid': _uuid, 'inspected_on': _fmt(_on), 'kind': _kind, 'colony_condition': _cond, 'hive_uuid': widget.hiveUuid,
      if (_queen != null) 'queen_observation': _queen,
      if (_comb != null) 'comb_condition': _comb,
      if (_maturity != null) 'honey_maturity': _maturity,
      if (_opt(_pests.text) != null) 'pests_disease': _opt(_pests.text),
      if (_opt(_water.text) != null) 'water_forage': _opt(_water.text),
      if (_opt(_hive.text) != null) 'hive_condition': _opt(_hive.text),
      if (_opt(_action.text) != null) 'action_taken': _opt(_action.text),
      if (_opt(_next.text) != null) 'next_inspection_on': _opt(_next.text),
      if (_opt(_notes.text) != null) 'notes': _opt(_notes.text),
    };
    if (_manualGps) {
      final la = double.tryParse(_latC.text.trim()), ln = double.tryParse(_lngC.text.trim());
      if (la != null && ln != null) {
        d['latitude'] = la;
        d['longitude'] = ln;
        d['gps_manual_reason'] = _manual.text.trim();
      }
    } else if (_lat != null) {
      d['latitude'] = _lat;
      d['longitude'] = _lng;
      d['gps_accuracy_m'] = _acc;
      d['gps_captured_at'] = _gpsAt!.toIso8601String();
    }
    await send('inspection', d, 'Inspection ${widget.hiveLabel} ${_fmt(_on)}', 'inspection_image');
  }

  Widget _dd(String label, String? v, List<String> items, ValueChanged<String?> on, [String? field, bool nullable = false]) =>
      DropdownButtonFormField<String>(
        value: v,
        isExpanded: true,
        decoration: dec(label, field),
        items: [if (nullable) const DropdownMenuItem<String>(value: null, child: Text('—')), for (final i in items) DropdownMenuItem(value: i, child: Text(i.replaceAll('_', ' ')))],
        onChanged: on,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text('Inspect ${widget.hiveLabel}'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Date: ${_fmt(_on)}'),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _on, firstDate: DateTime(2020), lastDate: DateTime.now());
            if (d != null) setState(() => _on = d);
          },
        ),
        _dd('Type', _kind, ['scheduled', 'ad_hoc', 'maintenance'], (v) => setState(() => _kind = v!), 'kind'),
        _dd('Colony strength / condition', _cond, ['strong', 'good', 'weak', 'queenless', 'diseased', 'pests', 'absconded'], (v) => setState(() => _cond = v!), 'colony_condition'),
        _dd('Queen observation', _queen, ['seen', 'eggs_seen', 'not_seen', 'queenless_suspected'], (v) => setState(() => _queen = v), 'queen_observation', true),
        _dd('Comb condition', _comb, ['intact', 'partial', 'removed'], (v) => setState(() => _comb = v), 'comb_condition', true),
        _dd('Honey maturity', _maturity, ['not_ready', 'approaching', 'ready'], (v) => setState(() => _maturity = v), 'honey_maturity', true),
        TextField(controller: _pests, decoration: dec('Pests / disease', 'pests_disease')),
        TextField(controller: _water, decoration: dec('Water / forage', 'water_forage')),
        TextField(controller: _hive, decoration: dec('Hive condition', 'hive_condition')),
        TextField(controller: _action, decoration: dec('Action taken', 'action_taken')),
        TextField(controller: _next, decoration: dec('Next inspection (YYYY-MM-DD)', 'next_inspection_on')),
        TextField(controller: _notes, decoration: dec('Notes', 'notes')),
        const SizedBox(height: 8),
        Row(children: [
          OutlinedButton.icon(onPressed: _gps, icon: const Icon(Icons.my_location), label: const Text('Capture location')),
          const SizedBox(width: 8),
          TextButton(onPressed: () => setState(() => _manualGps = !_manualGps), child: Text(_manualGps ? 'Use GPS' : 'Enter manually')),
        ]),
        if (_lat != null && !_manualGps) Text("${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)} (±${_acc!.toStringAsFixed(0)} m)"),
        if (_manualGps) ...[
          TextField(controller: _latC, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: dec('Latitude', 'latitude')),
          TextField(controller: _lngC, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: dec('Longitude')),
          TextField(controller: _manual, decoration: dec('Reason for manual location', 'gps_manual_reason')),
        ],
        const SizedBox(height: 8),
        photoRow(),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save inspection')),
      ]),
    );
  }
}

class HarvestFormScreen extends StatefulWidget {
  final String hiveUuid;
  final String hiveLabel;
  const HarvestFormScreen({Key? key, required this.hiveUuid, required this.hiveLabel}) : super(key: key);
  @override
  State<HarvestFormScreen> createState() => _HarvestFormState();
}

class _HarvestFormState extends State<HarvestFormScreen> with _FormBits {
  final _uuid = ApiClient.newIdempotencyKey();
  DateTime _on = DateTime.now();
  final _honey = TextEditingController(), _wax = TextEditingController(), _gross = TextEditingController(), _method = TextEditingController(text: 'smoke');
  final _moisture = TextEditingController(), _notes = TextEditingController(), _exception = TextEditingController();
  String _comb = 'intact';
  bool _completed = true;

  String? _opt(String v) => v.trim().isEmpty ? null : v.trim();

  Future<void> _save() async {
    final d = <String, dynamic>{
      'uuid': _uuid, 'hive_uuid': widget.hiveUuid, 'harvested_on': _fmt(_on),
      'honey_kg': double.tryParse(_honey.text.trim()) ?? 0, 'wax_kg': double.tryParse(_wax.text.trim()) ?? 0,
      'method': _method.text.trim(), 'cycle_completed': _completed,
      if (_completed) 'comb_condition': _comb,
      if (_opt(_gross.text) != null) 'gross_comb_kg': double.tryParse(_gross.text.trim()) ?? _gross.text.trim(),
      if (_opt(_moisture.text) != null) 'moisture_pct': double.tryParse(_moisture.text.trim()) ?? _moisture.text.trim(),
      if (_opt(_notes.text) != null) 'notes': _opt(_notes.text),
      if (_opt(_exception.text) != null) 'maturity_exception_reason': _opt(_exception.text),
    };
    await send('harvest', d, 'Harvest ${widget.hiveLabel} ${_fmt(_on)}', 'harvest_image');
  }

  TextInputType get _num => const TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text('Harvest ${widget.hiveLabel}'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Date: ${_fmt(_on)}'),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _on, firstDate: DateTime(2020), lastDate: DateTime.now());
            if (d != null) setState(() => _on = d);
          },
        ),
        TextField(controller: _honey, keyboardType: _num, decoration: dec('Honey net weight (kg)', 'honey_kg')),
        TextField(controller: _wax, keyboardType: _num, decoration: dec('Wax (kg)', 'wax_kg')),
        TextField(controller: _gross, keyboardType: _num, decoration: dec('Gross comb weight (kg, optional)', 'gross_comb_kg')),
        TextField(controller: _moisture, keyboardType: _num, decoration: dec('Moisture % (optional)', 'moisture_pct')),
        TextField(controller: _method, decoration: dec('Harvest method', 'method')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('This completes the harvest cycle'), value: _completed, onChanged: (v) => setState(() => _completed = v)),
        if (_completed)
          DropdownButtonFormField<String>(
            value: _comb,
            decoration: dec('Comb condition after harvest', 'comb_condition'),
            items: [for (final i in ['intact', 'partial', 'removed']) DropdownMenuItem(value: i, child: Text(i))],
            onChanged: (v) => setState(() => _comb = v!),
          ),
        TextField(controller: _exception, decoration: dec('Maturity exception reason (only if not verified; administrator only)', 'maturity_exception_reason')),
        TextField(controller: _notes, decoration: dec('Notes', 'notes')),
        const SizedBox(height: 8),
        photoRow(),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save harvest')),
      ]),
    );
  }
}

/// Opened from a QR scan when offline: actions for a cached hive.
class HiveActionScreen extends StatelessWidget {
  final Map hive;
  const HiveActionScreen({Key? key, required this.hive}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final label = "${hive['number']}";
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text('Hive $label'), backgroundColor: Globals.swatchColor),
      body: ListView(children: [
        AppTile(title: Text("$label · ${hive['apiary']['name']}"), subtitle: Text("${hive['farm']['name']} · ${hive['farmer']['name']}\nState: ${"${hive['state']}".replaceAll('_', ' ')} (as of the last download)"), isThreeLine: true),
        const AppTile(leading: Icon(Icons.cloud_off), title: Text('Offline: records are saved on this device and sent when you are connected.')),
        if (_can('inspection.create')) AppTile(leading: const Icon(Icons.fact_check), title: const Text('Record inspection'), onTap: () => go(InspectionFormScreen(hiveUuid: "${hive['uuid']}", hiveLabel: label))),
        if (_can('harvest.create')) AppTile(leading: const Icon(Icons.opacity), title: const Text('Record harvest'), onTap: () => go(HarvestFormScreen(hiveUuid: "${hive['uuid']}", hiveLabel: label))),
        if (_can('lifecycle.record')) AppTile(leading: const Icon(Icons.add_task), title: const Text('Record lifecycle event'), onTap: () => go(EventFormScreen(hiveUuid: "${hive['uuid']}", state: "${hive['state']}"))),
      ]),
    );
  }
}

/// Everything waiting on this device, with the truth about each record.
class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({Key? key}) : super(key: key);
  @override
  State<SyncStatusScreen> createState() => _SyncStatusState();
}

class _SyncStatusState extends State<SyncStatusScreen> {
  List<OutboxOp> _ops = [];
  String? _msg;

  @override
  void initState() {
    super.initState();
    Outbox.instance.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Outbox.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final o = await Outbox.instance.list();
    if (mounted) setState(() => _ops = o);
  }

  Future<void> _download() async {
    try {
      final n = await Outbox.instance.refreshHiveCache();
      setState(() => _msg = 'Downloaded $n assigned hives for offline use.');
    } on ApiException catch (e) {
      setState(() => _msg = e.message);
    }
  }

  (IconData, Color, String) _look(OutboxOp o) {
    switch (o.status) {
      case 'conflict':
        return (Icons.warning_amber, Colors.orange, 'Conflict: the server history disagrees. Review, then retry or discard.');
      case 'failed':
        return (Icons.error_outline, Colors.red, 'Rejected by the server');
      default:
        return (Icons.schedule, Colors.blueGrey, 'Waiting to sync — not yet confirmed by the server');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ob = Outbox.instance;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Sync status'), backgroundColor: Globals.swatchColor),
      body: Column(children: [
        AppTile(
          title: Text(_ops.isEmpty ? 'Everything is synced' : '${_ops.length} record(s) not confirmed by the server'),
          subtitle: Text([if (ob.lastSyncAt != null) 'Last attempt ${ob.lastSyncAt}', if (ob.lastError != null) ob.lastError!, if (_msg != null) _msg!].join('\n')),
          isThreeLine: ob.lastError != null || _msg != null,
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          FilledButton.icon(onPressed: ob.syncing ? null : () => ob.sync(), icon: const Icon(Icons.sync), label: Text(ob.syncing ? 'Syncing…' : 'Sync now')),
          const SizedBox(width: 8),
          OutlinedButton.icon(onPressed: _download, icon: const Icon(Icons.download), label: const Text('Download my hives')),
        ]),
        const Divider(),
        Expanded(
          child: ListView(children: [
            for (final o in _ops)
              Builder(builder: (_) {
                final (icon, color, text) = _look(o);
                return AppTile(
                  leading: Icon(icon, color: color),
                  title: Text(o.label),
                  subtitle: Text(o.message == null ? text : '$text\n${o.message}'),
                  isThreeLine: o.message != null,
                  trailing: o.status == 'conflict' || o.status == 'failed'
                      ? PopupMenuButton<String>(
                          onSelected: (v) => v == 'retry' ? ob.retry(o.opUuid) : ob.discard(o.opUuid),
                          itemBuilder: (_) => const [PopupMenuItem(value: 'retry', child: Text('Retry')), PopupMenuItem(value: 'discard', child: Text('Discard'))])
                      : null,
                );
              }),
          ]),
        ),
      ]),
    );
  }
}
