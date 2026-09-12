
import 'dart:convert';
import '../log.dart';

import 'package:LaQuete/client/tour_package.dart';
import 'package:LaQuete/client/tour_package_reservation_status.dart';
import 'package:LaQuete/client/amenity_list_screen.dart';
import 'package:LaQuete/client/my_bookings_screen.dart';
import 'package:LaQuete/client/booking_detail_screen.dart';
import 'package:LaQuete/client/custom_booking_screen.dart';
import 'client_nav.dart';
import 'notifications_screen.dart';
import 'documents_screen.dart';
import 'favourites_screen.dart';
import 'faq_screen.dart';
import 'complaints_screen.dart';

import '../component/hero_atmosphere.dart';
import '../weather.dart';
import '../component/loading.dart';
import '../component/safe_state.dart';
import 'package:expansion_tile_card/expansion_tile_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import '../component/titled_container.dart';
import '../component/active_trip_sheet.dart';
import '../component/app_background.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import '../localization/dynamic_translation_cache.dart';
import '../localization/language_picker.dart';
import '../models/booking_models.dart';
import 'package:LaQuete/features/translator/presentation/translator_screen.dart';
import '../payments/mpesa_pending.dart';
import '../payments/payment_paypal.dart';
import 'my_profile.dart';


HttpClient httpClient=new HttpClient();
Globals globals=Globals();
String currentyearmonth="";
String support_mobile="";
bool displayAnalysis=false;
List <Package> ?package;
List<Reservation> ?my_reservation;
List<MyBooking> ?my_booking;
List<PendingInvoiceNotice> ?pendingInvoiceNotices;
List<InvoiceNoticeItem> ?allInvoiceNotices;

/// Billing currencies the client may choose.
///
/// Mirrors the whitelist in appi/profile_update.php (act=update_currency) and
/// the list offered at sign-up. Prices are only published in these, so adding
/// one here without a price book would leave packages with no cost to show.
class AppCurrency {
  final String code;
  final String label;
  final String symbol;
  const AppCurrency(this.code, this.label, this.symbol);
}

const List<AppCurrency> supportedCurrencies = [
  AppCurrency("KES", "Kenya Shillings (KES)", "KSh"),
  AppCurrency("USD", "US Dollars (USD)", "\$"),
];

String currencyLabel(String? code) {
  for (final item in supportedCurrencies) {
    if (item.code == code) {
      return item.label;
    }
  }
  return code == null || code.isEmpty ? "Not set" : code;
}

void clearClientSession() {
  package = null;
  my_reservation = null;
  my_booking = null;
  pendingInvoiceNotices = null;
  allInvoiceNotices = null;
  loaded = false;
  support_mobile = "";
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
  // Translations are cached per session; a new account may read a different
  // language, and the previous user's text should not linger.
  DynamicTranslationCache.instance.clear();
  NotificationCentre.instance.clear();
}

List<GlobalKey<ExpansionTileCardState>> analysisCardKey=[];
String year="";
String month="";
List <double> value=[];
bool busy=false;
bool loaded=false;

/// The destinations shown as home tiles and offered in search.
///
/// Defined once: the tile grid and the search index were previously two
/// separate lists of the same five places with different subtitles, so they
/// had already drifted apart.
class HomeDestination {
  final String key;
  final String title;
  final String tileSubtitle;
  final String tileImage;
  final IconData icon;
  final Color color;
  final AmenityKind kind;
  final String? filterKey;
  final String? filterValue;

  const HomeDestination({
    required this.key,
    required this.title,
    required this.tileSubtitle,
    required this.tileImage,
    required this.icon,
    required this.color,
    required this.kind,
    this.filterKey,
    this.filterValue,
  });
}

const List<HomeDestination> homeDestinations = [
  HomeDestination(
    key: 'hotels', title: 'hotels', tileSubtitle: 'stays',
    tileImage: "assets/images/btn_hotel.png",
    icon: Icons.hotel, color: Colors.teal, kind: AmenityKind.hotels,
  ),
  HomeDestination(
    key: 'game parks', title: 'game parks', tileSubtitle: 'safaris',
    tileImage: "assets/images/btn_game.png",
    icon: Icons.park, color: Colors.green, kind: AmenityKind.sites,
    filterKey: "site_type", filterValue: "Game park",
  ),
  HomeDestination(
    key: 'beaches', title: 'beaches', tileSubtitle: 'relax',
    tileImage: "assets/images/btn_beach.png",
    icon: Icons.beach_access, color: Colors.blue, kind: AmenityKind.sites,
    filterKey: "site_type", filterValue: "Beach",
  ),
  HomeDestination(
    key: 'nature walks', title: 'nature walks', tileSubtitle: 'explore',
    tileImage: "assets/images/btn_nature_walk.png",
    icon: Icons.terrain, color: Colors.brown, kind: AmenityKind.sites,
    filterKey: "site_type", filterValue: "Nature walk",
  ),
  HomeDestination(
    key: 'tour vehicles', title: 'tour vehicles', tileSubtitle: 'transfers',
    tileImage: "assets/images/btn_tour_vehicle.png",
    icon: Icons.directions_car, color: Colors.orange, kind: AmenityKind.vehicles,
  ),
];

/// One searchable destination: a hotel, park, beach or vehicle by its own name.
class _SearchablePlace {
  final String name;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AmenityKind kind;
  final String listTitle;
  final String? filterKey;
  final String? filterValue;

  _SearchablePlace({
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.kind,
    required this.listTitle,
    this.filterKey,
    this.filterValue,
  });
}

