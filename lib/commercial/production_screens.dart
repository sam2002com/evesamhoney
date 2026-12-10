import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config.dart';
import 'commercial_common.dart';
import 'commercial_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

/// Production officer screens (FR-15, FR-16): processing work orders, SKUs and packaging runs. Online only; the
/// server checks released lots, stock, and mass/weight balance, and its message is shown when it refuses.

Future<List<Map>> _lots(Map<String, String> q) async {
  final r = await cApi.request("GET", "/v1/stock/lots", query: {...q, 'status': 'released', 'in_stock': '1', 'per_page': '100'});
  return (r['data'] as List).cast<Map>();
}

String _woColor(String s) => s == 'completed' ? 'released' : (s == 'cancelled' ? 'rejected' : (s == 'in_progress' ? 'quarantine' : 'closed'));

// ------------------------------------------------------------ processing orders

class ProcessingListScreen extends StatefulWidget {
  const ProcessingListScreen({Key? key}) : super(key: key);
  @override
  State<ProcessingListScreen> createState() => _ProcessingListState();
}

class _ProcessingListState extends State<ProcessingListScreen> {
  final _p = CPager('/v1/processing/orders', {});
  bool _first = true;

  Future<void> _load() async {
    setState(() => _first = true);
    await _p.reset();
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Processing'), backgroundColor: Globals.swatchColor),
      floatingActionButton: cCan('processing.manage')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor,
              onPressed: () async {
                final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ProcessingFormScreen()));
                if (done == true) _load();
              },
              child: const Icon(Icons.add))
          : null,
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No work orders yet.'))),
                    for (final w in _p.rows)
                      AppTile(
                        title: Text("${w['number']}  ·  ${w['family']}"),
                        subtitle: Text("In ${cKg(w['input_kg'])}${w['output_kg'] != null ? '  ·  out ${cKg(w['output_kg'])}  ·  yield ${w['yield_pct']}%' : ''}\nPlanned ${w['planned_on']}"),
                        isThreeLine: true,
                        trailing: cChip("${w['status']}".replaceAll('in_progress', 'in progress')),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProcessingDetailScreen(uuid: "${w['uuid']}")));
                          _load();
                        },
                      ),
                    if (_p.more)
                      TextButton(
                          onPressed: () async {
                            await _p.next();
                            if (mounted) setState(() {});
                          },
                          child: Text('Load more (${_p.rows.length} of ${_p.total})')),
                  ]),
                ),
    );
  }
}

class ProcessingFormScreen extends StatefulWidget {
  const ProcessingFormScreen({Key? key}) : super(key: key);
  @override
  State<ProcessingFormScreen> createState() => _ProcessingFormState();
}

