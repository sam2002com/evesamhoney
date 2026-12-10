import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config.dart';
import 'commercial_common.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

/// Sales officer, accountant and dispatch screens (FR-18, FR-19). Online only. Totals, tax, discount approval,
/// stock reservation and payment limits are all decided by the server; its message is shown when it refuses.

String _money(dynamic v) => "KES ${cKg(v, '').trim()}";
String _firstOfMonth() {
  final d = DateTime.now();
  return "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-01";
}

String _detailMsg(Object e) {
  var m = cMsg(e);
  if (e is ApiException && e.details is Map) {
    final d = e.details as Map;
    final bits = d.entries.map((x) => x.value is Map ? "${x.key}: short by ${x.value['short_by']}" : "${x.value}").join('; ');
    if (bits.isNotEmpty) m = "$m $bits";
  }
  return m;
}

Future<void> _say(BuildContext c, String title, String m) => showDialog(context: c, builder: (d) => AlertDialog(title: Text(title), content: Text(m), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));

/// Amount, method and reference for a payment, refund or supplier payment. Returns null if cancelled.
Future<Map<String, dynamic>?> _moneyDialog(BuildContext c, String title, {double? max}) {
  final amount = TextEditingController(text: max == null ? '' : max.toStringAsFixed(2));
  final ref = TextEditingController();
  String method = 'mpesa';
  return showDialog<Map<String, dynamic>>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c2, set) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (KES)', helperText: max == null ? null : 'At most ${max.toStringAsFixed(2)}')),
          DropdownButtonFormField<String>(
              value: method,
              decoration: const InputDecoration(labelText: 'Method'),
              items: [for (final m in ['mpesa', 'cash', 'bank', 'cheque', 'other']) DropdownMenuItem(value: m, child: Text(m))],
              onChanged: (v) => set(() => method = v!)),
          TextField(controller: ref, decoration: const InputDecoration(labelText: 'Reference (e.g. M-Pesa code)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                final a = double.tryParse(amount.text.trim());
                if (a == null || a <= 0 || ref.text.trim().isEmpty) return;
                Navigator.pop(d, {'uuid': const Uuid().v4(), 'amount': a, 'method': method, 'reference': ref.text.trim()});
              },
              child: const Text('Record')),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------ customers

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({Key? key}) : super(key: key);
  @override
  State<CustomerListScreen> createState() => _CustomerListState();
}

Future<String?> newCustomerDialog(BuildContext c) async {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  String kind = 'retail';
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c2, set) => AlertDialog(
        title: const Text('New customer'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [for (final k in ['retail', 'wholesale', 'distributor', 'other']) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => set(() => kind = v!)),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)')),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (optional)')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
      ),
    ),
  );
  if (ok != true) return null;
  try {
    final r = await cApi.request("POST", "/v1/customers",
        body: {'name': name.text.trim(), 'kind': kind, if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim(), if (email.text.trim().isNotEmpty) 'email': email.text.trim()}, idempotencyKey: ApiClient.newIdempotencyKey());
    return r['data']['uuid'] as String;
  } catch (e) {
    if (c.mounted) await _say(c, 'Not saved', _detailMsg(e));
    return null;
  }
}

class _CustomerListState extends State<CustomerListScreen> {
  final _p = CPager('/v1/customers', {});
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
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Customers'), backgroundColor: Globals.swatchColor),
      floatingActionButton: cCan('customer.manage')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor,
              onPressed: () async {
                if (await newCustomerDialog(context) != null) _load();
              },
              child: const Icon(Icons.person_add))
          : null,
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : ListView(children: [
                  if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No customers yet.'))),
                  for (final c in _p.rows) AppTile(title: Text("${c['number']}  ·  ${c['name']}"), subtitle: Text("${c['kind']}${c['phone'] != null ? '  ·  ${c['phone']}' : ''}")),
                  if (_p.more)
                    TextButton(
                        onPressed: () async {
                          await _p.next();
                          if (mounted) setState(() {});
                        },
                        child: Text('Load more (${_p.rows.length} of ${_p.total})')),
                ]),
    );
  }
}