class _HomeSearchTarget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _HomeSearchTarget({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class ClientHomePage extends StatefulWidget  {
  final int initialTab;
  const ClientHomePage({Key? key, this.initialTab = 0}) : super(key: key);
  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<ClientHomePage> with TickerProviderStateMixin, SafeStateMixin {

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    navBarIndex = widget.initialTab;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: Globals.swatchColor,
        systemNavigationBarIconBrightness: Brightness.light, // or Brightness.dark
      ),
    );

    () async { support_mobile=await fetchSettings ("contact_us");}();
    () async {
      fetchPackage();
      fetchReservation();
      fetchMyBookings();
      fetchAllInvoices();
      NotificationCentre.instance.refreshUnread();
      _loadSaved();
      _refreshWeather();
    }();

    // A traveller whose complaint was closed may never open the complaints
    // screen again, so the home page asks too. Deferred to after the first
    // frame: the dialog needs a mounted context, and the home page should
    // paint before anything is put on top of it. Once per screen, not on
    // pull-to-refresh - the prompt is a nudge, not a gate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      promptForClosedComplaintRating(context);
      _maybeShowPendingPayment();
    });
    _controller.addListener(() {
      if (!_controller.hasClients || navBarIndex != 0) {
        return;
      }
      final direction = _controller.position.userScrollDirection;
      final shouldShow = _controller.offset <= 0 || direction == ScrollDirection.forward;
      if (shouldShow != _showAppBar) {
        setState(() {
          _showAppBar = shouldShow;
        });
      }
    });

  }

  /// What this traveller has saved, as 'kind|id' so a card can ask in one
  /// lookup rather than searching a list on every rebuild.
  final Set<String> _savedKeys = <String>{};

  Future<void> _loadSaved() async {
    final decoded = await favouriteKeys();
    if (!mounted || decoded == null) return;
    setState(() {
      _savedKeys
        ..clear()
        ..addAll(decoded);
    });
  }

  Future<void> _toggleSaved(String kind, String id) async {
    final key = '$kind|$id';
    // Flip first so the tap lands, then correct if the server disagrees.
    setState(() {
      _savedKeys.contains(key) ? _savedKeys.remove(key) : _savedKeys.add(key);
    });
    final now = await toggleFavourite(kind, id);
    if (!mounted) return;
    if (now == null) {
      setState(() {
        _savedKeys.contains(key) ? _savedKeys.remove(key) : _savedKeys.add(key);
      });
      return;
    }
    setState(() {
      now ? _savedKeys.add(key) : _savedKeys.remove(key);
    });
  }

  int navBarIndex=0;
  List<_SearchablePlace> _searchablePlaces = [];
  bool _loadError = false;
  bool _placesLoaded = false;
  bool _placesLoading = false;
  final ScrollController _controller = ScrollController();
  bool _showAppBar = true;
  DateTime? _lastBackPress;

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    return  PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        if (navBarIndex != 0) {
          setState(() {
            navBarIndex = 0;
          });
          return;
        }
        final now = DateTime.now();
        if (_lastBackPress == null || now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(appLanguage.tr("press_back_again"))),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
      resizeToAvoidBottomInset: true,
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFE6EAE6),



      appBar: navBarIndex==0 && _showAppBar ? AppBar(
        systemOverlayStyle: SystemUiOverlayStyle(
          // Status bar color
          statusBarColor: Colors.transparent,
          // Status bar brightness (optional)
          statusBarIconBrightness: Brightness.light, // For Android (dark icons)
          statusBarBrightness: Brightness.light, // For iOS (dark icons)
        ),

        elevation: 0,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        //leading:  Image.asset("assets/images/white_kebs_logo.png", height: 20,  ) ,
        title:Row(
          children: [
            Image.asset("assets/images/logo_bevel.png", height: 30, ),
            SizedBox(width: 5,),
            Text( "LaQuete" ),
          ],
        ),
        actions: [
          // Bell with an unread badge. The count is shared state, so it stays
          // in step with the notifications screen without a second fetch.
          ValueListenableBuilder<int>(
            valueListenable: NotificationCentre.instance.unread,
            builder: (context, unread, _) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    tooltip: appLanguage.translateDerivedText('notifications'),
                    icon: const Icon(Icons.notifications_none_rounded),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const NotificationsScreen(),
                        ),
                      ).then((_) => NotificationCentre.instance.refreshUnread());
                    },
                  ),
                  if (unread > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        constraints: const BoxConstraints(minWidth: 16),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: Text(
                          unread > 99 ? "99+" : "$unread",
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ):null,
      drawer: navBarIndex==0 && _showAppBar ? Drawer(
        // Add a ListView to the drawer. This ensures the user can scroll
        // through the options in the drawer if there isn't enough vertical
        // space to fit everything.


        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: Globals.swatchColor,
              padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(40),
                      side: BorderSide(color: Globals.swatchColor, width: 1.0),
                    ),
                    elevation: 2,
                    child: SizedBox(
                      height: 80,
                      width: 80,
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(40)),
                        ),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(Radius.circular(40)),
                          child: Globals.image != ""
                              ? FadeInImage.assetNetwork(
                                  image: Globals.server + "" + Globals.image,
                                  fit: BoxFit.cover,
                                  placeholder: "assets/images/acc_avator.png",
                                  imageErrorBuilder: (BuildContext, Object, StackTrace) {
                                    return Image.asset("assets/images/acc_avator.png");
                                  },
                                  height: 50,
                                )
                              : Image(
                                  fit: BoxFit.cover,
                                  image: Image.asset("assets/images/acc_avator.png").image,
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "${Globals.names}",
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${Globals.email}",
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                    ),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(Icons.person, color:Globals.swatchColor ),
              title: const Text('Profile'),
              onTap: (){
                Navigator.pop(context);
                Navigator.of(context).push(MaterialPageRoute( builder: (context) => MyProfile( ),)).then((value) {
                  //setState((){});
                });
              },
            ),
            ListTile(
              leading: Icon(Icons.policy, color:Globals.swatchColor ),
              title: const Text('Privacy Policy'),
              onTap: () async {
                Navigator.pop(context);
                final Uri url = Uri.parse('https://comelyglobalconsulting.com/privacy-policy-for-comely-global-consulting/');
                if (!await launchUrl(url)) {

                }
              },
            ),
            ListTile(
              leading: Icon(Icons.notes, color:Globals.swatchColor ),
              title: const Text('Terms and Conditions of Service'),
              onTap: () async {
                Navigator.pop(context);
                final Uri url = Uri.parse('https://comelyglobalconsulting.com/terms-and-conditions-2/');
                if (!await launchUrl(url)) {

                }
              },
            ),
            ListTile(
              leading: Icon(Icons.logout, color:Globals.swatchColor ),
              title: const Text('Logout'),
              onTap: (){
                Navigator.pop(context);
                _confirmLogout();
              },
            ) ,
            const SizedBox(height: 24),
          ],
        ),
      ):null,
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Globals.swatchColor,
        unselectedItemColor: Colors.white70,
        selectedItemColor: Globals.swatchColor2,
        currentIndex: navBarIndex,
        onTap: (index) {
          setState(() {
            navBarIndex = index;
          });
        },
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: appLanguage.tr('home'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bookmark),
            label: appLanguage.tr('my_bookings'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: appLanguage.tr('invoices'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: appLanguage.tr('settings'),
          ),
        ],
      ),
      body: navBarIndex == 0
          ? RefreshIndicator(
              onRefresh: () async {
                // Awaited, otherwise the future completes immediately and the
                // spinner retracts before any data arrives - which reads as
                // "refresh is broken". Run together so the wait is the
                // slowest call rather than the sum of all four.
                await Future.wait([
                  fetchPackage(),
                  fetchReservation(),
                  fetchMyBookings(),
                    fetchAllInvoices(),
                  NotificationCentre.instance.refreshUnread(),
                  _refreshWeather(force: true),
                ]);
              },
              child: SingleChildScrollView(
                controller: _controller,
                physics: const AlwaysScrollableScrollPhysics(),
                child: _tabBackground(
                  child: Column(
                    children: [
                      DashboardHeader(),
                      if (_loadError)
                        Container(
                          margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.red.shade100),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.wifi_off_rounded, color: Colors.red.shade400, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  AppLanguageController.instance.translateDerivedText(
                                      'could not reach the server. pull down to try again'),
                                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      _nextTripAction(),
                      _translatorAccessCard(),
                      Amenities(),
                      Packages(),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            )
          : navBarIndex == 1
              ? MyBookingsScreen(showBottomNav: false)
              : navBarIndex == 2
              ? _invoicesTabSection()
              : _settingsTabSection(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: navBarIndex == 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton.small(
                      heroTag: "callSupportFab",
                      tooltip: "Call support",
                      backgroundColor: Colors.white,
                      foregroundColor: Globals.swatchColor,
                      elevation: 4,
                      onPressed: () {
                        launchUrl(Uri.parse("tel://${support_mobile}"));
                      },
                      child: const Icon(Icons.call_rounded),
                    ),
                    const SizedBox(width: 12),
                    FloatingActionButton.extended(
                      heroTag: "customBookingFab",
                      tooltip: "Create a custom booking",
                      backgroundColor: Globals.swatchColor2,
                      foregroundColor: Colors.white,
                      elevation: 6,
                      icon: const Icon(Icons.event_available_rounded),
                      label: Text(
                        AppLanguageController.instance.translateDerivedText('custom booking'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      shape: const StadiumBorder(),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const CustomBookingScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            )
          : null,

      ),
    );
  }


  Widget _nextTripAction() {
    final t = AppLanguageController.instance;
    final candidates = (my_booking ?? <MyBooking>[]).where((b) =>
      ['3', 'active', '2', 'confirmed'].contains(b.bookingStatus.trim())).toList();
    candidates.sort((a, b) {
      final aActive = ['3', 'active'].contains(a.bookingStatus.trim());
      final bActive = ['3', 'active'].contains(b.bookingStatus.trim());
      if (aActive != bActive) return aActive ? -1 : 1;
      return a.startDate.compareTo(b.startDate);
    });
    final payable = (allInvoiceNotices ?? <InvoiceNoticeItem>[]).where((i) => i.isPayable).toList();
    if (candidates.isEmpty && payable.isEmpty) return const SizedBox.shrink();
    final active = candidates.isNotEmpty && ['3', 'active'].contains(candidates.first.bookingStatus.trim());
    final showInvoice = !active && payable.isNotEmpty;
    final title = showInvoice ? payable.first.packageName : candidates.first.packageName;
    final label = showInvoice ? 'View amount due' : active ? 'Open itinerary' : 'View itinerary';
    return Card(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0), elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Globals.swatchColor.withValues(alpha: 0.25))),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.translateDerivedText(showInvoice ? 'Action required' : active ? 'Your active trip' : 'Your next trip'),
            style: TextStyle(fontSize: 14, color: Globals.swatchColor)),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Globals.swatchColor),
            onPressed: () {
              if (showInvoice) {
                final item = payable.first;
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaypalPayment(
                  invoice_id: item.invoiceId, package_name: item.packageName)));
              } else {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookingDetailScreen(
                  bookingId: candidates.first.id)));
              }
            },
            icon: const Icon(Icons.arrow_forward), label: Text(t.translateDerivedText(label))),
        ])),
    );
  }

  Widget _themedTabSection(String heading, Widget child){
    return Container(
      decoration: AppBackground.decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            color: Globals.swatchColor,
            padding: EdgeInsets.fromLTRB(20, 40, 20, 16),
            child: Text(
              heading,
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Center(child: child),
          ),
        ],
      ),
    );
  }

  Widget _tabBackground({required Widget child}) {
    final minHeight = MediaQuery.of(context).size.height;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: AppBackground.decoration,
      child: child,
    );
  }

  Widget _settingsTabSection() {
    final appLanguage = AppLanguageController.instance;
    return _tabBackground(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildReservationDetailsDashboardHeader(
              title: appLanguage.tr('settings'),
              iconImagePath: "assets/images/my_bookings.png",
            ),
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appLanguage.tr('account_support'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _settingsTile(
                        icon: Icons.person_outline_rounded,
                        title: appLanguage.tr('profile'),
                        subtitle: appLanguage.tr('profile_subtitle'),
                        color: Globals.swatchColor,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => MyProfile(
                                showBottomNav: false,
                                handleBackToHome: false,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.language_rounded,
                        title: appLanguage.tr('app_language'),
                        subtitle: appLanguage.languageLabel(appLanguage.languageCode),
                        color: Colors.deepPurple,
                        onTap: _showAppLanguageSelector,
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.payments_outlined,
                        title: appLanguage.translateDerivedText('billing currency'),
                        subtitle: currencyLabel(Globals.currency),
                        color: Colors.indigo,
                        onTap: _showCurrencySelector,
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.favorite_border_rounded,
                        title: appLanguage.translateDerivedText('Saved'),
                        subtitle: appLanguage.translateDerivedText(
                            'packages and places you kept for later'),
                        color: const Color(0xFFC0392B),
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => const FavouritesScreen(),
                          ));
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.badge_outlined,
                        title: appLanguage.translateDerivedText('Documents'),
                        subtitle: appLanguage.translateDerivedText(
                            'your ID and who to call in an emergency'),
                        color: const Color(0xFF0B7A4B),
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => const DocumentsScreen(),
                          ));
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.help_outline_rounded,
                        title: appLanguage.translateDerivedText('Help'),
                        subtitle: appLanguage.translateDerivedText(
                            'answers to the questions we are asked most'),
                        color: Colors.blueGrey,
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => const FaqScreen(),
                          ));
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.report_problem_outlined,
                        title: appLanguage.translateDerivedText('my complaints'),
                        subtitle: appLanguage.translateDerivedText(
                            'raise a problem and follow up on the resolution'),
                        color: Colors.redAccent,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const ComplaintsScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.support_agent_rounded,
                        title: appLanguage.tr('contact_support'),
                        subtitle: support_mobile.isEmpty
                            ? appLanguage.tr('contact_support_subtitle')
                            : support_mobile,
                        color: Colors.teal,
                        onTap: () async {
                          if (support_mobile.isNotEmpty) {
                            await launchUrl(Uri.parse("tel://$support_mobile"));
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.privacy_tip_outlined,
                        title: appLanguage.tr('privacy_policy'),
                        subtitle: appLanguage.tr('privacy_policy_subtitle'),
                        color: Colors.blue,
                        onTap: () async {
                          final Uri url = Uri.parse(
                            'https://comelyglobalconsulting.com/privacy-policy-for-comely-global-consulting/',
                          );
                          if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {}
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.description_outlined,
                        title: appLanguage.tr('terms_conditions'),
                        subtitle: appLanguage.tr('terms_conditions_subtitle'),
                        color: Colors.orange,
                        onTap: () async {
                          final Uri url = Uri.parse(
                            'https://comelyglobalconsulting.com/terms-and-conditions-2/',
                          );
                          if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {}
                        },
                      ),
                      const SizedBox(height: 10),
                      _settingsTile(
                        icon: Icons.logout_rounded,
                        title: appLanguage.tr('logout'),
                        subtitle: appLanguage.tr('logout_subtitle'),
                        color: Colors.red,
                        onTap: _confirmLogout,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _invoicesTabSection() {
    final appLanguage = AppLanguageController.instance;
    final notices = allInvoiceNotices ?? [];
    final payableCount = notices.where((invoice) => invoice.isPayable).length;
    final paidCount = notices.length - payableCount;
    return _tabBackground(
      child: RefreshIndicator(
        onRefresh: _refreshInvoicesTab,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildReservationDetailsDashboardHeader(
                title: appLanguage.tr('invoices'),
                iconImagePath: "assets/images/my_bookings.png",
              ),
              const SizedBox(height: 10),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appLanguage.translateDerivedText('all invoices'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.grey.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          appLanguage.translateDerivedText('paid and unpaid invoices across your bookings'),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    // A dash rather than 0 until the fetch lands - three
                    // zeroes read as "you have no invoices", which is a
                    // different statement from "still loading".
                    Expanded(
                      child: _invoiceSummaryTile(
                        title: appLanguage.translateDerivedText('total'),
                        value: allInvoiceNotices == null ? "-" : "${notices.length}",
                        color: Globals.swatchColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _invoiceSummaryTile(
                        title: appLanguage.tr('pending'),
                        value: allInvoiceNotices == null ? "-" : "$payableCount",
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _invoiceSummaryTile(
                        title: appLanguage.translateDerivedText('paid'),
                        value: allInvoiceNotices == null ? "-" : "$paidCount",
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (allInvoiceNotices == null)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  alignment: Alignment.center,
                  child: LoadingAnimation(20),
                )
              else if (allInvoiceNotices!.isEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        appLanguage.translateDerivedText('no invoices found'),
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: allInvoiceNotices!.map((invoice) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: _invoiceCard(invoice),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _refreshInvoicesTab() async {
    await Future.wait([fetchReservation(), fetchMyBookings(), fetchAllInvoices()]);
  }

  Widget _invoiceSummaryTile({
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _invoiceCard(InvoiceNoticeItem invoice) {
    final bgColor = invoice.isPayable ? Colors.orange : Colors.green;
    final label = invoice.isPayable
        ? AppLanguageController.instance.translateDerivedText('pay now')
        : AppLanguageController.instance.translateDerivedText('paid');
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            if (invoice.isPayable) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => PaypalPayment(
                    invoice_id: invoice.invoiceId,
                    package_name: invoice.packageName,
                  ),
                ),
              ).then((value) {
                if (value == true) {
                  fetchReservation();
                  fetchMyBookings();
                  // The invoice list this was opened from - without it a
                  // just-paid invoice still reads as payable right where
                  // the traveller is looking.
                  fetchAllInvoices();
                }
              });
            } else {
              _showPaidInvoiceReceipt(invoice);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 64,
                    height: 64,
                    color: Colors.grey.shade100,
                    child: invoice.profileImages.isNotEmpty
                        ? Image.network(
                            "${Globals.server}${invoice.profileImages.first}",
                            fit: BoxFit.cover,
                          )
                        : Icon(Icons.receipt_long_rounded, color: bgColor, size: 28),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLanguageController.instance.translateDerivedText(invoice.packageName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _pillTag(
                            "${AppLanguageController.instance.translateDerivedText('invoice')} ${invoice.invoiceNo}",
                            backgroundColor: Colors.grey.shade100,
                            foregroundColor: Colors.grey.shade800,
                          ),
                          // The invoice's own currency, not the app's. These
                          // can differ, and labelling a USD figure "KES" made
                          // the amount read as wrong by two orders of size.
                          _pillTag(
                            invoice.money.label,
                            backgroundColor: bgColor.withValues(alpha: 0.10),
                            foregroundColor: bgColor,
                          ),
                          if (invoice.money.isConverted)
                            _pillTag(
                              invoice.money.convertedLabel,
                              backgroundColor: Colors.grey.shade100,
                              foregroundColor: Colors.grey.shade800,
                            ),
                          _pillTag(
                            invoice.invoiceDate,
                            backgroundColor: Colors.grey.shade100,
                            foregroundColor: Colors.grey.shade700,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: bgColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: bgColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPaidInvoiceReceipt(InvoiceNoticeItem invoice) async {
    await showDialog(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.green.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                Text(
                  AppLanguageController.instance.translateDerivedText('paid receipt'),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      invoice.invoiceNo,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _receiptRow(AppLanguageController.instance.translateDerivedText('package'), AppLanguageController.instance.translateDerivedText(invoice.packageName)),
                _receiptRow(AppLanguageController.instance.translateDerivedText('invoice number'), invoice.invoiceNo),
                _receiptRow(AppLanguageController.instance.translateDerivedText('invoice date'), invoice.invoiceDate),
                _receiptRow(AppLanguageController.instance.translateDerivedText('amount'), invoice.money.label),
                if (invoice.money.isConverted)
                  _receiptRow(
                    "${AppLanguageController.instance.translateDerivedText('approx')} (${invoice.money.displayCurrency})",
                    "${invoice.money.displayAmount}  @ ${invoice.money.rate}",
                  ),
                _receiptRow(AppLanguageController.instance.translateDerivedText('status'), AppLanguageController.instance.translateDerivedText('paid'), valueColor: Colors.green.shade700),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                AppLanguageController.instance.translateDerivedText('close'),
                style: TextStyle(color: Globals.swatchColor),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _receiptRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: Colors.grey.shade500),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Confirm"),
          content: const Text("Are you sure you want to logout?"),
          actions: <Widget>[
            ElevatedButton(
              child: const Text('Yes'),
              onPressed: () async {
                String logged_in = await Globals.dbcon.fetchValue_query(
                  "SELECT value FROM settings where settings='logged_in' ",
                  "value",
                ) ?? "";
                if (logged_in == "1") {
                  await Globals.dbcon.updateRow_query(
                    "update settings set value=? where settings='logged_in'",
                    ["0"],
                  );
                }
                clearClientSession();
                SystemNavigator.pop();
              },
            ),
            ElevatedButton(
              child: const Text('No'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  /// Same sheet the sign-in screen shows, from one implementation.
  Future<void> _showAppLanguageSelector() async {
    await showAppLanguageSheet(context);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _showCurrencySelector() async {
    final appLanguage = AppLanguageController.instance;
    final selected = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appLanguage.translateDerivedText('billing currency'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  appLanguage.translateDerivedText(
                      'prices and invoices are shown and charged in this currency'),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                ...supportedCurrencies.map((item) {
                  final isSelected = item.code == Globals.currency;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Globals.swatchColor.withValues(alpha: 0.10)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        item.symbol,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(child: Text(item.label)),
                        if (isSelected)
                          Icon(Icons.check, color: Globals.swatchColor, size: 18),
                      ],
                    ),
                    // M-Pesa settles in KES only, so say so here rather than
                    // letting the payment screen silently drop the option.
                    subtitle: item.code == "KES"
                        ? Text(
                            appLanguage.translateDerivedText('M-Pesa available'),
                            style: TextStyle(fontSize: 11, color: Colors.green.shade700),
                          )
                        : Text(
                            appLanguage.translateDerivedText('card and PayPal only'),
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                    onTap: () => Navigator.of(sheetContext).pop(item.code),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || selected == Globals.currency || !mounted) {
      return;
    }
    await _updateCurrency(selected);
  }

  /// The server owns the client's billing currency - it is read back as
  /// data[9] on every login - so it is changed there first and only mirrored
  /// locally once the write succeeds.
  Future<void> _updateCurrency(String code) async {
    final appLanguage = AppLanguageController.instance;
    final previous = Globals.currency;

    final param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "update_currency",
      "imei": Globals.deviceid,
      "currency": code,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};

    String response = "";
    try {
      response = await httpClient.postPage(
          Globals.server + "profile_update.php", param, headers);
    } catch (_) {
      response = "";
    }

    if (!mounted) {
      return;
    }

    Map<String, dynamic>? decoded;
    if (response.isNotEmpty) {
      try {
        decoded = json.decode(response) as Map<String, dynamic>;
      } catch (_) {
        decoded = null;
      }
    }

    if (decoded == null || decoded["status"] != "Ok") {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(decoded?["statusMessage"]?.toString() ??
              appLanguage.translateDerivedText(
                  'could not change currency. check your connection and try again')),
        ),
      );
      return;
    }

    // The handler echoes the stored profile back, with currency at [9] and its
    // label at [10]. Taking them from the response keeps the local copy
    // byte-identical to what login will hand back next time.
    final profile = decoded["data"];
    Globals.currency = (profile is List && profile.length > 9)
        ? "${profile[9]}"
        : code;
    Globals.currencydetails = (profile is List && profile.length > 10)
        ? "${profile[10]}"
        : currencyLabel(code);
    await saveOption("currency", Globals.currency!);
    await saveOption("currencydetails", Globals.currencydetails!);

    if (!mounted) {
      return;
    }
    setState(() {});

    // Prices are quoted per currency, so anything already on screen is stale.
    fetchPackage();
    fetchReservation();
    fetchMyBookings();

    if (previous != code) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "${appLanguage.translateDerivedText('billing currency')}: ${currencyLabel(code)}",
          ),
        ),
      );
    }
  }

  Widget _sectionHeader(String title, {String? subtitle, Widget? action}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }

  Widget _pillTag(String text, {Color? backgroundColor, Color? foregroundColor, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey.shade200,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foregroundColor ?? Colors.black87),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: foregroundColor ?? Colors.black87,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeCardShell({required Widget child}) {
    return Card(
      elevation: 4,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _amenityButtonTile({
    required String title,
    required String subtitle,
    required String imagePath,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                Globals.swatchColor.withOpacity(0.06),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Globals.swatchColor.withOpacity(0.18)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  height: 44,
                  width: 44,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Globals.swatchColor.withOpacity(0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(imagePath, fit: BoxFit.contain),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<_HomeSearchTarget> _searchTargets() {
    final appLanguage = AppLanguageController.instance;
    final List<_HomeSearchTarget> targets = [];

    if (package != null) {
      for (final item in package!) {
        targets.add(
          _HomeSearchTarget(
            title: item.package,
            subtitle: appLanguage.translateDerivedText('package'),
            icon: Icons.card_travel,
            color: Globals.swatchColor,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => TourPackage(
                    packageid: item.id,
                    package_name: item.package,
                    profile_image: item.images,
                    rating: item.rating,
                  ),
                ),
              ).then((value) {
                fetchReservation();
                fetchMyBookings();
                fetchAllInvoices();
              });
            },
          ),
        );
      }
    }

    // Same five destinations the tiles use - one definition, so the two can
    // no longer drift apart the way they had.
    targets.addAll(homeDestinations.map((d) => _HomeSearchTarget(
          title: appLanguage.translateDerivedText(d.title),
          subtitle: appLanguage.translateDerivedText('amenity'),
          icon: d.icon,
          color: d.color,
          onTap: () => _openDestination(d),
        )));

    targets.add(
      _HomeSearchTarget(
        title: AppLanguageController.instance.tr('voice_translator'),
        subtitle: appLanguage.translateDerivedText('translation'),
        icon: Icons.record_voice_over_rounded,
        color: Colors.deepPurple,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const TranslatorScreen()),
          );
        },
      ),
    );

    return targets;
  }

  List<_HomeSearchTarget> _filterSearchTargets(String query) {
    final q = query.trim().toLowerCase();
    final targets = [..._searchTargets(), ..._placeSearchTargets()];
    if (q.isEmpty) {
      return _searchTargets();
    }
    return targets.where((item) {
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q);
    }).toList();
  }

  /// Hotels, parks, beaches and vehicles by name.
  ///
  /// The search used to cover loaded packages plus six category labels, so
  /// typing an actual destination - "Maasai Mara", the name of a lodge -
  /// returned "no results found" under a box captioned "search your
  /// destination". These are fetched once, lazily, the first time the user
  /// opens the search view.
  List<_HomeSearchTarget> _placeSearchTargets() {
    final appLanguage = AppLanguageController.instance;
    return _searchablePlaces.map((place) {
      return _HomeSearchTarget(
        title: place.name,
        subtitle: place.subtitle,
        icon: place.icon,
        color: place.color,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => AmenityListScreen(
                title: appLanguage.translateDerivedText(place.listTitle),
                kind: place.kind,
                filterKey: place.filterKey,
                filterValue: place.filterValue,
              ),
            ),
          );
        },
      );
    }).toList();
  }

  /// Loads the searchable place index once per session.
  Future<void> _loadSearchablePlaces() async {
    if (_placesLoaded || _placesLoading) {
      return;
    }
    _placesLoading = true;

    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final found = <_SearchablePlace>[];

    Future<void> pull(String action, String label, IconData icon, Color color,
        AmenityKind kind, {String? typeIndexKey}) async {
      final param = "rid=" + json.encode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": action,
        "imei": Globals.deviceid,
      });
      try {
        final response = await httpClient.postPage(
            Globals.server + "get_tourism.php", param, headers);
        if (response.isEmpty) {
          return;
        }
        final decoded = json.decode(response);
        if (decoded["status"] != "Ok" || decoded["data"] == null) {
          return;
        }
        for (final row in List.from(decoded["data"])) {
          // load_hotels/load_sites: 1 name, 6 type. load_vehicles: 1 regno.
          final name = "${row[1]}".trim();
          if (name.isEmpty) {
            continue;
          }
          final type = (typeIndexKey != null && row.length > 6)
              ? "${row[6]}".trim()
              : "";
          found.add(_SearchablePlace(
            name: name,
            subtitle: type.isEmpty ? label : type,
            icon: icon,
            color: color,
            kind: kind,
            listTitle: label,
            filterKey: typeIndexKey,
            filterValue: type.isEmpty ? null : type,
          ));
        }
      } catch (_) {
        // A place index that fails to load just leaves search as it was.
      }
    }

    await pull("load_hotels", "hotels", Icons.hotel, Colors.teal, AmenityKind.hotels);
    await pull("load_sites", "game parks", Icons.park, Colors.green, AmenityKind.sites,
        typeIndexKey: "site_type");
    await pull("load_vehicles", "tour vehicles", Icons.directions_car, Colors.orange,
        AmenityKind.vehicles);

    _placesLoading = false;
    if (!mounted) {
      _searchablePlaces = found;
      _placesLoaded = true;
      return;
    }
    setState(() {
      _searchablePlaces = found;
      _placesLoaded = true;
    });
  }



  /// Asks the weather service what the sky is doing and repaints the hero.
  ///
  /// Never awaited by anything that draws: a null answer - no network, no
  /// location, a reply we could not read - simply leaves the hero on the light
  /// of the clock, which is what it did before there was a weather service.
  Future<void> _refreshWeather({bool force = false}) async {
    final spec = await WeatherService.instance.refresh(force: force);
    if (spec == null || !mounted) return;
    setState(() {});
  }

  Widget DashboardHeader(){
    final appLanguage = AppLanguageController.instance;
    return Container(
      height: 320,
      decoration: BoxDecoration(
          color: Globals.swatchColor
      ),
      child: Stack(
        children: [
          // The landscape lags the scroll slightly, which is all the depth a
          // still photograph needs. The image itself is built once; only the
          // transform around it follows the scroll.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: -100,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                child: Opacity(
                    opacity: 0.3,child: Image.asset("assets/images/wildlife.png",fit: BoxFit.fitHeight,)),
                builder: (context, child) {
                  final offset = _controller.hasClients ? _controller.offset : 0.0;
                  final shift = (offset * 0.18).clamp(0.0, 44.0);
                  return Transform.translate(offset: Offset(0, shift), child: child);
                },
              ),
            ),
          ),
          // Rain, mist and the light of the hour - painted over the landscape
          // and under everything that has to stay readable.
          Positioned.fill(
            child: IgnorePointer(
              child: HeroAtmosphere(
                spec: HeroConditions.current(),
                scrollController: _controller,
                visibleUntil: 320,
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.only(topLeft: Radius.elliptical(40,20),topRight: Radius.elliptical(40,20),),
                  //color:  Color(0xFFE6EAE6),
                  color: Color(0xFFE6EAE6),
                  image: DecorationImage(
                      image: Image.asset("assets/images/bg.png").image,
                      fit: BoxFit.none,
                      repeat: ImageRepeat.repeat

                  ),
                border:  Border (top: BorderSide(width: 5, color: Globals.swatchColor)  ),

              ),
            ),
          ),
          Positioned(
              top: 80,
              left: 0,
              right: 0,
              child: Container(
                margin: EdgeInsets.fromLTRB(10, 0, 10, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${appLanguage.translateDerivedText('hi')}, ${Globals.names},", overflow: TextOverflow.fade,textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 20), ),
                          Text(appLanguage.translateDerivedText('lets discover the best places'), style: TextStyle( color: Colors.white, ), overflow: TextOverflow.fade,textAlign: TextAlign.center,  ),
                        ],
                      ),
                    ),
                    Card(
                      color:  Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular( 50/2 ),
                          side: new BorderSide(color: Globals.swatchColor, width: 1.0)
                      ),
                      elevation: 2,
                      child: SizedBox(
                        height: 50,
                        width: 50,
                        child: Container(
                          margin: EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:BorderRadius.all(Radius.circular(50/2)) ,
                          ),
                          child:  ClipRRect(
                              borderRadius:BorderRadius.all(Radius.circular(50/2)) ,
                              child:Globals.image!=""? FadeInImage.assetNetwork( image: Globals.server+""+ Globals.image ,
                                fit: BoxFit.cover,
                                placeholder:  "assets/images/acc_avator.png"  ,imageErrorBuilder: (BuildContext, Object, StackTrace){
                                  return Image.asset("assets/images/acc_avator.png" );
                                }, height:50, ): Image(
                                  fit: BoxFit.cover,
                                  image:  Image.asset("assets/images/acc_avator.png",   ).image
                              )
                          ) ,
                        ),
                      ),
                    ),
                  ],
                ),
              )
          ),
          Positioned(
            top: 180,
            left: 20,
            right: 20,
            child: SearchAnchor(builder: (BuildContext context, SearchController controller) {
              return SearchBar(
                controller: controller,
                elevation: const WidgetStatePropertyAll(0),
                backgroundColor: WidgetStatePropertyAll(
                  Colors.white.withValues(alpha: 0.92),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: BorderSide(
                      color: Globals.swatchColor.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                textStyle: WidgetStatePropertyAll(
                  TextStyle(
                    color: Colors.grey.shade900,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                hintStyle: WidgetStatePropertyAll(
                  TextStyle(
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                leading: Icon(Icons.search_rounded, color: Globals.swatchColor),
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.search,
                hintText: AppLanguageController.instance.translateDerivedText('search your destination'),
                onTap: () {
                  // Index of real destination names, pulled once on first use.
                  _loadSearchablePlaces();
                  controller.openView();
                },
                onChanged: (_) {
                  _loadSearchablePlaces();
                  controller.openView();
                },
              );
            } ,
              viewConstraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.45,
              ),
              suggestionsBuilder: (BuildContext context, SearchController controller) {
                final results = _filterSearchTargets(controller.text);
                if (results.isEmpty) {
                  return [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        AppLanguageController.instance.translateDerivedText('no results found'),
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ),
                  ];
                }
                return results.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.96),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: Colors.grey.shade200,
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: item.color.withValues(alpha: 0.14),
                          child: Icon(item.icon, color: item.color, size: 18),
                        ),
                        title: Text(
                          item.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(item.subtitle),
                        onTap: () {
                          controller.closeView(item.title);
                          item.onTap();
                        },
                      ),
                    ),
                  );
                }).toList();
              },



            ),
          ),

        ],
      ),
    );
  }
  Widget Amenities(){
    final appLanguage = AppLanguageController.instance;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Columns follow the space, so tiles keep the size they were drawn
          // at instead of inflating. Hardcoding 3 turned a 116dp tile on a
          // phone into 245dp on a tablet. The floor of 3 leaves phones
          // rendering exactly as before.
          const spacing = 12.0;
          const targetTile = 120.0;
          final columns =
              ((constraints.maxWidth + spacing) / (targetTile + spacing))
                  .floor()
                  .clamp(3, 6);
          final tileWidth =
              (constraints.maxWidth - spacing * (columns - 1)) / columns;
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: homeDestinations.map((d) {
              return SizedBox(
                width: tileWidth,
                child: _amenityButtonTile(
                  title: appLanguage.translateDerivedText(d.title),
                  subtitle: appLanguage.translateDerivedText(d.tileSubtitle),
                  imagePath: d.tileImage,
                  onTap: () => _openDestination(d),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  /// Single place that knows how to open a destination, shared by the tiles
  /// and the search results.
  void _openDestination(HomeDestination d) {
    final appLanguage = AppLanguageController.instance;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => AmenityListScreen(
        title: appLanguage.translateDerivedText(d.title),
        kind: d.kind,
        filterKey: d.filterKey,
        filterValue: d.filterValue,
        headerIconPath: d.tileImage,
      ),
    ));
  }

  Widget _translatorAccessCard() {
    final appLanguage = AppLanguageController.instance;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const TranslatorScreen(),
              ),
            );
          },
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.deepPurple.withValues(alpha: 0.95),
                  Colors.deepPurple.shade700,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.record_voice_over_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          appLanguage.tr('voice_translator'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          appLanguage.tr('voice_translator_subtitle'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  Widget Packages(){
    final appLanguage = AppLanguageController.instance;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          pendingInvoiceNotices==null ?Container(): pendingInvoiceNotices!.length==0?Container(): Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                  margin: EdgeInsets.only(left: 20, top: 10),
                  child: Text(appLanguage.translateDerivedText('pending invoice payment'), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),)
              ),
              Container(
                margin: EdgeInsets.only(left: 20, right: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    ...pendingInvoiceNotices!.map(
                      (e) => Container(
                        margin: const EdgeInsets.all(5),
                        child: Card(
                          elevation: 5,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(Radius.circular(12)),
                            child: Material(
                              color: Colors.white,
                              child: InkWell(
                                splashColor: Colors.orange.withOpacity(0.4),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => PaypalPayment(
                                        invoice_id: e.invoiceId,
                                        package_name: e.packageName,
                                      ),
                                    ),
                                  ).then((value) {
                                    if (value == true) {
                                      fetchReservation();
                                      fetchMyBookings();
                                      fetchAllInvoices();
                                    }
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: Colors.orange.withOpacity(0.12),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.payment_rounded, color: Colors.orange, size: 22),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  AppLanguageController.instance.translateDerivedText(e.packageName),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Text("${AppLanguageController.instance.translateDerivedText('invoice')}: ", style: const TextStyle(fontSize: 12)),
                                                    Expanded(
                                                      child: Text(
                                                        e.invoiceNo,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    Text("${AppLanguageController.instance.translateDerivedText('amount')}: ", style: const TextStyle(fontSize: 12)),
                                                    Expanded(
                                                      child: Text(
                                                        e.money.isConverted
                                                            ? "${e.money.label}  ${e.money.convertedLabel}"
                                                            : e.money.label,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade100,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(Icons.chevron_right, color: Colors.grey.shade700, size: 18),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: Colors.orange,
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            AppLanguageController.instance.translateDerivedText('pay now'),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          my_reservation==null ?Container(): my_reservation!.length==0?Container(): Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                AppLanguageController.instance.translateDerivedText('my reservation'),
                subtitle: AppLanguageController.instance.translateDerivedText('package amenity and custom reservations'),
              ),
              Container(
                margin: EdgeInsets.only(left: 20, right: 20),
                child: Column(
                    children:[Container(child: SizedBox( height: 10,),)]..addAll(my_reservation!.map((e) => Container(
                      margin: EdgeInsets.all(5),
                      child: ConstrainedBox(
                        // Was a hard height: 96. The card holds a title, a pill
                        // and two text rows, all of which grow with the user's
                        // text-scale setting - at large sizes the contents
                        // overflowed the box. A minimum keeps the layout even
                        // while letting it grow.
                        constraints: const BoxConstraints(minHeight: 96),
                        child: _homeCardShell(
                          child: Stack(
                            children: [
                              // Kept below the Row so interactive children (delete)
                              // win the hit test; taps on inert content fall through.
                              Positioned.fill(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    splashColor: Globals.swatchColor.withOpacity(0.4),
                                    onTap: (){
                                      Navigator.of(context).push(MaterialPageRoute(
                                        builder: (context) => TourPackageReservationStatus(
                                          reservationid: e.id,
                                          package_name: e.package,
                                          profile_image: e.images,
                                        ),
                                      )).then((value){
                                        if(value==true){
                                          Navigator.of(context).pop(true);
                                        }
                                      });
                                    },
                                  ),
                                ),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                    Container(
                                      // The thumbnail keeps a fixed box - an
                                      // image does not grow with text scale, and
                                      // without a bound the FittedBox would size
                                      // to the source image.
                                      height: 96,
                                      width: 100,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                    ),
                                    child: ClipRRect(
                                      child: FittedBox(
                                        fit: BoxFit.cover,
                                        child: e.images.isNotEmpty
                                            ? Image.network("${Globals.server}${e.images[0]}")
                                            : Image.asset("assets/images/pending_doc_due.png"),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(vertical: 8),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            e.package,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          _pillTag(
                                            e.reservation_type == "package"
                                                ? AppLanguageController.instance.translateDerivedText('package')
                                                : e.reservation_type == "custom"
                                                    ? AppLanguageController.instance.translateDerivedText('custom')
                                                    : e.reservation_type == "amenity"
                                                        ? AppLanguageController.instance.translateDerivedText('amenity')
                                                        : e.reservation_type,
                                            backgroundColor: Globals.swatchColor.withOpacity(0.12),
                                            foregroundColor: Globals.swatchColor,
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  "${AppLanguageController.instance.translateDerivedText('travel')}: ${e.start_date}",
                                                  style: const TextStyle(fontSize: 12),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  "${e.reservation_type == "package" ? AppLanguageController.instance.translateDerivedText('persons') : AppLanguageController.instance.translateDerivedText('stops')}: ${e.persons_count}",
                                                  style: const TextStyle(fontSize: 12),
                                                  overflow: TextOverflow.ellipsis,
                                                  textAlign: TextAlign.end,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!e.manifestConfirmed)
                                          Container(
                                            decoration: BoxDecoration(
                                              color: Colors.red.withOpacity(0.10),
                                              shape: BoxShape.circle,
                                            ),
                                            child: IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                                              icon: const Icon(Icons.delete_outline),
                                              color: Colors.red,
                                              onPressed: () => _deleteReservation(e),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            shape: BoxShape.circle,
                                          ),
                                          padding: const EdgeInsets.all(6),
                                          child: const Icon(Icons.chevron_right),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    )).toList())
                ),
              ),
            ],
          ),
          my_booking==null ?Container(): my_booking!.length==0?Container(): Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                AppLanguageController.instance.translateDerivedText('my bookings'),
                subtitle: AppLanguageController.instance.translateDerivedText('confirmed stays and active trips'),
                action: TextButton(
                  onPressed: (){
                    setState(() {
                      navBarIndex = 1;
                    });
                  },
                  child: Text(AppLanguageController.instance.translateDerivedText('see all')),
                ),
              ),
              Container(
                margin: EdgeInsets.only(left: 20, right: 20),
                child: Column(
                    children:[Container(child: SizedBox( height: 10,),)]..addAll(my_booking!.map((e) => Container(
                    margin: EdgeInsets.all(5),
                      child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 104),
                        child: _homeCardShell(
                          child: Stack(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                  height: MediaQuery.of(context).size.width < 360 ? 96 : 104,
                                  width: MediaQuery.of(context).size.width < 360 ? 92 : 100,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                    ),
                                    child: ClipRRect(
                                      child: FittedBox(
                                        fit: BoxFit.cover,
                                        child: e.images.isNotEmpty ? Image.network("${Globals.server}${e.images[0]}") : Image.asset("assets/images/pending_doc_due.png"),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(vertical: 6),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            AppLanguageController.instance.translateDerivedText(e.packageName),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                          ),
                                          const SizedBox(height: 4),
                                          _pillTag(
                                            bookingStatusLabel(e.bookingStatus),
                                            backgroundColor: normalizeBookingStatus(e.bookingStatus) == "pending"
                                                ? Colors.orange.withOpacity(0.12)
                                                : normalizeBookingStatus(e.bookingStatus) == "confirmed"
                                                    ? Colors.teal.withOpacity(0.12)
                                                    : normalizeBookingStatus(e.bookingStatus) == "active"
                                                        ? Colors.blue.withOpacity(0.12)
                                                        : normalizeBookingStatus(e.bookingStatus) == "cancelled"
                                                            ? Colors.red.withOpacity(0.12)
                                                            : Colors.green.withOpacity(0.12),
                                            foregroundColor: normalizeBookingStatus(e.bookingStatus) == "pending"
                                                ? Colors.orange
                                                : normalizeBookingStatus(e.bookingStatus) == "confirmed"
                                                    ? Colors.teal
                                                    : normalizeBookingStatus(e.bookingStatus) == "active"
                                                        ? Colors.blue
                                                        : normalizeBookingStatus(e.bookingStatus) == "cancelled"
                                                            ? Colors.red
                                                            : Colors.green,
                                            icon: Icons.circle,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            "${AppLanguageController.instance.translateDerivedText('travel')}: ${e.startDate} - ${e.endDate}",
                                            style: const TextStyle(fontSize: 12),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            "${AppLanguageController.instance.translateDerivedText('tourists')}: ${e.touristCount}",
                                            style: const TextStyle(fontSize: 12),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Padding(
                                    padding: EdgeInsets.only(right: 10),
                                    child: Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.9),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  child: Text(
                                    bookingStatusLabel(e.bookingStatus),
                                    style: TextStyle(
                                      color: normalizeBookingStatus(e.bookingStatus) == "pending"
                                          ? Colors.orange
                                          : normalizeBookingStatus(e.bookingStatus) == "confirmed"
                                              ? Colors.teal
                                              : normalizeBookingStatus(e.bookingStatus) == "active"
                                                  ? Colors.blue
                                                  : normalizeBookingStatus(e.bookingStatus) == "cancelled"
                                                      ? Colors.red
                                                      : Colors.green,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    splashColor: Globals.swatchColor.withOpacity(0.4),
                                    onTap: (){
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) => BookingDetailScreen(bookingId: e.id),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )).toList())
                ),
              ),
            ],
          ),
          // Nothing booked yet. Without this a first-run user sees the hero,
          // the tiles and a bare carousel, with no indication that reservations
          // and bookings will ever appear here.
          if (loaded &&
              (my_reservation?.isEmpty ?? true) &&
              (my_booking?.isEmpty ?? true) &&
              (pendingInvoiceNotices?.isEmpty ?? true))
            Container(
              margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Globals.swatchColor.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.explore_outlined, color: Globals.swatchColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguageController.instance.translateDerivedText('no trips yet'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppLanguageController.instance.translateDerivedText(
                              'browse the packages below to plan your first safari'),
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(height: 10,),
          package==null && loaded==true?Container():Container(
              child: _sectionHeader(
                appLanguage.translateDerivedText('available packages'),
                subtitle: appLanguage.translateDerivedText('popular safaris and tours'),
                action: TextButton(
                  onPressed: () => goHomePage(context, tabIndex: 0),
                  child: Text(appLanguage.translateDerivedText('see all')),
                ),
              ),
          ),
            package==null && loaded==true
                ? Container()
                : package == null
                    ? Container(child: Center(child: LoadingAnimation(20)))
                    : SizedBox(
                        // Lazy: only the cards near the viewport are built.
                        // A horizontal SingleChildScrollView + Row built every
                        // package up front, however long the list got.
                        height: MediaQuery.of(context).size.width < 360 ? 208 : 200,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(left: 10),
                          itemCount: package!.length,
                          itemBuilder: (context, index) {
                            final e = package![index];
                  final cost = adultCostForCurrency(e.charges);

                  final screenWidth = MediaQuery.of(context).size.width;
                  final cardWidth = screenWidth < 360 ? 160.0 : screenWidth < 420 ? 175.0 : 190.0;
                  final smallCard = cardWidth < 170;

                  return Container(
                  margin: EdgeInsets.all(5),
                  child: SizedBox(
                    width: cardWidth,
                    height: smallCard ? 198 : 190,
                    child: Card(
                      elevation: 5,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.all(Radius.circular(12)),
                        child: Container(
                          padding: EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: Colors.white,
                          ),
                          child: ClipRRect(
                            borderRadius:const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),

                            child: Stack(
                              children: [
                                // Saving from where a traveller is already looking, rather than
                                // making them open the package first.
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Material(
                                    color: Colors.black.withValues(alpha: 0.28),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => _toggleSaved('package', e.id),
                                      child: Padding(
                                        padding: const EdgeInsets.all(5),
                                        child: Icon(
                                          _savedKeys.contains('package|${e.id}')
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          size: 17,
                                          color: _savedKeys.contains('package|${e.id}')
                                              ? const Color(0xFFFF6B6B)
                                              : Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                        height: 96,
                                        width: cardWidth,
                                        child: ClipRRect(
                                        borderRadius:const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                                        child: FittedBox(
                                          fit: BoxFit.cover,
                                          child: e.images.length>0?   Image.network( "${Globals.server}${e.images[0]}"  ,    ):Image.asset("assets/images/pending_doc_due.png",  ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.all(4),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                           Text(AppLanguageController.instance.translateDerivedText(e.package), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15 ),),
                                           Row(
                                             children: [
                                               Text("${e.days} ${appLanguage.translateDerivedText('days tour')}", style: TextStyle(color: Colors.grey, fontSize: 12 )),
                                             ],
                                           ),
                                           const SizedBox(height: 8,),
                                           Column(
                                             crossAxisAlignment: CrossAxisAlignment.start,
                                             children: [
                                               if (cost.isNotEmpty)
                                                 Row(
                                                   mainAxisSize: MainAxisSize.min,
                                                   children: [
                                                     Flexible(
                                                       child: Text("${Globals.currency}${cost}", overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.blue, fontSize: 12, fontWeight: FontWeight.bold )),
                                                     ),
                                                     Text("/${appLanguage.translateDerivedText('adult')}", style: TextStyle(color: Colors.grey, fontSize: 10 )),
                                                   ],
                                                 ),
                                               const SizedBox(height: 4),
                                               Row(
                                                 mainAxisAlignment: MainAxisAlignment.start,
                                                 children: [
                                                   for (final star in [1, 2, 3, 4, 5])
                                                     Icon(
                                                       star <= (int.tryParse(e.rating) ?? 0) ? Icons.star : Icons.star_border,
                                                       color: Colors.amber,
                                                       size: 12,
                                                     ),
                                                 ],
                                               ),
                                             ],
                                           ),
                                         ],
                                       ),
                                     ),
                                  ],
                                ),
                                Positioned.fill(child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    splashColor: Globals.swatchColor.withOpacity(0.4),
                                      onTap: (){
                                        Navigator.of(context).push(MaterialPageRoute( builder: (context) => TourPackage(packageid: e.id, package_name: e.package, profile_image: e.images, rating: e.rating,),)).then((value){
                                          fetchReservation();
                                          fetchMyBookings();
                                        });
                                      },
                                  ),
                                ))
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                          },
                        ),
                      ),
        ],
      ),
    );
  }

  Future<void> fetchPackage() async {
    applyState(() {
      Globals.busy= true;
      loaded=false;
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "load_package",
      "imei":Globals.deviceid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response = await httpClient.postPage( Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if (response == "") {
      // Empty body means the request never reached the API. Previously this
      // fell straight through, leaving the page looking merely empty.
      applyState(() {
        Globals.busy = false;
        loaded = true;
        _loadError = true;
      });
      return;
    }
    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        applyState(() {
          _loadError = false;
          package=List.from(http_response["data"]).map((e) {
            appLog(e.toString());
            return Package(
              id: e[0],
              package: e[1],
              description: e[2],
              days: e[3],
              rating: e[4],
              images: List.from(e[5]),
              sites: e[6],
              charges: e[7].isNotEmpty?  Charges(
                  resident:List.from(e[7]["resident"]).map((j) {
                    appLog("here x");
                    return AgeGroup(
                      agegroup: j["age_group"],
                      costs: List.from(  j["charges"] ).map((k) =>Cost(currency: k["currency"], amount: k["amount"])).toList()   ,
                  );
                  }).toList() ,
                  nonresident:  List.from(e[7]["nonresident"]).map((j) => AgeGroup(
                      agegroup: j["age_group"],
                      costs:  List.from(  j["charges"] ).map((k) =>Cost(currency: k["currency"], amount: k["amount"])).toList()
                  )).toList(),
              ):null,
          );
          }).toList();
        });
      }else{
        if(mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text("Error"),
                content: Text("${http_response["statusMessage"]}"),
                actions: <Widget>[
                  ElevatedButton(child: const Text('Ok'),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              );
            },);
        }
      }
    }
    applyState(() {
      Globals.busy=false;
      loaded=true;
    });
  }
  Future<void> fetchReservation() async {
    applyState(() {
      Globals.busy= true;
      loaded=false;
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "load_reservation",
      "imei":Globals.deviceid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response = await httpClient.postPage( Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        applyState(() {
          my_reservation=List.from(http_response["data"]).map((e) {
            appLog(e.toString());
            bool manifestConfirmed = false;
            if (e.length > 7 && e[7] != null) {
              try {
                final confirmation = json.decode(e[7].toString());
                manifestConfirmed = confirmation["manifest"].toString() == "1";
              } catch (_) {}
            }
            return Reservation(
                id: e[0],
                package: e[1],
                reservation_type: e[2],
                start_date: e[3],
                end_date: e[4],
                persons_count: e[5],
                images: List.from(e[6]).map((e) => e.toString()).toList(),
                manifestConfirmed: manifestConfirmed,
            );
          }).toList();
        });
      }else{
        if(mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text("Error"),
                content: Text("${http_response["statusMessage"]}"),
                actions: <Widget>[
                  ElevatedButton(child: const Text('Ok'),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              );
            },);
        }
      }
    }
    applyState(() {
      Globals.busy=false;
      loaded=true;
    });

    // Invoices are fetched once by the caller (fetchAllInvoices), not from
    // here - this used to fire the whole sweep from two places per refresh.
  }

  Future<void> _deleteReservation(Reservation reservation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete reservation"),
        content: const Text("This reservation will be removed if the manifest is not confirmed."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    final param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "do": "delete_reservation",
      "imei": Globals.deviceid,
      "reservationid": reservation.id,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final response = await httpClient.postPage(Globals.server + "get_tourism.php", param, headers);
    if (response == "") {
      return;
    }
    final decoded = json.decode(response);
    if (decoded["status"] == "Ok") {
      await fetchReservation();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Reservation deleted")),
        );
      }
    } else if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Delete failed"),
          content: Text(decoded["statusMessage"]?.toString() ?? "Unable to delete"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Ok"),
            ),
          ],
        ),
      );
    }
  }

  /// Shown once per app launch, not once per visit to this screen.
  ///
  /// A static, so it survives this widget being rebuilt or the traveller moving
  /// between tabs, and resets when the process does. Anything stored would mean
  /// remembering to clear it when the trip ends.
  static bool _activeTripShown = false;
  static bool _mpesaPendingShown = false;

  /// Asks about an M-Pesa payment that was started and never confirmed.
  ///
  /// The push is written to the device when it goes out, so an app that was
  /// closed between the PIN and the confirmation can pick it back up. Money the
  /// traveller may already have sent is the most urgent thing the home page can
  /// have to say, so it goes ahead of the running-trip sheet - which is only a
  /// convenience and will be there next launch.
  Future<void> _maybeShowPendingPayment() async {
    if (_mpesaPendingShown) return;

    final pending = await MpesaPending.load();
    if (pending == null || !mounted) return;

    // Marked before the dialog opens, so a back gesture does not bring it
    // straight back. Suppressing the trip sheet for this launch keeps two
    // things from being put in front of the traveller at once.
    _mpesaPendingShown = true;
    _activeTripShown = true;

    final appLanguage = AppLanguageController.instance;
    final amount = pending.amountKes.trim();
    final invoice = pending.invoiceNo.trim();

    showDialog(
      context: context,
      builder: (BuildContext diagContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.phonelink_ring_rounded, color: Globals.swatchColor, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                appLanguage.translateDerivedText("Payment not confirmed"),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: Text(
          appLanguage.translateDerivedText(
                  "You started an M-Pesa payment that was never confirmed.") +
              (amount.isEmpty ? "" : "\n\nKES $amount") +
              (invoice.isEmpty
                  ? ""
                  : "\n${appLanguage.translateDerivedText('Invoice')}: $invoice") +
              (pending.phone.isEmpty ? "" : "\n${pending.phone}") +
              "\n\n" +
              appLanguage.translateDerivedText(
                  "If you entered your PIN, confirm it now so your booking is updated."),
          style: const TextStyle(fontSize: 14, height: 1.35),
        ),
        actions: <Widget>[
          TextButton(
            child: Text(appLanguage.translateDerivedText("Later")),
            onPressed: () => Navigator.pop(diagContext),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Globals.swatchColor),
            child: Text(appLanguage.translateDerivedText("Confirm now"),
                style: const TextStyle(color: Colors.white)),
            onPressed: () {
              Navigator.pop(diagContext);
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => PaypalPayment(
                  invoice_id: pending.invoiceId,
                  package_name: pending.packageName,
                ),
              )).then((value) {
                if (value == true) {
                  fetchReservation();
                  fetchMyBookings();
                  fetchAllInvoices();
                }
              });
            },
          ),
        ],
      ),
    );
  }

  /// Puts a running trip in front of the traveller on first load.
  ///
  /// Someone mid-safari almost always opened the app for the trip they are on,
  /// and making them find it under My Bookings is a step for no reason. Only
  /// status 3 counts - a confirmed trip that has not started is not urgent, and
  /// a finished one is history.
  void _maybeShowActiveTrip() {
    if (_activeTripShown) return;

    final bookings = my_booking;
    if (bookings == null || bookings.isEmpty) return;

    MyBooking? active;
    for (final b in bookings) {
      if (b.bookingStatus.trim() == "3") {
        active = b;
        break;
      }
    }
    if (active == null) return;

    // Marked before the sheet opens: if it is dismissed by a back gesture the
    // callback never runs, and the traveller should still not be asked twice.
    _activeTripShown = true;

    // After this frame - fetchMyBookings can land during a build, and a route
    // cannot be pushed from inside one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showActiveTripSheet(active!);
    });
  }

  void _showActiveTripSheet(MyBooking booking) {
    final appLanguage = AppLanguageController.instance;
    showActiveTripSheet(
      context,
      heading: appLanguage.translateDerivedText('your trip is under way'),
      packageName: booking.packageName,
      dateRange: booking.startDate.trim().isEmpty
          ? ''
          : "${booking.startDate} - ${booking.endDate}",
      openLabel: appLanguage.translateDerivedText('open my trip'),
      onOpen: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (context) => BookingDetailScreen(bookingId: booking.id),
      )),
    );
  }

  Future<void> fetchMyBookings() async {
    List<MyBooking> allBookings = [];
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };

    for (final status in ["pending", "active", "past"]) {
      String param="rid="+json.encode({
        "HTTP_USER_AGENT":"ANDROID",
        "act": "get_tourism",
        "do": "load_my_bookings",
        "imei":Globals.deviceid,
        "filter_status": status,
      });
      String response = await httpClient.postPage( Globals.server + "get_tourism.php", param, headers);

      if(response!="") {
        Map<String, dynamic> http_response = json.decode(response);
        if (http_response["status"] == "Ok") {
          allBookings.addAll(List.from(http_response["data"]).map((e) => MyBooking.fromArray(e)).toList());
        }
      }
    }

    if (mounted) {
      setState(() {
        my_booking = allBookings;
      });
      _maybeShowActiveTrip();
    }

    // Invoices are fetched once by the caller (fetchAllInvoices), not from
    // here - this used to fire the whole sweep from two places per refresh.
  }

  /// Every invoice for this client, in one request.
  ///
  /// This used to issue one `load_reservation_invoice` per booking AND per
  /// reservation, and was called from both fetchReservation and
  /// fetchMyBookings - so a single home refresh ran the whole sweep twice at
  /// 5 + 2N round trips. `load_all_invoices` returns the lot with the package
  /// name, images and converted amount already joined on.
  Future<void> fetchAllInvoices() async {
    final param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "do": "load_all_invoices",
      "imei": Globals.deviceid,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};

    try {
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);
      if (response.isEmpty) {
        return;
      }
      final decoded = json.decode(response);
      if (decoded["status"] != "Ok") {
        return;
      }

      final notices = <PendingInvoiceNotice>[];
      final invoices = <InvoiceNoticeItem>[];

      double parseAmount(dynamic value) {
        final normalized = value.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
        return double.tryParse(normalized) ?? 0;
      }

      for (final row in List.from(decoded["data"] ?? [])) {
        final r = List.from(row);
        final status = "${r[6]}".trim().toLowerCase();
        final amountDue = parseAmount(r[5]);
        final amountPaid = parseAmount(r[7]);

        // Settled invoices are never payable, whatever the amounts say.
        final payable = (status == "2" || status == "99" || status == "paid")
            ? false
            : (status == "1" ||
                status == "pending" ||
                status == "unpaid" ||
                status == "due" ||
                amountDue > amountPaid);

        final money = InvoiceMoney(
          currency: "${r[4]}".trim(),
          amountDue: "${r[5]}".trim(),
          displayCurrency: r.length > 9 ? "${r[9]}".trim() : "${r[4]}".trim(),
          displayAmount: r.length > 10 ? "${r[10]}".trim() : "${r[5]}".trim(),
          rate: r.length > 11 ? "${r[11]}".trim() : "1",
        );
        final images = r.length > 12
            ? List.from(r[12]).map((e) => e.toString()).toList()
            : <String>[];

        invoices.add(InvoiceNoticeItem(
          invoiceId: "${r[0]}",
          reservationId: "${r[1]}",
          packageName: "${r[8]}",
          profileImages: images,
          invoiceNo: "${r[2]}",
          amountDue: "${r[5]}",
          invoiceDate: "${r[3]}",
          isPayable: payable,
          money: money,
        ));

        if (payable) {
          notices.add(PendingInvoiceNotice(
            money: money,
            invoiceId: "${r[0]}",
            reservationId: "${r[1]}",
            packageName: "${r[8]}",
            profileImages: images,
            invoiceNo: "${r[2]}",
            amountDue: "${r[5]}",
            invoiceDate: "${r[3]}",
          ));
        }
      }

      applyState(() {
        pendingInvoiceNotices = notices;
        allInvoiceNotices = invoices;
      });
    } catch (_) {
      // Leave whatever was already on screen rather than blanking it.
    }
  }

}

