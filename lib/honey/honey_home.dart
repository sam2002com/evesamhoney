import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../api/api_client.dart';
import '../auth/login_screen.dart';
import '../component/app_tile.dart';
import '../component/site_photo.dart';
import '../config.dart';
import '../apiaries/apiary_screens.dart';
import '../farmers/farmer_screens.dart';
import '../harvests/harvest_screens.dart';
import '../hives/hive_screens.dart';
import '../farms/farm_screens.dart';
import '../lifecycle/lifecycle_screens.dart';
import '../location/nearby.dart';
import '../location/site_map_screen.dart';
import '../sync/outbox.dart';
import '../sync/sync_screens.dart';
import '../reports/report_screens.dart';
import '../commercial/commercial_screens.dart';
import '../commercial/production_screens.dart';
import '../commercial/sales_screens.dart';
import '../commercial/trace_screens.dart';
import '../commercial/commercial_report_screens.dart';
import '../theme/app_theme.dart';
import '../component/honeycomb.dart';
import '../component/page_states.dart';

const _honeyGold = Color(0xFFE8A317);

class _Item {
  final String title;
  final IconData icon;
  final bool visible;
  final Widget Function() screen;
  final VoidCallback? action;
  const _Item(this.title, this.icon, this.visible, this.screen, [this.action]);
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

  List<Site> _sites = const [];
  LatLng? _here;
  String? _locationNote;
  bool _locating = false;

  bool get _canLocate => SiteKind.values.any((k) => _can(k.name, 'read'));

