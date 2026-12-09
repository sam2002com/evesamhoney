import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config.dart';

/// Storekeeper and quality officer screens (FR-13, FR-14, FR-17). They work online only: the server owns stock
/// integrity, so a rejected action (insufficient stock, no passing sample...) is shown as the server's message.

final _api = ApiClient.instance;
bool _can(String p) => _api.session?.can(p) ?? false;
String _today() {
  final d = DateTime.now();
  return "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}

String _msg(Object e) => e is ApiException ? e.message : 'Something went wrong. Try again.';

void _toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String _kg(dynamic v, [String unit = 'kg']) {
  final n = (v is num) ? v.toDouble() : double.tryParse("$v") ?? 0;
  return "${n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2)} $unit";
}

Color _statusColor(String s) {
  switch (s) {
    case 'released':
      return Colors.green.shade700;
    case 'quarantine':
      return Colors.orange.shade800;
    case 'rejected':
    case 'recalled':
      return Colors.red.shade700;
    default:
      return Colors.grey.shade700;
  }
}

Widget _chip(String s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: _statusColor(s), borderRadius: BorderRadius.circular(10)),
      child: Text(s.replaceAll('_', ' '), style: const TextStyle(color: Colors.white, fontSize: 12)),
    );

Future<String?> _askReason(BuildContext c, String title, {String hint = 'Reason (at least 5 characters)'}) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, maxLength: 255, decoration: InputDecoration(labelText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        TextButton(
            onPressed: () {
              if (ctl.text.trim().length >= 5) Navigator.pop(d, ctl.text.trim());
            },
            child: const Text('Confirm')),
      ],
    ),
  );
}

/// Pages through a list endpoint; used by lots, deliveries and suppliers.
class _Pager {
  final String path;
  final Map<String, String> query;
  _Pager(this.path, this.query);
  final rows = <Map>[];
  int page = 0;
  int total = 0;
  bool loading = false;
  String? error;
  bool get more => rows.length < total;

  Future<void> next() async {
    if (loading) return;
    loading = true;
    error = null;
    try {
      final r = await _api.request("GET", path, query: {...query, 'page': "${page + 1}", 'per_page': '25'});
      page++;
      total = (r['meta']['total'] as num).toInt();
      rows.addAll((r['data'] as List).cast<Map>());
    } catch (e) {
      error = _msg(e);
    }
    loading = false;
  }

  Future<void> reset() async {
    rows.clear();
    page = 0;
    total = 0;
    await next();
  }
}

// ---------------------------------------------------------------- stock lots

class StockLotListScreen extends StatefulWidget {
  final String title;
  final String? status;
  const StockLotListScreen({Key? key, this.title = 'Stock', this.status}) : super(key: key);
  @override
  State<StockLotListScreen> createState() => _StockLotListState();
}

class _StockLotListState extends State<StockLotListScreen> {
  late String? _status = widget.status;
  String? _item;
  late _Pager _p;
  bool _first = true;

  _Pager _build() => _Pager('/v1/stock/lots', {if (_status != null) 'status': _status!, if (_item != null) 'item': _item!});

  Future<void> _load() async {
    _p = _build();
    setState(() => _first = true);
    await _p.next();
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _p = _build();
    _load();
  }