// ------------------------------------------------------------ orders

String _orderColor(String s) => s == 'dispatched' ? 'released' : (s == 'cancelled' ? 'rejected' : (s == 'confirmed' ? 'quarantine' : 'closed'));

class SalesOrderListScreen extends StatefulWidget {
  const SalesOrderListScreen({Key? key}) : super(key: key);
  @override
  State<SalesOrderListScreen> createState() => _OrderListState();
}

class _OrderListState extends State<SalesOrderListScreen> {
  String? _status;
  late CPager _p = CPager('/v1/sales/orders', {});
  bool _first = true;

  Future<void> _load() async {
    _p = CPager('/v1/sales/orders', {if (_status != null) 'status': _status!});
    setState(() => _first = true);
    await _p.next();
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
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Sales orders'), backgroundColor: Globals.swatchColor, actions: [
        if (cCan('customer.read')) IconButton(tooltip: 'Customers', icon: const Icon(Icons.people), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CustomerListScreen()))),
        IconButton(tooltip: 'Invoices', icon: const Icon(Icons.receipt_long), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InvoiceListScreen()))),
      ]),
      floatingActionButton: cCan('sales.create')
          ? FloatingActionButton(
              backgroundColor: Globals.swatchColor,
              onPressed: () async {
                final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const SalesOrderFormScreen()));
                if (done == true) _load();
              },
              child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: DropdownButtonFormField<String?>(
            value: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: null, child: Text('All')),
              DropdownMenuItem(value: 'draft', child: Text('Draft')),
              DropdownMenuItem(value: 'confirmed', child: Text('Confirmed (to dispatch)')),
              DropdownMenuItem(value: 'dispatched', child: Text('Dispatched')),
              DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
            ],
            onChanged: (v) {
              _status = v;
              _load();
            },
          ),
        ),
        Expanded(
          child: _first
              ? const Center(child: CircularProgressIndicator())
              : _p.error != null && _p.rows.isEmpty
                  ? Center(child: Text(_p.error!))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(children: [
                        if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No orders.'))),
                        for (final o in _p.rows)
                          AppTile(
                            title: Text("${o['number']}  ·  ${o['customer']['name']}"),
                            subtitle: Text("${_money(o['total'])}  ·  ${o['order_date']}"),
                            trailing: cChip(_orderColor("${o['status']}") == 'closed' ? 'closed' : "${o['status']}"),
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesOrderDetailScreen(uuid: "${o['uuid']}")));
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
        ),
      ]),
    );
  }
}

class _Line {
  String? sku;
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  final disc = TextEditingController(text: '0');
}

class SalesOrderFormScreen extends StatefulWidget {
  const SalesOrderFormScreen({Key? key}) : super(key: key);
  @override
  State<SalesOrderFormScreen> createState() => _OrderFormState();
}

