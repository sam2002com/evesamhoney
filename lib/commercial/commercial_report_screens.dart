import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/api_client.dart';
import '../config.dart';
import 'commercial_common.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

/// Commercial reports (FR-21): stock, expiry, processing yield, sales and receivables, with CSV/Excel/PDF export.

const _reports = [
  ['stock_on_hand', 'Stock on hand', 'Quantity by lot from the stock ledger'],
  ['expiring_stock', 'Expiring stock', 'Best-before within 90 days, including expired'],
  ['production_yield', 'Processing yield', 'Input, output, loss and yield by work order'],
  ['sales_by_sku', 'Sales by product', 'Packs, revenue, cost and margin'],
  ['receivables', 'Receivables', 'Open invoices and their age'],
];
const _dated = ['production_yield', 'sales_by_sku'];

class CommercialReportListScreen extends StatelessWidget {
  const CommercialReportListScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Stock and sales reports'), backgroundColor: Globals.swatchColor),
      body: ListView(children: [
        for (final r in _reports)
          AppTile(
            leading: const Icon(Icons.table_chart),
            title: Text(r[1]),
            subtitle: Text(r[2]),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CommercialReportScreen(name: r[0], title: r[1]))),
          ),
      ]),
    );
  }
}

class CommercialReportScreen extends StatefulWidget {
  final String name;
  final String title;
  const CommercialReportScreen({Key? key, required this.name, required this.title}) : super(key: key);
  @override
  State<CommercialReportScreen> createState() => _ReportState();
}

class _ReportState extends State<CommercialReportScreen> {
  Map? _rep;
  final _rows = <Map>[];
  int _page = 0;
  int _total = 0;
  bool _loading = false;
  bool _exporting = false;
  bool _month = false;
  String? _error;

  Map<String, String> get _filters {
    if (!_month || !_dated.contains(widget.name)) return {};
    final d = DateTime.now();
    return {'from': "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-01"};
  }

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _reset() async {
    _rows.clear();
    _page = 0;
    _total = 0;
    _rep = null;
    await _next();
  }

  Future<void> _next() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await cApi.request("GET", "/v1/commercial-reports/${widget.name}", query: {..._filters, 'page': "${_page + 1}", 'per_page': '50'});
      _page++;
      _rep = r['data'] as Map;
      _total = (r['meta']['total'] as num).toInt();
      _rows.addAll((_rep!['rows'] as List).cast<Map>());
    } catch (e) {
      _error = cMsg(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _export(String fmt) async {
    setState(() => _exporting = true);
    try {
      final bytes = await cApi.download("/v1/commercial-reports/${widget.name}", {..._filters, 'format': fmt});
      final dir = await getTemporaryDirectory();
      final file = File("${dir.path}/evesam_${widget.name}_${cToday()}.$fmt");
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: widget.title);
    } on ApiException catch (e) {
      if (mounted) cToast(context, e.message);
    }
    if (mounted) setState(() => _exporting = false);
  }

  String _cell(Map col, dynamic v) {
    if (v == null || v == '') return col['type'] == 'text' || col['type'] == 'date' ? '-' : 'N/A';
    if (col['type'] == 'rate') return "${((v as num) * 100).toStringAsFixed(1)}%";
    if (col['type'] == 'dec') return (v as num).toStringAsFixed(2);
    return "$v";
  }

  @override
  Widget build(BuildContext context) {
    final rep = _rep;
    final cols = rep == null ? <Map>[] : (rep['columns'] as List).cast<Map>();
    // The server sends an empty list (not an object) when a report has no totals.
    final totals = rep?['totals'] is Map ? rep!['totals'] as Map : const {};
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(widget.title), backgroundColor: Globals.swatchColor, actions: [
        if (cCan('creports.export'))
          PopupMenuButton<String>(
            icon: const Icon(Icons.share),
            tooltip: 'Export',
            enabled: !_exporting,
            onSelected: _export,
            itemBuilder: (_) => const [PopupMenuItem(value: 'csv', child: Text('CSV')), PopupMenuItem(value: 'xlsx', child: Text('Excel')), PopupMenuItem(value: 'pdf', child: Text('PDF'))],
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        if (_dated.contains(widget.name))
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('All time')), ButtonSegment(value: true, label: Text('This month'))],
            selected: {_month},
            onSelectionChanged: (v) {
              _month = v.first;
              _reset();
            },
          ),
        if (_loading || _exporting) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        if (rep != null) ...[
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text("As of ${rep['as_of']}. ${rep['basis']}", style: Theme.of(context).textTheme.bodySmall)),
          if (_rows.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nothing to report.')))
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 20,
                columns: [for (final c in cols) DataColumn(label: Text("${c['label']}"), numeric: c['type'] != 'text' && c['type'] != 'date')],
                rows: [
                  for (final r in _rows) DataRow(cells: [for (final c in cols) DataCell(Text(_cell(c, r[c['key']])))]),
                  if (totals.isNotEmpty)
                    DataRow(cells: [
                      for (var i = 0; i < cols.length; i++)
                        DataCell(Text(i == 0 ? 'TOTAL' : (totals.containsKey(cols[i]['key']) ? _cell(cols[i], totals[cols[i]['key']]) : ''), style: const TextStyle(fontWeight: FontWeight.bold))),
                    ]),
                ],
              ),
            ),
          if (_rows.length < _total) TextButton(onPressed: _loading ? null : _next, child: Text('Load more (${_rows.length} of $_total)')),
        ],
      ]),
    );
  }
}