class _ProcessingFormState extends State<ProcessingFormScreen> {
  final _uuid = const Uuid().v4();
  List<Map> _available = [];
  final _picked = <String, TextEditingController>{};
  final _loc = <String, String>{};
  final _operator = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;
  Map? _fe;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final all = [...await _lots({'item': 'raw_honey'}), ...await _lots({'item': 'bulk_honey'}), ...await _lots({'item': 'raw_wax'})];
        if (mounted) setState(() => _available = all);
      } catch (e) {
        if (mounted) setState(() => _error = cMsg(e));
      }
    }();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fe = null;
    });
    try {
      final inputs = [
        for (final e in _picked.entries)
          {'lot_uuid': e.key, 'location': _loc[e.key] ?? 'MAIN', 'qty_kg': double.tryParse(e.value.text.trim()) ?? 0}
      ];
      await cApi.request("POST", "/v1/processing/orders",
          body: {'uuid': _uuid, 'planned_on': cToday(), 'inputs': inputs, if (_operator.text.trim().isNotEmpty) 'operator': _operator.text.trim(), if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim()},
          idempotencyKey: _uuid);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _error = cMsg(e);
        if (e is ApiException && e.details is Map) _fe = e.details as Map;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('New work order'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Select released input lots (honey and wax cannot be mixed)', style: Theme.of(context).textTheme.titleMedium),
        if (_available.isEmpty && _error == null) const Padding(padding: EdgeInsets.all(12), child: Text('No released stock available. Release lots in the quality queue first.')),
        for (final l in _available)
          Builder(builder: (c) {
            final id = "${l['uuid']}";
            final locs = (l['locations'] as Map).keys.cast<String>().toList();
            final on = _picked.containsKey(id);
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: on,
                    title: Text("${l['lot_no']}  ·  ${"${l['item']}".replaceAll('_', ' ')}"),
                    subtitle: Text("${cKg(l['qty_kg'])} on hand  ·  batch ${l['batch_no'] ?? '-'}"),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _picked[id] = TextEditingController(text: "${l['qty_kg']}");
                        _loc[id] = locs.contains('MAIN') ? 'MAIN' : (locs.isNotEmpty ? locs.first : 'MAIN');
                      } else {
                        _picked.remove(id);
                      }
                    }),
                  ),
                  if (on)
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: locs.contains(_loc[id]) ? _loc[id] : (locs.isNotEmpty ? locs.first : null),
                          decoration: const InputDecoration(labelText: 'Take from'),
                          items: [for (final x in locs) DropdownMenuItem(value: x, child: Text("$x  (${cKg((l['locations'] as Map)[x], '')})"))],
                          onChanged: (v) => setState(() => _loc[id] = v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _picked[id], keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Quantity (kg)'))),
                    ]),
                ]),
              ),
            );
          }),
        TextField(controller: _operator, decoration: const InputDecoration(labelText: 'Operator (optional)')),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        if (_fe != null) for (final e in _fe!.entries) Text("${e.key}: ${e.value}", style: const TextStyle(color: Colors.red)),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy || _picked.isEmpty ? null : _save, child: Text(_busy ? 'Saving...' : 'Create work order')),
      ]),
    );
  }
}

class ProcessingDetailScreen extends StatefulWidget {
  final String uuid;
  const ProcessingDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<ProcessingDetailScreen> createState() => _ProcessingDetailState();
}

class _ProcessingDetailState extends State<ProcessingDetailScreen> {
  Map? _w;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await cApi.request("GET", "/v1/processing/orders/${widget.uuid}");
      if (mounted) setState(() => _w = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Future<void> _call(String path, Map<String, dynamic> body, String done) async {
    setState(() => _busy = true);
    try {
      await cApi.request("POST", "/v1/processing/orders/${widget.uuid}/$path", body: body, idempotencyKey: ApiClient.newIdempotencyKey());
      if (mounted) cToast(context, done);
      await _load();
    } catch (e) {
      if (mounted) {
        var m = cMsg(e);
        if (e is ApiException && e.code == 'mass_balance_failed' && e.details is Map) {
          final d = e.details as Map;
          m = "Mass balance is off by ${d['difference_kg']} kg; the allowance is ${d['tolerance_kg']} kg (${d['tolerance_pct']}%). Check the outputs and loss.";
        }
        await showDialog(context: context, builder: (c) => AlertDialog(title: const Text('Not done'), content: Text(m), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _step() async {
    String kind = 'extraction';
    final op = TextEditingController();
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Record a step'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'Step'),
                items: [for (final k in ['extraction', 'filtering', 'settling', 'blending', 'other']) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => set(() => kind = v!)),
            TextField(controller: op, decoration: const InputDecoration(labelText: 'Operator (optional)')),
            TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok != true) return;
    await _call('steps', {'uuid': const Uuid().v4(), 'kind': kind, 'performed_on': cToday(), if (op.text.trim().isNotEmpty) 'operator': op.text.trim(), if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim()}, 'Step recorded');
  }

  Future<void> _complete() async {
    final w = _w!;
    final outs = <TextEditingController>[TextEditingController()];
    final loss = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text("Complete (input ${cKg(w['input_kg'])})"),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < outs.length; i++)
                TextField(controller: outs[i], keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Output lot ${i + 1} (kg)')),
              TextButton.icon(onPressed: () => set(() => outs.add(TextEditingController())), icon: const Icon(Icons.add), label: const Text('Another output lot')),
              TextField(controller: loss, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Loss (kg)')),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Complete'))],
        ),
      ),
    );
    if (ok != true) return;
    await _call('complete', {
      'outputs': [for (final o in outs) if (o.text.trim().isNotEmpty) {'qty_kg': double.tryParse(o.text.trim()) ?? 0}],
      'loss_kg': double.tryParse(loss.text.trim()) ?? 0,
    }, 'Work order completed; output lots are in quarantine awaiting quality');
  }

