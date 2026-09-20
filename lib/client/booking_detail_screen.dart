import 'dart:async';
import '../log.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../features/trip_talk/trip_talk_screen.dart';
import 'package:LaQuete/config.dart';
import 'package:LaQuete/httpclient.dart';
import 'package:LaQuete/models/booking_models.dart';
import 'package:LaQuete/component/loading.dart';
import 'client_nav.dart';
import 'package:url_launcher/url_launcher.dart';
import '../payments/payment_paypal.dart';
import '../localization/app_language_controller.dart';
import '../localization/dynamic_translation_cache.dart';
import 'complaints_screen.dart';

HttpClient httpClient = HttpClient();

class BookingDetailScreen extends StatefulWidget {
  final String bookingId;

  BookingDetailScreen({Key? key, required this.bookingId}) : super(key: key);

  @override
  _BookingDetailScreenState createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  BookingDetails? bookingDetails;
  List<_BookingInvoice> bookingInvoices = [];
  _BookingReview? bookingReview;
  bool isLoading = true;
  bool isLoadingInvoices = false;
  bool isLoadingReview = false;
  bool isLoadingActionRequests = false;
  bool isSavingReview = false;
  bool isSubmittingActionRequest = false;
  bool isUpdatingProgress = false;
  bool _showTopBar = true;
  Timer? _refreshTimer;
  final TextEditingController _reviewController = TextEditingController();
  int _reviewRating = 0;
  List<_BookingActionRequest> bookingActionRequests = [];

  @override
  void initState() {
    super.initState();
    _loadBookingDetails();
    _refreshTimer = Timer.periodic(Duration(seconds: 20), (_) {
      if (mounted) {
        _refreshProgressOnly();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadBookingDetails() async {
    setState(() => isLoading = true);

    try {
      String param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "get_booking_details",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
          });

      Map<String, String> headers = {
        "Content-Type": "application/x-www-form-urlencoded"
      };
      String response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);

      if (response != "") {
        Map<String, dynamic> httpResponse = jsonDecode(response);
        if (httpResponse["status"] == "Ok") {
          setState(() {
            bookingDetails = BookingDetails.fromArray(httpResponse["data"]);
          });
          // Three independent round trips. They each need the booking, but not
          // one another, and awaiting them in series cost the sum of three
          // latencies - about 2.2s of the measured 11s open on a live server.
          // Issued together they cost the slowest one.
          await Future.wait([
            _loadBookingInvoices(),
            _loadBookingReview(),
            _loadBookingActionRequests(),
          ]);
          _warmItineraryTranslations();
          // Not awaited: the page is already usable, and a slow sightings
          // call should not hold up the booking behind it.
          _loadNearbySightings();
        } else {
          _showError(httpResponse["statusMessage"] ?? "Failed to load booking");
        }
      }
    } catch (e) {
      appLog("Error loading booking details: $e");
      _showError("Error: $e");
    }

    setState(() => isLoading = false);
  }

  Future<void> _loadBookingInvoices() async {
    setState(() => isLoadingInvoices = true);

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final candidateIds = <String>{widget.bookingId};
      if (bookingDetails != null) {
        candidateIds.add(bookingDetails!.bookingId);
        if (bookingDetails!.packageId.isNotEmpty) {
          candidateIds.add(bookingDetails!.packageId);
        }
      }

      final invoices = <_BookingInvoice>[];
      for (final reservationId in candidateIds) {
        final param = "rid=" +
            jsonEncode({
              "HTTP_USER_AGENT": "ANDROID",
              "act": "get_tourism",
              "do": "load_reservation_invoice",
              "imei": Globals.deviceid,
              "reservationid": reservationId,
            });

        final response = await httpClient.postPage(
            Globals.server + "get_tourism.php", param, headers);

        if (response == "") {
          continue;
        }

        final httpResponse = jsonDecode(response);
        if (httpResponse["status"] != "Ok" || httpResponse["data"] == null) {
          continue;
        }

        for (final row in List.from(httpResponse["data"])) {
          invoices.add(_BookingInvoice.fromArray(List.from(row)));
        }
      }

      if (mounted) {
        setState(() {
          bookingInvoices = invoices;
        });
      }
    } catch (e) {
      appLog("Error loading booking invoices: $e");
    }

    if (mounted) {
      setState(() => isLoadingInvoices = false);
    }
  }

  /// Itinerary text is written per booking in the portal, so it is free text
  /// the phrase map cannot cover. Translate it in the background and rebuild
  /// when the results land.
  void _warmItineraryTranslations() {
    final details = bookingDetails;
    if (details == null) {
      return;
    }
    final phrases = <String>{details.packageName};
    for (final item in details.itinerary) {
      phrases.add(item.dayDescription);
      phrases.add(item.destination);
      phrases.add(item.activities);
    }
    DynamicTranslationCache.instance.warm(phrases).then((changed) {
      if (changed && mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _loadBookingReview() async {
    setState(() => isLoadingReview = true);

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "load_booking_review",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
          });

      final response = await httpClient.postPage(
        Globals.server + "get_tourism.php",
        param,
        headers,
      );

      if (response != "") {
        final httpResponse = jsonDecode(response);
        if (httpResponse["status"] == "Ok" && httpResponse["data"] != null) {
          final data = List.from(httpResponse["data"]);
          if (data.isNotEmpty && data.first is List) {
            final review = _BookingReview.fromArray(List.from(data.first));
            if (mounted) {
              setState(() {
                bookingReview = review;
                _reviewRating = review.rating;
                _reviewController.text = review.feedback;
              });
            }
          }
        }
      }
    } catch (e) {
      appLog("Error loading booking review: $e");
    }

    if (mounted) {
      setState(() => isLoadingReview = false);
    }
  }

  Future<void> _loadBookingActionRequests() async {
    setState(() => isLoadingActionRequests = true);

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "load_booking_action_requests",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
          });

      final response = await httpClient.postPage(
        Globals.server + "get_tourism.php",
        param,
        headers,
      );