  @override
  void initState() {
    super.initState();
    Outbox.instance.startAutoSync();
    Outbox.instance.addListener(_refreshCount);
    _refreshCount();
    Outbox.instance.sync();
    _loadTasks();
    _loadNearby(ask: false);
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

  /// With [ask] false (on opening) the permission prompt is never raised.
  Future<void> _loadNearby({bool ask = true}) async {
    if (!_canLocate || _locating) return;
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    try {
      final here = await currentLocation(ask: ask);
      final sites = await loadSites();
      if (mounted) {
        setState(() {
          _here = here;
          _sites = sites;
        });
      }
    } catch (e) {
      if (mounted && ask) setState(() => _locationNote = '$e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _photograph(Site s) async {
    final messenger = ScaffoldMessenger.of(context);
    final x = await takePhoto(context);
    if (x != null) await uploadPhoto(messenger, '${s.kind.path}/${s.uuid}', x);
  }

  /// Field actions start by choosing the site, nearest first.
  Future<void> _withSite(SiteKind kind, void Function(Site) act) async {
    final here = currentLocation().then<LatLng?>((p) => p, onError: (_) => null);
    final sites = loadSites().then((all) async => byDistance(all.where((s) => s.kind == kind), await here));
    final picked = await showModalBottomSheet<Site>(
      context: context,
      showDragHandle: true,
      builder: (c) => FutureBuilder(
        future: Future.wait([sites, here]),
        builder: (c, snap) {
          if (snap.hasError) return SizedBox(height: 160, child: AppEmpty('${snap.error}'));
          if (!snap.hasData) return const SizedBox(height: 160, child: AppLoading());
          final list = snap.data![0] as List<Site>;
          final at = snap.data![1] as LatLng?;
          if (list.isEmpty) return SizedBox(height: 160, child: AppEmpty('No active ${kind.label.toLowerCase()} found'));
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final s = list[i];
              final away = at == null || s.point == null ? '' : ' · ${distanceLabel(metres(at, s.point!))}';
              return AppTile(
                leading: Icon(s.kind.icon),
                title: Text('${s.title}$away'),
                subtitle: Text(s.detail),
                onTap: () => Navigator.pop(c, s),
              );
            },
          );
        },
      ),
    );
    if (picked != null && mounted) act(picked);
  }

  List<_Item> get _quickActions => [
        _Item('Inspect hive', Icons.fact_check_outlined, _can('hive', 'read') && _can('inspection', 'create'),
            () => const SizedBox(), () => _withSite(SiteKind.hive, (h) => _push(InspectionFormScreen(hiveUuid: h.uuid, hiveLabel: h.name)))),
        _Item('Record harvest', Icons.opacity, _can('hive', 'read') && _can('harvest', 'create'),
            () => const SizedBox(), () => _withSite(SiteKind.hive, (h) => _push(HarvestFormScreen(hiveUuid: h.uuid, hiveLabel: h.name)))),
        _Item('Log hive event', Icons.add_task, _can('hive', 'read') && _can('lifecycle', 'record'),
            () => const SizedBox(), () => _withSite(SiteKind.hive, (h) => _push(HiveTimelineScreen(uuid: h.uuid)))),
        _Item('Photo hive', Icons.photo_camera_outlined, _can('hive', 'read') && _can('hive', 'update'), () => const SizedBox(),
            () => _withSite(SiteKind.hive, _photograph)),
        _Item('Photo apiary', Icons.add_a_photo_outlined, _can('apiary', 'read') && _can('apiary', 'update'), () => const SizedBox(),
            () => _withSite(SiteKind.apiary, _photograph)),
        _Item('Scan hive', Icons.qr_code_scanner, _can('hive', 'read'), () => const HiveScanScreen()),
        _Item('Nearby map', Icons.map_outlined, _canLocate, () => const SiteMapScreen()),
        _Item('My tasks', Icons.checklist, _can('lifecycle', 'read'), () => const TaskListScreen()),
      ];

  Widget _nearestRow(Site s) => ListTile(
        leading: Icon(s.kind.icon, color: AppColors.honey),
        title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: Text('${distanceLabel(metres(_here!, s.point!))}${s.approximate ? ' (apiary position)' : ''} · ${s.detail}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
            tooltip: 'Directions',
            icon: const Icon(Icons.directions, color: AppColors.honey),
            onPressed: () => openDirections(context, s.point!)),
        onTap: () => _push(s.screen()),
      );

  Widget _nearest() {
    final nearest = _here == null
        ? <Site>[]
        : [
            for (final k in SiteKind.values)
              ...byDistance(_sites.where((s) => s.kind == k && s.point != null), _here).take(1),
          ];
    return Container(
      decoration: _cardDecoration,
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          if (nearest.isEmpty)
            ListTile(
              leading: const Icon(Icons.my_location, color: AppColors.honey),
              title: Text(_locationNote ?? (_here == null ? 'Find the nearest farm, apiary or hive' : 'No sites with a GPS location yet'),
                  style: const TextStyle(fontSize: 14)),
              trailing: _locating
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right),
              onTap: _loadNearby,
            )
          else
            for (final s in nearest) _nearestRow(s),
        ]),
      ),
    );
  }

  Widget _sectionTitle(String t, [Widget? action]) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Expanded(child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
          if (action != null) action,
        ]),
      );

  Widget _grid(List<_Item> items) => GridView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        // Four tiles sit two by two rather than leaving one on its own.
        gridDelegate: items.length == 4
            ? const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisExtent: 112, crossAxisSpacing: 10, mainAxisSpacing: 10)
            : const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 140, mainAxisExtent: 112, crossAxisSpacing: 10, mainAxisSpacing: 10),
        children: [for (final i in items) _tile(i)],
      );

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
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.headerGradient,
        ),
      ),
      child: ShimmerHoneycomb(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 12, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/images/logo_light.png', height: 44, semanticLabel: 'Evesam Honey'),
          const Spacer(),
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
        if (_session?.orgLabel != null)
          Text(_session!.orgLabel!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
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
        ),
      ),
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
            onTap: item.action ?? () => _push(item.screen()),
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
    final quick = _quickActions.where((i) => i.visible).toList();
    if (quick.isNotEmpty) body.addAll([_sectionTitle('Quick actions'), _grid(quick)]);
    if (_canLocate) {
      body.addAll([
        _sectionTitle('Nearest to you',
            _here == null ? null : IconButton(visualDensity: VisualDensity.compact, tooltip: 'Refresh location', icon: const Icon(Icons.refresh, size: 20), onPressed: _loadNearby)),
        _nearest(),
      ]);
    }
    _sections.forEach((title, items) {
      final shown = items.where((i) => i.visible).toList();
      if (shown.isEmpty) return;
      body.addAll([_sectionTitle(title), _grid(shown)]);
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: () async {
          Outbox.instance.sync();
          await _loadTasks();
          await _loadNearby(ask: false);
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
        appBar: AppBar(flexibleSpace: const HoneycombBar(), title: const Text('Account'), backgroundColor: Globals.swatchColor),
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
          if (_session?.orgLabel != null)
            AppTile(leading: const Icon(Icons.business_outlined), title: Text(_session!.orgLabel!), subtitle: const Text('Company and branch')),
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
    await clearSiteCache();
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
      bottomNavigationBar: ColoredBox(
        color: AppColors.barGreen,
        child: NavigationBar(
          height: 66,
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
          ],
        ),
      ),
    );
  }
}
