import 'package:flutter/material.dart';

import '../config.dart';
import 'honey_api.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({Key? key}) : super(key: key);

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  DateTime? _from;
  DateTime? _to;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String? _fmt(DateTime? d) => d?.toIso8601String().substring(0, 10);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await honeyCall('report', {
        if (_from != null) "from": _fmt(_from),
        if (_to != null) "to": _fmt(_to),
      });
      _data = Map<String, dynamic>.from(d);
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pick(bool from) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
    );
    if (d == null) return;
    setState(() => from ? _from = d : _to = d);
    _load();
  }

  Widget _tile(String label, dynamic v) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Text('$v',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Globals.swatchColor)),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center),
            ]),
          ),
        ),
      );

  Widget _table(String title, List rows, List<List<String>> cols) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (rows.isEmpty) const Text('No data'),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                for (var i = 0; i < cols.length; i++)
                  Expanded(
                    flex: i == 0 ? 3 : 2,
                    child: Text('${r[cols[i][0]] ?? ''}',
                        textAlign: i == 0 ? TextAlign.left : TextAlign.right),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final t = d?['totals'] as Map? ?? {};
    return Scaffold(
      appBar: AppBar(
          title: const Text('Reports'), backgroundColor: Globals.swatchColor),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    Row(children: [
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => _pick(true),
                              child: Text('From: ${_fmt(_from) ?? 'any'}'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => _pick(false),
                              child: Text('To: ${_fmt(_to) ?? 'any'}'))),
                      IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _from = null;
                            _to = null;
                            _load();
                          }),
                    ]),
                    Row(children: [
                      _tile('Farmers', t['farmers']),
                      _tile('Farms', t['farms']),
                      _tile('Apiaries', t['apiaries']),
                      _tile('Hives', t['hives']),
                    ]),
                    Row(children: [
                      _tile('Honey (kg)', t['honey_kg']),
                      _tile('Wax (kg)', t['wax_kg']),
                      _tile('Overdue hives', t['overdue']),
                    ]),
                    _table('Hives by lifecycle stage', d?['by_stage'] ?? [],
                        [['stage_name'], ['hives']]),
                    _table('Harvest by month', d?['by_month'] ?? [],
                        [['month'], ['honey_kg'], ['wax_kg']]),
                    _table('Harvest by apiary', d?['by_apiary'] ?? [],
                        [['label'], ['hives'], ['honey_kg'], ['wax_kg']]),
                    _table('Harvest by farmer', d?['by_farmer'] ?? [],
                        [['label'], ['honey_kg'], ['wax_kg']]),
                  ]),
                ),
    );
  }
}
