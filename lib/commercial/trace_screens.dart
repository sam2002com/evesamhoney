import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config.dart';
import 'commercial_common.dart';
import 'commercial_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

/// Traceability and recall (FR-20). Internal screens: they show farm, hive, supplier and customer references.

String _name(dynamic item) => "$item".replaceAll('_', ' ');

Widget _distribution(BuildContext context, List rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Customers who received packs', style: Theme.of(context).textTheme.titleMedium),
      if (rows.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('None dispatched.')),
      for (final d in rows)
        AppTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text("${d['customer_name']}  ·  ${d['packs']} packs${(d['returned'] as num) > 0 ? ' (${d['returned']} returned)' : ''}"),
          subtitle: Text("${d['order_no']}  ·  lot ${d['lot_no']}  ·  ${d['dispatched_at']}${d['customer_phone'] != null ? '\n${d['customer_phone']}' : ''}"),
        ),
    ]);

/// One lot in the upward tree with where it came from, then its inputs indented beneath it.
List<Widget> _node(Map n, [int depth = 0]) {
  final o = n['origin'] as Map?;
  var from = '';
  if (o != null) {
    switch (o['type']) {
      case 'harvest':
        from = "Harvest ${o['harvest_batch'] ?? ''} on ${o['harvested_on'] ?? '-'}${o['county'] != null ? ', ${o['county']}' : ''}";
        break;
      case 'procurement':
        from = "Delivery ${o['delivery_no'] ?? ''} from ${o['supplier_name'] ?? 'supplier'} on ${o['delivery_date'] ?? '-'}";
        break;
      case 'processing':
        from = "Processed in ${o['work_order_no']}";
        break;
      case 'packaging':
        from = "Packed in ${o['run_no']} (${o['sku']}) on ${o['packed_on']}";
        break;
    }
  }
  final material = n['packaging_material'] as Map?;
  return [
    Padding(
      padding: EdgeInsets.only(left: depth * 16.0),
      child: AppTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Icon(depth == 0 ? Icons.inventory_2 : Icons.subdirectory_arrow_right),
        title: Text("${n['lot_no']}  ·  ${_name(n['item'])}${n['used_kg'] != null ? '  ·  used ${cKg(n['used_kg'])}' : ''}"),
        subtitle: Text("$from${material != null ? '\nPackaging: ${material['name']} (${material['lot_no']})' : ''}"),
        trailing: cChip("${n['status']}"),
      ),
    ),
    for (final c in (n['inputs'] as List? ?? [])) ..._node(c as Map, depth + 1),
  ];
}

// ------------------------------------------------------------ trace by serial

class TraceSerialScreen extends StatefulWidget {
  const TraceSerialScreen({Key? key}) : super(key: key);
  @override
  State<TraceSerialScreen> createState() => _TraceSerialState();
}

class _TraceSerialState extends State<TraceSerialScreen> {
  final _serial = TextEditingController();
  Map? _t;
  String? _error;
  bool _busy = false;

