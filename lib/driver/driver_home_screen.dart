import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:LaQuete/config.dart';

import '../guide/guide_itinerary_screen.dart';
import '../features/tracking/vehicle_tracking.dart';
import '../features/trip_talk/position_reporter.dart';
import '../features/walkie/walkie_screen.dart';
import '../features/sightings/sightings_screen.dart';
import '../features/pa_translator/sound_channels_screen.dart';
import '../features/pa_translator/ptt_button.dart';
import '../features/pa_translator/pa_translator_screen.dart';
import '../component/active_trip_sheet.dart';
import '../component/app_background.dart';
import '../component/page_header.dart';
import '../httpclient.dart';
import '../models/booking_models.dart';
import '../client/notifications_screen.dart';
import '../localization/app_language_controller.dart';
import '../localization/language_picker.dart';
import 'guide_account_screen.dart';
import '../client/faq_screen.dart';

/// Home for a host, driver or guide. load_my_bookings is scoped server-side by
/// hostid for these roles, so this lists exactly the bookings assigned to the
/// signed-in user - no need to know a booking id up front.
class DriverHomeScreen extends StatefulWidget {
  final String role;

  DriverHomeScreen({Key? key, required this.role}) : super(key: key);

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final HttpClient httpClient = HttpClient();
  List<MyBooking> bookings = [];
  bool isLoading = true;
  String error = "";

  bool get _isHost => widget.role.toLowerCase() == "host";

  @override
  void initState() {
    super.initState();
    _loadAssignedBookings();
    // Loads the saved talk-button binding and tells the activity to claim
    // that key. Done here rather than only on the screens that listen for
    // it, because an unclaimed key still belongs to the firmware - and a
    // long press anywhere in the app opens its key settings on top.
    PttButton.start();
  }

  @override
  void dispose() {
    // The foreground service is deliberately left running: it exists precisely
    // so the vehicle stays on the map once the guide closes the app. It stops
    // when the tour stops being active.
    PositionReporter.stopLive();
    super.dispose();
  }

  bool _trackingAsked = false;

  /// What the tracking is actually doing, shown on the page. Without this the
  /// only way to answer "is it reporting?" is to look in the database, which
  /// is how a silent failure went unnoticed the first time.
  String _trackingState = "";

