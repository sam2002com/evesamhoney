import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../sync/outbox.dart';
import '../component/app_tile.dart';
import '../theme/app_theme.dart';
import '../component/honeycomb.dart';

bool _can(String p) => ApiClient.instance.session?.can(p) ?? false;

void _snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String _msg(ApiException e) =>
    e.details is Map ? (e.details as Map).values.join(' ') : e.message;

String _fmt(DateTime d) =>
    "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

const _eventLabels = <String, String>{
  'INSTALL': 'Hive installed',
  'ARRIVAL': 'First bee arrival',
  'SETTLED': 'Colony settled',
  'CHAMBER_INSTALLED': 'Honey chamber installed',
  'ASSESS': 'Assessment',
  'HARVEST': 'Harvest',
  'ABANDON': 'Colony abandoned',
  'REOCCUPY': 'Hive re-occupied',
  'RETIRE': 'Hive retired',
  'CORRECTION': 'Correction',
  'RECALCULATE': 'Recalculated',
};

String _state(String s) => s.replaceAll('_', ' ');

Color _statusColor(String? s) {
  switch (s) {
    case 'overdue':
      return AppColors.danger;
    case 'due':
      return AppColors.warning;
    case 'upcoming':
      return AppColors.honey;
    default:
      return AppColors.success;
  }
}

/// Timeline and current state of one hive, with the event form and corrections.
class HiveTimelineScreen extends StatefulWidget {
  final String uuid;
  const HiveTimelineScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<HiveTimelineScreen> createState() => _HiveTimelineScreenState();
}

class _HiveTimelineScreenState extends State<HiveTimelineScreen> {
  Map? _t;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _t = (await ApiClient.instance.request("GET", "/v1/hives/${widget.uuid}/lifecycle"))["data"] as Map;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _record() async {
    final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => EventFormScreen(hiveUuid: widget.uuid, state: "${_t!['projection']['state']}")));
    if (ok == true) _load();
  }

  Future<void> _correct(Map e) async {
    final reason = TextEditingController();
    final date = TextEditingController(text: "${e['effective_occurred_on'] ?? e['occurred_on']}");
    bool void_ = false;
    String? error;
    final key = ApiClient.newIdempotencyKey();
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text('Correct ${_eventLabels[e['type']] ?? e['type']}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('The original entry is kept; a correction is added to the history.', style: TextStyle(fontSize: 12)),
              TextField(controller: date, decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Void this entry'), value: void_, onChanged: (v) => setD(() => void_ = v)),
              TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (required)')),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.request("POST", "/v1/hives/${widget.uuid}/events/${e['uuid']}/correct",
                      body: {if (void_) "void": true else "occurred_on": date.text.trim(), "reason": reason.text.trim()},
                      idempotencyKey: key);
                  if (c.mounted) Navigator.pop(c);
                  _load();
                } on ApiException catch (x) {
                  setD(() => error = _msg(x));
                }
              },
              child: const Text('Save correction'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(Map p) {
    final task = p['next_task'] as Map?;
    final rule = p['rule'] as Map?;
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_state("${p['state']}").toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text("Colony cycle ${p['colony_cycle_no']} · production cycle ${p['production_cycle_no']}"),
          if (task != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Icon(Icons.flag, color: _statusColor("${task['status']}")),
                const SizedBox(width: 6),
                Expanded(child: Text("Next: ${"${task['code']}".replaceAll('_', ' ').toLowerCase()} due ${task['due_on']} (${task['status']})")),
              ]),
            ),
          if (p['expected_harvest_on'] != null) Text("Expected harvest assessment: ${p['expected_harvest_on']} (estimate)"),
          if (p['maturity_confirmed'] == true) const Text('Honey maturity verified'),
          if (rule != null && rule['provisional'] == true)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Dates use provisional default durations awaiting approval.', style: TextStyle(color: Colors.orange, fontSize: 12)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(t == null ? 'Lifecycle' : "Hive ${t['hive']['number']}"), backgroundColor: Globals.swatchColor),
      floatingActionButton: t != null && _can('lifecycle.record')
          ? FloatingActionButton.extended(onPressed: _record, icon: const Icon(Icons.add), label: const Text('Record event'))
          : null,
      body: _error != null
          ? Center(child: Text(_error!))
          : t == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                    _summary(t['projection'] as Map),
                    const AppTile(title: Text('History', style: TextStyle(fontWeight: FontWeight.w700))),
                    for (final e in (t['events'] as List).reversed) _eventTile(e as Map),
                  ]),
                ),
    );
  }

  Widget _eventTile(Map e) {
    final voided = e['voided'] == true;
    final moved = e['effective_occurred_on'] != null && e['effective_occurred_on'] != e['occurred_on'];
    final p = (e['payload'] is Map) ? e['payload'] as Map : {};
    final bits = <String>[
      if (p['honey_kg'] != null) "honey ${p['honey_kg']} kg",
      if (p['wax_kg'] != null && "${p['wax_kg']}" != '0' && "${p['wax_kg']}" != '0.00') "wax ${p['wax_kg']} kg",
      if (p['outcome'] != null) "${p['outcome']}",
      if (p['reason'] != null) "${p['reason']}",
      if (e['type'] == 'CORRECTION' && e['reason'] != null) "${e['reason']}",
    ];
    return AppTile(
      leading: Icon(e['type'] == 'CORRECTION' ? Icons.edit_note : Icons.circle, size: 20, color: voided ? Colors.grey : Globals.swatchColor),
      title: Text(_eventLabels["${e['type']}"] ?? "${e['type']}",
          style: TextStyle(decoration: voided ? TextDecoration.lineThrough : null)),
      subtitle: Text([
        moved ? "${e['effective_occurred_on']} (was ${e['occurred_on']})" : "${e['occurred_on']}",
        if (voided) 'voided',
        ...bits,
      ].join(' · ')),
      onLongPress: e['type'] != 'CORRECTION' && e['superseded_by'] == null && _can('lifecycle.correct') ? () => _correct(e) : null,
      trailing: e['type'] != 'CORRECTION' && _can('lifecycle.correct')
          ? IconButton(icon: const Icon(Icons.edit, size: 18), tooltip: 'Correct', onPressed: () => _correct(e))
          : null,
    );
  }
}