  Future<void> _find() async {
    final s = _serial.text.trim().toUpperCase();
    if (s.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _t = null;
    });
    try {
      final r = await cApi.request("GET", "/v1/trace/serial/${Uri.encodeComponent(s)}");
      if (mounted) setState(() => _t = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Trace a pack'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        TextField(
          controller: _serial,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (_) => _find(),
          decoration: InputDecoration(labelText: 'Pack serial (e.g. EV-PK000001-0001)', suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _busy ? null : _find)),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        if (t != null) ...[
          const SizedBox(height: 12),
          Text("${t['run']['sku']['name']}", style: Theme.of(context).textTheme.titleLarge),
          Text("Scanned ${t['times_scanned']} times${t['flagged_for_review'] == true ? '  ·  flagged for review' : ''}"),
          const Divider(height: 24),
          Text('Where it came from', style: Theme.of(context).textTheme.titleMedium),
          ..._node(t['trace'] as Map),
          const Divider(height: 24),
          _distribution(context, t['distribution'] as List),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------ one lot: both directions

class LotTraceScreen extends StatefulWidget {
  final String uuid;
  const LotTraceScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<LotTraceScreen> createState() => _LotTraceState();
}

class _LotTraceState extends State<LotTraceScreen> {
  Map? _up, _down;
  String? _error;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final u = await cApi.request("GET", "/v1/trace/lots/${widget.uuid}/up");
        final d = await cApi.request("GET", "/v1/trace/lots/${widget.uuid}/down");
        if (mounted) setState(() { _up = u['data'] as Map; _down = d['data'] as Map; });
      } catch (e) {
        if (mounted) setState(() => _error = cMsg(e));
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final up = _up, down = _down;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(up == null ? 'Trace' : "Trace ${up['lot_no']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : up == null || down == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(12), children: [
                  Text('Where it came from', style: Theme.of(context).textTheme.titleMedium),
                  ..._node(up),
                  const Divider(height: 24),
                  Text('Everything made from it', style: Theme.of(context).textTheme.titleMedium),
                  Text("${down['finished_packs_on_hand']} finished packs on hand"),
                  for (final l in down['lots'] as List)
                    AppTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text("${l['lot_no']}  ·  ${_name(l['item'])}"),
                        subtitle: Text("On hand ${cKg(l['on_hand'], "${l['unit']}")}"),
                        trailing: cChip("${l['status']}")),
                  const Divider(height: 24),
                  _distribution(context, down['distribution'] as List),
                ]),
    );
  }
}

// ------------------------------------------------------------ recalls

/// Asks for a reason, then opens a recall on the lot and everything made from it.
Future<void> startRecall(BuildContext context, String lotUuid, String lotNo) async {
  final reason = await cAskReason(context, 'Recall $lotNo and everything made from it?');
  if (reason == null) return;
  try {
    final r = await cApi.request("POST", "/v1/recalls", body: {'uuid': const Uuid().v4(), 'lot_uuid': lotUuid, 'reason': reason}, idempotencyKey: ApiClient.newIdempotencyKey());
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecallDetailScreen(uuid: "${r['data']['uuid']}")));
  } catch (e) {
    if (context.mounted) cToast(context, cMsg(e));
  }
}

class RecallListScreen extends StatefulWidget {
  const RecallListScreen({Key? key}) : super(key: key);
  @override
  State<RecallListScreen> createState() => _RecallListState();
}

class _RecallListState extends State<RecallListScreen> {
  final _p = CPager('/v1/recalls', {});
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
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Recalls'), backgroundColor: Globals.swatchColor),
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No recalls. To start one, open the affected lot from Stock.'))),
                    for (final r in _p.rows)
                      AppTile(
                        title: Text("${r['number']}  ·  lot ${r['root_lot']['lot_no']}"),
                        subtitle: Text("${r['reason']}\n${r['created_at']}"),
                        isThreeLine: true,
                        trailing: cChip(r['status'] == 'open' ? 'recalled' : 'closed'),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecallDetailScreen(uuid: "${r['uuid']}")));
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

class RecallDetailScreen extends StatefulWidget {
  final String uuid;
  const RecallDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<RecallDetailScreen> createState() => _RecallDetailState();
}