  Future<void> _receiveMaterial() async {
    final name = TextEditingController();
    final qty = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Receive packaging material'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Material (e.g. Jar 500g)')),
          TextField(controller: qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units received')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Receive')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.request("POST", "/v1/packaging/materials",
          body: {'uuid': const Uuid().v4(), 'name': name.text.trim(), 'qty_units': int.tryParse(qty.text.trim()) ?? 0}, idempotencyKey: ApiClient.newIdempotencyKey());
      if (mounted) _toast(context, 'Material received');
      _load();
    } catch (e) {
      if (mounted) _toast(context, _msg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), backgroundColor: Globals.swatchColor, actions: [
        if (_can('packaging.receive')) IconButton(tooltip: 'Receive packaging', icon: const Icon(Icons.inventory_2), onPressed: _receiveMaterial),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                value: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All')),
                  DropdownMenuItem(value: 'quarantine', child: Text('Quarantine')),
                  DropdownMenuItem(value: 'released', child: Text('Released')),
                  DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                  DropdownMenuItem(value: 'recalled', child: Text('Recalled')),
                  DropdownMenuItem(value: 'closed', child: Text('Closed')),
                ],
                onChanged: (v) {
                  _status = v;
                  _load();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String?>(
                value: _item,
                decoration: const InputDecoration(labelText: 'Item'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All')),
                  DropdownMenuItem(value: 'raw_honey', child: Text('Raw honey')),
                  DropdownMenuItem(value: 'raw_wax', child: Text('Raw wax')),
                  DropdownMenuItem(value: 'bulk_honey', child: Text('Bulk honey')),
                  DropdownMenuItem(value: 'bulk_wax', child: Text('Bulk wax')),
                  DropdownMenuItem(value: 'packaging', child: Text('Packaging')),
                  DropdownMenuItem(value: 'finished', child: Text('Finished')),
                ],
                onChanged: (v) {
                  _item = v;
                  _load();
                },
              ),
            ),
          ]),
        ),
        Expanded(
          child: _first
              ? const Center(child: CircularProgressIndicator())
              : _p.error != null && _p.rows.isEmpty
                  ? Center(child: Text(_p.error!))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(children: [
                        if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No lots match.'))),
                        for (final l in _p.rows)
                          ListTile(
                            title: Text("${l['lot_no']}  ·  ${"${l['item']}".replaceAll('_', ' ')}"),
                            subtitle: Text("Batch ${l['batch_no'] ?? '-'}  ·  ${_kg(l['qty_kg'], "${l['unit']}")}${l['expiry_on'] != null ? '  ·  BB ${l['expiry_on']}' : ''}"),
                            trailing: _chip("${l['status']}"),
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotDetailScreen(uuid: "${l['uuid']}")));
                              _load();
                            },
                          ),
                        if (_p.more)
                          TextButton(
                              onPressed: () async {
                                await _p.next();
                                if (mounted) setState(() {});
                              },
                              child: Text(_p.loading ? 'Loading...' : 'Load more (${_p.rows.length} of ${_p.total})')),
                      ]),
                    ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- lot detail

class LotDetailScreen extends StatefulWidget {
  final String uuid;
  const LotDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<LotDetailScreen> createState() => _LotDetailState();
}