/// Record one lifecycle event. The backend validates the transition; its message is shown as-is.
class EventFormScreen extends StatefulWidget {
  final String hiveUuid;
  final String state;
  const EventFormScreen({Key? key, required this.hiveUuid, required this.state}) : super(key: key);
  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  static const _types = ['ARRIVAL', 'SETTLED', 'CHAMBER_INSTALLED', 'ASSESS', 'HARVEST', 'ABANDON', 'REOCCUPY', 'RETIRE'];
  final _key = ApiClient.newIdempotencyKey();
  String _type = 'ASSESS';
  DateTime _on = DateTime.now();
  String _outcome = 'observed';
  String? _condition;
  bool _maturity = false;
  bool _completed = true;
  bool _bees = true;
  bool _chamber = false;
  bool _comb = false;
  String _comb2 = 'intact';
  final _reason = TextEditingController();
  final _next = TextEditingController();
  final _honey = TextEditingController();
  final _wax = TextEditingController();
  final _method = TextEditingController();
  final _note = TextEditingController();
  final _exception = TextEditingController();
  bool _busy = false;
  String? _error;
  Map _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _type = widget.state == 'awaiting_colonisation'
        ? 'ARRIVAL'
        : widget.state == 'abandoned'
            ? 'REOCCUPY'
            : 'ASSESS';
  }

  Map<String, dynamic> _payload() {
    switch (_type) {
      case 'ARRIVAL':
        return {"bees_observed": _bees};
      case 'ASSESS':
        return {
          "outcome": _outcome,
          if (_condition != null) "colony_condition": _condition,
          "maturity_verified": _maturity,
          if (_outcome == 'deferred') ...{"reason": _reason.text.trim(), "next_assessment_on": _next.text.trim()},
          if (_note.text.trim().isNotEmpty) "notes": _note.text.trim(),
        };
      case 'HARVEST':
        return {
          "honey_kg": double.tryParse(_honey.text.trim()) ?? 0,
          "wax_kg": double.tryParse(_wax.text.trim()) ?? 0,
          "method": _method.text.trim(),
          "cycle_completed": _completed,
          "comb_condition": _comb2,
          if (_exception.text.trim().isNotEmpty) "maturity_exception_reason": _exception.text.trim(),
        };
      case 'ABANDON':
      case 'RETIRE':
        return {"reason": _reason.text.trim()};
      case 'REOCCUPY':
        return {"chamber_present": _chamber, "comb_present": _comb};
      default:
        return {};
    }
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
    });
    final r = await Outbox.instance.submit([
      Outbox.op('event', {'uuid': _key, 'hive_uuid': widget.hiveUuid, 'type': _type, 'occurred_on': _fmt(_on), 'payload': _payload()},
          "${_eventLabels[_type] ?? _type} ${_fmt(_on)}")
    ]);
    if (!mounted) return;
    if (r.saved || r.queued) {
      if (r.queued) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No connection: saved on this device, NOT yet confirmed. It will sync automatically.')));
      }
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = r.message;
        if (r.details != null) _fieldErrors = r.details!;
      });
    }
  }

  InputDecoration _dec(String label, [String? field]) =>
      InputDecoration(labelText: label, errorText: field == null ? null : _fieldErrors[field]?.toString());

  Widget _dd(String label, String? value, List<String> items, ValueChanged<String?> on, [String? field]) =>
      DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: _dec(label, field),
        items: [for (final i in items) DropdownMenuItem(value: i, child: Text(i))],
        onChanged: on,
      );

  List<Widget> _fields() {
    switch (_type) {
      case 'ARRIVAL':
        return [SwitchListTile(title: const Text('Bees observed in the hive'), value: _bees, onChanged: (v) => setState(() => _bees = v))];
      case 'ASSESS':
        return [
          _dd('Outcome', _outcome, ['observed', 'ready', 'deferred'], (v) => setState(() => _outcome = v!), 'outcome'),
          _dd('Colony condition', _condition, ['strong', 'good', 'weak', 'queenless', 'diseased', 'pests', 'absconded'], (v) => setState(() => _condition = v), 'colony_condition'),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Honey maturity verified'), value: _maturity, onChanged: (v) => setState(() => _maturity = v)),
          if (_outcome == 'deferred') ...[
            TextField(controller: _reason, decoration: _dec('Reason for deferral', 'reason')),
            TextField(controller: _next, decoration: _dec('Next assessment (YYYY-MM-DD)', 'next_assessment_on')),
          ],
          TextField(controller: _note, decoration: _dec('Notes', 'notes')),
        ];
      case 'HARVEST':
        return [
          TextField(controller: _honey, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _dec('Honey (kg)', 'honey_kg')),
          TextField(controller: _wax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _dec('Wax (kg)', 'wax_kg')),
          TextField(controller: _method, decoration: _dec('Harvest method', 'method')),
          _dd('Comb condition', _comb2, ['intact', 'partial', 'removed'], (v) => setState(() => _comb2 = v!), 'comb_condition'),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('This completes the harvest cycle'), value: _completed, onChanged: (v) => setState(() => _completed = v)),
          TextField(controller: _exception, decoration: _dec('Maturity exception reason (only if not verified)', 'maturity_exception_reason')),
        ];
      case 'ABANDON':
      case 'RETIRE':
        return [TextField(controller: _reason, decoration: _dec('Reason', 'reason'))];
      case 'REOCCUPY':
        return [
          SwitchListTile(title: const Text('Honey chamber present'), value: _chamber, onChanged: (v) => setState(() => _chamber = v)),
          SwitchListTile(title: const Text('Comb present'), value: _comb, onChanged: (v) => setState(() => _comb = v)),
        ];
      default:
        return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Record event'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _dd('Event', _type, _types, (v) => setState(() {
              _type = v!;
              _error = null;
              _fieldErrors = {};
            }), 'type'),
        AppTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Date: ${_fmt(_on)}'),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _on, firstDate: DateTime(2020), lastDate: DateTime.now());
            if (d != null) setState(() => _on = d);
          },
        ),
        ..._fields(),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Saving…' : 'Save event')),
      ]),
    );
  }
}

