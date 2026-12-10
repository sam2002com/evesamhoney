import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/login_screen.dart';
import '../config.dart';
import '../apiaries/apiary_screens.dart';
import '../farmers/farmer_screens.dart';
import '../hives/hive_screens.dart';
import '../farms/farm_screens.dart';
import 'crud_screen.dart';
import 'honey_entities.dart';
import '../lifecycle/lifecycle_screens.dart';
import '../sync/outbox.dart';
import '../sync/sync_screens.dart';
import '../reports/report_screens.dart';
import '../commercial/commercial_screens.dart';
import '../commercial/production_screens.dart';
import '../commercial/sales_screens.dart';
import '../commercial/trace_screens.dart';
import '../commercial/commercial_report_screens.dart';

const _icons = <String, IconData>{
  'person': Icons.person,
  'landscape': Icons.landscape,
  'hive': Icons.hive,
  'home_work': Icons.home_work,
  'opacity': Icons.opacity,
};

class HoneyHome extends StatefulWidget {
  final int initialTab;
  const HoneyHome({Key? key, this.initialTab = 0}) : super(key: key);

  @override
  State<HoneyHome> createState() => _HoneyHomeState();
}

class _HoneyHomeState extends State<HoneyHome> {
  late int _tab = widget.initialTab;
  int _unsynced = 0;

  @override
  void initState() {
    super.initState();
    Outbox.instance.startAutoSync();
    Outbox.instance.addListener(_refreshCount);
    _refreshCount();
    Outbox.instance.sync();
  }

  @override
  void dispose() {
    Outbox.instance.removeListener(_refreshCount);
    super.dispose();
  }

  Future<void> _refreshCount() async {
    final n = await Outbox.instance.unsyncedCount();
    if (mounted && n != _unsynced) setState(() => _unsynced = n);
  }

  void _push(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Widget _card(String title, IconData icon, VoidCallback onTap) => Card(
        child: InkWell(
          onTap: onTap,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 40, color: Globals.swatchColor),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  final _session = ApiClient.instance.session;
  bool _can(String r, String a) => _session?.can('$r.$a') ?? false;

  Widget _home() => Scaffold(
        appBar: AppBar(
          title: const Text('Evesam Honey'),
          backgroundColor: Globals.swatchColor,
        ),
        body: GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(12),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            if (_can('farmer', 'read'))
              _card('Farmers', Icons.person,
                  () => _push(const FarmerListScreen())),
            if (_can('farm', 'read'))
              _card('Farms', Icons.landscape,
                  () => _push(const FarmListScreen())),
            if (_can('apiary', 'read'))
              _card('Apiaries', Icons.home_work,
                  () => _push(const ApiaryListScreen())),
            if (_can('hive', 'read'))
              _card('Hives', Icons.hive,
                  () => _push(const HiveListScreen())),
            if (_can('hive', 'read'))
              _card('Scan hive QR', Icons.qr_code_scanner,
                  () => _push(const HiveScanScreen())),
            for (final e in honeyEntities)
              if (e.name != 'farmer' && e.name != 'farm' && e.name != 'apiary' && e.name != 'beehive' && _can(e.name, 'read'))
                _card(e.title, _icons[e.icon] ?? Icons.circle,
                    () => _push(CrudListScreen(entity: e))),
            if (_can('lifecycle', 'read'))
              _card('Tasks', Icons.checklist,
                  () => _push(const TaskListScreen())),
            if (_can('notification', 'read'))
              _card('Notifications', Icons.notifications,
                  () => _push(const NotificationListScreen())),
            if (_can('sync', 'use'))
              _card(_unsynced > 0 ? 'Sync status ($_unsynced waiting)' : 'Sync status', _unsynced > 0 ? Icons.sync_problem : Icons.sync,
                  () => _push(const SyncStatusScreen())),
            if (_can('processing', 'read'))
              _card('Processing', Icons.precision_manufacturing,
                  () => _push(const ProcessingListScreen())),
            if (_can('packaging', 'read'))
              _card('Packaging', Icons.inventory_2,
                  () => _push(const PackagingRunListScreen())),
            if (_can('sales', 'read'))
              _card('Sales', Icons.point_of_sale,
                  () => _push(const SalesOrderListScreen())),
            if (_can('payable', 'read'))
              _card('Supplier payables', Icons.account_balance_wallet,
                  () => _push(const PayableListScreen())),
            if (_can('finance', 'read'))
              _card('Finance', Icons.stacked_line_chart,
                  () => _push(const FinanceSummaryScreen())),
            if (_can('finance', 'read'))
              _card('Expenses', Icons.receipt,
                  () => _push(const ExpenseListScreen())),
            if (_can('trace', 'read'))
              _card('Trace a pack', Icons.account_tree,
                  () => _push(const TraceSerialScreen())),
            if (_can('recall', 'read'))
              _card('Recalls', Icons.warning_amber,
                  () => _push(const RecallListScreen())),
            if (_can('quality', 'test') || _can('quality', 'decide'))
              _card('Quality queue', Icons.science,
                  () => _push(const StockLotListScreen(title: 'Quality queue', status: 'quarantine'))),
            if (_can('procurement', 'read'))
              _card('Deliveries', Icons.local_shipping,
                  () => _push(const DeliveryListScreen())),
            if (_can('stock', 'read'))
              _card('Stock', Icons.inventory,
                  () => _push(const StockLotListScreen())),
            if (_can('creports', 'read'))
              _card('Stock & sales reports', Icons.table_chart,
                  () => _push(const CommercialReportListScreen())),
            if (_can('reports', 'read'))
              _card('Reports', Icons.bar_chart,
                  () => _push(const ReportListScreen())),
          ],
        ),
      );

  Widget _account() => Scaffold(
        appBar: AppBar(
          title: const Text('Account'),
          backgroundColor: Globals.swatchColor,
        ),
        body: ListView(children: [
          ListTile(
              leading: const Icon(Icons.person),
              title: Text(_session?.name ?? ''),
              subtitle: Text((_session?.role ?? '').replaceAll('_', ' '))),
          ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: _logout),
        ]),
      );

  Future<void> _logout() async {
    final pending = await Outbox.instance.unsyncedCount();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Log out?'),
        content: pending > 0
            ? Text('$pending record(s) are not confirmed by the server yet. Logging out DELETES them from this device. Sync first, or log out anyway?')
            : const Text('Offline data on this device will be cleared.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Yes')),
        ],
      ),
    );
    if (ok != true) return;
    await Outbox.instance.clearAll();
    await ApiClient.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _account()];
    return Scaffold(
      body: pages[_tab],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Globals.swatchColor,
        unselectedItemColor: Colors.white70,
        selectedItemColor: Globals.swatchColor2,
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    );
  }
}