class _LotDetailState extends State<LotDetailScreen> {
  Map? _lot;
  List _ledger = [];
  List _decisions = [];
  List _samples = [];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await _api.request("GET", "/v1/stock/lots/${widget.uuid}/ledger");
      final d = l['data'] as Map;
      List samples = [];
      if (_can('quality.read')) {
        samples = (await _api.request("GET", "/v1/stock/lots/${widget.uuid}/samples"))['data'] as List;
      }
      if (mounted) {
        setState(() {
          _lot = d['lot'] as Map;
          _ledger = d['ledger'] as List;
          _decisions = d['decisions'] as List;
          _samples = samples;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    }
  }

  Future<void> _run(Future<dynamic> Function() f, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _toast(context, done);
      await _load();
    } catch (e) {
      if (mounted) _toast(context, _msg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _decide(String action, String title) async {
    final reason = await _askReason(context, title);
    if (reason == null) return;
    await _run(() => _api.request("POST", "/v1/stock/lots/${widget.uuid}/$action", body: {'reason': reason}, idempotencyKey: ApiClient.newIdempotencyKey()),
        action == 'release' ? 'Lot released' : 'Lot rejected');
  }

  Future<void> _sample() async {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => SampleFormScreen(lot: _lot!)));
    if (done == true) _load();
  }

  Future<void> _transfer() async {
    final locs = (_lot!['locations'] as Map).keys.cast<String>().toList();
    String from = locs.isNotEmpty ? locs.first : 'QUAR';
    String to = 'MAIN';
    final qty = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Move stock'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
                value: from,
                decoration: const InputDecoration(labelText: 'From'),
                items: [for (final c in {...locs, 'QUAR', 'MAIN', 'PROD', 'FIELD'}) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => set(() => from = v!)),
            DropdownButtonFormField<String>(
                value: to,
                decoration: const InputDecoration(labelText: 'To'),
                items: [for (final c in const ['MAIN', 'QUAR', 'PROD', 'FIELD']) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => set(() => to = v!)),
            TextField(controller: qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Quantity (${_lot!['unit']})')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Move')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(
        () => _api.request("POST", "/v1/stock/transfers",
            body: {'uuid': const Uuid().v4(), 'lot_uuid': widget.uuid, 'from': from, 'to': to, 'qty_kg': double.tryParse(qty.text.trim()) ?? 0}, idempotencyKey: ApiClient.newIdempotencyKey()),
        'Stock moved');
  }

  Future<void> _adjust() async {
    String loc = 'MAIN';
    final qty = TextEditingController();
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Stock count correction'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
                value: loc,
                decoration: const InputDecoration(labelText: 'Location'),
                items: [for (final c in const ['MAIN', 'QUAR', 'PROD', 'FIELD']) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => set(() => loc = v!)),
            TextField(controller: qty, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Difference (negative = shortage)')),
            TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (at least 5 characters)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Record')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(
        () => _api.request("POST", "/v1/stock/adjustments",
            body: {'uuid': const Uuid().v4(), 'lot_uuid': widget.uuid, 'location': loc, 'qty_kg': double.tryParse(qty.text.trim()) ?? 0, 'reason': reason.text.trim()},
            idempotencyKey: ApiClient.newIdempotencyKey()),
        'Adjustment recorded');
  }

  Future<void> _dispose() async {
    String action = 'dispose';
    String loc = ((_lot!['locations'] as Map).keys.isNotEmpty ? (_lot!['locations'] as Map).keys.first : 'QUAR') as String;
    final qty = TextEditingController(text: "${_lot!['qty_kg']}");
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Dispose or return'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
                value: action,
                decoration: const InputDecoration(labelText: 'Action'),
                items: const [DropdownMenuItem(value: 'dispose', child: Text('Dispose')), DropdownMenuItem(value: 'return_to_supplier', child: Text('Return to supplier'))],
                onChanged: (v) => set(() => action = v!)),
            TextField(controller: qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Quantity')),
            TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (at least 5 characters)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Confirm')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(
        () => _api.request("POST", "/v1/stock/lots/${widget.uuid}/dispose",
            body: {'uuid': const Uuid().v4(), 'action': action, 'location': loc, 'qty_kg': double.tryParse(qty.text.trim()) ?? 0, 'reason': reason.text.trim()},
            idempotencyKey: ApiClient.newIdempotencyKey()),
        'Recorded');
  }

  @override
  Widget build(BuildContext context) {
    final l = _lot;
    return Scaffold(
      appBar: AppBar(title: Text(l == null ? 'Lot' : "${l['lot_no']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : l == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    Row(children: [Expanded(child: Text("${"${l['item']}".replaceAll('_', ' ')}", style: Theme.of(context).textTheme.titleLarge)), _chip("${l['status']}")]),
                    const SizedBox(height: 4),
                    Text("On hand: ${_kg(l['qty_kg'], "${l['unit']}")}   Batch: ${l['batch_no'] ?? '-'}"),
                    if (l['expiry_on'] != null) Text("Best before: ${l['expiry_on']}"),
                    Text("Locations: ${(l['locations'] as Map).entries.map((e) => "${e.key} ${_kg(e.value, '')}").join(', ')}"),
                    const SizedBox(height: 8),
                    if (_busy) const LinearProgressIndicator(),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      if (_can('quality.test') && (l['status'] == 'quarantine' || l['status'] == 'released'))
                        ElevatedButton.icon(onPressed: _busy ? null : _sample, icon: const Icon(Icons.science), label: const Text('Record sample')),
                      if (_can('quality.decide') && l['status'] == 'quarantine') ...[
                        ElevatedButton.icon(onPressed: _busy ? null : () => _decide('release', 'Release this lot'), icon: const Icon(Icons.check_circle), label: const Text('Release')),
                        ElevatedButton.icon(onPressed: _busy ? null : () => _decide('reject', 'Reject this lot'), icon: const Icon(Icons.cancel), label: const Text('Reject')),
                      ],
                      if (_can('quality.decide') && (l['status'] == 'rejected' || l['status'] == 'recalled') && (l['qty_kg'] as num) > 0)
                        ElevatedButton.icon(onPressed: _busy ? null : _dispose, icon: const Icon(Icons.delete_outline), label: const Text('Dispose / return')),
                      if (_can('stock.transfer') && l['status'] != 'closed' && l['status'] != 'rejected')
                        OutlinedButton.icon(onPressed: _busy ? null : _transfer, icon: const Icon(Icons.swap_horiz), label: const Text('Move')),
                      if (_can('stock.adjust') && l['status'] != 'closed')
                        OutlinedButton.icon(onPressed: _busy ? null : _adjust, icon: const Icon(Icons.tune), label: const Text('Count correction')),
                    ]),
                    if (_samples.isNotEmpty) ...[
                      const Divider(height: 28),
                      Text('Quality samples', style: Theme.of(context).textTheme.titleMedium),
                      for (final s in _samples)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text("${s['sample_no']}  ·  ${s['tested_on']}  ·  ${s['method']}"),
                          subtitle: Text("Moisture ${s['moisture_pct'] ?? '-'}%${s['contamination_detected'] == true ? '  ·  contamination' : ''}"),
                          trailing: _chip("${s['result']}" == 'pass' ? 'released' : ("${s['result']}" == 'fail' ? 'rejected' : 'quarantine')),
                        ),
                    ],
                    if (_decisions.isNotEmpty) ...[
                      const Divider(height: 28),
                      Text('Decisions', style: Theme.of(context).textTheme.titleMedium),
                      for (final d in _decisions) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${d['action']}: ${d['from_status']} -> ${d['to_status']}"), subtitle: Text("${d['reason'] ?? ''}\n${d['created_at']}")),
                    ],
                    const Divider(height: 28),
                    Text('Ledger (cannot be edited)', style: Theme.of(context).textTheme.titleMedium),
                    for (final r in _ledger)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text("${r['kind']}  ${_kg(r['qty_kg'], '')}  @ ${r['location']}"),
                        subtitle: Text("${r['reason'] ?? ''} ${r['created_at']}"),
                      ),
                  ]),
                ),
    );
  }
}

