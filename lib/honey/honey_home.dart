import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../client/complaints_screen.dart';
import '../client/faq_screen.dart';
import '../client/my_profile.dart';
import '../client/notifications_screen.dart';
import '../config.dart';
import '../localization/dynamic_translation_cache.dart';
import 'crud_screen.dart';
import 'honey_entities.dart';
import 'lifecycle_screen.dart';
import 'reports_screen.dart';

void clearClientSession() {
  Globals.id = "";
  Globals.names = "";
  Globals.email = "";
  Globals.mobile = "";
  Globals.image = "";
  Globals.client_type = "";
  Globals.idnumber = "";
  Globals.qrcode = "";
  Globals.residence = "";
  Globals.country_of_residence = "";
  Globals.loggedin = false;
  DynamicTranslationCache.instance.clear();
  NotificationCentre.instance.clear();
}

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
            for (final e in honeyEntities)
              _card(e.title, _icons[e.icon] ?? Icons.circle,
                  () => _push(CrudListScreen(entity: e))),
            _card('Lifecycle monitor', Icons.timeline,
                () => _push(const LifecycleScreen())),
            _card('Reports', Icons.bar_chart,
                () => _push(const ReportsScreen())),
          ],
        ),
      );

  Widget _more() => Scaffold(
        appBar: AppBar(
          title: const Text('More'),
          backgroundColor: Globals.swatchColor,
        ),
        body: ListView(children: [
          ListTile(
              leading: const Icon(Icons.notifications),
              title: const Text('Notifications'),
              onTap: () => _push(const NotificationsScreen())),
          ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('FAQ'),
              onTap: () => _push(const FaqScreen(audience: 'staff'))),
          ListTile(
              leading: const Icon(Icons.support_agent),
              title: const Text('Support'),
              onTap: () => _push(const ComplaintsScreen())),
          ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: _logout),
        ]),
      );

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Log out?'),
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
    await Globals.dbcon.updateRow_query(
        "update settings set value=? where settings='logged_in'", ["0"]);
    clearClientSession();
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _home(),
      const MyProfile(showBottomNav: false, handleBackToHome: false),
      _more(),
    ];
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
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}