class _OrderFormState extends State<SalesOrderFormScreen> {
  final _uuid = const Uuid().v4();
  List _customers = [], _skus = [];
  String? _customer;
  final _lines = <_Line>[_Line()];
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRefs();
  }

  Future<void> _loadRefs() async {
    try {
      final c = await cApi.request("GET", "/v1/customers", query: {'per_page': '100'});
      final s = await cApi.request("GET", "/v1/skus", query: {'status': 'active', 'per_page': '100'});
      if (mounted) setState(() { _customers = c['data'] as List; _skus = s['data'] as List; });
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Map? _sku(String? u) => _skus.cast<Map?>().firstWhere((s) => s!['uuid'] == u, orElse: () => null);

  double get _estimate {
    var t = 0.0;
    for (final l in _lines) {
      final q = int.tryParse(l.qty.text) ?? 0;
      final p = double.tryParse(l.price.text) ?? 0;
      final d = double.tryParse(l.disc.text) ?? 0;
      t += q * p * (1 - d / 100);
    }
    return t;
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await cApi.request("POST", "/v1/sales/orders",
          body: {
            'uuid': _uuid,
            'customer_uuid': _customer,
            if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
            'lines': [
              for (final l in _lines)
                if (l.sku != null) {'sku_uuid': l.sku, 'qty': int.tryParse(l.qty.text.trim()) ?? 0, if (l.price.text.trim().isNotEmpty) 'unit_price': double.tryParse(l.price.text.trim()), 'discount_pct': double.tryParse(l.disc.text.trim()) ?? 0}
            ],
          },
          idempotencyKey: _uuid);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _error = _detailMsg(e);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('New order'), backgroundColor: Globals.swatchColor),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _customer,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Customer'),
              items: [for (final c in _customers) DropdownMenuItem(value: "${c['uuid']}", child: Text("${c['name']}", overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _customer = v),
            ),
          ),
          if (cCan('customer.manage'))
            IconButton(
                icon: const Icon(Icons.person_add),
                onPressed: () async {
                  final u = await newCustomerDialog(context);
                  if (u != null) {
                    await _loadRefs();
                    if (mounted) setState(() => _customer = u);
                  }
                }),
        ]),
        const SizedBox(height: 8),
        Text('Lines', style: Theme.of(context).textTheme.titleMedium),
        for (var i = 0; i < _lines.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                DropdownButtonFormField<String>(
                  value: _lines[i].sku,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: [for (final s in _skus) DropdownMenuItem(value: "${s['uuid']}", child: Text("${s['code']}  ·  ${s['name']}", overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() {
                    _lines[i].sku = v;
                    final lp = _sku(v)?['list_price'];
                    _lines[i].price.text = lp == null ? '' : "$lp";
                  }),
                ),
                Row(children: [
                  Expanded(child: TextField(controller: _lines[i].qty, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Packs'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _lines[i].price, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (KES)'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _lines[i].disc, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Discount %'))),
                  if (_lines.length > 1) IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _lines.removeAt(i))),
                ]),
              ]),
            ),
          ),
        TextButton.icon(onPressed: () => setState(() => _lines.add(_Line())), icon: const Icon(Icons.add), label: const Text('Add line')),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
        Padding(padding: const EdgeInsets.only(top: 8), child: Text("Estimate before tax: ${_money(_estimate.toStringAsFixed(2))} (the server computes the final total)", style: Theme.of(context).textTheme.bodySmall)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy || _customer == null ? null : _save, child: Text(_busy ? 'Saving...' : 'Create order')),
      ]),
    );
  }
}

class SalesOrderDetailScreen extends StatefulWidget {
  final String uuid;
  const SalesOrderDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<SalesOrderDetailScreen> createState() => _OrderDetailState();
}