// ---------------------------------------------------------------- quality sample form

class SampleFormScreen extends StatefulWidget {
  final Map lot;
  const SampleFormScreen({Key? key, required this.lot}) : super(key: key);
  @override
  State<SampleFormScreen> createState() => _SampleFormState();
}

class _SampleFormState extends State<SampleFormScreen> {
  final _uuid = const Uuid().v4(); // one id per form, so a retry after a dropped connection cannot create a second sample
  final _method = TextEditingController(text: 'refractometer');
  final _moisture = TextEditingController();
  final _sensory = TextEditingController();
  final _contam = TextEditingController();
  final _notes = TextEditingController();
  bool _detected = false;
  bool _busy = false;
  String? _error;
  Map? _fieldErrors;
  late final bool _honey = const ['raw_honey', 'bulk_honey', 'finished'].contains(widget.lot['item']);

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = null;
    });
    try {
      final r = await _api.request("POST", "/v1/stock/lots/${widget.lot['uuid']}/samples",
          body: {
            'uuid': _uuid,
            'tested_on': _today(),
            'method': _method.text.trim(),
            if (_moisture.text.trim().isNotEmpty) 'moisture_pct': double.tryParse(_moisture.text.trim()) ?? -1,
            if (_sensory.text.trim().isNotEmpty) 'sensory': _sensory.text.trim(),
            'contamination_detected': _detected,
            if (_contam.text.trim().isNotEmpty) 'contamination': _contam.text.trim(),
            if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
          },
          idempotencyKey: _uuid);
      final res = r['data']['result'];
      if (!mounted) return;
      await showDialog(
          context: context,
          builder: (d) => AlertDialog(
                title: Text(res == 'pass' ? 'Sample passed' : (res == 'fail' ? 'Sample failed' : 'Result pending')),
                content: Text(res == 'pass'
                    ? 'The lot can now be released.'
                    : res == 'fail'
                        ? 'The result is computed from the approved limits. A failing sample keeps the lot out of release.'
                        : 'Honey needs a moisture reading before it can pass.'),
                actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
              ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _error = _msg(e);
        if (e is ApiException && e.details is Map) _fieldErrors = e.details as Map;
        _busy = false;
      });
    }
  }

  String? _fe(String k) => _fieldErrors?[k]?.toString();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Sample for ${widget.lot['lot_no']}"), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _method, decoration: InputDecoration(labelText: 'Test method', errorText: _fe('method'))),
        if (_honey)
          TextField(controller: _moisture, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Moisture %', errorText: _fe('moisture_pct'))),
        TextField(controller: _sensory, decoration: InputDecoration(labelText: 'Sensory notes (optional)', errorText: _fe('sensory'))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Contamination detected'), value: _detected, onChanged: (v) => setState(() => _detected = v)),
        if (_detected) TextField(controller: _contam, decoration: InputDecoration(labelText: 'Describe the contamination', errorText: _fe('contamination'))),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save sample')),
      ]),
    );
  }
}