class Package{
  String id;
  String package;
  String description;
  String days;
  String rating;
  String sites;
  Charges ?charges;
  List<String> images;
  Package({required this.id,required this.package, required this.description, required this.days, required this.rating, required this.images, required this.sites, required this.charges});
}

class Destination{
  String id;
  String packageid;
  String day;
  String day_description;
  String itinerary;
  String trip_type;
  String origin_type;
  String origin;
  String origin_latlng;
  String originid;
  String destination_type;
  String destination;
  String destination_latlng;
  String destinationid;
  String travel_mode;
  String travel_distance;
  String travel_duration;
  String travel_starttime;
  String travel_endtime;
  String destination_starttime;
  String destination_endtime;
  String destination_activities;
  String destination_transport_mode;
  String destination_index;
  Destination({required this.id,required this.packageid,required this.day,required this.day_description,required this.itinerary,required this.trip_type,required this.origin_type,required this.origin,required this.origin_latlng,required this.originid,required this.destination_type,required this.destination,required this.destination_latlng,required this.destinationid,required this.travel_mode,required this.travel_distance,required this.travel_duration,required this.travel_starttime,required this.travel_endtime,required this.destination_starttime,required this.destination_endtime,required this.destination_activities,required this.destination_transport_mode,required this.destination_index});
}

