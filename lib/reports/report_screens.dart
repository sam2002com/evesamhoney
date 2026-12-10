import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../lifecycle/lifecycle_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';

String _fmt(DateTime d) =>
    "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

/// Reports available to the signed-in role (the server filters every report to what the user may see).
class ReportListScreen extends StatefulWidget {
  const ReportListScreen({Key? key}) : super(key: key);
  @override
  State<ReportListScreen> createState() => _ReportListState();
}

class _ReportListState extends State<ReportListScreen> {
  List _reports = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    ApiClient.instance.request("GET", "/v1/reports").then((r) {
      if (mounted) setState(() => _reports = r["data"] as List);
    }).catchError((e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Could not load reports');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Reports'), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? AppError(_error!)
          : ListView(children: [
              for (final r in _reports)
                AppTile(
                  leading: const Icon(Icons.bar_chart),
                  title: Text("${r['title']}"),
                  subtitle: Text("${r['description']}"),
                  isThreeLine: true,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportViewScreen(name: "${r['name']}", title: "${r['title']}"))),
                ),
            ]),
    );
  }
}

/// One report with filters, totals, a simple bar chart, drill-down and exports.
class ReportViewScreen extends StatefulWidget {
  final String name;
  final String title;
  final Map<String, String> filters;
  const ReportViewScreen({Key? key, required this.name, required this.title, this.filters = const {}}) : super(key: key);
  @override
  State<ReportViewScreen> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportViewScreen> {
  static const _groups = {
    'production': ['month', 'day', 'year', 'month_of_year', 'farmer', 'farm', 'apiary', 'type', 'comb'],
    'lifecycle': ['apiary', 'farm', 'farmer', 'type', 'county'],
  };
  late Map<String, String> _f = Map.of(widget.filters);
  Map? _rep;
  final _rows = <Map>[];
  int _total = 0;
  int _page = 1;
  bool _loading = true;
  String? _error;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _page = 1;
      _rows.clear();
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ApiClient.instance.request("GET", "/v1/reports/${widget.name}", query: {..._f, 'page': '$_page', 'per_page': '50'});
      _rep = r["data"] as Map;
      _total = (r["meta"]["total"] as int);
      _rows.addAll((_rep!["rows"] as List).cast<Map>());
    } on ApiException catch (e) {
      _error = e.details is Map ? (e.details as Map).values.join(' ') : e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickDate(String key) async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) {
      _f[key] = _fmt(d);
      _load(reset: true);
    }
  }

  Future<void> _export(String fmt) async {
    setState(() => _exporting = true);
    try {
      final bytes = await ApiClient.instance.download("/v1/reports/${widget.name}", {..._f, 'format': fmt});
      final dir = await getTemporaryDirectory();
      final file = File("${dir.path}/evesam_${widget.name}_${_fmt(DateTime.now())}.$fmt");
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: widget.title);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _exporting = false);
  }

  String _cell(Map col, dynamic v) {
    if (v == null || v == '') return col['type'] == 'text' || col['type'] == 'date' ? '—' : 'N/A';
    if (col['type'] == 'rate') return "${((v as num) * 100).toStringAsFixed(1)}%";
    if (col['type'] == 'dec') return (v as num).toStringAsFixed(2);
    return "$v";
  }

  void _drill(Map row) {
    final d = row['drill'];
    if (d is! Map) return;
    if (d['hive_timeline'] != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => HiveTimelineScreen(uuid: "${d['hive_timeline']}")));
      return;
    }
    final next = "${d['report']}";
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ReportViewScreen(name: next, title: next[0].toUpperCase() + next.substring(1), filters: {..._f, ...Map<String, String>.from((d['filters'] as Map).map((k, v) => MapEntry("$k", "$v")))})));
  }

  Widget _chart(List<Map> cols) {
    final key = cols.any((c) => c['key'] == 'honey_kg') ? 'honey_kg' : null;
    if (key == null || _rows.isEmpty) return const SizedBox.shrink();
    final max = _rows.map((r) => (r[key] as num?)?.toDouble() ?? 0).fold<double>(0, (a, b) => a > b ? a : b);
    if (max <= 0) return const SizedBox.shrink();
    final labelKey = "${cols.first['key']}";
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Honey net kg', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final r in _rows.take(12))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                SizedBox(width: 90, child: Text("${r[labelKey]}", overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                Expanded(child: LinearProgressIndicator(value: ((r[key] as num?)?.toDouble() ?? 0) / max, minHeight: 10, color: Globals.swatchColor, backgroundColor: Colors.black12)),
                SizedBox(width: 56, child: Text(" ${((r[key] as num?) ?? 0).toStringAsFixed(1)}", style: const TextStyle(fontSize: 12))),
              ]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cols = (_rep?['columns'] as List?)?.cast<Map>() ?? <Map>[];
    final totals = (_rep?['totals'] as Map?) ?? {};
    final groups = _groups[widget.name];
    final canExport = ApiClient.instance.session?.can('reports.export') ?? false;
    final branches = ApiClient.instance.session?.branches ?? const <Map>[];
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(widget.title), backgroundColor: Globals.swatchColor, actions: [
        if (canExport)
          PopupMenuButton<String>(
            enabled: !_exporting,
            icon: _exporting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.ios_share),
            tooltip: 'Export',
            onSelected: _export,
            itemBuilder: (_) => const [PopupMenuItem(value: 'csv', child: Text('CSV')), PopupMenuItem(value: 'xlsx', child: Text('Excel')), PopupMenuItem(value: 'pdf', child: Text('PDF'))],
          ),
      ]),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Wrap(spacing: 8, children: [
            ActionChip(avatar: const Icon(Icons.date_range, size: 18), label: Text(_f['from'] == null ? 'From' : 'From ${_f['from']}'), onPressed: () => _pickDate('from')),
            ActionChip(avatar: const Icon(Icons.date_range, size: 18), label: Text(_f['to'] == null ? 'To' : 'To ${_f['to']}'), onPressed: () => _pickDate('to')),
            if (branches.length > 1)
              DropdownButton<String>(
                value: _f['branch_id'] != null ? 'b${_f['branch_id']}' : (_f['company_id'] != null ? 'c${_f['company_id']}' : ''),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All branches')),
                  for (final c in {for (final b in branches) b['company_id']: "${b['company']}"}.entries)
                    DropdownMenuItem(value: 'c${c.key}', child: Text('${c.value} (all)')),
                  for (final b in branches) DropdownMenuItem(value: 'b${b['id']}', child: Text("${b['company']} - ${b['branch']}")),
                ],
                onChanged: (v) {
                  _f.remove('branch_id');
                  _f.remove('company_id');
                  if (v != null && v.isNotEmpty) _f[v.startsWith('b') ? 'branch_id' : 'company_id'] = v.substring(1);
                  _load(reset: true);
                },
              ),
            if (groups != null)
              DropdownButton<String>(
                value: _f['group_by'] ?? groups.first,
                items: [for (final g in groups) DropdownMenuItem(value: g, child: Text('By ${g.replaceAll('_', ' ')}'))],
                onChanged: (v) {
                  _f['group_by'] = v!;
                  _load(reset: true);
                },
              ),
            if (_f.keys.any((k) => k.endsWith('_uuid') || k == 'from' || k == 'to'))
              ActionChip(
                  avatar: const Icon(Icons.clear, size: 18),
                  label: const Text('Clear filters'),
                  onPressed: () {
                    _f = {if (_f['group_by'] != null) 'group_by': _f['group_by']!};
                    _load(reset: true);
                  }),
          ]),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        if (_rep != null) ...[
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Totals', style: TextStyle(fontWeight: FontWeight.w800)),
                for (final c in cols)
                  if (totals.containsKey(c['key'])) Text("${c['label']}: ${_cell(c, totals[c['key']])}"),
                const SizedBox(height: 6),
                Text("${_rep!['basis']}", style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ]),
            ),
          ),
          _chart(cols),
          for (final r in _rows)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: InkWell(
                onTap: r['drill'] is Map ? () => _drill(r) : null,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(_cell(cols.first, r[cols.first['key']]), style: const TextStyle(fontWeight: FontWeight.w700))),
                      if (r['drill'] is Map) const Icon(Icons.chevron_right, size: 18),
                    ]),
                    for (final c in cols.skip(1)) Text("${c['label']}: ${_cell(c, r[c['key']])}", style: const TextStyle(fontSize: 12)),
                  ]),
                ),
              ),
            ),
          if (_rows.isEmpty && !_loading) AppEmpty('No data for these filters'),
          if (_rows.length < _total)
            Padding(
              padding: const EdgeInsets.all(12),
              child: OutlinedButton(
                  onPressed: _loading
                      ? null
                      : () {
                          _page++;
                          _load();
                        },
                  child: Text('Load more (${_rows.length} of $_total)')),
            ),
        ],
        if (_loading) const Padding(padding: EdgeInsets.all(24), child: AppLoading()),
      ]),
    );
  }
}