// ---------------------------------------------------------------- deliveries (procurement)

class DeliveryListScreen extends StatefulWidget {
  const DeliveryListScreen({Key? key}) : super(key: key);
  @override
  State<DeliveryListScreen> createState() => _DeliveryListState();
}

class _DeliveryListState extends State<DeliveryListScreen> {
  final _p = _Pager('/v1/procurement/deliveries', {});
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
      appBar: AppBar(title: const Text('Deliveries'), backgroundColor: Globals.swatchColor),
      floatingActionButton: _can('procurement.receive')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor,
              onPressed: () async {
                final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const DeliveryFormScreen()));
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
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No deliveries yet.'))),
                    for (final d in _p.rows)
                      ListTile(
                        title: Text("${d['number']}  ·  ${d['supplier']['name']}"),
                        subtitle: Text("${"${d['item']}".replaceAll('_', ' ')}  ·  ${_kg(d['net_kg'])}  ·  KES ${_kg(d['amount'], '')}\nLot ${d['lot']['lot_no']} (${d['lot']['status']})"),
                        isThreeLine: true,
                        trailing: _chip("${d['status']}" == 'accepted' ? 'released' : ("${d['status']}" == 'rejected' ? 'rejected' : 'quarantine')),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeliveryDetailScreen(uuid: "${d['uuid']}")));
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

class DeliveryFormScreen extends StatefulWidget {
  const DeliveryFormScreen({Key? key}) : super(key: key);
  @override
  State<DeliveryFormScreen> createState() => _DeliveryFormState();
}

class _DeliveryFormState extends State<DeliveryFormScreen> {
  final _uuid = const Uuid().v4();
  List _suppliers = [];
  String? _supplier;
  String _item = 'raw_honey';
  final _net = TextEditingController();
  final _gross = TextEditingController();
  final _price = TextEditingController();
  final _batch = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;
  Map? _fe;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    try {
      final r = await _api.request("GET", "/v1/suppliers", query: {'status': 'active', 'per_page': '100'});
      if (mounted) setState(() => _suppliers = r['data'] as List);
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    }
  }

  Future<void> _newSupplier() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    String kind = 'farmer';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('New supplier'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)')),
            DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [for (final k in ['farmer', 'trader', 'cooperative', 'other']) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => set(() => kind = v!)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final r = await _api.request("POST", "/v1/suppliers",
          body: {'name': name.text.trim(), 'kind': kind, if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim()}, idempotencyKey: ApiClient.newIdempotencyKey());
      await _loadSuppliers();
      if (mounted) setState(() => _supplier = r['data']['uuid'] as String);
    } catch (e) {
      if (mounted) _toast(context, _msg(e));
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fe = null;
    });
    try {
      await _api.request("POST", "/v1/procurement/deliveries",
          body: {
            'uuid': _uuid,
            'supplier_uuid': _supplier,
            'delivery_date': _today(),
            'item': _item,
            'net_kg': double.tryParse(_net.text.trim()) ?? 0,
            if (_gross.text.trim().isNotEmpty) 'gross_kg': double.tryParse(_gross.text.trim()) ?? 0,
            'unit_price': double.tryParse(_price.text.trim()) ?? 0,
            if (_batch.text.trim().isNotEmpty) 'source_batch': _batch.text.trim(),
            if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
          },
          idempotencyKey: _uuid);
      if (mounted) {
        _toast(context, 'Delivery received into quarantine');
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() {
        _error = _msg(e);
        if (e is ApiException && e.details is Map) _fe = e.details as Map;
        _busy = false;
      });
    }
  }

  String? _e(String k) => _fe?[k]?.toString();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receive delivery'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _supplier,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'Supplier', errorText: _e('supplier_uuid')),
              items: [for (final s in _suppliers) DropdownMenuItem(value: "${s['uuid']}", child: Text("${s['name']} (${s['kind']})", overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _supplier = v),
            ),
          ),
          if (_can('supplier.manage')) IconButton(tooltip: 'New supplier', icon: const Icon(Icons.person_add), onPressed: _newSupplier),
        ]),
        DropdownButtonFormField<String>(
          value: _item,
          decoration: InputDecoration(labelText: 'Product', errorText: _e('item')),
          items: const [DropdownMenuItem(value: 'raw_honey', child: Text('Raw honey')), DropdownMenuItem(value: 'raw_wax', child: Text('Raw wax'))],
          onChanged: (v) => setState(() => _item = v!),
        ),
        TextField(controller: _net, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Net weight (kg)', errorText: _e('net_kg'))),
        TextField(controller: _gross, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Gross weight (kg, optional)', errorText: _e('gross_kg'))),
        TextField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Agreed price (KES per kg)', errorText: _e('unit_price'))),
        TextField(controller: _batch, decoration: InputDecoration(labelText: "Supplier's batch reference (optional)", errorText: _e('source_batch'))),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy || _supplier == null ? null : _save, child: Text(_busy ? 'Saving...' : 'Receive into quarantine')),
      ]),
    );
  }
}