class Charges{
  List<AgeGroup> resident;
  List<AgeGroup> nonresident;
  Charges({required this.resident,required this.nonresident});
}
class AgeGroup{
  String agegroup;
  List<Cost> costs;
  AgeGroup({required this.agegroup, required this.costs});
}
class Cost{
  String currency;
  String amount;
  Cost({required this.currency, required this.amount});
}

String adultCostForCurrency(Charges? charges) {
  if (charges == null) {
    return "";
  }
  final groups = Globals.residence == "resident" ? charges.resident : charges.nonresident;
  final adult = groups.where((i) => i.agegroup == "adult");
  if (adult.isEmpty) {
    return "";
  }
  final priced = adult.first.costs.where((k) => k.currency == Globals.currency);
  return priced.isEmpty ? "" : priced.first.amount;
}

class Reservation{
  String id;
  String package;
  String reservation_type;
  String start_date;
  String end_date;
  String persons_count;
  List<String> images;
  bool manifestConfirmed;
  Reservation({required this.id, required this.package, required this.reservation_type, required this.start_date, required this.end_date, required this.persons_count, required this.images, required this.manifestConfirmed});
}

/// The currency an invoice is actually raised in, plus the same figure
/// expressed in the currency the client reads prices in.
///
/// [currency]/[amountDue] are authoritative - they are what PayPal is charged
/// and what M-Pesa checks against. [displayCurrency]/[displayAmount] are for
/// reading only, and equal the originals when no conversion applies or the
/// server has no rate for the pair.
class InvoiceMoney {
  final String currency;
  final String amountDue;
  final String displayCurrency;
  final String displayAmount;
  final String rate;