  Future<void> _cancel() async {
    final reason = await cAskReason(context, 'Cancel this work order');
    if (reason == null) return;
    await _call('cancel', {'reason': reason}, 'Cancelled; any issued stock was put back');
  }

  @override
  Widget build(BuildContext context) {
    final w = _w;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(w == null ? 'Work order' : "${w['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : w == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    Row(children: [Expanded(child: Text("${w['family']} processing", style: Theme.of(context).textTheme.titleLarge)), cChip(_woColor("${w['status']}") == 'closed' ? 'closed' : "${w['status']}".replaceAll('in_progress', 'in progress'))]),
                    Text("Planned ${w['planned_on']}${w['operator'] != null ? '  ·  ${w['operator']}' : ''}"),
                    Text("Input ${cKg(w['input_kg'])}${w['output_kg'] != null ? '  ·  output ${cKg(w['output_kg'])}  ·  loss ${cKg(w['loss_kg'])}  ·  yield ${w['yield_pct']}%' : ''}"),
                    if (w['cancel_reason'] != null) Text("Cancelled: ${w['cancel_reason']}"),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      if (w['status'] == 'draft' && cCan('processing.manage'))
                        ElevatedButton.icon(onPressed: _busy ? null : () => _call('start', {}, 'Started; inputs issued from stock'), icon: const Icon(Icons.play_arrow), label: const Text('Start')),
                      if (w['status'] == 'in_progress' && cCan('processing.manage'))
                        OutlinedButton.icon(onPressed: _busy ? null : _step, icon: const Icon(Icons.playlist_add), label: const Text('Record step')),
                      if (w['status'] == 'in_progress' && cCan('processing.complete'))
                        ElevatedButton.icon(onPressed: _busy ? null : _complete, icon: const Icon(Icons.done_all), label: const Text('Complete')),
                      if ((w['status'] == 'draft' || w['status'] == 'in_progress') && cCan('processing.manage'))
                        OutlinedButton.icon(onPressed: _busy ? null : _cancel, icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel')),
                    ]),
                    const Divider(height: 28),
                    Text('Inputs', style: Theme.of(context).textTheme.titleMedium),
                    for (final i in w['inputs'] as List)
                      AppTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${i['lot_no']}  ·  ${cKg(i['qty_kg'])} from ${i['location']}"), subtitle: Text("${"${i['item']}".replaceAll('_', ' ')}  ·  batch ${i['batch_no'] ?? '-'}")),
                    if ((w['outputs'] as List).isNotEmpty) ...[
                      const Divider(height: 28),
                      Text('Output lots (open to sample and release)', style: Theme.of(context).textTheme.titleMedium),
                      for (final o in w['outputs'] as List)
                        AppTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text("${o['lot_no']}  ·  ${cKg(o['qty_kg'])}"),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotDetailScreen(uuid: "${o['lot_uuid']}")));
                              _load();
                            }),
                    ],
                    if ((w['steps'] as List).isNotEmpty) ...[
                      const Divider(height: 28),
                      Text('Steps', style: Theme.of(context).textTheme.titleMedium),
                      for (final s in w['steps'] as List) AppTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${s['kind']}  ·  ${s['performed_on']}"), subtitle: Text("${s['operator'] ?? ''} ${s['notes'] ?? ''}")),
                    ],
                  ]),
                ),
    );
  }
}

// ------------------------------------------------------------ SKUs

class SkuListScreen extends StatefulWidget {
  const SkuListScreen({Key? key}) : super(key: key);
  @override
  State<SkuListScreen> createState() => _SkuListState();
}

class _SkuListState extends State<SkuListScreen> {
  final _p = CPager('/v1/skus', {});
  bool _first = true;

