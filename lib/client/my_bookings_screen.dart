import 'dart:convert';
import '../log.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:LaQuete/config.dart';
import 'package:LaQuete/httpclient.dart';
import 'package:LaQuete/models/booking_models.dart';
import 'package:LaQuete/component/loading.dart';
import 'client_nav.dart';
import 'booking_detail_screen.dart';
import '../localization/app_language_controller.dart';

HttpClient httpClient = HttpClient();

class MyBookingsScreen extends StatefulWidget {
  final bool showBottomNav;
  const MyBookingsScreen({super.key, this.showBottomNav = true});
  @override
  _MyBookingsScreenState createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<MyBooking> pendingBookings = [];
  List<MyBooking> activeBookings = [];
  List<MyBooking> pastBookings = [];
  bool isLoading = false;
  /// Set when the server does not recognise this device. Distinct from "no
  /// bookings": the traveller may have several, we just cannot tell who they
  /// are because the app's stored id no longer matches their account.
  bool deviceNotLinked = false;

  String _dt(String value) =>
      AppLanguageController.instance.translateDerivedText(value);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        deviceNotLinked = false;
      });
    }

    try {
      // The three buckets are independent, so fetch them together rather than
      // one after another - the wait is the slowest call, not their sum.
      await Future.wait([
        _fetchBookingsByStatus('pending'),
        _fetchBookingsByStatus('active'),
        _fetchBookingsByStatus('past'),
      ]);
    } catch (e) {
      appLog("Error loading bookings: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error loading bookings: $e")),
        );
      }
    }

    // Must run on every path. This line was commented out, so isLoading stayed
    // true forever and the screen sat on its spinner no matter what came back -
    // including when the fetch succeeded.
    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  /// How many bookings each tab has asked the server for so far.
  ///
  /// load_my_bookings takes limit/offset and defaults to 50; the app never
  /// sent either, so a tourist with more than 50 bookings in one bucket simply
  /// could not reach the rest. Pages are requested in blocks and appended.
  static const int _pageSize = 25;
  final Map<String, int> _loadedCount = {"pending": 0, "active": 0, "past": 0};
  final Map<String, bool> _hasMore = {"pending": true, "active": true, "past": true};
  final Map<String, bool> _loadingMore = {"pending": false, "active": false, "past": false};

  Future<void> _fetchBookingsByStatus(String status, {bool append = false}) async {
    if (append && (_loadingMore[status] == true || _hasMore[status] != true)) {
      return;
    }
    if (append) {
      setState(() => _loadingMore[status] = true);
    }

    final offset = append ? (_loadedCount[status] ?? 0) : 0;

    String param = "rid=" +
        jsonEncode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "load_my_bookings",
          "imei": Globals.deviceid,
          "filter_status": status,
          "limit": _pageSize,
          "offset": offset,
        });

    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    String response = await httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);

    if (response != "") {
      Map<String, dynamic> httpResponse = jsonDecode(response);
      if ("${httpResponse["client_known"] ?? ""}" == "0") {
        if (mounted) {
          setState(() => deviceNotLinked = true);
        }
        return;
      }
      if (httpResponse["status"] == "Ok") {
        List<MyBooking> bookings = List<MyBooking>.from(
            (httpResponse["data"] as List).map((e) => MyBooking.fromArray(e)));

        if (!mounted) {
          return;
        }
        setState(() {
          // A short page means the server has nothing further for this bucket.
          _hasMore[status] = bookings.length >= _pageSize;
          _loadedCount[status] = offset + bookings.length;
          if (status == 'pending') {
            pendingBookings = append ? (pendingBookings..addAll(bookings)) : bookings;
          } else if (status == 'active') {
            activeBookings = append ? (activeBookings..addAll(bookings)) : bookings;
          } else if (status == 'past') {
            pastBookings = append ? (pastBookings..addAll(bookings)) : bookings;
          }
        });
      }
    }

    if (mounted && append) {
      setState(() => _loadingMore[status] = false);
    }
  }

  /// Shown when the server does not recognise this device.
  ///
  /// Signing in rebinds the account to this installation - profile_login.php
  /// writes the app's current id onto the client record - after which the
  /// bookings reappear.
  Widget _buildNotLinked() {
    final t = AppLanguageController.instance;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_outlined, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              t.translateDerivedText('we could not recognise this device'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              t.translateDerivedText(
                  'sign in once to link this app to your account and your bookings will appear here'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700, height: 1.4),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _loadBookings,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(t.translateDerivedText('try again')),
            ),
          ],
        ),
      ),
    );
  }

  /// "Show more" for a tab that still has pages left on the server.
  Widget _buildLoadMore(String status) {
    if (_hasMore[status] != true) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: OutlinedButton(
        onPressed: _loadingMore[status] == true
            ? null
            : () => _fetchBookingsByStatus(status, append: true),
        child: Text(
          _loadingMore[status] == true
              ? AppLanguageController.instance.translateDerivedText('loading')
              : AppLanguageController.instance.translateDerivedText('show more'),
        ),
      ),
    );
  }

  Widget _buildBookingCard(MyBooking booking) {
    final status = normalizeBookingStatus(booking.bookingStatus);
    Color statusColor = Colors.grey;
    if (status == 'pending') {
      statusColor = Colors.orange;
    } else if (status == 'confirmed') {
      statusColor = Colors.teal;
    } else if (status == 'active') {
      statusColor = Colors.blue;
    } else if (status == 'completed') {
      statusColor = Colors.green;
    } else if (status == 'cancelled') {
      statusColor = Colors.red;
    }

    final nextAction = status == 'pending' ? 'View request'
        : status == 'active' ? 'Open itinerary'
        : status == 'confirmed' ? 'View itinerary' : 'View trip';
    final bool compact = MediaQuery.of(context).size.width < 360;
    final double imageHeight = compact ? 134 : 164;
    final double cardPadding = compact ? 14 : 16;
    final Color statusTint = statusColor.withValues(alpha: 0.12);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      elevation: 6,
      shadowColor: Colors.black12,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: () {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (context) =>
                        BookingDetailScreen(bookingId: booking.id),
                  ),
                )
                .then((_) => _loadBookings());
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: imageHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    booking.images.isNotEmpty
                        ? Image.network(
                            Globals.server + booking.images[0],
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: Colors.grey.shade200,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.landscape_rounded,
                              color: Colors.grey.shade500,
                              size: 36,
                            ),
                          ),
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x22000000),
                            Color(0x88000000),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText(
                                          booking.packageName),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _bookingBadge(
                                bookingStatusLabel(booking.bookingStatus),
                                backgroundColor:
                                    statusColor.withValues(alpha: 0.88),
                              ),
                              if (booking.paymentDepositConfirmed)
                                _bookingBadge(
                                  _dt('Deposit confirmed'),
                                  backgroundColor:
                                      Colors.green.withValues(alpha: 0.88),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    cardPadding, cardPadding, cardPadding, cardPadding + 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            "${_dt('travel')} ${booking.startDate} - ${booking.endDate}",
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _bookingMetaChip(
                          Icons.person_outline_rounded,
                          "${booking.touristCount} ${_dt('guests')}",
                          tint: Globals.swatchColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('${_dt('Trip reference')}: ${booking.id}',
                      style: const TextStyle(fontSize: 14)),
                    Align(alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => BookingDetailScreen(bookingId: booking.id))),
                        icon: const Icon(Icons.arrow_forward), label: Text(_dt(nextAction)))),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_month_rounded,
                                    size: 18, color: statusColor),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    booking.startDate,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey.shade800,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: statusTint,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.verified_rounded,
                                    size: 18, color: statusColor),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    bookingStatusLabel(booking.bookingStatus),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: statusColor,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bookingBadge(String text, {required Color backgroundColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _bookingMetaChip(IconData icon, String text, {required Color tint}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: tint,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingMetaRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.grey),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildTabContent(List<MyBooking> bookings, String status) {
    return RefreshIndicator(
      onRefresh: _loadBookings,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: appListPadding(context, top: 10, bottom: 20),
        children: bookings.isEmpty
            ? [
                const SizedBox(height: 120),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.inbox_outlined,
                        size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(
                      AppLanguageController.instance
                          .translateDerivedText('no bookings found'),
                      style: const TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                ),
              ]
            : [
                ...bookings.map((booking) => _buildBookingCard(booking)),
                _buildLoadMore(status),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }
          goHomePage(context, tabIndex: 0);
        },
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            leading: BackButton(
              onPressed: () {
                goHomePage(context, tabIndex: 0);
              },
            ),
            systemOverlayStyle: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.light,
            ),
            elevation: 0,
            foregroundColor: Colors.white,
            title: Text(appLanguage.tr('my_bookings')),
            backgroundColor: Colors.transparent,
          ),
          body: Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              image: DecorationImage(
                image: Image.asset("assets/images/bg.png").image,
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildReservationDetailsDashboardHeader(
                    title: appLanguage.tr('my_bookings'),
                    iconImagePath: "assets/images/my_bookings.png"),
                SizedBox(height: 10),
                Container(
                  margin: EdgeInsets.only(left: 20, right: 20, bottom: 10),
                  decoration: BoxDecoration(
                    color: Globals.swatchColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white70,
                    indicatorColor: Globals.swatchColor2,
                    indicatorWeight: 3,
                    tabs: [
                      Tab(
                          text:
                              "${appLanguage.tr('pending')} (${pendingBookings.length})"),
                      Tab(
                          text:
                              "${appLanguage.tr('active')} (${activeBookings.length})"),
                      Tab(
                          text:
                              "${appLanguage.tr('past')} (${pastBookings.length})"),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(left: 20, right: 20, bottom: 20),
                    child: isLoading
                        ? Center(child: LoadingAnimation(30))
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildTabContent(pendingBookings, 'pending'),
                              _buildTabContent(activeBookings, 'active'),
                              _buildTabContent(pastBookings, 'past'),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: widget.showBottomNav
              ? buildClientBottomNavigationBar(
                  context: context,
                  activeIndex: 1,
                )
              : null,
        ));
  }
}