class DeliveryDetailScreen extends StatefulWidget {
  final String uuid;
  const DeliveryDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<DeliveryDetailScreen> createState() => _DeliveryDetailState();
}

class _DeliveryDetailState extends State<DeliveryDetailScreen> {
  Map? _d;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.request("GET", "/v1/procurement/deliveries/${widget.uuid}");
      if (mounted) setState(() => _d = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    }
  }

  Future<void> _act(String action) async {
    Map<String, dynamic> body = {};
    if (action == 'reject') {
      final reason = await _askReason(context, 'Reject this delivery');
      if (reason == null) return;
      body = {'reason': reason};
    }
    setState(() => _busy = true);
    try {
      await _api.request("POST", "/v1/procurement/deliveries/${widget.uuid}/$action", body: body, idempotencyKey: ApiClient.newIdempotencyKey());
      if (mounted) _toast(context, action == 'accept' ? 'Delivery accepted; payable created' : 'Delivery rejected');
      await _load();
    } catch (e) {
      if (mounted) _toast(context, _msg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(d == null ? 'Delivery' : "${d['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : d == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Text("${d['supplier']['name']}", style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text("${"${d['item']}".replaceAll('_', ' ')}  ·  net ${_kg(d['net_kg'])}${d['gross_kg'] != null ? ', gross ${_kg(d['gross_kg'])}' : ''}"),
                  Text("KES ${_kg(d['unit_price'], '')} per kg  =  KES ${_kg(d['amount'], '')}"),
                  Text("Received ${d['delivery_date']}"),
                  if (d['source_batch'] != null) Text("Supplier batch ${d['source_batch']}"),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text("Lot ${d['lot']['lot_no']}"),
                    subtitle: const Text('Open the lot to sample, release or move it'),
                    trailing: _chip("${d['lot']['status']}"),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotDetailScreen(uuid: "${d['lot']['uuid']}")));
                      _load();
                    },
                  ),
                  if (d['payable'] != null)
                    Card(child: ListTile(title: Text("Payable KES ${_kg(d['payable']['amount'], '')}"), subtitle: Text("Paid ${_kg(d['payable']['paid'], '')}, balance ${_kg(d['payable']['balance'], '')}  (${d['payable']['status']})"))),
                  if (_busy) const LinearProgressIndicator(),
                  if (d['status'] == 'received' && _can('procurement.decide'))
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(spacing: 8, children: [
                        ElevatedButton.icon(
                            onPressed: _busy || d['lot']['status'] != 'released' ? null : () => _act('accept'), icon: const Icon(Icons.check), label: const Text('Accept (needs released lot)')),
                        OutlinedButton.icon(onPressed: _busy ? null : () => _act('reject'), icon: const Icon(Icons.close), label: const Text('Reject')),
                      ]),
                    ),
                ]),
    );
  }
}
