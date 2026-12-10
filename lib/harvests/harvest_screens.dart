import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../hives/hive_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';

bool _can(String a) => ApiClient.instance.session?.can('harvest.$a') ?? false;

/// Harvests from /v1/harvests. A harvest is recorded from its hive and is never
/// edited or deleted; a wrong one is reversed.
class HarvestListScreen extends StatefulWidget {
  const HarvestListScreen({Key? key}) : super(key: key);
  @override
  State<HarvestListScreen> createState() => _HarvestListState();
}

class _HarvestListState extends State<HarvestListScreen> {
  final _rows = <Map>[];
  int _total = 0;
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) _page = 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ApiClient.instance.request("GET", "/v1/harvests",
          query: {"page": "$_page", "per_page": "50"});
      if (reset) _rows.clear();
      _rows.addAll((r["data"] as List).cast<Map>());
      _total = int.tryParse("${r["meta"]["total"]}") ?? _rows.length;
      _page++;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    if (mounted) _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Harvests'), backgroundColor: Globals.swatchColor),
      floatingActionButton: _can('create')
          ? FloatingActionButton.extended(
              backgroundColor: Globals.swatchColor2,
              onPressed: () => _open(const HiveListScreen()),
              icon: const Icon(Icons.add),
              label: const Text('Choose a hive to harvest'))
          : null,
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
          for (final h in _rows)
            AppTile(
              leading: const Icon(Icons.opacity),
              title: Text("${h['batch_no']} · ${h['honey_net_kg']} kg honey"),
              subtitle: Text("${h['harvested_on']} · Hive ${h['hive']['number']}"),
              trailing: h['status'] != 'posted' ? Chip(label: Text("${h['status']}")) : null,
              onTap: () => _open(HarvestDetailScreen(uuid: "${h['uuid']}")),
            ),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)),
          if (_loading)
            const Padding(padding: EdgeInsets.all(24), child: AppLoading())
          else if (_error == null && _rows.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('No harvests recorded yet', textAlign: TextAlign.center))
          else if (_rows.length < _total)
            TextButton(onPressed: _load, child: const Text('Load more')),
        ]),
      ),
    );
  }
}

class HarvestDetailScreen extends StatefulWidget {
  final String uuid;
  const HarvestDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<HarvestDetailScreen> createState() => _HarvestDetailState();
}

class _HarvestDetailState extends State<HarvestDetailScreen> {
  Map? _h;
  String? _error;
  bool _busy = false;
  // One key per screen, so a retried reversal is not applied twice.
  final _reverseKey = ApiClient.newIdempotencyKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _h = (await ApiClient.instance.request("GET", "/v1/harvests/${widget.uuid}"))["data"] as Map;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _reverse() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Reverse harvest?'),
        content: TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (at least 5 characters)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reverse')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _h = (await ApiClient.instance.request("POST", "/v1/harvests/${widget.uuid}/reverse",
          body: {"reason": reason.text.trim()}, idempotencyKey: "$_reverseKey-${reason.text.trim().hashCode}"))["data"] as Map;
    } on ApiException catch (e) {
      _error = e.details is Map ? (e.details as Map).values.join(' ') : e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _row(String label, dynamic v) =>
      AppTile(dense: true, title: Text(label), trailing: Text(v == null || "$v".isEmpty ? '-' : "$v"));

  @override
  Widget build(BuildContext context) {
    final h = _h;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(h == null ? 'Harvest' : "${h['batch_no']}"), backgroundColor: Globals.swatchColor),
      body: h == null
          ? Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator())
          : ListView(children: [
              Card(
                margin: const EdgeInsets.all(12),
                child: Column(children: [
                  _row('Status', h['status']),
                  _row('Hive', h['hive']['number']),
                  _row('Date', h['harvested_on']),
                  _row('Honey net (kg)', h['honey_net_kg']),
                  _row('Wax (kg)', h['wax_kg']),
                  _row('Gross comb (kg)', h['gross_comb_kg']),
                  _row('Moisture %', h['moisture_pct']),
                  _row('Method', h['method']),
                  _row('Comb condition', h['comb_condition']),
                  _row('Completed the cycle', h['cycle_completed'] == true ? 'Yes' : 'No'),
                  _row('Notes', h['notes']),
                  if (h['status'] == 'reversed') _row('Reversal reason', h['reversal_reason']),
                ]),
              ),
              if (_error != null)
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              if (_can('reverse') && h['status'] == 'posted')
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton(onPressed: _busy ? null : _reverse, child: Text(_busy ? 'Reversing…' : 'Reverse harvest')),
                ),
            ]),
    );
  }
}