      if (response != "") {
        final httpResponse = jsonDecode(response);
        if (httpResponse["status"] == "Ok" && httpResponse["data"] != null) {
          final rows = List.from(httpResponse["data"]);
          if (mounted) {
            setState(() {
              bookingActionRequests = rows
                  .where((row) => row is List)
                  .map((row) => _BookingActionRequest.fromArray(List.from(row)))
                  .toList();
            });
          }
        }
      }
    } catch (e) {
      appLog("Error loading booking action requests: $e");
    }

    if (mounted) {
      setState(() => isLoadingActionRequests = false);
    }
  }

  Future<void> _saveBookingReview() async {
    if (bookingDetails == null) {
      return;
    }
    if (_reviewRating < 1) {
      _showError("Please select a rating");
      return;
    }

    setState(() => isSavingReview = true);

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "save_booking_review",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
            "rating": _reviewRating,
            "feedback": _reviewController.text.trim(),
          });

      final response = await httpClient.postPage(
        Globals.server + "get_tourism.php",
        param,
        headers,
      );

      if (response == "") {
        _showError("Unable to save review");
        return;
      }

      final httpResponse = jsonDecode(response);
      if (httpResponse["status"] == "Ok") {
        await _loadBookingReview();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Review saved")),
          );
        }
      } else {
        _showError(httpResponse["statusMessage"] ?? "Unable to save review");
      }
    } catch (e) {
      appLog("Error saving booking review: $e");
      _showError("Unable to save review");
    }

    if (mounted) {
      setState(() => isSavingReview = false);
    }
  }

  String _bookingActionTypeLabel(String requestType) {
    final appLanguage = AppLanguageController.instance;
    switch (requestType.toLowerCase()) {
      case 'cancel':
        return appLanguage.tr('cancellation');
      case 'reschedule':
        return appLanguage.tr('reschedule');
      case 'change':
        return appLanguage.tr('change_request');
      default:
        return requestType;
    }
  }

  String _screenLabel(String key, String fallback) {
    final appLanguage = AppLanguageController.instance;
    final translated = appLanguage.tr(key);
    return translated == key ? fallback : translated;
  }

  String _bookingActionStatusLabel(String status) {
    final appLanguage = AppLanguageController.instance;
    switch (status.toLowerCase()) {
      case 'approved':
        return appLanguage.tr('approved');
      case 'rejected':
        return appLanguage.tr('rejected');
      case 'done':
        return appLanguage.tr('resolved');
      default:
        return appLanguage.tr('pending');
    }
  }

  Color _bookingActionStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'done':
        return Colors.blueGrey;
      default:
        return Colors.amber;
    }
  }

  String _formatDateValue(DateTime date) {
    return date.toIso8601String().split('T').first;
  }

  Future<void> _submitBookingActionRequest({
    required String requestType,
    String? startDate,
    String? endDate,
    required String notes,
  }) async {
    if (bookingDetails == null) {
      return;
    }

    final normalizedStatus = normalizeBookingStatus(bookingDetails!.bookingStatus);
    if (normalizedStatus == 'completed' || normalizedStatus == 'cancelled') {
      _showError("This booking can no longer be changed");
      return;
    }

    if (requestType == 'reschedule' && (startDate == null || startDate.isEmpty)) {
      _showError("Please select a new start date");
      return;
    }

    setState(() => isSubmittingActionRequest = true);

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "submit_booking_action_request",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
            "request_type": requestType,
            "requested_start_date": startDate ?? "",
            "requested_end_date": endDate ?? "",
            "request_notes": notes,
          });

      final response = await httpClient.postPage(
        Globals.server + "get_tourism.php",
        param,
        headers,
      );

      if (response == "") {
        _showError("Unable to submit request");
        return;
      }

      final httpResponse = jsonDecode(response);
      if (httpResponse["status"] == "Ok") {
        await _loadBookingActionRequests();
        if (mounted) {
          Navigator.of(context).pop();
        }
        _showError(httpResponse["statusMessage"] ?? "Request submitted");
      } else {
        _showError(httpResponse["statusMessage"] ?? "Request failed");
      }
    } catch (e) {
      appLog("Error submitting booking action request: $e");
      _showError("Error: $e");
    }

    if (mounted) {
      setState(() => isSubmittingActionRequest = false);
    }
  }

  Future<void> _openBookingActionDialog(String requestType) async {
    if (bookingDetails == null) {
      return;
    }

    final normalizedStatus = normalizeBookingStatus(bookingDetails!.bookingStatus);
    if (normalizedStatus == 'completed' || normalizedStatus == 'cancelled') {
      _showError("This booking can no longer be changed");
      return;
    }

    final notesController = TextEditingController();
    DateTime? selectedStart;
    DateTime? selectedEnd;

    await showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickStartDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedStart ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 1)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setDialogState(() {
                  selectedStart = picked;
                  if (selectedEnd == null || selectedEnd!.isBefore(picked)) {
                    selectedEnd = picked;
                  }
                });
              }
            }

            Future<void> pickEndDate() async {
              final baseDate = selectedStart ?? DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedEnd ?? baseDate,
                firstDate: baseDate,
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setDialogState(() {
                  selectedEnd = picked;
                });
              }
            }

            return AlertDialog(
              title: Text("${_bookingActionTypeLabel(requestType)} request"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      requestType == 'cancel'
                          ? "Tell us why you need to cancel this booking."
                          : requestType == 'reschedule'
                              ? "Choose your preferred new travel dates."
                              : "Tell us what should be changed in this booking.",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    if (requestType == 'reschedule') ...[
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text("New start date"),
                        subtitle: Text(
                          selectedStart == null ? "Select a date" : _formatDateValue(selectedStart!),
                        ),
                        trailing: const Icon(Icons.date_range_rounded),
                        onTap: pickStartDate,
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text("New end date"),
                        subtitle: Text(
                          selectedEnd == null ? "Select a date" : _formatDateValue(selectedEnd!),
                        ),
                        trailing: const Icon(Icons.event_available_rounded),
                        onTap: pickEndDate,
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: requestType == 'cancel'
                            ? "Reason for cancellation"
                            : requestType == 'reschedule'
                                ? "Reason for rescheduling"
                                : "Describe the changes you need",
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Globals.swatchColor),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text("Close"),
                ),
                ElevatedButton(
                  onPressed: isSubmittingActionRequest
                      ? null
                      : () {
                          _submitBookingActionRequest(
                            requestType: requestType,
                            startDate: selectedStart == null ? null : _formatDateValue(selectedStart!),
                            endDate: selectedEnd == null ? null : _formatDateValue(selectedEnd!),
                            notes: notesController.text.trim(),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    foregroundColor: Colors.white,
                  ),
                  child: isSubmittingActionRequest
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text("Submit"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _refreshProgressOnly() async {
    if (bookingDetails == null) {
      await _loadBookingDetails();
      return;
    }

    try {
      String param = "rid=" +
          jsonEncode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "get_itinerary_progress",
            "imei": Globals.deviceid,
            "reservationid": widget.bookingId,
          });

      Map<String, String> headers = {
        "Content-Type": "application/x-www-form-urlencoded"
      };
      String response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);

      if (response == "") {
        return;
      }

      Map<String, dynamic> httpResponse = jsonDecode(response);
      if (httpResponse["status"] != "Ok" || httpResponse["data"] == null) {
        return;
      }

      Map<int, List<dynamic>> progressByIndex = {};
      for (final row in httpResponse["data"]) {
        final index = int.tryParse(row[0].toString()) ?? 0;
        progressByIndex[index] = row;
      }

      final refreshedItinerary = bookingDetails!.itinerary.map((item) {
        final progress = progressByIndex[item.destinationIndex];
        if (progress == null) {
          return item;
        }

        return item.copyWith(
          progressStatus: progress[1].toString(),
          startedAt: progress[2]?.toString(),
          completedAt: progress[3]?.toString(),
          notes: progress[4]?.toString(),
        );
      }).toList();

      if (mounted) {
        setState(() {
          bookingDetails = BookingDetails(
            bookingId: bookingDetails!.bookingId,
            packageId: bookingDetails!.packageId,
            packageName: bookingDetails!.packageName,
            startDate: bookingDetails!.startDate,
            endDate: bookingDetails!.endDate,
            bookingStatus: bookingDetails!.bookingStatus,
            paymentDepositConfirmed: bookingDetails!.paymentDepositConfirmed,
            touristManifest: bookingDetails!.touristManifest,
            itinerary: refreshedItinerary,
            tickets: bookingDetails!.tickets,
            amountDue: bookingDetails!.amountDue,
            hostId: bookingDetails!.hostId,
            hostName: bookingDetails!.hostName,
            hostMobile: bookingDetails!.hostMobile,
            hostPhoto: bookingDetails!.hostPhoto,
            driverId: bookingDetails!.driverId,
            driverName: bookingDetails!.driverName,
            driverMobile: bookingDetails!.driverMobile,
            driverPhoto: bookingDetails!.driverPhoto,
            vehicleId: bookingDetails!.vehicleId,
            vehicleName: bookingDetails!.vehicleName,
            vehicleRegno: bookingDetails!.vehicleRegno,
            vehiclePhotos: bookingDetails!.vehiclePhotos,
          );
        });
      }
    } catch (e) {
      appLog("Error refreshing itinerary progress: $e");
    }
  }

  Future<void> _refreshBookingDetails() async {
    await _loadBookingDetails();
  }

  Future<void> _openTicket(String filePath) async {
    String fullUrl = Globals.server + filePath;
    if (filePath.startsWith('http://') || filePath.startsWith('https://')) {
      fullUrl = filePath;
    } else if (filePath.startsWith('settings/')) {
      fullUrl = Globals.server.replaceAll('/appi/', '/') + filePath;
    }
    try {
      await launchUrl(Uri.parse(fullUrl), mode: LaunchMode.externalApplication);
    } catch (e) {
      _showError("Cannot open ticket: $e");
    }
  }

  Future<void> _openItineraryTicket(String filePath) async {
    await _openTicket(filePath);
  }

  String _buildFlightDetailsText(BookingItineraryItem item) {
    final appLanguage = AppLanguageController.instance;
    final parts = <String>[];
    final dayDescription = item.dayDescription.trim();
    final destination = item.destination.trim();
    final travelStart = item.travelStartTime.trim();
    final travelEnd = item.travelEndTime.trim();

    if (dayDescription.isNotEmpty) {
      parts.add(dayDescription);
    }
    if (destination.isNotEmpty) {
      parts.add(destination);
    }
    if (travelStart.isNotEmpty || travelEnd.isNotEmpty) {
      parts.add("${appLanguage.tr('flight_time')}: ${travelStart.isEmpty ? '-' : travelStart} - ${travelEnd.isEmpty ? '-' : travelEnd}");
    }

    if (parts.isEmpty) {
      return appLanguage.tr('flight_details');
    }

    return parts.join(" • ");
  }

  String _buildTicketFlightDetailsText(BookingTicket ticket) {
    final appLanguage = AppLanguageController.instance;
    final ticketType = ticket.ticketType.trim().toLowerCase();
    if (ticketType == 'arrival' || ticketType == 'arrival_air') {
      return appLanguage.tr('arrival_flight_ticket');
    }
    if (ticketType == 'departure' || ticketType == 'departure_air') {
      return appLanguage.tr('departure_flight_ticket');
    }

    final booking = bookingDetails;
    if (booking == null) {
      return appLanguage.tr('flight_details');
    }

    final matchedItinerary = booking.itinerary.cast<BookingItineraryItem?>().firstWhere(
          (item) => item != null && item.airTicketFile == ticket.filePath,
          orElse: () => null,
        );

    if (matchedItinerary == null) {
      return appLanguage.tr('flight_details');
    }

    return _buildFlightDetailsText(matchedItinerary);
  }

  String _firstItineraryText(String Function(BookingItineraryItem item) getter) {
    final details = bookingDetails;
    if (details == null || details.itinerary.isEmpty) {
      return '';
    }
    for (final item in details.itinerary) {
      final value = getter(item).trim();
      if (value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  String _overviewHostName() {
    final value = (bookingDetails?.hostName ?? '').trim();
    if (value.isNotEmpty) {
      return value;
    }
    return _firstItineraryText((item) => item.hostName ?? '');
  }

  String _overviewDriverName() {
    final value = (bookingDetails?.driverName ?? '').trim();
    if (value.isNotEmpty) {
      return value;
    }
    return _firstItineraryText((item) => item.driverName ?? '');
  }

  /// Contacts are only useful once the trip is under way. Releasing them
  /// earlier invites travellers to ring a guide who has not been briefed, or
  /// one who is still reassignable. They open at activation and stay open
  /// afterwards, since a traveller may still need to reach the team about
  /// something that happened on the trip.
  bool _contactsUnlocked() {
    final status = normalizeBookingStatus(bookingDetails?.bookingStatus ?? '');
    return status == 'active' || status == 'completed';
  }

  /// One person often does both jobs. The staff id decides it; where a leg
  /// carried only names, fall back to the mobile, then the name.
  bool _guideIsAlsoDriver() {
    final guideId = (bookingDetails?.hostId ?? '').trim();
    final driverId = (bookingDetails?.driverId ?? '').trim();
    if (guideId.isNotEmpty && driverId.isNotEmpty) {
      return guideId == driverId;
    }
    final guideName = _overviewHostName().trim().toLowerCase();
    final driverName = _overviewDriverName().trim().toLowerCase();
    if (guideName.isEmpty || driverName.isEmpty) {
      return false;
    }
    final guideMobile = (bookingDetails?.hostMobile ?? '').trim();
    final driverMobile = (bookingDetails?.driverMobile ?? '').trim();
    if (guideMobile.isNotEmpty && driverMobile.isNotEmpty) {
      return guideMobile == driverMobile;
    }
    return guideName == driverName;
  }

  Widget _buildContactsLockedNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_clock_rounded, size: 20, color: Globals.swatchColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLanguageController.instance.translateDerivedText(
                'Your tour guide and driver contacts appear here once your booking is activated',
              ),
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The guide and driver cards, with the way to reach them directly beneath.
  ///
  /// The talk button lives here rather than only in the overflow menu because
  /// this is the part of the page a traveller looks at when they want to reach
  /// somebody - a menu is where you go when you already know what you want.
  /// What other vehicles have found nearby today.
  ///
  /// Row shape matches load_sightings; for a traveller the server blanks the
  /// finder, so these carry no identity at all. Loaded once when the booking
  /// opens - it is colour, not something to poll for.
  List<List<dynamic>> _nearbySightings = [];

  Future<void> _loadNearbySightings() async {
    // Only worth showing on a trip that is actually running. Before and after,
    // there is nothing nearby and the section would just be empty.
    if (normalizeBookingStatus(bookingDetails?.bookingStatus ?? '') != 'active') {
      return;
    }
    try {
      final param = "rid=" + jsonEncode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "load_sightings",
        "imei": Globals.deviceid,
      });
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php",
          param,
          {"Content-Type": "application/x-www-form-urlencoded"});
      if (response.isEmpty || !mounted) return;
      final decoded = jsonDecode(response);
      if (decoded["status"] != "Ok") return;
      setState(() {
        _nearbySightings = List.from(decoded["data"] ?? [])
            .map((e) => List<dynamic>.from(e))
            .toList();
      });
    } catch (_) {
      // Colour, not content. A failure leaves the section off the page.
    }
  }

  String _sightingAgo(int minutes) {
    final appLanguage = AppLanguageController.instance;
    if (minutes < 1) return appLanguage.translateDerivedText('just now');
    if (minutes < 60) {
      return "$minutes ${appLanguage.translateDerivedText('minutes ago')}";
    }
    final hours = minutes ~/ 60;
    return "$hours ${appLanguage.translateDerivedText(hours == 1 ? 'hour ago' : 'hours ago')}";
  }

  Widget _buildNearbySightings() {
    if (_nearbySightings.isEmpty) return const SizedBox.shrink();
    final appLanguage = AppLanguageController.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          appLanguage.translateDerivedText('Seen nearby today'),
          subtitle: appLanguage
              .translateDerivedText('Spotted by other vehicles in this park'),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _nearbySightings.length,
            itemBuilder: (context, i) {
              final row = _nearbySightings[i];
              final species = "${row[1]}";
              final notes = "${row[2]}";
              final minutes = int.tryParse("${row[7]}") ?? 0;
              final photos = row.length > 10
                  ? List.from(row[10]).map((e) => "$e").toList()
                  : <String>[];

              return Container(
                width: 190,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(13)),
                      child: SizedBox(
                        height: 96,
                        width: double.infinity,
                        child: photos.isEmpty
                            ? Container(
                                color: Colors.grey.shade100,
                                child: Icon(Icons.photo_camera_back_outlined,
                                    color: Colors.grey.shade400),
                              )
                            : Image.network(
                                Globals.server +
                                    photos.first.replaceFirst('../', ''),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: Colors.grey.shade100,
                                  child: Icon(Icons.image_not_supported_rounded,
                                      color: Colors.grey.shade400),
                                ),
                              ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            species,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          Text(
                            _sightingAgo(minutes),
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                          if (notes.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                notes,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildOverviewContacts() {
    if (!_contactsUnlocked()) {
      return _buildContactsLockedNotice();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildOverviewContactCards(),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (context) => TripTalkScreen(
              reservationId: widget.bookingId,
              counterpartLabel: AppLanguageController.instance
                  .translateDerivedText(
                      _guideIsAlsoDriver() ? 'driver' : 'tour guide'),
            ),
          )),
          icon: const Icon(Icons.record_voice_over_rounded, size: 18),
          label: Text(AppLanguageController.instance
              .translateDerivedText('talk with translation')),
          style: OutlinedButton.styleFrom(
            foregroundColor: Globals.swatchColor,
            side: BorderSide(color: Globals.swatchColor),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewContactCards() {
    final appLanguage = AppLanguageController.instance;
    if (!_contactsUnlocked()) {
      return _buildContactsLockedNotice();
    }
    // Two cards carrying the same name and number read as two different
    // people, so when one person covers both roles only the driver shows.
    if (_guideIsAlsoDriver()) {
      return Row(
        children: [
          _buildOverviewContactCard(
            title: appLanguage.tr('driver'),
            name: _overviewDriverName(),
            photo: bookingDetails?.driverPhoto ?? '',
            fallbackIcon: Icons.drive_eta_rounded,
            onTap: _showDriverDetailsSheet,
          ),
        ],
      );
    }
    return Row(
      children: [
        _buildOverviewContactCard(
          title: appLanguage.tr('host'),
          name: _overviewHostName(),
          photo: bookingDetails?.hostPhoto ?? '',
          fallbackIcon: Icons.person_rounded,
          onTap: _showHostDetailsSheet,
        ),
        const SizedBox(width: 10),
        _buildOverviewContactCard(
          title: appLanguage.tr('driver'),
          name: _overviewDriverName(),
          photo: bookingDetails?.driverPhoto ?? '',
          fallbackIcon: Icons.drive_eta_rounded,
          onTap: _showDriverDetailsSheet,
        ),
      ],
    );
  }

  String _overviewVehicleName() {
    final value = (bookingDetails?.vehicleName ?? '').trim();
    if (value.isNotEmpty) {
      return value;
    }
    return _firstItineraryText((item) => item.vehicleName ?? '');
  }

  String _resolvePhotoUrl(String path) {
    final value = path.trim();
    if (value.isEmpty) {
      return '';
    }
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return Globals.server + value;
  }

  Widget _buildAvatar(String name, String photo, IconData fallbackIcon) {
    final cleanName = name.trim();
    final initials = cleanName.isNotEmpty ? cleanName.substring(0, 1).toUpperCase() : '?';
    final photoUrl = _resolvePhotoUrl(photo);
    return CircleAvatar(
      radius: 24,
      backgroundColor: Globals.swatchColor.withValues(alpha: 0.12),
      backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
      child: photoUrl.isEmpty
          ? Text(
              initials,
              style: TextStyle(
                color: Globals.swatchColor,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
      onBackgroundImageError: photoUrl.isNotEmpty
          ? (_, __) {}
          : null,
    );
  }

  Widget _buildOverviewContactCard({
    required String title,
    required String name,
    required String photo,
    required IconData fallbackIcon,
    required VoidCallback onTap,
  }) {
    final appLanguage = AppLanguageController.instance;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              _buildAvatar(name, photo, fallbackIcon),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name.isEmpty ? appLanguage.tr('not_assigned') : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appLanguage.tr('tap_for_details'),
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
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

  /// Asks the server for a short-lived signed link to the printable receipt,
  /// then hands it to the browser. The app has no browser session, so the
  /// signature is what proves the receipt is this traveller's.
  Future<void> _openReceipt(String invoiceId) async {
    try {
      final param = 'rid=' + jsonEncode({
        'HTTP_USER_AGENT': 'ANDROID',
        'act': 'get_tourism',
        'do': 'get_receipt_url',
        'imei': Globals.deviceid,
        'invoiceid': invoiceId,
      });
      final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
      final response = await httpClient.postPage(
          Globals.server + 'get_tourism.php', param, headers);
      if (response.isEmpty) {
        _showError('Could not open the receipt');
        return;
      }
      final decoded = jsonDecode(response) as Map<String, dynamic>;
      if (decoded['status'] != 'Ok') {
        _showError(decoded['statusMessage']?.toString() ??
            'Could not open the receipt');
        return;
      }
      final url = '${List.from(decoded['data'] ?? []).first}';
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _showError('Could not open the receipt: $e');
    }
  }

  Future<void> _callPhone(String mobile) async {
    final phone = mobile.trim();
    if (phone.isEmpty) {
      _showError("No phone number available");
      return;
    }
    final uri = Uri.parse("tel:$phone");
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      _showError("Cannot place call: $e");
    }
  }

  void _showHostDetailsSheet() {
    // The sheet is where the mobile number actually lives, so the gate sits
    // here too rather than only on the card that opens it.
    if (!_contactsUnlocked()) {
      return;
    }
    final appLanguage = AppLanguageController.instance;
    final hostName = _overviewHostName();
    final hostMobile = (bookingDetails?.hostMobile ?? '').trim();
    final hostPhoto = (bookingDetails?.hostPhoto ?? '').trim();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(18),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildAvatar(hostName, hostPhoto, Icons.person_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appLanguage.tr('host_details'),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hostName.isEmpty ? appLanguage.tr('not_assigned') : hostName,
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _detailTile(_screenLabel('mobile', 'Mobile'), hostMobile.isEmpty ? "-" : hostMobile, Icons.phone_android_rounded, Globals.swatchColor),
                const SizedBox(height: 12),
                // Translated in-app call. Above the phone call because it is
                // the one that helps when the two do not share a language;
                // the phone call stays for when they do, or when there is no
                // data. The screen says when talk is not open.
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => TripTalkScreen(
                          reservationId: widget.bookingId,
                          counterpartLabel: AppLanguageController.instance
                              .translateDerivedText('tour guide'),
                        ),
                      ));
                    },
                    icon: const Icon(Icons.record_voice_over_rounded),
                    label: Text(AppLanguageController.instance
                        .translateDerivedText('talk with translation')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Globals.swatchColor,
                      side: BorderSide(color: Globals.swatchColor),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: hostMobile.isEmpty ? null : () => _callPhone(hostMobile),
                    icon: const Icon(Icons.call),
                    label: Text(appLanguage.tr('call_host')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Globals.swatchColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDriverDetailsSheet() {
    if (!_contactsUnlocked()) {
      return;
    }
    final appLanguage = AppLanguageController.instance;
    final driverName = _overviewDriverName();
    final driverMobile = (bookingDetails?.driverMobile ?? '').trim();
    final driverPhoto = (bookingDetails?.driverPhoto ?? '').trim();
    final vehicleName = _overviewVehicleName();
    final vehicleRegno = (bookingDetails?.vehicleRegno ?? '').trim();
    final vehiclePhotos = bookingDetails?.vehiclePhotos ?? const [];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(18),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 46,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildAvatar(driverName, driverPhoto, Icons.person_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appLanguage.tr('driver_details'),
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              driverName.isEmpty ? appLanguage.tr('not_assigned') : driverName,
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _detailTile(_screenLabel('mobile', 'Mobile'), driverMobile.isEmpty ? "-" : driverMobile, Icons.phone_android_rounded, Globals.swatchColor),
                  const SizedBox(height: 10),
                  _detailTile(_screenLabel('vehicle', 'Vehicle'), vehicleName.isEmpty ? "-" : vehicleName, Icons.directions_car_rounded, Colors.teal),
                  const SizedBox(height: 10),
                  _detailTile(_screenLabel('regno', 'Regno'), vehicleRegno.isEmpty ? "-" : vehicleRegno, Icons.confirmation_number_rounded, Colors.orange),
                  if (vehiclePhotos.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      _screenLabel('vehicle photos', 'Vehicle photos'),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemBuilder: (context, index) {
                          final photoUrl = _resolvePhotoUrl(vehiclePhotos[index]);
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 120,
                              color: Colors.grey.shade100,
                              child: photoUrl.isEmpty
                                  ? const Icon(Icons.directions_car_rounded)
                                  : Image.network(
                                      photoUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.directions_car_rounded),
                                    ),
                            ),
                          );
                        },
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemCount: vehiclePhotos.length,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Translated in-app call. Above the phone call because it is
                  // the one that helps when the two do not share a language;
                  // the phone call stays for when they do, or when there is no
                  // data. The screen says when talk is not open.
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => TripTalkScreen(
                            reservationId: widget.bookingId,
                            counterpartLabel: AppLanguageController.instance
                                .translateDerivedText('driver'),
                          ),
                        ));
                      },
                      icon: const Icon(Icons.record_voice_over_rounded),
                      label: Text(AppLanguageController.instance
                          .translateDerivedText('talk with translation')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Globals.swatchColor,
                        side: BorderSide(color: Globals.swatchColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: driverMobile.isEmpty ? null : () => _callPhone(driverMobile),
                      icon: const Icon(Icons.call),
                      label: Text(_screenLabel('call driver', 'Call driver')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Globals.swatchColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  String _formatActivities(String rawActivities) {
    final value = rawActivities.trim();
    if (value.isEmpty || value.toLowerCase() == 'null') {
      return '-';
    }
    try {
      final decoded = jsonDecode(value);
      final names = _extractActivityNames(decoded);
      if (names.isNotEmpty) {
        return names.join(', ');
      }
    } catch (_) {}
    return value;
  }

  List<String> _extractActivityNames(dynamic source) {
    final names = <String>[];
    void collect(dynamic node) {
      if (node == null) {
        return;
      }
      if (node is String) {
        final text = node.trim();
        if (text.isNotEmpty && text.toLowerCase() != 'null') {
          names.add(text);
        }
        return;
      }
      if (node is List) {
        for (final item in node) {
          collect(item);
        }
        return;
      }
      if (node is Map) {
        final labelKeys = [
          'activity_name',
          'activity',
          'name',
          'title',
          'label'
        ];
        bool pickedLabel = false;
        for (final key in labelKeys) {
          final value = node[key];
          if (value is String && value.trim().isNotEmpty) {
            names.add(value.trim());
            pickedLabel = true;
            break;
          }
        }
        if (!pickedLabel) {
          node.forEach((_, value) {
            if (value is List || value is Map || value is String) {
              collect(value);
            }
          });
        }
      }
    }

    collect(source);
    return names.toSet().toList();
  }

  Widget _buildStatusBadge(String status, {bool isProgress = false}) {
    // A leg's progress has its own vocabulary and its own colours; only the
    // booking's own status goes through the booking normaliser below.
    if (isProgress) {
      final progressColor = itineraryProgressColor(status);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: progressColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          itineraryProgressLabel(status),
          style: TextStyle(
            color: progressColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    final normalizedStatus = normalizeBookingStatus(status);
    Color color = Colors.grey;
    Color foregroundColor = Colors.white;
    if (normalizedStatus == 'pending') {
      color = isProgress
          ? Colors.amber.withValues(alpha: 0.14)
          : Colors.deepOrange.shade700;
      foregroundColor = isProgress ? Colors.amber.shade900 : Colors.white;
    } else if (normalizedStatus == 'in_progress') {
      color = isProgress
          ? Colors.blueGrey.withValues(alpha: 0.12)
          : Colors.blueGrey.shade700;
      foregroundColor = isProgress ? Colors.blueGrey.shade900 : Colors.white;
    } else if (normalizedStatus == 'done') {
      color = isProgress
          ? Colors.green.withValues(alpha: 0.12)
          : Colors.green.shade700;
      foregroundColor = isProgress ? Colors.green.shade900 : Colors.white;
    } else if (normalizedStatus == 'cancelled') {
      color = isProgress
          ? Colors.red.withValues(alpha: 0.12)
          : Colors.red.shade700;
      foregroundColor = isProgress ? Colors.red.shade900 : Colors.white;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isProgress ? 0.10 : 0.22),
            blurRadius: isProgress ? 8 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        isProgress
            ? status.replaceAll('_', ' ').toUpperCase()
            : bookingStatusLabel(status),
        style: TextStyle(
          color: foregroundColor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Uri _buildMapsUri(String destination) {
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      {
        'api': '1',
        'query': destination.trim().isEmpty ? 'Safari destination' : destination.trim(),
      },
    );
  }

  Future<void> _openDestinationMap(String destination) async {
    try {
      await launchUrl(
        _buildMapsUri(destination),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      _showError("Cannot open map: $e");
    }
  }

  BookingItineraryItem? _currentItineraryItem() {
    if (bookingDetails == null || bookingDetails!.itinerary.isEmpty) {
      return null;
    }

    for (final item in bookingDetails!.itinerary) {
      if (item.progressStatus == 'in_progress') {
        return item;
      }
    }

    for (final item in bookingDetails!.itinerary) {
      if (item.progressStatus == 'pending') {
        return item;
      }
    }

    return bookingDetails!.itinerary.first;
  }

  String _itineraryLiveLabel() {
    final current = _currentItineraryItem();
    if (current == null) {
      return "No itinerary live yet";
    }
    if (current.progressStatus == 'in_progress') {
      return "Live: Day ${current.day} in progress";
    }
    if (current.progressStatus == 'pending') {
      return "Next up: Day ${current.day}";
    }
    return "Completed: Day ${current.day}";
  }

  Color _itineraryLiveColor() {
    final current = _currentItineraryItem();
    if (current == null) {
      return Colors.blueGrey;
    }
    return itineraryProgressColor(current.progressStatus);
  }

  Widget _buildItineraryLiveSummary() {
    final current = _currentItineraryItem();
    final liveColor = _itineraryLiveColor();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: liveColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.timeline_rounded, color: liveColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _itineraryLiveLabel(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      current == null
                          ? "Timeline, route, and progress updates appear here"
                          : current.destination,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildStatusBadge(
                current?.progressStatus ?? bookingDetails!.bookingStatus,
                isProgress: true,
              ),
              _buildStatusBadge(
                bookingDetails!.bookingStatus,
              ),
            ],
          ),
          if (current != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _detailTile(
                    "Current day",
                    "Day ${current.day}",
                    Icons.calendar_today_rounded,
                    liveColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _detailTile(
                    "Route",
                    current.destination,
                    Icons.place_rounded,
                    Colors.teal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openDestinationMap(current.destination),
                icon: const Icon(Icons.map_outlined),
                label: const Text("Open live map"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Globals.swatchColor,
                  side: BorderSide(color: Globals.swatchColor.withValues(alpha: 0.25)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _isArrivalHandover(BookingItineraryItem item) =>
      item.destinationType.trim().toLowerCase() == 'arrival';

  bool _isDepartureHandover(BookingItineraryItem item) =>
      item.destinationType.trim().toLowerCase() == 'departure';

  List<Widget> _buildItineraryTimeline() {
    final widgets = <Widget>[];
    for (final item in bookingDetails!.itinerary) {
      if (_isArrivalHandover(item)) {
        widgets.add(_buildVirtualItineraryMarker(
          title: 'Arrival',
          message: '',
          icon: Icons.flight_land_rounded,
          color: const Color(0xff155b82),
          background: const Color(0xffeaf5fb),
        ));
      }
      widgets.add(_buildItineraryDayCard(item));
      if (_isDepartureHandover(item)) {
        widgets.add(_buildVirtualItineraryMarker(
          title: 'Departure',
          message: '',
          icon: Icons.flight_takeoff_rounded,
          color: const Color(0xff8b4a19),
          background: const Color(0xfffff3e7),
        ));
      }
    }
    return widgets;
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: title, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
              TextSpan(text: message, style: TextStyle(color: color, fontSize: 12)),
            ])),
          ),
        ],
      ),
    );
  }

  Widget _buildItineraryDayCard(BookingItineraryItem item) {
    final isActive = item.progressStatus == 'in_progress';
    final accentColor = itineraryProgressColor(item.progressStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: isActive ? accentColor.withValues(alpha: 0.35) : Colors.grey.shade200,
          width: isActive ? 1.4 : 1,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          collapsedIconColor: accentColor,
          iconColor: accentColor,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  "Day ${item.day}",
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  DynamicTranslationCache.instance.get(item.destination),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildStatusBadge(item.progressStatus, isProgress: true),
                if (item.startedAt != null)
                  const Icon(Icons.schedule_rounded, size: 16, color: Colors.grey),
                Text(
                  DynamicTranslationCache.instance.get(item.dayDescription),
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
              ],
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: "Open map",
                icon: const Icon(Icons.map_outlined),
                color: accentColor,
                onPressed: () => _openDestinationMap(item.destination),
              ),
              const Icon(Icons.expand_more),
            ],
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Type: ${item.destinationType}",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Activities: ${_formatActivities(item.activities)}",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Schedule",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Globals.swatchColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Travel: ${item.travelStartTime} - ${item.travelEndTime}",
                    style: const TextStyle(fontSize: 11),
                  ),
                  Text(
                    "Activity: ${item.destinationStartTime} - ${item.destinationEndTime}",
                    style: const TextStyle(fontSize: 11),
                  ),
                  if (item.hasFlight || (item.airTicketFile ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      (item.airTicketFile ?? '').isNotEmpty
                          ? "Air ticket status: Uploaded"
                          : "Air ticket status: Not uploaded",
                      style: TextStyle(
                        fontSize: 11,
                        color: (item.airTicketFile ?? '').isNotEmpty
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if ((item.airTicketFile ?? '').isNotEmpty)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _buildFlightDetailsText(item),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _openItineraryTicket(item.airTicketFile!),
                            icon: const Icon(
                              Icons.airplane_ticket_outlined,
                              size: 16,
                            ),
                            label: const Text("Open ticket"),
                          ),
                        ],
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.orange.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.airplane_ticket_outlined,
                              size: 16,
                              color: Colors.orange,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Ticket placeholder - not uploaded yet",
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if ((item.hostName ?? '').isNotEmpty ||
                      (item.vehicleName ?? '').isNotEmpty ||
                      (item.driverName ?? '').isNotEmpty ||
                      item.hasFlight ||
                      (item.airTicketFile ?? '').isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      "Logistics",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Globals.swatchColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Dropped when the same person drives, otherwise the leg
                    // lists one person twice under two role names.
                    if ((item.hostName ?? '').isNotEmpty &&
                        (item.hostName ?? '').trim().toLowerCase() !=
                            (item.driverName ?? '').trim().toLowerCase())
                      Text(
                        "Tour guide: ${item.hostName}",
                        style: const TextStyle(fontSize: 11),
                      ),
                    if ((item.vehicleName ?? '').isNotEmpty)
                      Text(
                        "Vehicle: ${item.vehicleName}",
                        style: const TextStyle(fontSize: 11),
                      ),
                    if ((item.driverName ?? '').isNotEmpty)
                      Text(
                        "Driver: ${item.driverName}",
                        style: const TextStyle(fontSize: 11),
                      ),
                  ],
                  if (item.startedAt != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      "Live status",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Globals.swatchColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Started: ${item.startedAt}",
                      style: const TextStyle(fontSize: 11),
                    ),
                    if (item.completedAt != null)
                      Text(
                        "Completed: ${item.completedAt}",
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.green,
                        ),
                      ),
                    if (item.notes != null && item.notes!.isNotEmpty)
                      Text(
                        "Notes: ${item.notes}",
                        style: const TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentBadge(bool isConfirmed) {
    final color = isConfirmed ? Colors.green.shade700 : Colors.amber.shade800;
    return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: 0.22),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Text(
      isConfirmed ? "Payment confirmed" : "Payment pending",
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.bold,
      ),
    ),
    );
  }

  Widget _buildInvoiceDetailRow(String label, String value, {Color? valueColor}) {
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

  Future<void> _showPaidReceipt(_BookingInvoice invoice) async {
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
                    const Text(
                      "Paid receipt",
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
                _buildInvoiceDetailRow("Invoice number", invoice.invoiceNo),
                _buildInvoiceDetailRow("Invoice date", invoice.invoiceDate),
                _buildInvoiceDetailRow(
                  "Amount due",
                  "${invoice.currency}${invoice.amountDue}",
                ),
                _buildInvoiceDetailRow(
                  "Amount paid",
                  "${invoice.currency}${invoice.amountPaid}",
                  valueColor: Colors.green.shade700,
                ),
                _buildInvoiceDetailRow(
                  "Balance",
                  "${invoice.currency}${invoice.balance}",
                  valueColor: Colors.green.shade700,
                ),
                _buildInvoiceDetailRow(
                  "Status",
                  "Paid",
                  valueColor: Colors.green.shade700,
                ),
              ],
            ),
          ),
          actions: [
            // Opens the printable receipt in the device browser, where the
            // browser's own Print saves it. Keeps a PDF library out of the app,
            // and the app and website print the same document.
            TextButton.icon(
              onPressed: () => _openReceipt(invoice.id),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: Text(
                AppLanguageController.instance
                    .translateDerivedText('Print or save as PDF'),
                style: TextStyle(color: Globals.swatchColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                "Close",
                style: TextStyle(color: Globals.swatchColor),
              ),
            ),
          ],
        );
      },
    );
  }

  List<_BookingInvoice> get _paidInvoices {
    return bookingInvoices.where((invoice) => invoice.isPaid).toList();
  }

  List<_BookingInvoice> get _unpaidInvoices {
    return bookingInvoices.where((invoice) => !invoice.isPaid).toList();
  }

  Widget _buildInvoiceSection(String title, List<_BookingInvoice> invoices, {required bool isPaid}) {
    if (invoices.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          "No ${isPaid ? "paid" : "unpaid"} invoices",
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ...invoices.map((invoice) => Card(
              child: isPaid
                  ? InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _showPaidReceipt(invoice),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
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
                                    invoice.invoiceNo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        "Paid invoice",
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade700,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: const Text(
                                          "PAID",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.open_in_new_rounded,
                              color: Colors.green.shade700,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.payments_rounded,
                          color: Colors.orange,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        invoice.invoiceNo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 4),
                          Text("Date: ${invoice.invoiceDate}",
                              style: const TextStyle(fontSize: 12)),
                          Text(
                            "Amount: ${invoice.currency}${invoice.amountDue}",
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          "UNPAID",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (context) => PaypalPayment(
                                  invoice_id: invoice.id,
                                  package_name: AppLanguageController.instance.translateDerivedText(bookingDetails!.packageName),
                                ),
                              ),
                            )
                            .then((value) {
                          if (value == true) {
                            _loadBookingDetails();
                          } else {
                            _loadBookingInvoices();
                          }
                        });
                      },
                    ),
            )),
      ],
    );
  }

  Widget DashboardHeader() {
    if (bookingDetails == null) {
      return const SizedBox.shrink();
    }

    return buildReservationDetailsDashboardHeader(
      title: AppLanguageController.instance.translateDerivedText(bookingDetails!.packageName),
      iconImagePath: "assets/images/my_bookings.png",
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      elevation: 1,
      shadowColor: Colors.black12,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(
            color: Globals.swatchColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewSection() {
    if (bookingDetails == null) {
      return const SizedBox.shrink();
    }

    final canReview = normalizeBookingStatus(bookingDetails!.bookingStatus) == 'completed';
    if (!canReview) {
      return const SizedBox.shrink();
    }

    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              "Trip review",
              subtitle: "Rate this trip and share your feedback",
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                    icon: Icon(
                      i <= _reviewRating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber.shade700,
                      size: 28,
                    ),
                    onPressed: isSavingReview
                        ? null
                        : () {
                            setState(() {
                              _reviewRating = i;
                            });
                          },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reviewController,
              maxLines: 4,
              enabled: !isSavingReview,
              decoration: InputDecoration(
                hintText: "Tell us about your trip...",
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Globals.swatchColor),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSavingReview ? null : _saveBookingReview,
                icon: isSavingReview
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(bookingReview == null ? "Submit review" : "Update review"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            if (bookingReview != null) ...[
              const SizedBox(height: 12),
              Text(
                "Reviewed on ${bookingReview!.reviewedAt}",
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBookingManagementSection() {
    if (bookingDetails == null) {
      return const SizedBox.shrink();
    }

    final normalizedStatus = normalizeBookingStatus(bookingDetails!.bookingStatus);
    final canManage = normalizedStatus != 'completed' && normalizedStatus != 'cancelled';

    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              "Booking management",
              subtitle: canManage
                  ? "Cancel, reschedule, or request changes for this booking"
                  : "This booking is closed for management requests",
            ),
            const SizedBox(height: 14),
            if (canManage) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isSubmittingActionRequest
                          ? null
                          : () => _openBookingActionDialog('cancel'),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text("Cancel"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isSubmittingActionRequest
                          ? null
                          : () => _openBookingActionDialog('reschedule'),
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text("Reschedule"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blue,
                        side: const BorderSide(color: Colors.blue),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isSubmittingActionRequest
                      ? null
                      : () => _openBookingActionDialog('change'),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text("Request changes"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ] else
              Text(
                "Management actions are no longer available for this booking.",
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            const SizedBox(height: 16),
            _sectionTitle(
              "Request history",
              subtitle: "Submitted booking changes and support decisions",
            ),
            const SizedBox(height: 12),
            if (isLoadingActionRequests)
              Center(child: LoadingAnimation(24))
            else if (bookingActionRequests.isEmpty)
              Text(
                "No booking requests submitted yet.",
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              )
            else
              Column(
                children: bookingActionRequests.map((request) {
                  final statusColor = _bookingActionStatusColor(request.status);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _bookingActionTypeLabel(request.requestType),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _bookingActionStatusLabel(request.status).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (request.requestType == 'reschedule') ...[
                          Text(
                            "New dates: ${request.requestedStartDate.isEmpty ? '-' : request.requestedStartDate} → ${request.requestedEndDate.isEmpty ? '-' : request.requestedEndDate}",
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          request.requestNotes.isEmpty ? 'No notes provided.' : request.requestNotes,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Submitted: ${request.createdAt}",
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          appBar: _showTopBar
              ? AppBar(
                  leading: BackButton(
                    onPressed: () {
                      goHomePage(context, tabIndex: 0);
                    },
                  ),
                  actions: [
                    // Reporting a problem is a low-frequency secondary action,
                    // so it belongs in the overflow rather than as a red button
                    // competing with the itinerary and invoices. From here it is
                    // reachable at the top of the screen without scrolling -
                    // where people look when something has gone wrong.
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded),
                      tooltip: AppLanguageController.instance
                          .translateDerivedText('more options'),
                      onSelected: (value) {
                        if (value == 'report') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  NewComplaintScreen(bookingId: widget.bookingId),
                            ),
                          );
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'report',
                          child: Row(
                            children: [
                              Icon(Icons.report_problem_outlined,
                                  size: 19, color: Colors.red.shade700),
                              const SizedBox(width: 12),
                              Text(AppLanguageController.instance
                                  .translateDerivedText('report a problem')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  systemOverlayStyle: const SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.light,
                    statusBarBrightness: Brightness.light,
                  ),
                  elevation: 0,
                  foregroundColor: Colors.white,
                  title: Text(AppLanguageController.instance.tr('booking_details')),
                  backgroundColor: Colors.transparent,
                )
              : null,
          body: Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              image: DecorationImage(
                image: Image.asset("assets/images/bg.png").image,
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
              ),
            ),
            child: isLoading
                ? Center(child: LoadingAnimation(30))
                : bookingDetails == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text("Failed to load booking details"),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadBookingDetails,
                              child: Text(AppLanguageController.instance
                                  .translateDerivedText("Retry")),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refreshBookingDetails,
                        color: Globals.swatchColor,
                        child: NotificationListener<UserScrollNotification>(
                          onNotification: (notification) {
                            final shouldShow =
                              notification.direction == ScrollDirection.idle;
                            if (shouldShow != _showTopBar) {
                            setState(() {
                              _showTopBar = shouldShow;
                            });
                            }
                            return false;
                          },
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DashboardHeader(),
                              SizedBox(height: 10),
                              _sectionCard(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: Globals.swatchColor
                                                  .withValues(alpha: 0.10),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.luggage_rounded,
                                              color: Globals.swatchColor,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  AppLanguageController.instance.translateDerivedText(bookingDetails!.packageName),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w800,
                                                    height: 1.1,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  "Booking overview",
                                                  style: TextStyle(
                                                    color: Colors.grey.shade700,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _buildStatusBadge(
                                            bookingDetails!.bookingStatus,
                                          ),
                                          _buildPaymentBadge(
                                            bookingDetails!
                                                .paymentDepositConfirmed,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      _buildOverviewContacts(),
                                      const SizedBox(height: 12),
                                      _buildNearbySightings(),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _detailTile(
                                              "Booking status",
                                              bookingStatusLabel(
                                                bookingDetails!.bookingStatus,
                                              ),
                                              Icons.assignment_turned_in,
                                              Globals.swatchColor,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: _detailTile(
                                              "Payment status",
                                              bookingDetails!
                                                      .paymentDepositConfirmed
                                                  ? "Confirmed"
                                                  : "Pending",
                                              Icons.payments_rounded,
                                              bookingDetails!
                                                      .paymentDepositConfirmed
                                                  ? Colors.green
                                                  : Colors.amber,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    ),
                                  ),
                                ),
                              _sectionCard(
                              child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _sectionTitle(
                                        "Travel dates",
                                        subtitle:
                                            "Start and end dates for this reservation",
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _detailTile(
                                              "Start date",
                                              bookingDetails!.startDate,
                                              Icons.calendar_month,
                                              Globals.swatchColor,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: _detailTile(
                                              "End date",
                                              bookingDetails!.endDate,
                                              Icons.event_available,
                                              Colors.teal,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (bookingDetails!.tickets.isNotEmpty)
                                _sectionCard(
                                  child: Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _sectionTitle(
                                          "Air tickets",
                                          subtitle:
                                              "Documents available for download",
                                        ),
                                        const SizedBox(height: 14),
                                        ...bookingDetails!.tickets.map(
                                          (ticket) {
                                            return Container(
                                              margin: const EdgeInsets.only(
                                                  bottom: 10),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: Border.all(
                                                  color:
                                                      Colors.grey.shade200,
                                                ),
                                              ),
                                              child: ListTile(
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 4),
                                                leading: Container(
                                                  width: 42,
                                                  height: 42,
                                                  decoration: BoxDecoration(
                                                    color: Globals.swatchColor
                                                        .withValues(
                                                            alpha: 0.1),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Icon(
                                                    Icons.flight,
                                                    color: Globals.swatchColor,
                                                    size: 20,
                                                  ),
                                                ),
                                                title: Text(
                                                  _buildTicketFlightDetailsText(ticket),
                                                  style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700,
                                                  ),
                                                ),
                                                subtitle: Text(
                                                  "Uploaded: ${ticket.uploadedAt}",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        Colors.grey.shade700,
                                                  ),
                                                ),
                                                trailing: Icon(
                                                  Icons.download_rounded,
                                                  color: Globals.swatchColor,
                                                ),
                                                onTap: () =>
                                                    _openTicket(ticket.filePath),
                                              ),
                                            );
                                          },
                                        ).toList(),
                                      ],
                                    ),
                                  ),
                                ),

                              _buildBookingManagementSection(),

                              _sectionCard(
                                child: Theme(
                                  data: Theme.of(context).copyWith(
                                    dividerColor: Colors.transparent,
                                    splashColor:
                                        Globals.swatchColor.withValues(alpha: 0.08),
                                    highlightColor:
                                        Globals.swatchColor.withValues(alpha: 0.04),
                                  ),
                                  child: ExpansionTile(
                                    key: const PageStorageKey<String>(
                                        'booking-invoices'),
                                    initiallyExpanded: false,
                                    tilePadding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 8),
                                    childrenPadding:
                                        const EdgeInsets.fromLTRB(18, 0, 18, 18),
                                    collapsedIconColor: Globals.swatchColor,
                                    iconColor: Globals.swatchColor,
                                    title: Text(
                                      AppLanguageController.instance.tr('invoices_title'),
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    subtitle: Text(
                                      "${bookingInvoices.length} invoice${bookingInvoices.length == 1 ? "" : "s"} available",
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    children: [
                                      if (isLoadingInvoices)
                                        Center(
                                          child: LoadingAnimation(24),
                                        )
                                      else ...[
                                        _buildInvoiceSection(
                                          "Unpaid invoices",
                                          _unpaidInvoices,
                                          isPaid: false,
                                        ),
                                        const SizedBox(height: 16),
                                        _buildInvoiceSection(
                                          "Paid invoices",
                                          _paidInvoices,
                                          isPaid: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),

                              _sectionCard(
                                child: Theme(
                                  data: Theme.of(context).copyWith(
                                    dividerColor: Colors.transparent,
                                    splashColor:
                                        Globals.swatchColor.withValues(alpha: 0.08),
                                    highlightColor:
                                        Globals.swatchColor.withValues(alpha: 0.04),
                                  ),
                                  child: ExpansionTile(
                                    key: const PageStorageKey<String>(
                                        'booking-itinerary'),
                                    initiallyExpanded: false,
                                    tilePadding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 8),
                                    childrenPadding:
                                        const EdgeInsets.fromLTRB(18, 0, 18, 18),
                                    collapsedIconColor: Globals.swatchColor,
                                    iconColor: Globals.swatchColor,
                                    title: const Text(
                                      "Itinerary",
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    subtitle: Text(
                                      "Daily schedule and progress for this booking",
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    children: [
                                      _buildItineraryLiveSummary(),
                                      const SizedBox(height: 14),
                                      ..._buildItineraryTimeline(),
                                    ],
                                  ),
                                ),
                              ),
                              _buildReviewSection(),
                              const SizedBox(height: 80),
                            ],
                          ),
                        ),
                      ),
          ),
                    ),

        ));
  }
}

/// Paid codes as the office writes them.
const _invoiceSettled = {"2", "99", "paid"};
const _invoiceOpen = {"0", "1", "unpaid", "pending"};
const _invoiceVoid = {"97", "98", "cancelled", "void"};

double _invoiceAmount(String value) {
  final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
  return double.tryParse(cleaned) ?? 0;
}

/// Whether an invoice is settled.
///
/// The status decides it, because the invoice row's `amount_paid` holds only
/// the most recent payment rather than a running total - the server says so
/// itself where it writes the column. A booking taken as a deposit and then a
/// balance ends up with less in that column than the invoice was for, so
/// comparing the two made a fully paid invoice show under "Unpaid invoices".
/// The portal and the tourist site have always gone by the status; so does
/// this now.
bool invoiceIsPaid(String status, String amountDue, String amountPaid) {
  final normalized = status.trim().toLowerCase();
  if (_invoiceSettled.contains(normalized)) return true;
  if (_invoiceOpen.contains(normalized) || _invoiceVoid.contains(normalized)) {
    return false;
  }
  // An unfamiliar code: fall back to the money, but an invoice for nothing is
  // not a paid one - zero against zero used to read as settled.
  final due = _invoiceAmount(amountDue);
  return due > 0 && _invoiceAmount(amountPaid) >= due;
}

/// What is still owed. A settled invoice owes nothing, whatever the last
/// instalment happened to be.
String invoiceBalance(String status, String amountDue, String amountPaid) {
  if (invoiceIsPaid(status, amountDue, amountPaid)) return "0.00";
  final owed = _invoiceAmount(amountDue) - _invoiceAmount(amountPaid);
  if (owed <= 0) return "0.00";
  return owed.toStringAsFixed(2);
}

class _BookingInvoice {
  final String id;
  final String invoiceNo;
  final String invoiceDate;
  final String currency;
  final String amountDue;
  final String amountPaid;
  final String status;

  _BookingInvoice({
    required this.id,
    required this.invoiceNo,
    required this.invoiceDate,
    required this.currency,
    required this.amountDue,
    required this.amountPaid,
    required this.status,
  });

  bool get isPaid => invoiceIsPaid(status, amountDue, amountPaid);

  String get balance => invoiceBalance(status, amountDue, amountPaid);

  factory _BookingInvoice.fromArray(List data) {
    return _BookingInvoice(
      id: data[0].toString(),
      invoiceNo: data[2].toString(),
      invoiceDate: data[3].toString(),
      currency: data[4].toString(),
      amountDue: data[5].toString(),
      // Everything paid against the invoice, appended by the server at 18. The
      // invoice row's own column holds only the latest payment, so a booking
      // settled in instalments read low. Older API builds stop short of 18.
      amountPaid: (data.length > 18 && data[18].toString().trim().isNotEmpty)
          ? data[18].toString()
          : data[7].toString(),
      status: data[6].toString(),
    );
  }
}

class _BookingReview {
  final String id;
  final int rating;
  final String feedback;
  final String reviewedAt;

  _BookingReview({
    required this.id,
    required this.rating,
    required this.feedback,
    required this.reviewedAt,
  });

  factory _BookingReview.fromArray(List data) {
    return _BookingReview(
      id: data[0].toString(),
      rating: int.tryParse(data[1].toString()) ?? 0,
      feedback: data[2].toString(),
      reviewedAt: data[3].toString(),
    );
  }
}

class _BookingActionRequest {
  final String id;
  final String requestType;
  final String requestedStartDate;
  final String requestedEndDate;
  final String requestNotes;
  final String status;
  final String adminNotes;
  final String createdAt;
  final String reviewedAt;

  _BookingActionRequest({
    required this.id,
    required this.requestType,
    required this.requestedStartDate,
    required this.requestedEndDate,
    required this.requestNotes,
    required this.status,
    required this.adminNotes,
    required this.createdAt,
    required this.reviewedAt,
  });

  factory _BookingActionRequest.fromArray(List data) {
    return _BookingActionRequest(
      id: data[0].toString(),
      requestType: data[2].toString(),
      requestedStartDate: data[3].toString(),
      requestedEndDate: data[4].toString(),
      requestNotes: data[5].toString(),
      status: data[6].toString(),
      adminNotes: data[7].toString(),
      createdAt: data[8].toString(),
      reviewedAt: data[9].toString(),
    );
  }
}