class _RecallDetailState extends State<RecallDetailScreen> {
  Map? _r;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await cApi.request("GET", "/v1/recalls/${widget.uuid}");
      if (mounted) setState(() => _r = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Future<void> _post(String path, Map<String, dynamic> body, String done) async {
    setState(() => _busy = true);
    try {
      await cApi.request("POST", "/v1/recalls/${widget.uuid}/$path", body: body, idempotencyKey: ApiClient.newIdempotencyKey());
      if (mounted) cToast(context, done);
      await _load();
    } catch (e) {
      if (mounted) {
        var m = cMsg(e);
        if (e is ApiException && e.code == 'recall_open_items' && e.details is Map) m = "$m ${((e.details as Map)['lots'] as List).join(', ')}";
        await showDialog(context: context, builder: (d) => AlertDialog(title: const Text('Not done'), content: Text(m), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _action() async {
    final lots = _r!['lots'] as List;
    String action = 'customer_notified';
    String? lot;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) {
          final needsLot = action == 'stock_retrieved' || action == 'stock_disposed';
          return AlertDialog(
            title: const Text('Record an action'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                  value: action,
                  decoration: const InputDecoration(labelText: 'Action'),
                  items: [for (final k in ['customer_notified', 'stock_retrieved', 'stock_disposed', 'note']) DropdownMenuItem(value: k, child: Text(_name(k)))],
                  onChanged: (v) => set(() => action = v!)),
              DropdownButtonFormField<String?>(
                  value: lot,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: needsLot ? 'Lot (required)' : 'Lot (optional)'),
                  items: [const DropdownMenuItem(value: null, child: Text('Not lot specific')), for (final l in lots) DropdownMenuItem(value: "${l['uuid']}", child: Text("${l['lot_no']}  ·  ${_name(l['item'])}"))],
                  onChanged: (v) => set(() => lot = v)),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
              TextButton(onPressed: needsLot && lot == null ? null : () => Navigator.pop(d, true), child: const Text('Save')),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    await _post('actions', {'uuid': const Uuid().v4(), 'action': action, if (lot != null) 'lot_uuid': lot, if (note.text.trim().isNotEmpty) 'note': note.text.trim()}, 'Action recorded');
  }

  Future<void> _close() async {
    final note = await cAskReason(context, 'Close this recall', hint: 'Closing note (at least 5 characters)');
    if (note != null) await _post('close', {'note': note}, 'Recall closed');
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(r == null ? 'Recall' : "${r['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : r == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    Row(children: [Expanded(child: Text("${r['reason']}", style: Theme.of(context).textTheme.titleMedium)), cChip(r['status'] == 'open' ? 'recalled' : 'closed')]),
                    Text("Opened ${r['created_at']}${r['closed_at'] != null ? '\nClosed ${r['closed_at']}: ${r['close_note']}' : ''}"),
                    if (_busy) const LinearProgressIndicator(),
                    if (r['status'] == 'open' && cCan('recall.manage'))
                      Wrap(spacing: 8, children: [
                        ElevatedButton.icon(onPressed: _busy ? null : _action, icon: const Icon(Icons.add_task), label: const Text('Record action')),
                        OutlinedButton.icon(onPressed: _busy ? null : _close, icon: const Icon(Icons.lock), label: const Text('Close recall')),
                      ]),
                    const Divider(height: 24),
                    Text('Affected lots (open one to dispose of its stock)', style: Theme.of(context).textTheme.titleMedium),
                    for (final l in r['lots'] as List)
                      AppTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text("${l['lot_no']}  ·  ${_name(l['item'])}"),
                        subtitle: Text("On hand ${cKg(l['on_hand_now'], "${l['unit']}")}  ·  at recall ${cKg(l['qty_at_recall'], "${l['unit']}")}"),
                        trailing: cChip("${l['status']}"),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotDetailScreen(uuid: "${l['uuid']}")));
                          _load();
                        },
                      ),
                    if ((r['blocked_orders'] as List).isNotEmpty) Text("Orders now blocked from dispatch: ${(r['blocked_orders'] as List).map((o) => o['order_no']).join(', ')}", style: const TextStyle(color: Colors.red)),
                    const Divider(height: 24),
                    _distribution(context, r['distribution'] as List),
                    if ((r['actions'] as List).isNotEmpty) ...[
                      const Divider(height: 24),
                      Text('Actions taken', style: Theme.of(context).textTheme.titleMedium),
                      for (final a in r['actions'] as List)
                        AppTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${_name(a['action'])}${a['lot_no'] != null ? '  ·  ${a['lot_no']}' : ''}"), subtitle: Text("${a['note'] ?? ''}\n${a['created_at']}")),
                    ],
                  ]),
                ),
    );
  }
}
