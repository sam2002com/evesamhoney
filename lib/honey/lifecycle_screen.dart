import 'package:flutter/material.dart';

import '../config.dart';
import 'honey_api.dart';

class LifecycleScreen extends StatefulWidget {
  const LifecycleScreen({Key? key}) : super(key: key);

  @override
  State<LifecycleScreen> createState() => _LifecycleScreenState();
}

class _LifecycleScreenState extends State<LifecycleScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  bool _overdueOnly = false;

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
      final data = await honeyCall('lifecycle_list');
      _rows = List<Map<String, dynamic>>.from(
          (data as List).map((e) => Map<String, dynamic>.from(e)));
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _advance(Map<String, dynamic> r) async {
    final stage = int.tryParse(r['stage_no'].toString()) ?? 1;
    String? combIntact;
    if (stage == 6) {
      combIntact = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Was the comb left intact?'),
          children: [
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, '1'),
                child: const Text('Yes - comb intact')),
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, '0'),
                child: const Text('No - comb harvested')),
          ],
        ),
      );
      if (combIntact == null) return;
    }
    try {
      await honeyCall('advance', {
        "beehiveid": r['id'],
        if (combIntact != null) "comb_intact": combIntact,
      });
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _history(Map<String, dynamic> r) async {
    try {
      final data = await honeyCall('lifecycle_history', {"beehiveid": r['id']});
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        builder: (c) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Hive ${r['label']}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final h in List.from(data))
              ListTile(
                dense: true,
                title: Text('${h['stage_no']}. ${h['stage_name']}'),
                subtitle: Text(
                    '${h['started']}  →  ${h['ended'] ?? 'in progress'}'),
              ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _rows
        .where((r) => !_overdueOnly || r['overdue'].toString() == '1')
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lifecycle monitor'),
        backgroundColor: Globals.swatchColor,
        actions: [
          IconButton(
            tooltip: 'Overdue only',
            icon: Icon(_overdueOnly
                ? Icons.warning_amber
                : Icons.warning_amber_outlined),
            onPressed: () => setState(() => _overdueOnly = !_overdueOnly),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : shown.isEmpty
                  ? const Center(child: Text('No beehives to monitor'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (c, i) {
                          final r = shown[i];
                          final overdue = r['overdue'].toString() == '1';
                          final stage = int.tryParse(r['stage_no'].toString()) ?? 1;
                          return Card(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            child: ListTile(
                              onTap: () => _history(r),
                              leading: CircleAvatar(
                                backgroundColor:
                                    overdue ? Colors.red : Globals.swatchColor,
                                child: Text('$stage',
                                    style:
                                        const TextStyle(color: Colors.white)),
                              ),
                              title: Text('${r['label']}'),
                              subtitle: Text(
                                  '${r['stage_name']}\nDue ${r['stage_due'] ?? '-'}'
                                  '${overdue ? '  (overdue ${r['days_overdue']} d)' : r['days_left'] != null ? '  (${r['days_left']} d left)' : ''}'),
                              isThreeLine: true,
                              trailing: TextButton(
                                onPressed: () => _advance(r),
                                child: const Text('Next'),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