  Future<void> _load() async {
    setState(() => _first = true);
    await _p.reset();
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _edit([Map? s]) async {
    final code = TextEditingController(text: s?['code'] ?? '');
    final name = TextEditingController(text: s?['name'] ?? '');
    final size = TextEditingController(text: s == null ? '' : "${s['pack_size_g']}");
    final price = TextEditingController(text: s?['list_price'] == null ? '' : "${s?['list_price']}");
    final shelf = TextEditingController(text: s?['shelf_life_days'] == null ? '' : "${s?['shelf_life_days']}");
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s == null ? 'New SKU' : 'Edit SKU'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: code, decoration: const InputDecoration(labelText: 'Code')),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Product name')),
            TextField(controller: size, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pack size (grams)')),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'List price (KES, optional)')),
            TextField(controller: shelf, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Shelf life (days, optional)')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
      ),
    );
    if (ok != true) return;
    final body = {
      'code': code.text.trim(),
      'name': name.text.trim(),
      'pack_size_g': int.tryParse(size.text.trim()) ?? 0,
      'list_price': price.text.trim().isEmpty ? null : double.tryParse(price.text.trim()),
      'shelf_life_days': shelf.text.trim().isEmpty ? null : int.tryParse(shelf.text.trim()),
    };
    try {
      if (s == null) {
        await cApi.request("POST", "/v1/skus", body: body, idempotencyKey: ApiClient.newIdempotencyKey());
      } else {
        await cApi.request("PATCH", "/v1/skus/${s['uuid']}", body: body);
      }
      _load();
    } catch (e) {
      if (mounted) {
        var m = cMsg(e);
        if (e is ApiException && e.details is Map) m = "$m ${(e.details as Map).values.join(' ')}";
        cToast(context, m);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('SKUs'), backgroundColor: Globals.swatchColor),
      floatingActionButton: cCan('packaging.manage') ? FloatingActionButton(backgroundColor: Globals.swatchColor, onPressed: () => _edit(), child: const Icon(Icons.add)) : null,
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : ListView(children: [
                  if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No SKUs yet.'))),
                  for (final s in _p.rows)
                    AppTile(
                      title: Text("${s['code']}  ·  ${s['name']}"),
                      subtitle: Text("${s['pack_size_g']} g${s['list_price'] != null ? '  ·  KES ${cKg(s['list_price'], '')}' : ''}${s['shelf_life_days'] != null ? '  ·  shelf life ${s['shelf_life_days']} d' : ''}"),
                      trailing: cChip("${s['status']}" == 'active' ? 'released' : 'closed'),
                      onTap: cCan('packaging.manage') ? () => _edit(s) : null,
                    ),
                ]),
    );
  }
}

// ------------------------------------------------------------ packaging runs

class PackagingRunListScreen extends StatefulWidget {
  const PackagingRunListScreen({Key? key}) : super(key: key);
  @override
  State<PackagingRunListScreen> createState() => _RunListState();
}

class _RunListState extends State<PackagingRunListScreen> {
  final _p = CPager('/v1/packaging/runs', {});
  bool _first = true;

  Future<void> _load() async {
    setState(() => _first = true);
    await _p.reset();
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Packaging'), backgroundColor: Globals.swatchColor, actions: [
        if (cCan('packaging.read')) IconButton(tooltip: 'SKUs', icon: const Icon(Icons.sell), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkuListScreen()))),
      ]),
      floatingActionButton: cCan('packaging.run')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor,
              onPressed: () async {
                final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const PackagingRunFormScreen()));
                if (done == true) _load();
              },
              child: const Icon(Icons.add))
          : null,
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No packaging runs yet.'))),
                    for (final r in _p.rows)
                      AppTile(
                        title: Text("${r['number']}  ·  ${r['sku']['name']}"),
                        subtitle: Text("${r['packs']} packs  ·  packed ${r['packed_on']}${r['expiry_on'] != null ? '  ·  BB ${r['expiry_on']}' : ''}"),
                        trailing: cChip("${r['finished_lot']['status']}"),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackagingRunDetailScreen(uuid: "${r['uuid']}"))),
                      ),
                    if (_p.more)
                      TextButton(
                          onPressed: () async {
                            await _p.next();
                            if (mounted) setState(() {});
                          },
                          child: Text('Load more (${_p.rows.length} of ${_p.total})')),
                  ]),
                ),
    );
  }
}

class PackagingRunFormScreen extends StatefulWidget {
  const PackagingRunFormScreen({Key? key}) : super(key: key);
  @override
  State<PackagingRunFormScreen> createState() => _RunFormState();
}

