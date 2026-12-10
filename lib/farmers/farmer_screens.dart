import 'package:flutter/material.dart';

import '../component/branch_field.dart';
import '../api/api_client.dart';
import '../config.dart';
import '../farms/farm_screens.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';
import '../component/detail.dart';

Future<dynamic> _get(String path, [Map<String, String>? q]) =>
    ApiClient.instance.request("GET", path, query: q);

void _toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class FarmerListScreen extends StatefulWidget {
  const FarmerListScreen({Key? key}) : super(key: key);
  @override
  State<FarmerListScreen> createState() => _FarmerListScreenState();
}

class _FarmerListScreenState extends State<FarmerListScreen> {
  final _q = TextEditingController();
  List _rows = [];
  bool _loading = true;
  String? _error;
  String _status = 'active';

  bool get _canCreate => ApiClient.instance.session?.can('farmer.create') ?? false;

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
      final r = await _get("/v1/farmers", {
        "per_page": "100",
        if (_q.text.trim().isNotEmpty) "q": _q.text.trim(),
        if (_status != 'all') "status": _status,
      });
      _rows = r["data"] as List;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Farmers'),
        backgroundColor: Globals.swatchColor,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            onSelected: (v) {
              _status = v;
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'active', child: Text('Active')),
              PopupMenuItem(value: 'inactive', child: Text('Inactive')),
              PopupMenuItem(value: 'all', child: Text('All')),
            ],
          ),
        ],
      ),
      floatingActionButton: _canCreate
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor2,
              onPressed: () => _open(const FarmerFormScreen()),
              child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Search name, number, phone or email',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _q.clear();
                    _load();
                  }),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const AppLoading()
              : _error != null
                  ? AppError(_error!, onRetry: _load)
                  : _rows.isEmpty
                      ? AppEmpty('No farmers found')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _rows.length,
                            itemBuilder: (_, i) {
                              final f = _rows[i] as Map;
                              return AppTile(
                                leading: const Icon(Icons.person),
                                title: Text("${f['name']}"),
                                subtitle: Text(
                                    "${f['farmer_no']} · ${f['mobile']}"),
                                trailing: f['status'] == 'inactive'
                                    ? const Chip(label: Text('Inactive'))
                                    : null,
                                onTap: () =>
                                    _open(FarmerDetailScreen(uuid: "${f['uuid']}")),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

class FarmerDetailScreen extends StatefulWidget {
  final String uuid;
  const FarmerDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<FarmerDetailScreen> createState() => _FarmerDetailScreenState();
}

class _FarmerDetailScreenState extends State<FarmerDetailScreen> {
  Map? _f;
  String? _error;

  bool _can(String a) => ApiClient.instance.session?.can('farmer.$a') ?? false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _f = (await _get("/v1/farmers/${widget.uuid}"))["data"] as Map;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _transfer() async {
    int? to;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Transfer farmer'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Their farms, apiaries and hives move with them.'),
            BranchField(value: to, label: 'New branch', onChanged: (v) => set(() => to = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            TextButton(onPressed: to == null ? null : () => Navigator.pop(c, true), child: const Text('Transfer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.instance.request("POST", "/v1/farmers/${widget.uuid}/transfer", body: {"branch_id": to});
      _load();
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    }
  }

  Future<void> _toggle() async {
    final deactivate = _f!['status'] == 'active';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(deactivate ? 'Deactivate farmer?' : 'Reactivate farmer?'),
        content: const Text('Records and history are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.instance.request("POST",
          "/v1/farmers/${widget.uuid}/${deactivate ? 'deactivate' : 'reactivate'}");
      _load();
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: const Text('Farmer'),
        backgroundColor: Globals.swatchColor,
        actions: [
          if (f != null && _can('update'))
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => FarmerFormScreen(existing: f)));
                _load();
              },
            ),
        ],
      ),
      body: _error != null
          ? AppError(_error!, onRetry: _load)
          : f == null
              ? const AppLoading()
              : ListView(children: [
                  DetailHeader(icon: Icons.person, title: "${f['name']}", subtitle: "${f['farmer_no']}", status: "${f['status']}"),
                  DetailGroup('Details', children: [
                  AppTile(leading: const Icon(Icons.phone), title: Text("${f['mobile']}")),
                  if ((f['email'] ?? '').toString().isNotEmpty)
                    AppTile(leading: const Icon(Icons.email), title: Text("${f['email']}")),
                  AppTile(
                      leading: const Icon(Icons.event),
                      title: Text("Registered ${f['registered_on']}")),
                  if (f['branch'] != null)
                    AppTile(
                        leading: const Icon(Icons.business),
                        title: Text("${f['company']} - ${f['branch']}"),
                        subtitle: const Text('Managing branch')),
                  if (f['added_by'] != null)
                    AppTile(leading: const Icon(Icons.person_add_alt), title: Text("Added by ${f['added_by']}")),
                  AppTile(
                      leading: const Icon(Icons.landscape),
                      title: Text("${f['farm_count']} farm(s)"),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => FarmListScreen(farmerUuid: widget.uuid)));
                        _load();
                      }),
                  ]),
                  if (_can('transfer') && (ApiClient.instance.session?.branches.length ?? 0) > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: OutlinedButton.icon(
                          onPressed: _transfer, icon: const Icon(Icons.swap_horiz), label: const Text('Transfer to another branch')),
                    ),
                  if (_can('deactivate'))
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton(
                        onPressed: _toggle,
                        child: Text(f['status'] == 'active' ? 'Deactivate' : 'Reactivate'),
                      ),
                    ),
                ]),
    );
  }
}

