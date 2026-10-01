import 'dart:async';
import '../log.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:LaQuete/config.dart';
import 'package:LaQuete/httpclient.dart';
import 'package:LaQuete/models/booking_models.dart';
import 'package:LaQuete/component/loading.dart';
import 'package:url_launcher/url_launcher.dart';
import '../component/app_background.dart';
import '../component/page_header.dart';
import '../features/pa_translator/pa_translator_screen.dart';
import '../features/sightings/sightings_screen.dart';
import '../features/trip_talk/trip_talk_screen.dart';
import '../localization/app_language_controller.dart';
import '../client/faq_screen.dart';
import 'guide_trip_state.dart';

HttpClient httpClient = HttpClient();

class GuideItineraryScreen extends StatefulWidget {
  final String bookingId;

  GuideItineraryScreen({Key? key, required this.bookingId}) : super(key: key);

  @override
  _GuideItineraryScreenState createState() => _GuideItineraryScreenState();
}

class _GuideItineraryScreenState extends State<GuideItineraryScreen> {
  BookingDetails? bookingDetails;
  bool isLoading = true;
  bool isUpdating = false;
  Map<int, bool> expandedItems = {};
  Timer? _refreshTimer;
  // When the screen last had a good answer from the server (or from the phone's
  // saved copy, in which case that copy's own time), and whether the most recent
  // attempt failed. Without these a dead connection looked exactly like a quiet
  // one: the poll swallowed its errors and the data just went quietly old.
  DateTime? _lastSynced;
  bool _syncFailing = false;
  bool _fromSavedCopy = false;
  bool _didFocusCurrentLeg = false;
  // The guide's updates that have not reached the server yet, kept on the phone
  // so they survive the app being closed, and sent when there is signal again.
  List<PendingProgress> _pending = [];
  bool _flushing = false;
  final ScrollController _scroll = ScrollController();
  final GlobalKey _currentLegKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _startUp();
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      // Skipped while the guide's own update is in flight - refreshing
      // mid-write shows them the state from before their change.
      if (mounted && !isUpdating) {
        _loadBookingDetails(background: true);
      }
      // The "updated ... ago" wording moves on even when nothing changed.
      if (mounted) setState(() {});
    });
  }

  Future<void> _startUp() async {
    final waiting = await GuideProgressQueue.load(widget.bookingId);
    if (mounted) setState(() => _pending = waiting);
    await _loadBookingDetails();
  }

  /// The booking with the guide's own waiting updates applied, so a leg they
  /// marked with no signal shows as marked rather than snapping back.
  BookingDetails _withWaiting(BookingDetails details) => _pending.isEmpty
      ? details
      : details.withItinerary(withPendingProgress(details.itinerary, _pending));

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Loads the booking.
  ///
  /// [background] is what the poll passes. A background refresh must not touch
  /// [isLoading]: flipping it swapped the whole screen for a spinner every 20
  /// seconds, throwing away the scroll position and every itinerary item the
  /// guide had expanded, mid-task. It must not raise a snackbar either, or a
  /// patch of bad signal becomes an error message every 20 seconds. It replaces
  /// the data and nothing else.
  Future<void> _loadBookingDetails({bool background = false}) async {
    if (!background) setState(() => isLoading = true);

    String? failure;
    try {
      String param = "rid=" + jsonEncode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "get_booking_details",
        "imei": Globals.deviceid,
        "reservationid": widget.bookingId,
      });

      Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded"};
      String response = await httpClient.postPage(Globals.server + "get_tourism.php", param, headers);

      if (response != "") {
        Map<String, dynamic> httpResponse = jsonDecode(response);
        if (httpResponse["status"] == "Ok") {
          final data = httpResponse["data"];
          final details = BookingDetails.fromArray(data);
          if (mounted) {
            setState(() {
              bookingDetails = _withWaiting(details);
              _lastSynced = DateTime.now();
              _syncFailing = false;
              _fromSavedCopy = false;
            });
            _focusCurrentLegOnce();
            // Signal is back: send what was made while it was gone.
            if (_pending.isNotEmpty) _flushPending();
          }
          GuideTripCache.save(widget.bookingId, List<dynamic>.from(data as List));
        } else {
          failure = httpResponse["statusMessage"] ?? "Failed to load booking";
        }
      } else {
        failure = "No response from the server";
      }
    } catch (e) {
      failure = "Error: $e";
    }

    if (failure != null && mounted) {
      // Nothing on screen yet: the phone's last good copy is far better than
      // an empty page - a guide out of signal still needs their itinerary.
      CachedTrip? saved;
      if (bookingDetails == null) saved = await GuideTripCache.load(widget.bookingId);
      if (!mounted) return;
      if (saved != null) {
        final copy = saved;
        setState(() {
          bookingDetails = _withWaiting(BookingDetails.fromArray(copy.data));
          _lastSynced = copy.savedAt;
          _fromSavedCopy = true;
          _syncFailing = true;
        });
        _focusCurrentLegOnce();
      } else {
        setState(() => _syncFailing = true);
        // The banner already says so for a background poll; a guide who asked
        // for the screen and got nothing needs to be told why.
        if (!background) _showError(failure);
      }
    }

    if (!background && mounted) setState(() => isLoading = false);
  }

  /// Opens the leg the guide is on and brings it into view, once, the first time
  /// there is an itinerary to show. Doing it on every refresh would fight the
  /// guide's own scrolling and collapse what they had opened.
  void _focusCurrentLegOnce() {
    if (_didFocusCurrentLeg || bookingDetails == null) return;
    final leg = currentLeg(bookingDetails!.itinerary);
    if (leg == null) return;
    _didFocusCurrentLeg = true;
    setState(() => expandedItems[leg.index] = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentLeg());
  }

  void _scrollToCurrentLeg() {
    final target = _currentLegKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      alignment: 0.1,
    );
  }

  Widget _buildSyncBanner() {
    final freshness = syncFreshness(_lastSynced, failing: _syncFailing);
    if (freshness == SyncFreshness.live && _pending.isEmpty) return const SizedBox.shrink();
    final t = AppLanguageController.instance.translateDerivedText;
    final offline = freshness == SyncFreshness.offline || freshness == SyncFreshness.live;
    final ageText = t(syncAgeText(_lastSynced));
    final waitingText = _pending.isEmpty
        ? ''
        : '${_pending.length} ${t(_pending.length == 1 ? 'update waiting to send' : 'updates waiting to send')} · ';
    final color = offline ? const Color(0xFFB45309) : const Color(0xFF8A6D00);
    // Below the transparent app bar this page extends under, so it is not hidden.
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + kToolbarHeight),
      child: Container(
      width: double.infinity,
      color: offline ? const Color(0xFFFFF1E0) : const Color(0xFFFFF8DC),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        Icon(offline ? Icons.cloud_off_rounded : Icons.schedule_rounded, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            freshness == SyncFreshness.live
                ? '$waitingText${t('Will be sent as soon as there is signal')}'
                : offline
                    ? '$waitingText${_fromSavedCopy ? t('Offline - showing your saved copy') : t('No connection')} · ${t('last updated')} $ageText'
                    : '$waitingText${t('Not updated for a while')} · ${t('last updated')} $ageText',
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: () {
            _loadBookingDetails(background: true);
            _flushPending();
          },
          child: Text(t('Retry'), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ),
      ]),
      ),
    );
  }

  /// Where the guide is in the day, at the top of the page: the leg in
  /// progress (NOW), or the first one not yet done (NEXT).
  Widget _buildCurrentLegBanner() {
    final leg = currentLeg(bookingDetails!.itinerary);
    if (leg == null) return const SizedBox.shrink();
    final item = bookingDetails!.itinerary[leg.index];
    final t = AppLanguageController.instance.translateDerivedText;
    final color = leg.isNow ? Colors.blue : Colors.amber.shade800;
    final time = item.travelStartTime.trim().isNotEmpty
        ? item.travelStartTime.trim()
        : item.destinationStartTime.trim();
    return InkWell(
      onTap: () {
        setState(() => expandedItems[leg.index] = true);
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentLeg());
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Row(children: [
          Icon(leg.isNow ? Icons.directions_car_filled_rounded : Icons.flag_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                leg.isNow ? t('NOW') : t('NEXT'),
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.6),
              ),
              Text(
                'Day ${item.day}: ${item.destination}${time.isEmpty ? '' : '  ·  $time'}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ]),
          ),
          Icon(Icons.keyboard_arrow_down_rounded, color: color),
        ]),
      ),
    );
  }

  /// One update to the server. "sent" when it was recorded (or already had been),
  /// "refused" when the server understood and said no (it will never work, so it
  /// is not worth keeping), "unreachable" when it could not be delivered at all.
  Future<({String result, String message})> _sendProgress(PendingProgress e) async {
    try {
      String param = "rid=" + jsonEncode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "update_itinerary_progress",
        "imei": Globals.deviceid,
        "reservationid": widget.bookingId,
        // destination_id identifies the stop uniquely; destination_index
        // restarts each day and cannot address a stop on its own.
        "destination_id": e.destinationId,
        "destination_index": e.destinationIndex,
        "status": e.status,
        "notes": e.notes,
        // When the guide actually did it, in seconds since 1970 - an update sent
        // an hour later must not read as done an hour later, and a number cannot
        // be read in the wrong time zone.
        "occurred_at": progressEpoch(e.occurredAt),
      });

      Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded"};
      String response = await httpClient.postPage(Globals.server + "get_tourism.php", param, headers);
      if (response == "") return (result: 'unreachable', message: '');

      Map<String, dynamic> httpResponse = jsonDecode(response);
      if (httpResponse["status"] == "Ok") return (result: 'sent', message: '');
      // The http client answers a dead connection with an envelope of its own
      // rather than an error: that is "could not be delivered", not a refusal.
      if (httpResponse["res"] == "network" ||
          httpResponse["status"] == "Network Error" ||
          httpResponse["status"] == "System Error") {
        return (result: 'unreachable', message: '');
      }
      return (result: 'refused', message: (httpResponse["statusMessage"] ?? "Failed to update").toString());
    } catch (err) {
      appLog("Error updating progress: $err");
      return (result: 'unreachable', message: '');
    }
  }

  Future<void> _updateProgress(String destinationId, int destinationIndex, String status, String notes) async {
    setState(() => isUpdating = true);
    final t = AppLanguageController.instance.translateDerivedText;
    final entry = PendingProgress.now(
      destinationId: destinationId,
      destinationIndex: destinationIndex,
      status: status,
      notes: notes,
    );

    final sent = await _sendProgress(entry);
    if (!mounted) return;

    if (sent.result == 'sent') {
      _showSuccess("Itinerary updated: $status");
      await Future.delayed(Duration(seconds: 1));
      // Background: the guide has just marked a stop and is still
      // looking at it. A foreground reload swapped that for a
      // spinner and collapsed every leg they had open.
      if (mounted) _loadBookingDetails(background: true);
    } else if (sent.result == 'refused') {
      _showError(sent.message);
    } else {
      // No signal: keep it, show it as done, and send it when there is.
      final waiting = await GuideProgressQueue.add(widget.bookingId, entry);
      if (!mounted) return;
      setState(() {
        _pending = waiting;
        if (bookingDetails != null) {
          bookingDetails = bookingDetails!.withItinerary(
              withPendingProgress(bookingDetails!.itinerary, [entry]));
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(t('Saved on this phone - it will be sent when you have signal.')),
        backgroundColor: const Color(0xFFB45309),
      ));
    }

    if (mounted) setState(() => isUpdating = false);
  }

  /// Sends what is waiting, oldest first, and stops at the first one that cannot
  /// be delivered so the order the guide worked in is the order the server hears.
  Future<void> _flushPending() async {
    if (_flushing || _pending.isEmpty) return;
    _flushing = true;
    var sentAny = false;
    try {
      for (final entry in List<PendingProgress>.from(_pending)) {
        final sent = await _sendProgress(entry);
        if (sent.result == 'unreachable') break;
        // Sent, or refused for good (the booking is no longer under way, the stop
        // is gone): either way it is finished with.
        if (sent.result == 'refused') appLog('Dropped a queued update: ${sent.message}');
        final waiting = await GuideProgressQueue.remove(widget.bookingId, entry.id);
        sentAny = true;
        if (mounted) setState(() => _pending = waiting);
      }
    } finally {
      _flushing = false;
    }
    if (sentAny && mounted) {
      final t = AppLanguageController.instance.translateDerivedText;
      if (_pending.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(t('Your saved updates have been sent.')),
          backgroundColor: Colors.green,
        ));
      }
      _loadBookingDetails(background: true);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  /// Reaches the traveller who made the booking. A guide at a pickup point
  /// with a list of names and no number cannot do their job.
  Future<void> _contactLead(String raw, {bool sms = false}) async {
    final value = raw.trim();
    if (value.isEmpty) {
      _showError(AppLanguageController.instance
          .translateDerivedText('No phone number available'));
      return;
    }
    final uri = Uri.parse((sms ? 'sms:' : 'tel:') + value);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      _showError('Cannot open: $e');
    }
  }

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  /// The two things a guide reaches for while a trip is running.
  ///
  /// Both are in the home screen's app bar as well, but this is the page they
  /// actually sit on during a drive — and the announcement binds to *this*
  /// booking rather than whichever one the home screen decided was active.
  Widget _fieldTools() {
    final appLanguage = AppLanguageController.instance;

    Widget tool({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) =>
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Icon(icon, color: Globals.swatchColor),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          tool(
            icon: Icons.campaign_rounded,
            label: appLanguage.translateDerivedText('Announce to the van'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (context) =>
                  PaTranslatorScreen(reservationId: widget.bookingId),
            )),
          ),
          const SizedBox(width: 10),
          tool(
            icon: Icons.visibility_outlined,
            label: appLanguage.translateDerivedText('Sightings today'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (context) => const SightingsScreen(),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusButton(String destinationId, int destinationIndex, String currentStatus) {
    final appLanguage = AppLanguageController.instance;
    bool isInProgress = currentStatus == 'in_progress';
    bool isDone = currentStatus == 'done';

    return Row(
      children: [
        if (!isDone)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: isUpdating
                  ? null
                  : () => _showNotesDialog(destinationId, destinationIndex, 'in_progress'),
              icon: Icon(Icons.play_arrow),
              label: Text(isInProgress ? appLanguage.tr('in_progress') : appLanguage.tr('start')),
              style: ElevatedButton.styleFrom(
                // Same colour the traveller sees for a leg in progress.
                backgroundColor: itineraryProgressColor('in_progress'),
                disabledBackgroundColor: Colors.grey.shade400,
              ),
            ),
          ),
        if (!isDone) SizedBox(width: 8),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: isUpdating
                ? null
                : () => _showNotesDialog(destinationId, destinationIndex, 'done'),
            icon: Icon(Icons.check_circle),
            label: Text(isDone ? appLanguage.tr('completed_status') : appLanguage.tr('complete')),
            style: ElevatedButton.styleFrom(
              backgroundColor: itineraryProgressColor('done'),
              disabledBackgroundColor: Colors.grey.shade400,
            ),
          ),
        ),
      ],
    );
  }

  void _showNotesDialog(String destinationId, int destinationIndex, String status) {
    final appLanguage = AppLanguageController.instance;
    TextEditingController notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(status == 'in_progress' ? appLanguage.tr('mark_as_in_progress') : appLanguage.tr('mark_as_complete')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              appLanguage.tr('add_optional_notes'),
              style: TextStyle(fontSize: 12),
            ),
            SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: appLanguage.tr('enter_notes'),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(appLanguage.tr('cancel')),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _updateProgress(destinationId, destinationIndex, status, notesController.text);
            },
            child: Text(appLanguage.tr('update')),
          ),
        ],
      ),
    );
  }

  bool _isArrivalHandover(BookingItineraryItem item) =>
      item.destinationType.trim().toLowerCase() == 'arrival';

  bool _isDepartureHandover(BookingItineraryItem item) =>
      item.destinationType.trim().toLowerCase() == 'departure';

  // A "Travel to X" leg's own card would read as a near-duplicate of the
  // stop it leads to (same day, same name) - shown folded into that stop's
  // card instead (see _travelLegFor) whenever that stop is actually in this
  // itinerary. One still missing its stop (a broken link) keeps its own
  // card rather than silently disappearing.
  bool _isMergedTravelLeg(BookingItineraryItem item) {
    if (item.autoKind != 'travel' || item.travelForId.trim().isEmpty) {
      return false;
    }
    return bookingDetails!.itinerary.any((i) => i.id == item.travelForId);
  }

  // The travel leg folded into this stop's card, if it has one - its own
  // progress (started/completed) is tracked separately from the stop's.
  BookingItineraryItem? _travelLegFor(BookingItineraryItem stop) {
    for (final i in bookingDetails!.itinerary) {
      if (i.autoKind == 'travel' && i.travelForId == stop.id) return i;
    }
    return null;
  }

  // The backend already resolves the vehicle/driver assigned to this leg
  // (BookingItineraryItem.vehicleName/driverName) - without this, a guide
  // sees a bare "Arrival"/"Departure" label with no way to tell which
  // vehicle or driver is actually on the handover.
  String _handoverMessage(BookingItineraryItem item) {
    final time = item.travelStartTime.trim().isNotEmpty
        ? item.travelStartTime.trim()
        : item.destinationStartTime.trim();
    final parts = <String>[
      if (time.isNotEmpty) time,
      if (item.destination.trim().isNotEmpty) item.destination.trim(),
      if ((item.vehicleName ?? '').trim().isNotEmpty) item.vehicleName!.trim(),
      if ((item.driverName ?? '').trim().isNotEmpty) item.driverName!.trim(),
    ];
    return parts.isEmpty ? '' : '  ·  ${parts.join('  ·  ')}';
  }

  Widget _buildVirtualItineraryMarker({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 9),
        Expanded(child: Text.rich(TextSpan(children: [
          TextSpan(text: title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
          TextSpan(text: message, style: TextStyle(color: color, fontSize: 12)),
        ]))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppBackground.ground,
      // Transparent over the banner, which carries the title instead.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      // Only while there is nothing to show. Once the booking has
      // loaded, a reload leaves the itinerary on screen rather than
      // swapping it for a spinner and collapsing every open leg.
      body: isLoading && bookingDetails == null
          ? Center(child: LoadingAnimation(30))
          : (bookingDetails == null
              ? Center(
                      child: Text(AppLanguageController.instance
                          .translateDerivedText('Could not load the booking.')))
              // The banner is held above the scrolling page: scrolled away with the
              // rest it hid the very thing a guide with no signal needs to see -
              // that their update is waiting, and the Retry beside it.
              : Column(children: [
                  _buildSyncBanner(),
                  Expanded(child: SingleChildScrollView(
                  controller: _scroll,
                  // The refresh button floats over the bottom of this page,
                  // so without clearance the last leg sits underneath it and
                  // reads as cut off. 56 is the button, 16 its margin, and the
                  // view padding is the gesture bar on phones that have one.
                  padding: EdgeInsets.only(
                    bottom: 56 +
                        kFloatingActionButtonMargin +
                        24 +
                        MediaQuery.of(context).padding.bottom,
                  ),
                  child: Column(
                    children: [
                      PageHeader(
                        title: AppLanguageController.instance
                            .translateDerivedText('Itinerary'),
                        subtitle: bookingDetails?.packageName ?? '',
                        height: 165,
                      ),
                      _fieldTools(),
                      // Booking Header
                      Container(
                        color: Globals.swatchColor.withOpacity(0.1),
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bookingDetails!.packageName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              "Booking ID: ${bookingDetails!.bookingId}",
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            SizedBox(height: 8),
                            Text(
                              "${bookingDetails!.startDate} to ${bookingDetails!.endDate}",
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),

                      // The assigned vehicle's own capacity, computed
                      // server-side, but nothing previously compared it to
                      // the party size - an overbooked vehicle went
                      // unflagged until someone counted heads at the gate.
                      if (bookingDetails!.vehicleCapacity != null &&
                          bookingDetails!.touristManifest.length >
                              bookingDetails!.vehicleCapacity!)
                        _buildVirtualItineraryMarker(
                          title: 'Vehicle capacity exceeded',
                          message:
                              '  ·  ${bookingDetails!.touristManifest.length} '
                              '${AppLanguageController.instance.translateDerivedText('travellers vs a')} '
                              '${bookingDetails!.vehicleCapacity} '
                              '${AppLanguageController.instance.translateDerivedText('seat vehicle')}'
                              '${bookingDetails!.vehicleName.trim().isEmpty ? '' : ' (${bookingDetails!.vehicleName})'}',
                          icon: Icons.warning_amber_rounded,
                          color: const Color(0xFFC0392B),
                          background: const Color(0xFFFDECEA),
                        ),

                      // Tourist List
                      if (bookingDetails!.touristManifest.isNotEmpty)
                        // Who to ring, and the paperwork for the day.
                        if (bookingDetails!.leadPhone.trim().isNotEmpty ||
                            bookingDetails!.leadName.trim().isNotEmpty)
                          _sectionCard(
                            title: AppLanguageController.instance.translateDerivedText('Lead traveller'),
                            children: [
                          Card(
                            child: ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.person_rounded, size: 20)),
                              title: Text(bookingDetails!.leadName.trim().isEmpty
                                  ? AppLanguageController.instance.translateDerivedText('Traveller')
                                  : bookingDetails!.leadName),
                              subtitle: Text(
                                [bookingDetails!.leadPhone, bookingDetails!.leadEmail]
                                    .where((v) => v.trim().isNotEmpty).join('  ·  '),
                                style: const TextStyle(fontSize: 12),
                              ),
                              // Translated talk instead of a phone call and an SMS: the guide and
                              // the traveller frequently do not share a language, and neither a
                              // call nor a text helps with that. The screen itself says when it
                              // is closed.
                              trailing: IconButton(
                                tooltip: AppLanguageController.instance
                                    .translateDerivedText('Talk to traveller'),
                                icon: Icon(Icons.record_voice_over_rounded,
                                    color: Globals.swatchColor),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (context) => TripTalkScreen(
                                    reservationId: widget.bookingId,
                                    counterpartLabel: AppLanguageController.instance
                                        .translateDerivedText('traveller'),
                                  ),
                                )),
                              ),
                            ),
                          ),
                            ],
                          ),

                        // Who to ring if something happens out there.
                        if (bookingDetails!.nextOfKin.isNotEmpty &&
                            '${bookingDetails!.nextOfKin[0]}'.trim().isNotEmpty)
                          _sectionCard(
                            title: AppLanguageController.instance.translateDerivedText('Emergency contact'),
                            children: [
                          Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFFDECEA),
                                child: Icon(Icons.emergency_rounded, size: 19, color: Color(0xFFC0392B)),
                              ),
                              title: Text('${bookingDetails!.nextOfKin[0]}'),
                              subtitle: Text(
                                [
                                  bookingDetails!.nextOfKin.length > 1 ? '${bookingDetails!.nextOfKin[1]}' : '',
                                  bookingDetails!.nextOfKin.length > 2 ? '${bookingDetails!.nextOfKin[2]}' : '',
                                ].where((v) => v.trim().isNotEmpty).join('  ·  '),
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.call_rounded, color: Color(0xFFC0392B)),
                                tooltip: AppLanguageController.instance.translateDerivedText('Call'),
                                onPressed: bookingDetails!.nextOfKin.length > 2
                                    ? () => _contactLead('${bookingDetails!.nextOfKin[2]}')
                                    : null,
                              ),
                            ),
                          ),
                            ],
                          ),

                        Container(
                          padding: EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${AppLanguageController.instance.translateDerivedText('Travellers')} (${bookingDetails!.touristManifest.length})",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 12),
                              ...bookingDetails!.touristManifest.asMap().entries.map((entry) {
                                int idx = entry.key;
                                dynamic tourist = entry.value;
                                return Card(
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      child: Text("${idx + 1}"),
                                    ),
                                    // The manifest writes 'names', not 'name', so every traveller
                                    // used to render as the literal word "Tourist".
                                    title: Text(
                                      "${tourist['names'] ?? tourist['name'] ?? 'Traveller'}".trim(),
                                    ),
                                    subtitle: Text(
                                      [
                                        "${tourist['nationality'] ?? ''}".trim(),
                                        "${tourist['agegroup'] ?? ''}".trim(),
                                        "${tourist['age'] ?? ''}".trim().isEmpty ? '' : "age ${tourist['age']}",
                                        "${tourist['passport'] ?? ''}".trim().isEmpty ? '' : "passport ${tourist['passport']}",
                                      ].where((v) => v.isNotEmpty).join('  ·  '),
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        ),

                      _buildCurrentLegBanner(),
                      // Itinerary Section
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Itinerary Progress",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 12),
                            ...bookingDetails!.itinerary.asMap().entries.map((entry) {
                              BookingItineraryItem item = entry.value;
                              if (_isMergedTravelLeg(item)) {
                                return const SizedBox.shrink();
                              }
                              bool isExpanded = expandedItems[entry.key] ?? false;
                              final current = currentLeg(bookingDetails!.itinerary);
                              final isCurrentLeg = current != null && current.index == entry.key;
                              final travelLeg = _travelLegFor(item);

                              return Column(
                                key: isCurrentLeg ? _currentLegKey : null,
                                children: [
                                  if (_isArrivalHandover(item))
                                    _buildVirtualItineraryMarker(
                                      title: 'Arrival',
                                      message: _handoverMessage(item),
                                      icon: Icons.flight_land_rounded,
                                      color: const Color(0xff155b82),
                                      background: const Color(0xffeaf5fb),
                                    ),
                                  GestureDetector(
                                onTap: () {
                                  setState(() {
                                    expandedItems[entry.key] = !isExpanded;
                                  });
                                },
                                child: Card(
                                  margin: EdgeInsets.only(bottom: 12),
                                  shape: isCurrentLeg
                                      ? RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(4),
                                          side: BorderSide(
                                            color: current.isNow ? Colors.blue : Colors.amber.shade800,
                                            width: 2,
                                          ),
                                        )
                                      : null,
                                  child: Column(
                                    children: [
                                      // Summary Row
                                      Container(
                                        padding: EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Globals.swatchColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(4),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    "Day ${item.day}: ${item.destination}",
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    item.destinationType,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isCurrentLeg)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 6),
                                                child: Text(
                                                  current.isNow
                                                      ? AppLanguageController.instance.translateDerivedText('NOW')
                                                      : AppLanguageController.instance.translateDerivedText('NEXT'),
                                                  style: TextStyle(
                                                    color: current.isNow ? Colors.blue : Colors.amber.shade800,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.6,
                                                  ),
                                                ),
                                              ),
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                              decoration: BoxDecoration(
                                                // Same colours the traveller sees for the same leg.
                                                color: itineraryProgressColor(item.progressStatus),
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                itineraryProgressLabel(item.progressStatus),
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Expanded Details
                                      if (isExpanded)
                                        Padding(
                                          padding: EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Divider(),
                                              SizedBox(height: 8),
                                              // Hidden when the leg has none -
                                              // a bare "Activities:" reads as
                                              // something failing to load.
                                              if (item.activities.trim().isNotEmpty) ...[
                                                Text(
                                                  "${AppLanguageController.instance.translateDerivedText('Activities')}: ${item.activities}",
                                                  style: const TextStyle(fontSize: 12),
                                                ),
                                                const SizedBox(height: 8),
                                              ],
                                              Text(
                                                "Travel: ${item.travelStartTime} - ${item.travelEndTime}",
                                                style: TextStyle(fontSize: 11, color: Colors.grey),
                                              ),
                                              Text(
                                                "Activity: ${item.destinationStartTime} - ${item.destinationEndTime}",
                                                style: TextStyle(fontSize: 11, color: Colors.grey),
                                              ),
                                              if (travelLeg != null) ...[
                                                const SizedBox(height: 10),
                                                const Divider(height: 1),
                                                const SizedBox(height: 10),
                                                Row(
                                                  children: [
                                                    Text(
                                                      AppLanguageController.instance.translateDerivedText('Depart'),
                                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: itineraryProgressColor(travelLeg.progressStatus),
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: Text(
                                                        itineraryProgressLabel(travelLeg.progressStatus),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (travelLeg.completedAt != null)
                                                  Padding(
                                                    padding: const EdgeInsets.only(top: 4),
                                                    child: Text(
                                                      "Completed: ${travelLeg.completedAt}",
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.green,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                const SizedBox(height: 8),
                                                _buildStatusButton(travelLeg.id, travelLeg.destinationIndex, travelLeg.progressStatus),
                                                const SizedBox(height: 10),
                                                const Divider(height: 1),
                                              ],
                                              if (item.completedAt != null)
                                                Padding(
                                                  padding: EdgeInsets.only(top: 8),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        "Completed: ${item.completedAt}",
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: Colors.green,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                      if (item.notes != null && item.notes!.isNotEmpty)
                                                        Padding(
                                                          padding: EdgeInsets.only(top: 4),
                                                          child: Text(
                                                            "Notes: ${item.notes}",
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontStyle: FontStyle.italic,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              SizedBox(height: 12),
                                                _buildStatusButton(item.id, item.destinationIndex, item.progressStatus),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                  ),
                                  if (_isDepartureHandover(item))
                                    _buildVirtualItineraryMarker(
                                      title: 'Departure',
                                      message: _handoverMessage(item),
                                      icon: Icons.flight_takeoff_rounded,
                                      color: const Color(0xff8b4a19),
                                      background: const Color(0xfffff3e7),
                                    ),
                                ],
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
                ])),
      floatingActionButton: FloatingActionButton(
        heroTag: "guide_itinerary_screen_1",
        onPressed: _loadBookingDetails,
        backgroundColor: Globals.swatchColor,
        child: Icon(Icons.refresh),
        tooltip: "Refresh itinerary",
      ),
    );
  }
}