class _RunFormState extends State<PackagingRunFormScreen> {
  final _uuid = const Uuid().v4();
  List<Map> _skus = [], _bulk = [], _mats = [];
  String? _sku, _bulkLot, _matLot, _bulkLoc;
  final _bulkKg = TextEditingController();
  final _packs = TextEditingController();
  final _matUnits = TextEditingController();
  final _waste = TextEditingController(text: '0');
  bool _busy = false;
  String? _error;
  Map? _fe;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final s = (await cApi.request("GET", "/v1/skus", query: {'status': 'active', 'per_page': '100'}))['data'] as List;
        final b = await _lots({'item': 'bulk_honey'});
        final m = await _lots({'item': 'packaging'});
        if (mounted) setState(() { _skus = s.cast<Map>(); _bulk = b; _mats = m; });
      } catch (e) {
        if (mounted) setState(() => _error = cMsg(e));
      }
    }();
  }

  Map? get _skuRow => _skus.cast<Map?>().firstWhere((s) => s!['uuid'] == _sku, orElse: () => null);
  Map? get _bulkRow => _bulk.cast<Map?>().firstWhere((s) => s!['uuid'] == _bulkLot, orElse: () => null);

  String _check() {
    final s = _skuRow;
    final packs = int.tryParse(_packs.text.trim());
    final bulk = double.tryParse(_bulkKg.text.trim());
    if (s == null || packs == null || bulk == null) return '';
    final packed = packs * (s['pack_size_g'] as num) / 1000;
    final diff = bulk - packed - (double.tryParse(_waste.text.trim()) ?? 0);
    return "Packed ${packed.toStringAsFixed(2)} kg; unexplained difference ${diff.toStringAsFixed(2)} kg (must be within the approved tolerance)";
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fe = null;
    });
    try {
      final packs = int.tryParse(_packs.text.trim()) ?? 0;
      await cApi.request("POST", "/v1/packaging/runs",
          body: {
            'uuid': _uuid,
            'sku_uuid': _sku,
            'bulk_lot_uuid': _bulkLot,
            'bulk_location': _bulkLoc ?? 'PROD',
            'bulk_kg': double.tryParse(_bulkKg.text.trim()) ?? 0,
            'material_lot_uuid': _matLot,
            'material_units': int.tryParse(_matUnits.text.trim()) ?? packs,
            'packs': packs,
            'waste_kg': double.tryParse(_waste.text.trim()) ?? 0,
            'packed_on': cToday(),
          },
          idempotencyKey: _uuid);
      if (mounted) {
        cToast(context, 'Packed. Finished stock and QR serials created.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() {
        _error = cMsg(e);
        if (e is ApiException && e.code == 'weight_reconciliation_failed' && e.details is Map) {
          final d = e.details as Map;
          _error = "Weight does not reconcile: difference ${d['difference_kg']} kg, allowed ${d['tolerance_kg']} kg. Check packs, bulk used and waste.";
        } else if (e is ApiException && e.details is Map) {
          _fe = e.details as Map;
        }
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locs = (_bulkRow?['locations'] as Map?)?.keys.cast<String>().toList() ?? <String>[];
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('New packaging run'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          value: _sku,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'SKU', errorText: _fe?['sku_uuid']?.toString()),
          items: [for (final s in _skus) DropdownMenuItem(value: "${s['uuid']}", child: Text("${s['code']}  ·  ${s['name']} (${s['pack_size_g']} g)", overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _sku = v),
        ),
        DropdownButtonFormField<String>(
          value: _bulkLot,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'Bulk honey lot (released)', errorText: _fe?['bulk_lot_uuid']?.toString()),
          items: [for (final b in _bulk) DropdownMenuItem(value: "${b['uuid']}", child: Text("${b['lot_no']}  ·  ${cKg(b['qty_kg'])}", overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() {
            _bulkLot = v;
            final l = (_bulkRow?['locations'] as Map?)?.keys.cast<String>().toList() ?? <String>[];
            _bulkLoc = l.contains('PROD') ? 'PROD' : (l.isNotEmpty ? l.first : null);
          }),
        ),
        if (locs.length > 1)
          DropdownButtonFormField<String>(
              value: _bulkLoc, decoration: const InputDecoration(labelText: 'Take bulk from'), items: [for (final x in locs) DropdownMenuItem(value: x, child: Text(x))], onChanged: (v) => setState(() => _bulkLoc = v)),
        DropdownButtonFormField<String>(
          value: _matLot,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'Packaging material lot', errorText: _fe?['material_lot_uuid']?.toString()),
          items: [for (final m in _mats) DropdownMenuItem(value: "${m['uuid']}", child: Text("${m['lot_no']}  ·  ${m['batch_no']}  ·  ${cKg(m['qty_kg'], 'units')}", overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _matLot = v),
        ),
        TextField(controller: _bulkKg, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Bulk honey used (kg)', errorText: _fe?['bulk_kg']?.toString())),
        TextField(controller: _packs, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Packs made', errorText: _fe?['packs']?.toString())),
        TextField(controller: _matUnits, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Packaging units used (default: one per pack)', errorText: _fe?['material_units']?.toString())),
        TextField(controller: _waste, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Honey waste (kg)', errorText: _fe?['waste_kg']?.toString())),
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(_check(), style: Theme.of(context).textTheme.bodySmall)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy || _sku == null || _bulkLot == null || _matLot == null ? null : _save, child: Text(_busy ? 'Saving...' : 'Create run')),
      ]),
    );
  }
}

class PackagingRunDetailScreen extends StatefulWidget {
  final String uuid;
  const PackagingRunDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<PackagingRunDetailScreen> createState() => _RunDetailState();
}

class _RunDetailState extends State<PackagingRunDetailScreen> {
  Map? _r;
  List _serials = [];
  int _serialTotal = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final r = await cApi.request("GET", "/v1/packaging/runs/${widget.uuid}");
        final s = await cApi.request("GET", "/v1/packaging/runs/${widget.uuid}/serials", query: {'per_page': '100'});
        if (mounted) setState(() { _r = r['data'] as Map; _serials = s['data'] as List; _serialTotal = (s['meta']['total'] as num).toInt(); });
      } catch (e) {
        if (mounted) setState(() => _error = cMsg(e));
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(r == null ? 'Packaging run' : "${r['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : r == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(12), children: [
                  Text("${r['sku']['name']}", style: Theme.of(context).textTheme.titleLarge),
                  Text("${r['packs']} packs of ${r['sku']['pack_size_g']} g  ·  packed ${r['packed_on']}${r['expiry_on'] != null ? '  ·  best before ${r['expiry_on']}' : ''}"),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Weight reconciliation', style: Theme.of(context).textTheme.titleMedium),
                        Text("Bulk used ${cKg(r['reconciliation']['bulk_kg'])}  =  packed ${cKg(r['reconciliation']['packed_kg'])}  +  waste ${cKg(r['reconciliation']['waste_kg'])}  (difference ${cKg(r['reconciliation']['difference_kg'])})"),
                        Text("Packaging used ${r['reconciliation']['material_units_used']} units, ${r['reconciliation']['material_waste_units']} wasted"),
                      ]),
                    ),
                  ),
                  AppTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text("Finished lot ${r['finished_lot']['lot_no']}"),
                    trailing: cChip("${r['finished_lot']['status']}"),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotDetailScreen(uuid: "${r['finished_lot']['uuid']}"))),
                  ),
                  AppTile(contentPadding: EdgeInsets.zero, title: Text("Bulk lot ${r['bulk_lot']['lot_no']}"), subtitle: Text("Material ${r['material_lot']['name'] ?? ''} ${r['material_lot']['lot_no']}")),
                  const Divider(),
                  Text("Serials and QR tokens ($_serialTotal)", style: Theme.of(context).textTheme.titleMedium),
                  const Text('Tap a serial to copy its QR token for label printing.', style: TextStyle(fontSize: 12)),
                  for (final s in _serials)
                    AppTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text("${s['serial']}"),
                      subtitle: Text("${s['qr_token']}${s['flagged'] == true ? '  ·  flagged for review' : ''}"),
                      trailing: Text("${s['scans']} scans"),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: "${s['qr_token']}"));
                        cToast(context, 'Token copied');
                      },
                    ),
                  if (_serialTotal > _serials.length) Text("Showing the first ${_serials.length} serials."),
                ]),
    );
  }
}