/// Open tasks in the user's scope with their clock status.
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({Key? key}) : super(key: key);
  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  List _rows = [];
  String? _status;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await ApiClient.instance.request("GET", "/v1/tasks", query: {"per_page": "100", if (_status != null) "status": _status!});
      _rows = r["data"] as List;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Tasks'), backgroundColor: Globals.swatchColor),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            for (final s in <String?>[null, 'overdue', 'due', 'upcoming', 'scheduled'])
              Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(
                  label: Text(s ?? 'All'),
                  selected: _status == s,
                  onSelected: (_) {
                    _status = s;
                    _load();
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!))
                  : _rows.isEmpty
                      ? const Center(child: Text('No open tasks'))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            itemCount: _rows.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final t = _rows[i] as Map;
                              final od = (t['days_overdue'] ?? 0) as int;
                              return AppTile(
                                leading: Icon(Icons.flag, color: _statusColor("${t['status']}")),
                                title: Text("${t['label']} · ${t['hive']['number']}"),
                                subtitle: Text("${t['apiary']['name']} · ${t['farm']['name']}\nDue ${t['due_on']}${od > 0 ? ' ($od days overdue)' : ''}"),
                                isThreeLine: true,
                                onTap: () => Navigator.of(context)
                                    .push(MaterialPageRoute(builder: (_) => HiveTimelineScreen(uuid: "${t['hive']['uuid']}")))
                                    .then((_) => _load()),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

/// The user's own in-app notifications.
class NotificationListScreen extends StatefulWidget {
  const NotificationListScreen({Key? key}) : super(key: key);
  @override
  State<NotificationListScreen> createState() => _NotificationListScreenState();
}

class _NotificationListScreenState extends State<NotificationListScreen> {
  List _rows = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _rows = (await ApiClient.instance.request("GET", "/v1/notifications", query: {"per_page": "50"}))["data"] as List;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Map n) async {
    if (n['read_at'] == null) {
      try {
        await ApiClient.instance.request("POST", "/v1/notifications/${n['uuid']}/read");
        n['read_at'] = DateTime.now().toIso8601String();
        if (mounted) setState(() {});
      } on ApiException catch (e) {
        if (mounted) _snack(context, e.message);
      }
    }
    if (n['hive_uuid'] != null && mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => HiveTimelineScreen(uuid: "${n['hive_uuid']}")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Notifications'), backgroundColor: Globals.swatchColor),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _rows.isEmpty
                  ? const Center(child: Text('No notifications'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final n = _rows[i] as Map;
                          final unread = n['read_at'] == null;
                          return AppTile(
                            leading: Icon(unread ? Icons.notifications_active : Icons.notifications_none,
                                color: unread ? Globals.swatchColor : Colors.grey),
                            title: Text("${n['title']}", style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w400)),
                            subtitle: Text("${n['body']}\n${n['created_at']}"),
                            isThreeLine: true,
                            onTap: () => _open(n),
                          );
                        },
                      ),
                    ),
    );
  }
}