  const InvoiceMoney({
    required this.currency,
    required this.amountDue,
    required this.displayCurrency,
    required this.displayAmount,
    required this.rate,
  });

  /// True only when the server actually converted the figure.
  bool get isConverted =>
      displayCurrency.isNotEmpty &&
      displayCurrency != currency &&
      displayAmount.isNotEmpty;

  String get label => "$currency $amountDue";
  String get convertedLabel => "≈ $displayCurrency $displayAmount";

  /// Row 4 is the invoice currency; 14/15/16 are the display view appended by
  /// load_reservation_invoice / get_invoice. Older responses stop at 13, so
  /// the display fields fall back to the originals.
  factory InvoiceMoney.fromRow(List<dynamic> invoice) {
    final currency = invoice.length > 4 ? "${invoice[4]}".trim() : "";
    final amount = invoice.length > 5 ? "${invoice[5]}".trim() : "";
    return InvoiceMoney(
      currency: currency,
      amountDue: amount,
      displayCurrency: invoice.length > 14 ? "${invoice[14]}".trim() : currency,
      displayAmount: invoice.length > 15 ? "${invoice[15]}".trim() : amount,
      rate: invoice.length > 16 ? "${invoice[16]}".trim() : "1",
    );
  }
}

class PendingInvoiceNotice {
  final String invoiceId;
  final String reservationId;
  final String packageName;
  final List<String> profileImages;
  final String invoiceNo;
  final String amountDue;
  final String invoiceDate;
  final InvoiceMoney money;

  PendingInvoiceNotice({
    required this.invoiceId,
    required this.reservationId,
    required this.packageName,
    required this.profileImages,
    required this.invoiceNo,
    required this.amountDue,
    required this.invoiceDate,
    required this.money,
  });
}

class InvoiceNoticeItem {
  final String invoiceId;
  final String reservationId;
  final String packageName;
  final List<String> profileImages;
  final String invoiceNo;
  final String amountDue;
  final String invoiceDate;
  final bool isPayable;
  final InvoiceMoney money;

  InvoiceNoticeItem({
    required this.invoiceId,
    required this.reservationId,
    required this.packageName,
    required this.profileImages,
    required this.invoiceNo,
    required this.amountDue,
    required this.invoiceDate,
    required this.isPayable,
    required this.money,
  });
}

class _PendingInvoiceSource {
  final String bookingId;
  final String packageName;
  final List<String> images;

  _PendingInvoiceSource({
    required this.bookingId,
    required this.packageName,
    required this.images,
  });
}