class _OrderDetailState extends State<SalesOrderDetailScreen> {
  Map? _o;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await cApi.request("GET", "/v1/sales/orders/${widget.uuid}");
      if (mounted) setState(() => _o = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Future<void> _call(String action, Map<String, dynamic> body, String done) async {
    setState(() => _busy = true);
    try {
      await cApi.request("POST", "/v1/sales/orders/${widget.uuid}/$action", body: body, idempotencyKey: ApiClient.newIdempotencyKey());
      if (mounted) cToast(context, done);
      await _load();
    } catch (e) {
      if (mounted) await _say(context, 'Not done', _detailMsg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancel() async {
    final r = await cAskReason(context, 'Cancel this order');
    if (r != null) await _call('cancel', {'reason': r}, 'Order cancelled');
  }

  Future<void> _return() async {
    final lines = _o!['lines'] as List;
    final qty = {for (final l in lines) l['line_id']: TextEditingController(text: '0')};
    final reason = TextEditingController();
    bool restock = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Customer return'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final l in lines)
                TextField(controller: qty[l['line_id']], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: "${l['sku']['name']} (sold ${l['qty']}, returned ${l['returned_qty']})")),
              TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (at least 5 characters)')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Put packs back in quarantine stock'), value: restock, onChanged: (v) => set(() => restock = v)),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Record return'))],
        ),
      ),
    );
    if (ok != true) return;
    final picked = [for (final l in lines) if ((int.tryParse(qty[l['line_id']]!.text.trim()) ?? 0) > 0) {'line_id': l['line_id'], 'qty': int.parse(qty[l['line_id']]!.text.trim())}];
    await _call('returns', {'uuid': const Uuid().v4(), 'reason': reason.text.trim(), 'restock': restock, 'lines': picked}, 'Return recorded; a credit note was added to the invoice');
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(o == null ? 'Order' : "${o['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : o == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    Row(children: [Expanded(child: Text("${o['customer']['name']}", style: Theme.of(context).textTheme.titleLarge)), cChip(_orderColor("${o['status']}") == 'closed' ? 'closed' : "${o['status']}")]),
                    Text("Ordered ${o['order_date']}${o['dispatched_at'] != null ? '  ·  dispatched ${o['dispatched_at']}' : ''}"),
                    if (o['cancel_reason'] != null) Text("Cancelled: ${o['cancel_reason']}"),
                    const SizedBox(height: 8),
                    for (final l in o['lines'] as List)
                      AppTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text("${l['qty']} x ${l['sku']['name']}"),
                        subtitle: Text("@ ${_money(l['unit_price'])}${(l['discount_pct'] as num) > 0 ? ' less ${l['discount_pct']}%' : ''}${l['returned_qty'] > 0 ? '  ·  ${l['returned_qty']} returned' : ''}"),
                        trailing: Text(_money(l['net_amount'])),
                      ),
                    const Divider(),
                    Text("Subtotal ${_money(o['subtotal'])}   Discount ${_money(o['discount_total'])}   Tax (${o['tax_rate_pct']}%) ${_money(o['tax_total'])}"),
                    Text("Total ${_money(o['total'])}", style: Theme.of(context).textTheme.titleMedium),
                    if ((o['reservations'] as List).isNotEmpty) Text("Stock: ${(o['reservations'] as List).map((r) => "${r['qty']} from ${r['lot_no']} (${r['state']})").join(', ')}", style: Theme.of(context).textTheme.bodySmall),
                    if (o['invoice'] != null)
                      AppTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text("Invoice ${o['invoice']['number']}"),
                        subtitle: Text("Paid ${_money(o['invoice']['paid'])}  ·  balance ${_money(o['invoice']['balance'])}"),
                        trailing: cChip(o['invoice']['status'] == 'paid' ? 'released' : (o['invoice']['status'] == 'void' ? 'rejected' : 'quarantine')),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(uuid: "${o['invoice']['uuid']}")));
                          _load();
                        },
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      if (o['status'] == 'draft' && cCan('sales.confirm'))
                        ElevatedButton.icon(onPressed: _busy ? null : () => _call('confirm', {}, 'Confirmed: stock reserved and invoice issued'), icon: const Icon(Icons.check), label: const Text('Confirm')),
                      if (o['status'] == 'confirmed' && cCan('sales.dispatch'))
                        ElevatedButton.icon(onPressed: _busy ? null : () => _call('dispatch', {}, 'Dispatched; stock issued'), icon: const Icon(Icons.local_shipping), label: const Text('Dispatch')),
                      if ((o['status'] == 'draft' || o['status'] == 'confirmed') && cCan('sales.cancel'))
                        OutlinedButton.icon(onPressed: _busy ? null : _cancel, icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel')),
                      if (o['status'] == 'dispatched' && cCan('sales.return'))
                        OutlinedButton.icon(onPressed: _busy ? null : _return, icon: const Icon(Icons.undo), label: const Text('Customer return')),
                    ]),
                  ]),
                ),
    );
  }
}

// ------------------------------------------------------------ invoices

class InvoiceListScreen extends StatefulWidget {
  const InvoiceListScreen({Key? key}) : super(key: key);
  @override
  State<InvoiceListScreen> createState() => _InvoiceListState();
}