class FarmerFormScreen extends StatefulWidget {
  final Map? existing;
  const FarmerFormScreen({Key? key, this.existing}) : super(key: key);
  @override
  State<FarmerFormScreen> createState() => _FarmerFormScreenState();
}

class _FarmerFormScreenState extends State<FarmerFormScreen> {
  late final _name = TextEditingController(text: widget.existing?['name']);
  late final _mobile = TextEditingController(text: widget.existing?['mobile']);
  late final _email = TextEditingController(text: widget.existing?['email']);
  // One key per form instance: a retry after a lost response replays, never duplicates.
  final _key = ApiClient.newIdempotencyKey();
  final _uuid = ApiClient.newIdempotencyKey();
  Map _fieldErrors = {};
  String? _error;
  bool _busy = false;

  final _branches = ApiClient.instance.session?.branches ?? const <Map>[];
  late int? _branch = _branches.length == 1 ? _branches.first['id'] as int : null;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
    });
    final body = {
      "name": _name.text.trim(),
      "mobile": _mobile.text.trim(),
      "email": _email.text.trim(),
    };
    try {
      if (widget.existing == null) {
        await ApiClient.instance.request("POST", "/v1/farmers",
            body: {...body, "uuid": _uuid, if (_branch != null) "branch_id": _branch}, idempotencyKey: _key);
      } else {
        await ApiClient.instance.request("PATCH", "/v1/farmers/${widget.existing!['uuid']}",
            body: body);
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      _error = e.message;
      final d = e.details;
      if (d is Map) _fieldErrors = d;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text(widget.existing == null ? 'New farmer' : 'Edit farmer'),
        backgroundColor: Globals.swatchColor,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
            controller: _name,
            decoration: InputDecoration(labelText: 'Name', errorText: _fieldErrors['name'])),
        TextField(
            controller: _mobile,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: 'Mobile', errorText: _fieldErrors['mobile'])),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: 'Email (optional)', errorText: _fieldErrors['email'])),
        if (widget.existing == null && _branches.length > 1)
          BranchField(value: _branch, errorText: _fieldErrors['branch_id'], onChanged: (v) => setState(() => _branch = v)),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save')),
      ]),
    );
  }
}
