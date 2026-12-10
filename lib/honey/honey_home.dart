import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/login_screen.dart';
import '../component/app_tile.dart';
import '../config.dart';
import '../apiaries/apiary_screens.dart';
import '../farmers/farmer_screens.dart';
import '../harvests/harvest_screens.dart';
import '../hives/hive_screens.dart';
import '../farms/farm_screens.dart';
import '../lifecycle/lifecycle_screens.dart';
import '../sync/outbox.dart';
import '../sync/sync_screens.dart';
import '../reports/report_screens.dart';
import '../commercial/commercial_screens.dart';
import '../commercial/production_screens.dart';
import '../commercial/sales_screens.dart';
import '../commercial/trace_screens.dart';
import '../commercial/commercial_report_screens.dart';
import '../theme/app_theme.dart';

const _honeyGold = Color(0xFFE8A317);

class _Item {
  final String title;
  final IconData icon;
  final bool visible;
  final Widget Function() screen;
  const _Item(this.title, this.icon, this.visible, this.screen);
}

class HoneyHome extends StatefulWidget {
  final int initialTab;
  const HoneyHome({Key? key, this.initialTab = 0}) : super(key: key);

  @override
  State<HoneyHome> createState() => _HoneyHomeState();
}

class _HoneyHomeState extends State<HoneyHome> {
  late int _tab = widget.initialTab;
  int _unsynced = 0;

  /// Open lifecycle tasks; null until loaded or when it cannot be (offline).
  Map<String, int>? _tasks;