class _InvoiceListState extends State<InvoiceListScreen> {
  final _p = CPager('/v1/sales/invoices', {});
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
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Invoices'), backgroundColor: Globals.swatchColor),
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No invoices yet.'))),
                    for (final i in _p.rows)
                      AppTile(
                        title: Text("${i['number']}  ·  ${i['customer']['name']}"),
                        subtitle: Text("Total ${_money(i['total'])}  ·  balance ${_money(i['balance'])}${(i['refund_due'] as num) > 0 ? '  ·  refund due ${_money(i['refund_due'])}' : ''}"),
                        trailing: cChip(i['status'] == 'paid' ? 'released' : (i['status'] == 'void' ? 'rejected' : 'quarantine')),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(uuid: "${i['uuid']}")));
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

class InvoiceDetailScreen extends StatefulWidget {
  final String uuid;
  const InvoiceDetailScreen({Key? key, required this.uuid}) : super(key: key);
  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailState();
}

class _InvoiceDetailState extends State<InvoiceDetailScreen> {
  Map? _i;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await cApi.request("GET", "/v1/sales/invoices/${widget.uuid}");
      if (mounted) setState(() => _i = r['data'] as Map);
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Future<void> _money2(String kind) async {
    final i = _i!;
    final max = ((kind == 'payments' ? i['balance'] : i['refund_due']) as num).toDouble();
    final body = await _moneyDialog(context, kind == 'payments' ? 'Record payment' : 'Record refund', max: max);
    if (body == null) return;
    setState(() => _busy = true);
    try {
      await cApi.request("POST", "/v1/sales/invoices/${widget.uuid}/$kind", body: body, idempotencyKey: body['uuid'] as String);
      if (mounted) cToast(context, kind == 'payments' ? 'Payment recorded' : 'Refund recorded');
      await _load();
    } catch (e) {
      if (mounted) await _say(context, 'Not recorded', _detailMsg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final i = _i;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: Text(i == null ? 'Invoice' : "${i['number']}"), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : i == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(12), children: [
                  Text("${i['customer']['name']}", style: Theme.of(context).textTheme.titleLarge),
                  Text("Order ${i['order']['number']}  ·  issued ${i['issued_on']}"),
                  const SizedBox(height: 8),
                  Text("Total ${_money(i['total'])}"),
                  if ((i['credited'] as num) > 0) Text("Credit notes ${_money(i['credited'])}"),
                  Text("Paid ${_money(i['paid'])}${(i['refunded'] as num) > 0 ? '  ·  refunded ${_money(i['refunded'])}' : ''}"),
                  Text("Balance ${_money(i['balance'])}", style: Theme.of(context).textTheme.titleMedium),
                  if ((i['refund_due'] as num) > 0) Text("Refund due ${_money(i['refund_due'])}", style: const TextStyle(color: Colors.red)),
                  if (_busy) const LinearProgressIndicator(),
                  Wrap(spacing: 8, children: [
                    if ((i['balance'] as num) > 0 && i['status'] != 'void' && cCan('sales.pay'))
                      ElevatedButton.icon(onPressed: _busy ? null : () => _money2('payments'), icon: const Icon(Icons.payments), label: const Text('Record payment')),
                    if ((i['refund_due'] as num) > 0 && cCan('sales.refund'))
                      OutlinedButton.icon(onPressed: _busy ? null : () => _money2('refunds'), icon: const Icon(Icons.currency_exchange), label: const Text('Record refund')),
                  ]),
                  const Divider(height: 28),
                  Text('Payments and refunds', style: Theme.of(context).textTheme.titleMedium),
                  for (final p in i['payments'] as List) AppTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${p['kind']}  ${_money(p['amount'])}  (${p['method']})"), subtitle: Text("${p['reference']}  ·  ${p['paid_on']}")),
                ]),
    );
  }
}

// ------------------------------------------------------------ payables (supplier / farmer payments)

class PayableListScreen extends StatefulWidget {
  const PayableListScreen({Key? key}) : super(key: key);
  @override
  State<PayableListScreen> createState() => _PayableListState();
}

class _PayableListState extends State<PayableListScreen> {
  final _p = CPager('/v1/payables', {});
  bool _first = true;
  Map? _meta;