  /// Starts background tracking, asking for the permission it needs the first
  /// time a tour goes active.
  Future<void> _ensureBackgroundTracking() async {
    if (_trackingAsked) return;
    _trackingAsked = true;

    if (await VehicleTracking.hasBackgroundPermission()) {
      await VehicleTracking.start();
      if (mounted) {
        setState(() => _trackingState = AppLanguageController.instance
            .translateDerivedText('Sharing position, including when closed'));
      }
      return;
    }
    if (await VehicleTracking.requestPermission()) {
      await VehicleTracking.start();
      if (mounted) {
        setState(() => _trackingState = AppLanguageController.instance
            .translateDerivedText('Sharing position, including when closed'));
      }
      return;
    }
    if (!mounted) return;
    setState(() => _trackingState = AppLanguageController.instance
        .translateDerivedText('Sharing position only while the app is open'));

    // Android 11 and up will not show a dialog for "all the time" - it only
    // exists on the settings screen, so the guide is told plainly why and
    // taken there rather than left wondering why the office cannot see them.
    final appLanguage = AppLanguageController.instance;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(appLanguage.translateDerivedText('Share the vehicle position')),
        content: Text(appLanguage.translateDerivedText(
            'The office shows your vehicle on the map while a tour is running. For it to keep working when the screen is off, set location to "Allow all the time".')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(appLanguage.translateDerivedText('not now'))),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(appLanguage.translateDerivedText('Open settings'))),
        ],
      ),
    );
    if (go == true) await VehicleTracking.openSettings();
  }

  /// Loads the bookings assigned to this driver or guide.
  ///
  /// [background] leaves the list on screen while it refetches. Coming back
  /// from an itinerary, and pulling to refresh, both used to raise the loading
  /// flag - which replaces the whole list with a spinner, so the screen the
  /// driver was just reading vanished and came back. Pull-to-refresh already
  /// shows its own indicator, and the first load is the only time there is
  /// genuinely nothing to show.
  Future<void> _loadAssignedBookings({bool background = false}) async {
    if (!background) {
      setState(() {
        isLoading = true;
        error = "";
      });
    }

    try {
      final param = "rid=" + jsonEncode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "load_my_bookings",
        "imei": Globals.deviceid,
      });
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);

      if (response.isEmpty) {
        // A background refresh keeps whatever is already on screen: a moment
        // of bad signal in a vehicle should not wipe the driver's list.
        _reportLoadFailure("No response from server", background);
        return;
      }

      final Map<String, dynamic> decoded = jsonDecode(response);
      if (decoded["status"] != "Ok") {
        _reportLoadFailure(
            decoded["statusMessage"]?.toString() ?? "Could not load bookings",
            background);
        return;
      }

      final List rows = decoded["data"] ?? [];
      if (!mounted) return;
      setState(() {
        bookings = rows.whereType<List>().map((r) => MyBooking.fromArray(r)).toList();
        isLoading = false;
        error = "";
      });
      _maybeShowActiveTrip();
      // The operations map wants the vehicle whether or not the guide has
      // started a stop, so this keys off the booking being active and nothing
      // else.
      if (_activeBookingId() != null) {
        // While the app is open.
        PositionReporter.startLive();
        // And with it closed, if the guide has allowed it. Asked once per
        // active tour rather than on every refresh.
        _ensureBackgroundTracking();
      } else {
        PositionReporter.stopLive();
        VehicleTracking.stop();
        _trackingAsked = false;
      }
    } catch (e) {
      _reportLoadFailure("Error: $e", background);
    }
  }

  /// Shows a load failure, unless it came from a background refresh — in which
  /// case the list already on screen is better than an error page.
  void _reportLoadFailure(String message, bool background) {
    if (!mounted) return;
    if (background) {
      setState(() => isLoading = false);
      return;
    }
    setState(() {
      isLoading = false;
      error = message;
    });
  }

  Widget _menuRow(IconData icon, String label) => Row(
        children: [
          Icon(icon, size: 19, color: Colors.grey.shade700),
          const SizedBox(width: 12),
          Text(AppLanguageController.instance.translateDerivedText(label)),
        ],
      );

  /// The three things a guide reaches for while working.
  ///
  /// On the page rather than in the bar. The bar had grown to eight targets as
  /// these were added one at a time, and an icon in a crowded bar is a guess;
  /// a labelled card is something you can hit in a moving vehicle.
  Widget _fieldTools() {
    final appLanguage = AppLanguageController.instance;

    Widget tool(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Icon(icon, color: Globals.swatchColor, size: 22),
                  const SizedBox(height: 6),
                  Text(
                    appLanguage.translateDerivedText(label),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      // IntrinsicHeight, because stretch needs a bounded height and this Row
      // sits in a Column inside a ListView, where the vertical constraint is
      // infinite. Without it the row throws and the whole body renders blank.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          tool(Icons.radio_rounded, 'Radio',
              () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (context) => const WalkieScreen(),
                  ))),
          const SizedBox(width: 10),
          tool(Icons.visibility_outlined, 'Sightings today',
              () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (context) => const SightingsScreen(),
                  ))),
          const SizedBox(width: 10),
          tool(Icons.campaign_rounded, 'Announce to the van',
              () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (context) =>
                        PaTranslatorScreen(reservationId: _activeBookingId()),
                  ))),
          ],
        ),
      ),
    );
  }

  /// The trip currently running, if any.
  ///
  /// Announcements are filed against it, so a traveller can read one they
  /// missed. With no running trip the PA still speaks - there is simply
  /// nowhere to file it.
  String? _activeBookingId() {
    for (final b in bookings) {
      if (b.bookingStatus.trim() == "3") return b.id;
    }
    return null;
  }

  /// Shown once per app launch, not once per visit to this screen.
  ///
  /// A static, so it survives the widget rebuilding and resets when the process
  /// does. Nothing is stored - a saved flag would need clearing when the trip
  /// ends, which is a bug waiting to happen.
  static bool _activeTripShown = false;

  /// Puts a running trip in front of the driver on first load.
  ///
  /// A guide opening the app during a safari is almost always opening it for
  /// the trip they are on. Only status 3 counts: an assigned trip that has not
  /// started is not urgent, and a finished one is history.
  void _maybeShowActiveTrip() {
    if (_activeTripShown) return;

    MyBooking? active;
    for (final b in bookings) {
      if (b.bookingStatus.trim() == "3") {
        active = b;
        break;
      }
    }
    if (active == null) return;

    // Marked before the sheet opens: a back gesture never runs the callback,
    // and being asked twice in one launch is the annoyance this avoids.
    _activeTripShown = true;

    // After this frame - the load can land during a build, and a route cannot
    // be pushed from inside one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final appLanguage = AppLanguageController.instance;
      showActiveTripSheet(
        context,
        heading: appLanguage.translateDerivedText('a trip is under way'),
        packageName: active!.packageName,
        dateRange: active.startDate.trim().isEmpty
            ? ''
            : "${active.startDate} - ${active.endDate}",
        openLabel: appLanguage.translateDerivedText('open the trip'),
        onOpen: () => _openItinerary(active!),
      );
    });
  }

  void _openItinerary(MyBooking booking) {
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (context) => GuideItineraryScreen(bookingId: booking.id),
        ))
        .then((_) => _loadAssignedBookings(background: true));
  }

  Color _statusColor(String status) {
    switch (normalizeBookingStatus(status)) {
      case 'confirmed':
        return Colors.teal;
      case 'active':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
  }

  Widget _bookingCard(MyBooking booking) {
    return Card(
      margin: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openItinerary(booking),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      booking.packageName,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _statusColor(booking.bookingStatus),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      bookingStatusLabel(booking.bookingStatus),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.event, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text("${booking.startDate}  to  ${booking.endDate}",
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade700)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.groups_outlined,
                      size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text("${booking.touristCount} tourist(s)",
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade700)),
                  const Spacer(),
                  Text("${AppLanguageController.instance.translateDerivedText('Booking')} #${booking.id}",
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade500)),
                ],
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _openItinerary(booking),
                  icon: const Icon(Icons.route, size: 18),
                  label: Text(AppLanguageController.instance
                      .translateDerivedText('Open itinerary')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  /// The greeting banner, matching the traveller homepage.
  ///
  /// Uses the shared PageHeader so every driver page wears the same banner and
  /// they cannot drift apart; the booking count is this page's subtitle.
  Widget DashboardHeader() {
    final appLanguage = AppLanguageController.instance;
    final roleLabel = appLanguage
        .translateDerivedText(_isHost ? 'Tour guide' : 'Driver')
        .toLowerCase();

    return PageHeader(
      title: "${appLanguage.translateDerivedText('hi')}, ${Globals.names},",
      subtitle: bookings.isEmpty
          ? appLanguage.translateDerivedText('no trips assigned to you yet')
          : "${bookings.length} ${appLanguage.translateDerivedText('trips assigned to you as')} $roleLabel",
      trailing: const PageHeaderAvatar(),
      height: 210,
    );
  }

  Widget _emptyState() {
    return ListView(
      children: [
        DashboardHeader(),
        const SizedBox(height: 60),
        Icon(Icons.assignment_outlined,
            size: 56, color: Colors.grey.shade400),
        const SizedBox(height: 12),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              "No bookings are assigned to you yet.\nAn administrator assigns you as host of a booking from the portal.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppBackground.ground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(AppLanguageController.instance.translateDerivedText(
            _isHost ? 'Tour guide' : 'Driver')),
        // Transparent over the header, the way the traveller homepage does it,
        // so the banner reads as one piece behind the bar.
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // The unread badge stays: it is the one thing here that changes on
          // its own and needs to be noticed.
          ValueListenableBuilder<int>(
            valueListenable: NotificationCentre.instance.unread,
            builder: (context, count, _) => Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_rounded),
                  tooltip: AppLanguageController.instance
                      .translateDerivedText('Notifications'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const NotificationsScreen())),
                ),
                if (count > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text('$count',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10)),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: LanguagePickerButton(),
          ),
          // Everything that is neither urgent nor a field tool.
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: AppLanguageController.instance
                .translateDerivedText('more options'),
            onSelected: (value) {
              switch (value) {
                case 'refresh':
                  if (!isLoading) _loadAssignedBookings();
                  break;
                case 'sound':
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const SoundChannelsScreen()));
                  break;
                case 'account':
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const GuideAccountScreen()));
                  break;
                case 'help':
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const FaqScreen(audience: 'guide')));
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'refresh',
                child: _menuRow(Icons.refresh_rounded, 'Refresh'),
              ),
              // Where the tablet's talk button is bound. It lived only inside
              // Announce to the van, which is not where a driver would look for
              // it - and unbound, the PTT key does nothing at all.
              PopupMenuItem<String>(
                value: 'sound',
                child: _menuRow(Icons.headset_mic_rounded, 'Sound channels'),
              ),
              PopupMenuItem<String>(
                value: 'account',
                child: _menuRow(Icons.person_rounded, 'Account'),
              ),
              PopupMenuItem<String>(
                value: 'help',
                child: _menuRow(Icons.help_outline_rounded, 'Help'),
              ),
            ],
          ),
        ],
      ),
      body: AppBackground(
        child: RefreshIndicator(
          onRefresh: () => _loadAssignedBookings(background: true),
          child: Builder(
            builder: (context) {
              // Only when there is genuinely nothing to show yet. Once the
              // list has loaded, a reload leaves it on screen - the refresh
              // button disables itself, which is feedback enough.
              if (isLoading && bookings.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (error.isNotEmpty) {
                return ListView(
                  children: [
                    const SizedBox(height: 100),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(error, textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                );
              }
              if (bookings.isEmpty) {
                return _emptyState();
              }
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: bookings.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      children: [
                        DashboardHeader(),
                        _fieldTools(),
                        if (_trackingState.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                            child: Row(
                              children: [
                                Icon(Icons.my_location_rounded,
                                    size: 15, color: Colors.grey.shade600),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _trackingState,
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.grey.shade700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  }
                  return _bookingCard(bookings[i - 1]);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}