  @override
  void initState() {
    super.initState();
    Outbox.instance.startAutoSync();
    Outbox.instance.addListener(_refreshCount);
    _refreshCount();
    Outbox.instance.sync();
    _loadTasks();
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

  Future<void> _loadTasks() async {
    if (!_can('lifecycle', 'read')) return;
    try {
      final rows = (await ApiClient.instance.request("GET", "/v1/dashboard/lifecycle",
          query: {"group_by": "date"}))["data"]["rows"] as List;
      final sum = {'overdue': 0, 'due': 0, 'upcoming': 0};
      for (final r in rows) {
        for (final k in sum.keys.toList()) {
          sum[k] = sum[k]! + (int.tryParse("${r[k]}") ?? 0);
        }
      }
      if (mounted) setState(() => _tasks = sum);
    } on ApiException catch (_) {
      if (mounted) setState(() => _tasks = null);
    }
  }

  Future<void> _push(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    if (mounted) _loadTasks();
  }

  final _session = ApiClient.instance.session;
  bool _can(String r, String a) => _session?.can('$r.$a') ?? false;

  Map<String, List<_Item>> get _sections => {
        'Field operations': [
          _Item('Farmers', Icons.person_outline, _can('farmer', 'read'), () => const FarmerListScreen()),
          _Item('Farms', Icons.landscape_outlined, _can('farm', 'read'), () => const FarmListScreen()),
          _Item('Apiaries', Icons.home_work_outlined, _can('apiary', 'read'), () => const ApiaryListScreen()),
          _Item('Hives', Icons.hive_outlined, _can('hive', 'read'), () => const HiveListScreen()),
          _Item('Harvests', Icons.opacity, _can('harvest', 'read'), () => const HarvestListScreen()),
          _Item('Tasks', Icons.checklist, _can('lifecycle', 'read'), () => const TaskListScreen()),
        ],
        'Production and quality': [
          _Item('Deliveries', Icons.local_shipping_outlined, _can('procurement', 'read'), () => const DeliveryListScreen()),
          _Item('Quality queue', Icons.science_outlined, _can('quality', 'test') || _can('quality', 'decide'),
              () => const StockLotListScreen(title: 'Quality queue', status: 'quarantine')),
          _Item('Processing', Icons.precision_manufacturing_outlined, _can('processing', 'read'), () => const ProcessingListScreen()),
          _Item('Packaging', Icons.inventory_2_outlined, _can('packaging', 'read'), () => const PackagingRunListScreen()),
          _Item('Stock', Icons.inventory_outlined, _can('stock', 'read'), () => const StockLotListScreen()),
          _Item('Trace a pack', Icons.account_tree_outlined, _can('trace', 'read'), () => const TraceSerialScreen()),
          _Item('Recalls', Icons.warning_amber_outlined, _can('recall', 'read'), () => const RecallListScreen()),
        ],
        'Sales and finance': [
          _Item('Sales', Icons.point_of_sale, _can('sales', 'read'), () => const SalesOrderListScreen()),
          _Item('Supplier payables', Icons.account_balance_wallet_outlined, _can('payable', 'read'), () => const PayableListScreen()),
          _Item('Finance', Icons.stacked_line_chart, _can('finance', 'read'), () => const FinanceSummaryScreen()),
          _Item('Expenses', Icons.receipt_long_outlined, _can('finance', 'read'), () => const ExpenseListScreen()),
        ],
        'Insights': [
          _Item('Reports', Icons.bar_chart, _can('reports', 'read'), () => const ReportListScreen()),
          _Item('Stock & sales reports', Icons.table_chart_outlined, _can('creports', 'read'), () => const CommercialReportListScreen()),
        ],
      };

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  String get _today {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final n = DateTime.now();
    return '${days[n.weekday - 1]}, ${n.day} ${months[n.month - 1]}';
  }

  Widget _header() {
    final name = (_session?.name ?? '').trim();
    final role = (_session?.role ?? '').replaceAll('_', ' ');
    return Container(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 12, 28),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.headerGradient,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Image.asset('assets/images/icon.png'),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Evesam Honey', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          if (_can('notification', 'read'))
            IconButton(
              tooltip: 'Notifications',
              icon: const Icon(Icons.notifications_none, color: Colors.white),
              onPressed: () => _push(const NotificationListScreen()),
            ),
          if (_can('hive', 'read'))
            IconButton(
              tooltip: 'Scan hive QR',
              icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
              onPressed: () => _push(const HiveScanScreen()),
            ),
        ]),
        const SizedBox(height: 20),
        Text('$_greeting,', style: const TextStyle(color: Colors.white70, fontSize: 14)),
        Text(name.isEmpty ? 'Welcome' : name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (role.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: _honeyGold, borderRadius: BorderRadius.circular(20)),
              child: Text(role[0].toUpperCase() + role.substring(1),
                  style: const TextStyle(color: Color(0xFF241800), fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          Text(_today, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ]),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.card,
      );

  Widget _stat(String label, int value, Color color) => Expanded(
        child: InkWell(
          onTap: () => _push(const TaskListScreen()),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [
              Text('$value', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: value > 0 ? color : AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
        ),
      );

  Widget _taskSummary(Map<String, int> t) => Container(
        decoration: _cardDecoration,
        child: Material(
          type: MaterialType.transparency,
          child: Row(children: [
            _stat('Overdue tasks', t['overdue']!, AppColors.danger),
            _stat('Due today', t['due']!, AppColors.warning),
            _stat('Coming up', t['upcoming']!, AppColors.success),
          ]),
        ),
      );

  Widget _syncBanner() => Card(
        margin: const EdgeInsets.only(top: 12),
        color: _unsynced > 0 ? AppColors.warningSoft : AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        child: ListTile(
          leading: Icon(_unsynced > 0 ? Icons.sync_problem : Icons.cloud_done_outlined,
              color: _unsynced > 0 ? AppColors.warning : AppColors.success),
          title: Text(_unsynced > 0 ? '$_unsynced waiting to sync' : 'Sync status',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(const SyncStatusScreen()),
        ),
      );

  Widget _tile(_Item item) => Container(
        decoration: _cardDecoration,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: () => _push(item.screen()),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFFDF3DF), borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Icon(item.icon, size: 26, color: const Color(0xFF9A6200)),
                ),
                const SizedBox(height: 8),
                Text(item.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              ]),
            ),
          ),
        ),
      );

  Widget _home() {
    final body = <Widget>[
      if (_tasks != null) _taskSummary(_tasks!),
      if (_can('sync', 'use')) _syncBanner(),
    ];
    _sections.forEach((title, items) {
      final shown = items.where((i) => i.visible).toList();
      if (shown.isEmpty) return;
      body.addAll([
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        ),
        GridView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140, mainAxisExtent: 112, crossAxisSpacing: 10, mainAxisSpacing: 10),
          children: [for (final i in shown) _tile(i)],
        ),
      ]);
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: () async {
          Outbox.instance.sync();
          await _loadTasks();
        },
        child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
          _header(),
          Padding(
            padding: appListPadding(context, left: 16, top: 16, right: 16, bottom: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
          ),
        ]),
      ),
    );
  }

  Widget _account() => Scaffold(
        appBar: AppBar(title: const Text('Account'), backgroundColor: Globals.swatchColor),
        body: ListView(padding: appListPadding(context, top: 16, bottom: 16), children: [
          Center(
            child: CircleAvatar(
              radius: 38,
              backgroundColor: AppColors.tint,
              child: Text(
                  (_session?.name ?? '').trim().isEmpty ? '?' : _session!.name.trim()[0].toUpperCase(),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.honey)),
            ),
          ),
          const SizedBox(height: 16),
          AppTile(
              leading: const Icon(Icons.person_outline),
              title: Text(_session?.name ?? ''),
              subtitle: Text((_session?.role ?? '').replaceAll('_', ' '))),
          AppTile(leading: const Icon(Icons.logout), title: const Text('Log out'), onTap: _logout),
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
      bottomNavigationBar: NavigationBar(
        height: 66,
        backgroundColor: AppColors.surface,
        indicatorColor: const Color(0xFFFDF3DF),
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    );
  }
}