  Future<void> _load() async {
    setState(() => _first = true);
    await _p.reset();
    try {
      final r = await cApi.request("GET", "/v1/payables", query: {'per_page': '1'});
      _meta = r['meta'] as Map;
    } catch (_) {}
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _pay(Map p) async {
    final body = await _moneyDialog(context, "Pay ${p['supplier']['name']}", max: (p['balance'] as num).toDouble());
    if (body == null) return;
    try {
      await cApi.request("POST", "/v1/payables/${p['uuid']}/payments", body: body, idempotencyKey: body['uuid'] as String);
      if (mounted) cToast(context, 'Payment recorded');
      _load();
    } catch (e) {
      if (mounted) await _say(context, 'Not recorded', _detailMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Supplier payables'), backgroundColor: Globals.swatchColor),
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_meta != null) Padding(padding: const EdgeInsets.all(12), child: Text("Owed ${_money(_meta!['balance'])} of ${_money(_meta!['amount'])} (paid ${_money(_meta!['paid'])})", style: Theme.of(context).textTheme.titleMedium)),
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Nothing payable yet. Payables appear when a delivery is accepted.'))),
                    for (final p in _p.rows)
                      AppTile(
                        title: Text("${p['supplier']['name']}  ·  ${p['delivery']['number']}"),
                        subtitle: Text("${_money(p['amount'])}  ·  paid ${_money(p['paid'])}  ·  balance ${_money(p['balance'])}"),
                        trailing: (p['balance'] as num) > 0 && cCan('payable.pay') ? TextButton(onPressed: () => _pay(p), child: const Text('Pay')) : cChip(p['status'] == 'paid' ? 'released' : 'quarantine'),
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

// ------------------------------------------------------------ finance

class ExpenseListScreen extends StatefulWidget {
  const ExpenseListScreen({Key? key}) : super(key: key);
  @override
  State<ExpenseListScreen> createState() => _ExpenseListState();
}

class _ExpenseListState extends State<ExpenseListScreen> {
  final _p = CPager('/v1/finance/expenses', {});
  bool _first = true;
  Map? _meta;

  Future<void> _load() async {
    setState(() => _first = true);
    await _p.reset();
    try {
      _meta = (await cApi.request("GET", "/v1/finance/expenses", query: {'per_page': '1'}))['meta'] as Map;
    } catch (_) {}
    if (mounted) setState(() => _first = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _add() async {
    final amount = TextEditingController();
    final payee = TextEditingController();
    final ref = TextEditingController();
    final desc = TextEditingController();
    final batch = TextEditingController();
    String cat = 'labour';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Record expense'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                  value: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [for (final k in ['labour', 'transport', 'packaging', 'utilities', 'equipment', 'marketing', 'other']) DropdownMenuItem(value: k, child: Text(k))],
                  onChanged: (v) => set(() => cat = v!)),
              TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (KES)')),
              TextField(controller: payee, decoration: const InputDecoration(labelText: 'Paid to (optional)')),
              TextField(controller: ref, decoration: const InputDecoration(labelText: 'Reference (optional)')),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description (optional)')),
              TextField(controller: batch, decoration: const InputDecoration(labelText: 'Allocate to batch no. (optional, e.g. PK000001)')),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok != true) return;
    final u = const Uuid().v4();
    try {
      await cApi.request("POST", "/v1/finance/expenses",
          body: {
            'uuid': u,
            'category': cat,
            'amount': double.tryParse(amount.text.trim()) ?? 0,
            if (payee.text.trim().isNotEmpty) 'payee': payee.text.trim(),
            if (ref.text.trim().isNotEmpty) 'reference': ref.text.trim(),
            if (desc.text.trim().isNotEmpty) 'description': desc.text.trim(),
            if (batch.text.trim().isNotEmpty) 'batch_no': batch.text.trim(),
          },
          idempotencyKey: u);
      _load();
    } catch (e) {
      if (mounted) await _say(context, 'Not saved', _detailMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Expenses'), backgroundColor: Globals.swatchColor),
      floatingActionButton: cCan('finance.expense') ? FloatingActionButton(backgroundColor: Globals.swatchColor, onPressed: _add, child: const Icon(Icons.add)) : null,
      body: _first
          ? const Center(child: CircularProgressIndicator())
          : _p.error != null && _p.rows.isEmpty
              ? Center(child: Text(_p.error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (_meta != null) Padding(padding: const EdgeInsets.all(12), child: Text("Total ${_money(_meta!['amount'])}", style: Theme.of(context).textTheme.titleMedium)),
                    if (_p.rows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No expenses recorded.'))),
                    for (final e in _p.rows)
                      AppTile(title: Text("${e['category']}  ·  ${_money(e['amount'])}"), subtitle: Text("${e['expense_on']}  ${e['payee'] ?? ''}  ${e['batch_no'] != null ? '· batch ${e['batch_no']}' : ''}\n${e['description'] ?? ''}"), isThreeLine: true),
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

class FinanceSummaryScreen extends StatefulWidget {
  const FinanceSummaryScreen({Key? key}) : super(key: key);
  @override
  State<FinanceSummaryScreen> createState() => _FinanceSummaryState();
}

class _FinanceSummaryState extends State<FinanceSummaryScreen> {
  bool _month = true;
  Map? _s, _m;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _s = null;
      _error = null;
    });
    try {
      final q = _month ? {'from': _firstOfMonth()} : <String, String>{};
      final s = await cApi.request("GET", "/v1/finance/summary", query: q);
      final m = await cApi.request("GET", "/v1/finance/margins", query: q);
      if (mounted) setState(() { _s = s['data'] as Map; _m = m['data'] as Map; });
    } catch (e) {
      if (mounted) setState(() => _error = cMsg(e));
    }
  }

  Widget _row(String k, dynamic v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(k, style: TextStyle(fontWeight: bold ? FontWeight.bold : null))), Text(v is String ? v : _money(v), style: TextStyle(fontWeight: bold ? FontWeight.bold : null))]),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Finance'), backgroundColor: Globals.swatchColor),
      body: _error != null
          ? Center(child: Text(_error!))
          : s == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    SegmentedButton<bool>(
                      segments: const [ButtonSegment(value: true, label: Text('This month')), ButtonSegment(value: false, label: Text('All time'))],
                      selected: {_month},
                      onSelectionChanged: (v) {
                        _month = v.first;
                        _load();
                      },
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(children: [
                          _row('Revenue (net of tax)', s['revenue_net']),
                          _row('Cost of goods', s['cost_of_goods']),
                          _row('Gross margin', s['gross_margin'], bold: true),
                          _row('Gross margin %', s['gross_margin_pct'] == null ? 'N/A' : "${s['gross_margin_pct']}%"),
                          const Divider(),
                          for (final e in s['expenses'] as List) _row("  ${e['category']}", e['amount']),
                          _row('Expenses', s['expenses_total']),
                          _row('Operating profit', s['operating_profit'], bold: true),
                        ]),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(children: [
                          _row('Cash received (net of refunds)', s['cash_received_net']),
                          _row('Owed by customers', s['receivables']),
                          _row('Owed to suppliers', s['payables']['total_balance']),
                          _row('  of which farmers', s['payables']['farmer_balance']),
                        ]),
                      ),
                    ),
                    if ((_m?['batches'] as List?)?.isNotEmpty ?? false) ...[
                      Text('Margin by batch', style: Theme.of(context).textTheme.titleMedium),
                      for (final b in _m!['batches'] as List)
                        AppTile(dense: true, contentPadding: EdgeInsets.zero, title: Text("${b['batch_no']}  ·  ${b['packs']} packs"), subtitle: Text("Revenue ${_money(b['revenue_net'])}, cost ${_money(b['cost_of_goods'])}"), trailing: Text("${_money(b['gross_margin'])}${b['gross_margin_pct'] != null ? ' (${b['gross_margin_pct']}%)' : ''}")),
                    ],
                    const SizedBox(height: 8),
                    Text("${s['costing_rule']}", style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
    );
  }
}
