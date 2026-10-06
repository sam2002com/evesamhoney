import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';

import '../component/loading.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../httpclient.dart';
import 'amenity_list_screen.dart';
import 'client_nav.dart';
import 'booking_detail_screen.dart';
import '../itinerary_planner.dart';
import '../localization/app_language_controller.dart';
import 'hotel_rooms.dart';
import 'traveller_manifest.dart';

class _BookingStopDraft {
  String kind;
  String? entityId;
  int day;
  int days;
  List<String> activities;

  /// Only meaningful on a hotel: one entry per room asked for. Left empty on a
  /// site, where the server writes the older shape that nothing reads as rooms.
  List<HotelRoom> rooms;

  /// Whether the "what a room needs" popup has already been shown for this
  /// stop, so picking "hotel" only explains itself once.
  bool roomsIntroduced = false;

  /// The first room's type and board - what a server that knows only one room
  /// per hotel is sent alongside the full list.
  String get roomType => rooms.isEmpty ? "" : rooms.first.type;
  String get boardingType => rooms.isEmpty ? "" : rooms.first.boarding;

  /// When this stop happens, if the traveller has a view. Left null when they
  /// do not: the server then schedules it from the shape of the trip, which is
  /// a better answer than making somebody invent a time for every stop.
  TimeOfDay? startTime;

  /// How long the traveller wants to be here, once they have said.
  ///
  /// Null means they have not, and the planner suggests a length from what
  /// kind of place it is. Once it is set, recalculation moves what comes
  /// after this stop but never touches the figure itself.
  int? durationMinutes;
  bool durationEdited = false;

  /// How they get here, and what carries them about once they arrive.
  ///
  /// "Personal means" is the honest default: we should not put a vehicle and a
  /// charge against a journey nobody has asked us to make.
  String travelMode;
  String destinationTransportMode;
  String? transitRouteId;
  String? transitOriginId;
  int? customTransitDuration;

  _BookingStopDraft({
    this.kind = "site",
    this.entityId,
    this.day = 1,
    this.days = 1,
    this.startTime,
    this.travelMode = "Personal means",
    this.destinationTransportMode = "",
    this.transitRouteId,
    this.transitOriginId,
    this.customTransitDuration,
    List<String>? activities,
    List<HotelRoom>? rooms,
  })  : activities = activities ?? <String>[],
        rooms = rooms ?? <HotelRoom>[];
}

class _TransitRoute {
  final String id, type, originId, origin, destinationId, destination;
  final int durationMinutes;
  const _TransitRoute(
      {required this.id,
      required this.type,
      required this.originId,
      required this.origin,
      required this.destinationId,
      required this.destination,
      required this.durationMinutes});
  factory _TransitRoute.fromJson(Map<String, dynamic> value) => _TransitRoute(
      id: '${value['id'] ?? ''}',
      type: '${value['type'] ?? ''}',
      originId: '${value['originid'] ?? ''}',
      origin: '${value['origin'] ?? ''}',
      destinationId: '${value['destinationid'] ?? ''}',
      destination: '${value['destination'] ?? ''}',
      durationMinutes: (value['duration_minutes'] as num?)?.toInt() ?? 0);
}

/// A day heading in the itinerary list.
///
/// The list is one flat ReorderableListView holding headings and
/// destinations together, because that is what lets a destination be
/// dragged from under one heading to another - separate lists per day
/// cannot hand rows to each other.
class _DayHeading {
  final int day;
  const _DayHeading(this.day);
}

class CustomBookingScreen extends StatefulWidget {
  /// Carried over when an amenity booking grows a second destination.
  ///
  /// One hotel is an amenity booking; a hotel and a park is an itinerary, and
  /// this screen is what plans an itinerary. Rather than teach the amenity
  /// screen to be both, it hands over - and hands over what was already typed,
  /// because asking for the dates and the travellers a second time is how
  /// somebody gives up.
  final String? seedKind;
  final String? seedEntityId;
  final DateTime? seedStart;

  /// Nights already chosen on the amenity, so the derived end date lands
  /// where the traveller left it.
  final int? seedDays;
  final List<Map<String, String>>? seedTravellers;

  const CustomBookingScreen({
    Key? key,
    this.seedKind,
    this.seedEntityId,
    this.seedStart,
    this.seedDays,
    this.seedTravellers,
  }) : super(key: key);

  @override
  State<CustomBookingScreen> createState() => _CustomBookingScreenState();
}

class _CustomBookingScreenState extends State<CustomBookingScreen>
    with WidgetsBindingObserver {
  late final HttpClient httpClient = Globals.httpClientOverride ?? HttpClient();
  final _destinationsKey = GlobalKey();
  final _travellersKey = GlobalKey();
  final _contactKey = GlobalKey();
  final _datesKey = GlobalKey();
  final _transportKey = GlobalKey();
  final _vehicleKey = GlobalKey();
  bool _showValidation = false;
  bool _reviewing = false;
  bool _submitted = false;
  bool _draftReady = false;
  bool _draftSaved = false;
  Timer? _draftTimer;
  Future<void> _draftWrite = Future<void>.value();
  late final String _draftOwner = Globals.id;
  String get _draftKey => 'custom_booking_plan_v1_$_draftOwner';
  String _ux(String value) =>
      AppLanguageController.instance.translateDerivedText(value);
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _arrivalCountry = TextEditingController();
  final TextEditingController _arrivalPickup = TextEditingController();
  final TextEditingController _arrivalLocalAirport = TextEditingController();
  final TextEditingController _departureCountry = TextEditingController();
  final TextEditingController _departurePickup = TextEditingController();

  DateTime startDate = DateTime.now().add(const Duration(days: 1));
  String residence = "nonresident";
  String currency = "KES";

  /// People this client has booked for before, newest first.
  List<Map<String, String>> _previousTravellers = [];

  bool isLoading = true;
  bool isSaving = false;
  String error = "";
  bool needsVehicle = false;
  String? selectedVehicleType;
  String? arrivalMode;
  String? departureMode;
  final List<ManifestPersonDraft> _manifest = [ManifestPersonDraft()];

  // "self" - the traveller picks every stop themselves, the original flow.
  // "assisted" - they describe the trip they want and staff build the
  // itinerary from the brief on the confirm-itinerary page.
  String planningMode = "self";
  final TextEditingController _tripDescription = TextEditingController();
  int requestedDays = 5;

  List<AmenityItem> sites = [];
  List<AmenityItem> hotels = [];
  List<AmenityItem> airports = [];
  List<AmenityItem> sgrStations = [];
  List<_TransitRoute> transitRoutes = [];

  /// Rooms and boards per hotel id, as published by the hotel rather than
  /// by its rate book - a room it sells but has not priced is still a room
  /// somebody can ask for, and the office settles the figure when it
  /// checks availability.
  final Map<String, List<String>> _hotelRooms = {};
  final Map<String, List<String>> _hotelBoards = {};

  /// What to offer when the hotel names nothing.
  ///
  /// The same fallback the portal's rate form uses, and the same board list
  /// every hotel is priced against. Without it a hotel that has published no
  /// room list leaves both dropdowns empty - and an empty dropdown renders
  /// disabled, which reads as the feature being broken rather than as the
  /// hotel having said nothing.
  static const List<String> _defaultRooms = ["single", "double", "twin"];
  static const List<String> _defaultBoards = [
    "Full board",
    "Half board",
    "Bed and breakfast",
    "Bed only"
  ];

  List<String> _roomsFor(String? entityId) {
    final rooms = _hotelRooms[entityId ?? ""] ?? const <String>[];
    return rooms.isNotEmpty ? rooms : _defaultRooms;
  }

  List<String> _boardsFor(String? entityId) {
    final boards = _hotelBoards[entityId ?? ""] ?? const <String>[];
    return boards.isNotEmpty ? boards : _defaultBoards;
  }

  List<String> vehicleBrands = [];
  final List<_BookingStopDraft> stops = [];

  String _fmt(DateTime value) {
    return "${value.year.toString().padLeft(4, '0')}-"
        "${value.month.toString().padLeft(2, '0')}-"
        "${value.day.toString().padLeft(2, '0')}";
  }

  Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
    body.addAll({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "imei": Globals.deviceid,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final response = await httpClient.postPage(
      "${Globals.server}get_tourism.php",
      "rid=${jsonEncode(body)}",
      headers,
    );
    if (response.isEmpty) {
      return null;
    }
    return jsonDecode(response) as Map<String, dynamic>;
  }

  List<AmenityItem> _itemsForKind(String kind) {
    if (kind == "hotel") return hotels;
    if (kind == "airport") return airports;
    if (kind == "sgr_station") return sgrStations;
    return sites;
  }

  bool _isTransit(_BookingStopDraft stop) =>
      stop.kind == 'airport' || stop.kind == 'sgr_station';
  List<_TransitRoute> _routesFor(_BookingStopDraft stop) {
    final type = stop.kind == 'airport' ? 'Flight' : 'SGR';
    return transitRoutes.where((route) => route.type == type).toList();
  }

  _TransitRoute? _selectedRoute(_BookingStopDraft stop) {
    for (final route in _routesFor(stop)) {
      if (route.id == stop.transitRouteId) return route;
    }
    return null;
  }

  void _ensureStopEntity(_BookingStopDraft stop) {
    final options = _itemsForKind(stop.kind);
    if (!options.any((item) => item.id == stop.entityId)) return;
    final selected = _selectedItem(stop);
    final allowed = selected?.tags ?? const <String>[];
    stop.activities =
        stop.activities.where((tag) => allowed.contains(tag)).toList();
  }

  AmenityItem? _selectedItem(_BookingStopDraft stop) {
    final options = _itemsForKind(stop.kind);
    for (final item in options) {
      if (item.id == stop.entityId) {
        return item;
      }
    }
    return null;
  }

  List<String> _selectedActivities(_BookingStopDraft stop) {
    return _selectedItem(stop)?.tags ?? const <String>[];
  }

  int get _tripLength {
    // Nothing to derive a length from when staff are building the itinerary,
    // so the traveller's requested length stands.
    if (planningMode == "assisted") {
      return requestedDays < 1 ? 1 : requestedDays;
    }
    var length = 1;
    for (final stop in stops) {
      final stopEnd = stop.day + stop.days - 1;
      if (stopEnd > length) {
        length = stopEnd;
      }
    }
    return length;
  }

  DateTime get _estimatedEndDate {
    return startDate.add(Duration(days: _tripLength - 1));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDurationRules();
    // Repaint as these are typed, so a section turns green on the character
    // that completes it rather than at the next unrelated rebuild.
    for (final field in [
      _contact,
      _tripDescription,
      _arrivalPickup,
      _arrivalLocalAirport,
      _departurePickup,
    ]) {
      field.addListener(() {
        if (mounted) setState(() {});
      });
    }
    _contact.text = Globals.mobile;
    _email.text = Globals.email;

    // The first traveller is the account holder. They are booking for
    // themselves in the ordinary case, and retyping their own name on a
    // form that already knows it is pure friction.
    _manifest.first.isOwner = true;
    if (_manifest.first.names.text.trim().isEmpty) {
      _manifest.first.names.text = Globals.names;
    }
    if (_manifest.first.nationality.text.trim().isEmpty &&
        Globals.country_of_residence.trim().isNotEmpty) {
      _manifest.first.nationality.text = Globals.country_of_residence.trim();
    }
    if (Globals.residence.trim().toLowerCase() == "resident") {
      residence = "resident";
    }
    // Quote in the client's own currency when we have one on file - a
    // hardcoded KES quote for a non-resident risks a payment method (PayPal
    // cannot settle KES) that can't actually pay it.
    final declaredCurrency = (Globals.currency ?? "").trim().toUpperCase();
    if (declaredCurrency.isNotEmpty) {
      currency = declaredCurrency;
    }
    _manifest.first.documentType = _defaultDocumentType;
    _applySeed();
    _loadLists().then((_) => _offerDraft());
    _loadPreviousTravellers();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    _saveDraft();
    for (final person in _manifest) {
      person.dispose();
    }
    _contact.dispose();
    _email.dispose();
    _notes.dispose();
    _tripDescription.dispose();
    _arrivalCountry.dispose();
    _arrivalPickup.dispose();
    _arrivalLocalAirport.dispose();
    _departureCountry.dispose();
    _departurePickup.dispose();
    super.dispose();
  }

  void _syncModeDefaults() {
    arrivalMode ??= "Flight";
    departureMode ??= "Flight";
    _defaultKenyanAirports();
  }

  /// The Kenyan airport of a flight is JKIA unless the traveller says otherwise;
  /// leaving flight takes that default back out of the field.
  static const String _defaultAirport = "JKIA";
  void _defaultKenyanAirports() {
    void fill(String? mode, TextEditingController field) {
      final text = field.text.trim();
      if (mode == "Flight") {
        if (text.isEmpty) field.text = _defaultAirport;
      } else if (text == _defaultAirport) {
        field.text = "";
      }
    }

    fill(arrivalMode, _arrivalLocalAirport);
    fill(departureMode, _departurePickup);
  }

  Map<String, String> _modeDetails(String mode, bool isArrival) {
    final country =
        isArrival ? _arrivalCountry.text.trim() : _departureCountry.text.trim();
    final pickup =
        isArrival ? _arrivalPickup.text.trim() : _departurePickup.text.trim();
    final localAirport = isArrival
        ? _arrivalLocalAirport.text.trim()
        : _departurePickup.text.trim();
    if (mode == "Flight") {
      return {
        "country": isArrival ? (country.isEmpty ? "Kenya" : country) : "Kenya",
        "home_airport": isArrival ? pickup : "",
        "local_airport": localAirport,
        "airline": "",
      };
    }
    return {
      "country": country.isEmpty ? "Kenya" : country,
      "home_airport": "",
      "local_airport": pickup,
      "airline": "",
    };
  }

  Future<void> _addManifestPerson() async {
    setState(() {
      _manifest.add(ManifestPersonDraft()..documentType = _defaultDocumentType);
    });
    // Straight into the form: adding a row that says nothing and
    // waits to be tapped is a step for its own sake.
    _editPerson(_manifest.length - 1, isNew: true);
  }

  void _removeManifestPerson(int index) {
    if (_manifest.length == 1) {
      return;
    }
    setState(() {
      final person = _manifest[index];
      for (final stop in stops) {
        forgetGuest(stop.rooms.map((r) => r.guests), person);
      }
      if (_lastRoomGroups != null) forgetGuest(_lastRoomGroups!, person);
      person.dispose();
      _manifest.removeAt(index);
    });
  }

  List<Map<String, dynamic>> _manifestPayload() => manifestPayload(_manifest);

  /// Loads earlier travellers in the background.
  ///
  /// Failure is silent on purpose: this is a shortcut, and a booking must never
  /// be blocked because a convenience could not be fetched.
  Future<void> _loadPreviousTravellers() async {
    try {
      final decoded = await _post({"do": "load_previous_travellers"});
      if (decoded == null || decoded["status"] != "Ok") return;
      final data = decoded["data"];
      if (data is! List || !mounted) return;

      setState(() {
        _previousTravellers = data
            .whereType<Map>()
            .map((p) => {
                  "names": "${p["names"] ?? ""}",
                  "nationality": "${p["nationality"] ?? ""}",
                  "passport": "${p["passport"] ?? ""}",
                  "document_type":
                      "${p["document_type"] ?? _defaultDocumentType}",
                  "agegroup": "${p["agegroup"] ?? "Adult"}",
                  "age": "${p["age"] ?? ""}",
                })
            .where((p) => (p["names"] ?? "").trim().isNotEmpty)
            .toList();
      });
    } catch (_) {
      // Offline, or the server is older than this build. Nothing to offer.
    }
  }

  /// People from earlier bookings who are not already on this one.
  List<Map<String, String>> get _suggestedTravellers => _previousTravellers
      .where((p) => !_manifestHasName(p["names"] ?? ""))
      .toList();

  /// Adds whoever is picked. Nothing happens if the picker is dismissed - the
  /// suggestion is a shortcut, never a step.
  Future<void> _addSuggestedTravellers() async {
    final available = _suggestedTravellers;
    if (available.isEmpty) return;

    final picked = await _pickPreviousTravellers(available);
    if (picked == null || picked.isEmpty || !mounted) return;

    setState(() {
      for (final person in picked) {
        _manifest.add(_draftFrom(person));
      }
    });
  }

  bool _manifestHasName(String name) {
    final wanted = name.trim().toLowerCase();
    if (wanted.isEmpty) return false;
    return _manifest.any((p) => p.names.text.trim().toLowerCase() == wanted);
  }

  ManifestPersonDraft _draftFrom(Map<String, String> person) =>
      manifestDraftFrom(person, _defaultDocumentType);

  /// Offers the people already on file before asking for a name.
  ///
  /// Families come back, and a parent re-entering four passport numbers every
  /// visit is how manifests end up wrong. Returns the chosen travellers, an
  /// empty list for "someone new", or null if the picker was dismissed.
  Future<List<Map<String, String>>?> _pickPreviousTravellers(
      List<Map<String, String>> available) {
    final chosen = <String>{};

    return showDialog<List<Map<String, String>>>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            "Travelled with you before",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Add anyone from an earlier booking, or start with a blank form.",
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: available.map((person) {
                      final name = person["names"] ?? "";
                      final bits = <String>[
                        person["agegroup"] ?? "Adult",
                        if ((person["nationality"] ?? "").isNotEmpty)
                          person["nationality"]!,
                        if ((person["passport"] ?? "").isNotEmpty)
                          _maskedPassport(person["passport"]!),
                      ];
                      return CheckboxListTile(
                        dense: true,
                        value: chosen.contains(name),
                        title: Text(name, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(bits.join(" - "),
                            style: TextStyle(
                                fontSize: 14, color: Colors.grey.shade600)),
                        onChanged: (on) => setInner(() {
                          if (on == true) {
                            chosen.add(name);
                          } else {
                            chosen.remove(name);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () =>
                  Navigator.pop(diagContext, <Map<String, String>>[]),
              child: const Text("Someone new"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor),
              onPressed: chosen.isEmpty
                  ? null
                  : () => Navigator.pop(
                        diagContext,
                        available
                            .where((p) => chosen.contains(p["names"]))
                            .toList(),
                      ),
              child: Text(
                  "Add ${chosen.length == 0 ? "" : chosen.length}".trim(),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  /// One line per traveller. The detail lives behind a tap.
  ///
  /// A manifest of five people rendered as five expanded forms is a wall of
  /// identical boxes to scroll past when all somebody wants is to check who is
  /// on the booking - so the card lists names, and editing happens in a dialog.
  Widget _manifestRow(int index, ManifestPersonDraft person) => manifestRowCard(
        index: index,
        person: person,
        t: _ux,
        onEdit: () => _editPerson(index),
        onRemove:
            _manifest.length > 1 ? () => _removeManifestPerson(index) : null,
      );

  /// The traveller's details, edited in a dialog.
  ///
  /// The fields write straight to the draft's controllers, so the values are
  /// snapshotted on open and put back on cancel - otherwise a cancelled edit
  /// would already have been applied and the button would be lying.
  Future<void> _editPerson(int index, {bool isNew = false}) async {
    if (index < 0 || index >= _manifest.length) return;
    final person = _manifest[index];
    final before = person.snapshot();

    final saved = await showTravellerDialog(
      context: context,
      person: person,
      index: index,
      defaultDocumentType: _defaultDocumentType,
      t: _ux,
    );

    if (!mounted) return;

    if (saved == true) {
      setState(() {});
      return;
    }

    // Cancelled: a person added for this dialog goes with it; an existing one
    // keeps the values they had.
    if (isNew) {
      setState(() {
        _manifest[index].dispose();
        _manifest.removeAt(index);
      });
      return;
    }
    setState(() => person.restore(before));
  }

  Future<void> _loadLists() async {
    setState(() {
      isLoading = true;
      error = "";
    });

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final futures = await Future.wait([
        httpClient.postPage(
          "${Globals.server}get_tourism.php",
          "rid=${jsonEncode({
                "HTTP_USER_AGENT": "ANDROID",
                "act": "get_tourism",
                "do": "load_sites",
                "imei": Globals.deviceid,
              })}",
          headers,
        ),
        httpClient.postPage(
          "${Globals.server}get_tourism.php",
          "rid=${jsonEncode({
                "HTTP_USER_AGENT": "ANDROID",
                "act": "get_tourism",
                "do": "load_hotels",
                "imei": Globals.deviceid,
              })}",
          headers,
        ),
        httpClient.postPage(
          "${Globals.server}get_tourism.php",
          "rid=${jsonEncode({
                "HTTP_USER_AGENT": "ANDROID",
                "act": "get_tourism",
                "do": "load_vehicles",
                "imei": Globals.deviceid,
              })}",
          headers,
        ),
        httpClient.postPage(
          "${Globals.server}get_tourism.php",
          "rid=${jsonEncode({
                "HTTP_USER_AGENT": "ANDROID",
                "act": "get_tourism",
                "do": "load_transit_booking_data",
                "imei": Globals.deviceid,
              })}",
          headers,
        ),
      ]);

      if (!mounted) return;
      if (futures.any((response) => response.isEmpty)) {
        setState(() {
          isLoading = false;
          error = "No response from server";
        });
        return;
      }

      final sitesResponse = jsonDecode(futures[0]) as Map<String, dynamic>;
      final hotelsResponse = jsonDecode(futures[1]) as Map<String, dynamic>;
      final vehiclesResponse = jsonDecode(futures[2]) as Map<String, dynamic>;
      final transitResponse = jsonDecode(futures[3]) as Map<String, dynamic>;
      if (sitesResponse["status"] != "Ok" ||
          hotelsResponse["status"] != "Ok" ||
          vehiclesResponse["status"] != "Ok" ||
          transitResponse["status"] != "Ok") {
        setState(() {
          isLoading = false;
          error = sitesResponse["statusMessage"]?.toString() ??
              hotelsResponse["statusMessage"]?.toString() ??
              vehiclesResponse["statusMessage"]?.toString() ??
              "Could not load sites and hotels";
        });
        return;
      }

      final loadedSites = (sitesResponse["data"] as List? ?? [])
          .whereType<List>()
          .map((row) => AmenityItem.fromArray(row, AmenityKind.sites))
          .toList();
      final loadedHotels = (hotelsResponse["data"] as List? ?? [])
          .whereType<List>()
          .map((row) => AmenityItem.fromArray(row, AmenityKind.hotels))
          .toList();
      final transitData =
          transitResponse['data'] as Map<String, dynamic>? ?? const {};
      final loadedAirports = (transitData['airports'] as List? ?? [])
          .whereType<List>()
          .map((row) => AmenityItem.fromArray(row, AmenityKind.sites))
          .toList();
      final loadedStations = (transitData['sgr_stations'] as List? ?? [])
          .whereType<List>()
          .map((row) => AmenityItem.fromArray(row, AmenityKind.sites))
          .toList();
      final loadedRoutes = (transitData['routes'] as List? ?? [])
          .whereType<Map>()
          .map((row) => _TransitRoute.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      // The rooms and boards each hotel publishes, carried on the same rows.
      // Absent on an older server, in which case a hotel stop simply does not
      // ask for a room and the office fills it in.
      _hotelRooms.clear();
      _hotelBoards.clear();
      for (final row
          in (hotelsResponse["data"] as List? ?? []).whereType<List>()) {
        final id = row.isEmpty ? "" : row[0].toString();
        if (id.isEmpty) continue;
        if (row.length > 10 && row[10] is List) {
          _hotelRooms[id] =
              (row[10] as List).map((e) => e.toString().trim()).toList();
        }
        if (row.length > 11 && row[11] is List) {
          _hotelBoards[id] =
              (row[11] as List).map((e) => e.toString().trim()).toList();
        }
      }
      final loadedBrands =
          List<String>.from(vehiclesResponse["branding"] ?? const []);

      setState(() {
        sites = loadedSites;
        hotels = loadedHotels;
        airports = loadedAirports;
        sgrStations = loadedStations;
        transitRoutes = loadedRoutes;
        vehicleBrands = loadedBrands;
        _syncModeDefaults();
        if (vehicleBrands.isNotEmpty && selectedVehicleType == null) {
          selectedVehicleType = vehicleBrands.first;
        }
        for (final stop in stops) {
          _ensureStopEntity(stop);
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        error = "Error: $e";
      });
    }
  }

  Future<void> _pickStartDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: startDate.isBefore(today) ? today : startDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      startDate = picked;
    });
  }

  void _addStop({String kind = "site", int? day}) {
    setState(() {
      // A day's own "+" names its day; otherwise the one the trip has reached.
      // Never further than one day beyond what exists, so no day is skipped.
      final reached = stops.isEmpty
          ? 1
          : stops.map((e) => e.day).reduce((a, b) => a > b ? a : b);
      final chosen = day == null
          ? reached
          : (day < 1 ? 1 : (day > reached + 1 ? reached + 1 : day));
      final stop = _BookingStopDraft(
        kind: kind,
        entityId: null,
        // The day the trip has reached. A new day is something the traveller
        // picks (the editor offers one beyond the last), never counted up
        // for them.
        day: chosen,
        days: 1,
        activities: const <String>[],
      );
      _ensureStopEntity(stop);
      stops.add(stop);
    });
    // Straight into the form, rather than dropping in a blank line that
    // says nothing and waits to be tapped.
    _editStop(stops.length - 1, isNew: true);
  }

  /// The day as one timeline, the stop being edited marked. Rows are what the
  /// planner made of the order chosen, so it shows the sequence and any gap
  /// as they will be booked.
  Widget _dayTimeline(
      List<PlannedStop> rows, PlannedStop current, PlannedStop? drive) {
    if (rows.length < 2) return const SizedBox.shrink();
    final ordered = rows.toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in ordered)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${ItineraryPlanner.clock(row.startMinutes)} - ${ItineraryPlanner.clock(row.endMinutes)}  '
                '${row.shape == StopShape.travel ? '${_ux('Drive to')} ${row.name}' : row.name}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: identical(row, current) || identical(row, drive)
                      ? FontWeight.w700
                      : FontWeight.w400,
                  color: identical(row, current) || identical(row, drive)
                      ? Colors.black87
                      : Colors.blueGrey.shade600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Carries a change down the day. When a stop ends earlier or later than it
  /// did - it was removed, or its time or length was adjusted - the stops after
  /// it whose start the traveller fixed move by the same amount, so the gap
  /// they chose between them stays. Stops with no fixed time need nothing:
  /// they follow the one before on their own. Returns what each was before,
  /// so a removal can be undone.
  Map<_BookingStopDraft, TimeOfDay?> _shiftFollowing(
      _BookingStopDraft after, int delta) {
    final moved = <_BookingStopDraft, TimeOfDay?>{};
    if (delta == 0) return moved;
    var seen = false;
    for (final s in stops) {
      if (identical(s, after)) {
        seen = true;
        continue;
      }
      if (!seen ||
          s.day != after.day ||
          s.kind == 'hotel' ||
          s.startTime == null) continue;
      final minutes = s.startTime!.hour * 60 + s.startTime!.minute + delta;
      final clamped =
          minutes < 0 ? 0 : (minutes > 23 * 60 + 45 ? 23 * 60 + 45 : minutes);
      moved[s] = s.startTime;
      s.startTime = TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
    }
    return moved;
  }

  /// The last day any other stop is on; 0 when this is the only stop.
  int _lastDayOfOthers(_BookingStopDraft stop) => stops
      .where((s) => !identical(s, stop))
      .fold<int>(0, (m, s) => s.day > m ? s.day : m);

  /// The sightseeing stops of a day, in the order they run.
  List<_BookingStopDraft> _visitsOn(int day, {_BookingStopDraft? except}) =>
      stops
          .where(
              (s) => s.day == day && s.kind != 'hotel' && !identical(s, except))
          .toList();

  /// The stop this one comes straight after in its day; null when it opens it.
  _BookingStopDraft? _followedBy(_BookingStopDraft stop) {
    _BookingStopDraft? before;
    for (final other in stops) {
      if (identical(other, stop)) return before;
      if (other.day == stop.day && other.kind != 'hotel') before = other;
    }
    return before;
  }

  /// Puts a stop straight after another in the same day, or first in the day
  /// when [anchor] is null. Its time then follows from the stop before it, so
  /// nothing overlaps.
  void _placeAfter(_BookingStopDraft stop, _BookingStopDraft? anchor) {
    stops.remove(stop);
    if (anchor != null) {
      stops.insert(stops.indexOf(anchor) + 1, stop);
      return;
    }
    final firstOfDay =
        stops.indexWhere((s) => s.day == stop.day && s.kind != 'hotel');
    if (firstOfDay >= 0) {
      stops.insert(firstOfDay, stop);
    } else {
      stops.add(stop);
    }
  }

  /// What the planner has made of a site right now: when it starts and ends,
  /// what it follows, and whether it runs past the end of the site day.
  ///
  /// A new site is not stamped with a time or a length. The first site of a day
  /// starts at eight; every later one follows the one before it, drive
  /// included, and a length nobody chose is kept inside the site day. So
  /// adding a stop to a day never lands it on top of another or into the night.
  ({
    String when,
    String? after,
    bool spills,
    bool cannotFit,
    int? asked,
    List<PlannedStop> day,
    PlannedStop row,
    PlannedStop? drive,
  })? _plannedNote(_BookingStopDraft stop) {
    if (stop.kind != 'site') return null;
    final built = _plan();
    final row = built.rows[stop];
    if (row == null) return null;
    PlannedStop? before;
    var dayRows = <PlannedStop>[];
    for (final day in built.plan.days) {
      if (day.day != stop.day) continue;
      dayRows = day.rows.toList();
      final visits = day.visits.toList();
      final at = visits.indexWhere((v) => identical(v, row));
      if (at > 0) before = visits[at - 1];
    }
    final rules = ItineraryPlanner.rules;
    return (
      when:
          '${ItineraryPlanner.clock(row.startMinutes)} - ${ItineraryPlanner.clock(row.endMinutes)}',
      after: before?.name,
      spills: row.endMinutes > rules.siteDayEnd,
      cannotFit: row.startMinutes > rules.siteDayEnd - rules.minVisit,
      asked: row.askedMinutes,
      day: dayRows,
      row: row,
      drive: built.drives[stop],
    );
  }

  /// The operator's durations, fetched once. A failure leaves the seeded
  /// numbers in place rather than an empty plan.
  void _loadDurationRules() {
    ItineraryPlanner.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// The plan as it currently stands, and which card each row belongs to.
  ///
  /// Recomputed on every build rather than cached: it is a few dozen additions
  /// over a handful of stops, and a cache here is how the times on screen
  /// start disagreeing with the times being sent.
  ({
    ItineraryPlan plan,
    Map<_BookingStopDraft, PlannedStop> rows,
    Map<_BookingStopDraft, PlannedStop> drives,
  }) _plan() {
    final inputs = <PlannedInput>[];
    for (final stop in stops) {
      final item = _selectedItem(stop);
      final route = _selectedRoute(stop);
      final origin = _itemsForKind(stop.kind).where((p) => p.id == stop.transitOriginId).firstOrNull;
      inputs.add(PlannedInput(
        kind: stop.kind,
        entityId: stop.entityId ?? "",
        name: item?.name ?? "",
        subType: item?.type ?? "",
        latlng: item?.latlng ?? "",
        day: stop.day,
        days: stop.days,
        startMinutes: stop.startTime == null
            ? null
            : stop.startTime!.hour * 60 + stop.startTime!.minute,
        travelMode: stop.travelMode,
        journeyMinutes: _isTransit(stop) ? (route?.durationMinutes ?? stop.customTransitDuration) : null,
        journeyOrigin: origin?.name ?? '',
        journeyOriginLatlng: origin?.latlng ?? '',
        durationMinutes: stop.durationMinutes,
        isUserModified: stop.durationEdited,
      ));
    }
    final plan = ItineraryPlanner.plan(inputs,
        startDate: startDate,
        pickupRequired: arrivalMode == 'Tour vehicle',
        dropoffRequired: departureMode == 'Tour vehicle',
        totalDays: _tripLength,
        submittedSiteCount: _destinationsComplete
            ? _itineraryItems()
                .where((item) => item['entity_type'] != 'hotel')
                .length
            : null);

    // Matched back by position within the day, in the order they were given,
    // which is the order the planner keeps.
    final map = <_BookingStopDraft, PlannedStop>{};
    final drives = <_BookingStopDraft, PlannedStop>{};
    for (final day in plan.days) {
      final visits = day.visits.toList();
      final stays = day.stays.toList();
      // Pickup and drop-off are travel rows too, but they belong to nobody's
      // card, so only the legs that reach a stop are matched up.
      final legs = day.travel.where((t) => t.entityId.isNotEmpty).toList();
      var v = 0;
      var h = 0;
      var t = 0;
      for (final stop in stops.where((s) => s.day == day.day)) {
        if (ItineraryPlanner.needsTravel(stop.travelMode) && t < legs.length) {
          drives[stop] = legs[t++];
        }
        if (ItineraryPlanner.isAccommodation(stop.kind)) {
          if (h < stays.length) map[stop] = stays[h++];
        } else {
          if (v < visits.length) map[stop] = visits[v++];
        }
      }
    }
    return (plan: plan, rows: map, drives: drives);
  }

  /// Ask for a different length, in the units a person thinks in.
  Future<void> _changeDuration(
      _BookingStopDraft stop, PlannedStop planned) async {
    if (_isTransit(stop)) {
      await _editStop(stops.indexOf(stop));
      return;
    }
    final appLanguage = AppLanguageController.instance;
    var minutes = planned.durationMinutes;

    final picked = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          title: Text(appLanguage.translateDerivedText('How long here?')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ItineraryPlanner.spell(minutes),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              Slider(
                value: minutes.toDouble().clamp(30, 720),
                min: 30,
                max: 720,
                divisions: 23,
                label: ItineraryPlanner.spell(minutes),
                onChanged: (value) =>
                    setInner(() => minutes = (value / 30).round() * 30),
              ),
              Text(
                appLanguage.translateDerivedText(
                    'You can change this at any time before you book.'),
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
            ],
          ),
          actions: [
            if (stop.durationEdited)
              TextButton(
                onPressed: () => Navigator.of(context).pop(-1),
                child: Text(appLanguage.translateDerivedText('Use suggested')),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(appLanguage.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(minutes),
              child: Text(appLanguage.tr('save')),
            ),
          ],
        ),
      ),
    );

    if (picked == null) return;
    setState(() {
      if (picked < 0) {
        stop.durationMinutes = null;
        stop.durationEdited = false;
      } else {
        stop.durationMinutes = picked;
        stop.durationEdited = true;
      }
      // Ends sooner or later now: what follows with a fixed time moves with it.
      final after = _plan().rows[stop];
      if (after != null)
        _shiftFollowing(stop, after.endMinutes - planned.endMinutes);
    });
  }

  /// The itinerary as the server wants it: one item per stay.
  ///
  /// The screen holds a day at a time so each can be dragged; a run of
  /// consecutive days at the same place is one stay, and is sent as one item
  /// with its length. Anything not consecutive stays separate - going back to
  /// a lodge later in the week is two visits, not a longer one.
  List<Map<String, dynamic>> _itineraryItems() {
    // Stable: within a day the order the traveller built is the order sent,
    // because that is the sequence the server schedules.
    final position = {for (var i = 0; i < stops.length; i++) stops[i]: i};
    final ordered = List<_BookingStopDraft>.from(stops)
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        return byDay != 0 ? byDay : position[a]!.compareTo(position[b]!);
      });

    final items = <Map<String, dynamic>>[];
    final consumed = <_BookingStopDraft>[];

    for (final stop in ordered) {
      if (consumed.any((done) => identical(done, stop))) continue;

      final item = _selectedItem(stop);
      if (item == null) {
        throw StateError("Missing selected location");
      }

      final activities = List<String>.from(stop.activities);
      var days = stop.days < 1 ? 1 : stop.days;
      var nextDay = stop.day + days;

      // Walk forward while the same place continues on the next day.
      while (true) {
        _BookingStopDraft? run;
        for (final other in ordered) {
          if (identical(other, stop)) continue;
          if (consumed.any((done) => identical(done, other))) continue;
          if (other.day == nextDay &&
              _sameDestination(other, stop) &&
              _sameStopSettings(other, stop)) {
            run = other;
            break;
          }
        }
        if (run == null) break;

        consumed.add(run);
        for (final activity in run.activities) {
          if (!activities.contains(activity)) activities.add(activity);
        }
        days += run.days < 1 ? 1 : run.days;
        nextDay = run.day + (run.days < 1 ? 1 : run.days);
      }

      items.add({
        "entity_type": stop.kind,
        "entityid": item.id,
        "entity_name": item.name,
        "day": stop.day,
        "days": days,
        "activities": activities,
        // Only a hotel has these; a site's details keep the older shape.
        "room_type": stop.kind == "hotel" ? stop.roomType : "",
        "boarding_type": stop.kind == "hotel" ? stop.boardingType : "",
        "rooms": stop.kind == "hotel"
            ? roomsRequest(stop.rooms, _manifest)
            : const <Map<String, dynamic>>[],
        // Empty when the traveller gave no time, which is what tells the server
        // to schedule this stop itself rather than honour a time.
        "start_time": _hhmm(stop.startTime),
        // The traveller's own length, and whether it is theirs. Without the
        // flag the server would treat it as a suggestion and recompute it.
        "duration_minutes": stop.durationMinutes ?? 0,
        "is_user_modified": stop.durationEdited ? 1 : 0,
        "travel_mode": stop.travelMode,
        "destination_transport_mode": stop.destinationTransportMode,
        "transit_route_id": _isTransit(stop) ? (stop.transitRouteId ?? "") : "",
        "transit_originid": stop.transitOriginId ?? "",
        "custom_transit_duration":
            _isTransit(stop) ? (stop.customTransitDuration ?? 0) : 0,
      });
    }
    return items;
  }

  /// Takes over from an amenity booking that is becoming an itinerary.
  ///
  /// The amenity itself becomes day one, so the traveller carries on adding
  /// days rather than starting again.
  void _applySeed() {
    if (widget.seedStart != null) startDate = widget.seedStart!;

    final kind = (widget.seedKind ?? "").trim();
    final entity = (widget.seedEntityId ?? "").trim();
    if (kind.isNotEmpty && entity.isNotEmpty) {
      stops
        ..clear()
        ..add(_BookingStopDraft(
          kind: kind,
          entityId: entity,
          day: 1,
          days: (widget.seedDays ?? 1) < 1 ? 1 : (widget.seedDays ?? 1),
        ));
    }

    final travellers = widget.seedTravellers;
    if (travellers != null && travellers.isNotEmpty) {
      for (final person in _manifest) {
        person.dispose();
      }
      _manifest
        ..clear()
        ..addAll(travellers.map((person) {
          final draft = ManifestPersonDraft();
          draft.names.text = person["names"] ?? "";
          draft.nationality.text = person["nationality"] ?? "";
          draft.passport.text = person["passport"] ?? "";
          draft.documentType = person["document_type"] == "ID"
              ? "ID"
              : person["document_type"] == "Passport"
                  ? "Passport"
                  : _defaultDocumentType;
          draft.age.text = person["age"] ?? "";
          final group = (person["agegroup"] ?? "").trim().toLowerCase();
          draft.ageGroup = group == "child"
              ? "Child"
              : group == "infant"
                  ? "Infant"
                  : "Adult";
          return draft;
        }));
      if (_manifest.isEmpty) _manifest.add(ManifestPersonDraft());
    }
  }

  /// Closes any gap in the day numbers.
  ///
  /// Days exist only because destinations sit on them, so moving the last
  /// thing off day two leaves an itinerary that reads day one, day three -
  /// a day nobody is doing anything on. Renumbering keeps them consecutive,
  /// which also stops a downward drag from skipping a day: land on the one
  /// below and it is the one below, whatever the numbers were before.
  void _normaliseDays() {
    final present = stops.map((stop) => stop.day).toSet().toList()..sort();
    final renumbered = <int, int>{};
    for (var i = 0; i < present.length; i++) {
      renumbered[present[i]] = i + 1;
    }
    for (final stop in stops) {
      stop.day = renumbered[stop.day] ?? stop.day;
    }
  }

  /// Whether two entries are the same place.
  bool _sameDestination(_BookingStopDraft a, _BookingStopDraft b) =>
      a.entityId != null && a.entityId == b.entityId && a.kind == b.kind;

  /// Turns a stay of several days into one entry per day.
  ///
  /// A three-day park visit is three things you can move: the point of dragging
  /// is to say what happens on each day, and a single card covering days one to
  /// three cannot be split across the week. The days are collapsed back into
  /// one item per stay when the booking is sent, so the office still sees "three
  /// days at Amboseli" rather than three separate visits.
  void _splitStopAcrossDays(_BookingStopDraft stop) {
    final extra = stop.days - 1;
    if (extra < 1) return;

    stop.days = 1;
    for (var i = 1; i <= extra; i++) {
      final day = stop.day + i;
      // Never two of the same place on one day - that is the rule the merge
      // prompt exists to protect, and splitting must not break it itself.
      final taken = stops
          .any((other) => other.day == day && _sameDestination(other, stop));
      if (taken) continue;

      stops.add(_BookingStopDraft(
        kind: stop.kind,
        entityId: stop.entityId,
        day: day,
        days: 1,
        activities: List<String>.from(stop.activities),
        rooms: stop.rooms.map((r) => r.copy()).toList(),
        startTime: stop.startTime,
        travelMode: stop.travelMode,
        transitRouteId: stop.transitRouteId,
        transitOriginId: stop.transitOriginId,
        customTransitDuration: stop.customTransitDuration,
        destinationTransportMode: stop.destinationTransportMode,
      )
        ..durationMinutes = stop.durationMinutes
        ..durationEdited = stop.durationEdited);
    }
  }

  /// The day a row would land on, given the list as it would be after the move.
  int _dayAt(List<Object> rows, _BookingStopDraft moved) {
    var day = rows
            .whereType<_DayHeading>()
            .map((heading) => heading.day)
            .fold<int?>(null, (first, value) => first ?? value) ??
        1;
    for (final row in rows) {
      if (row is _DayHeading) {
        day = row.day;
      } else if (identical(row, moved)) {
        break;
      }
    }
    return day;
  }

  /// Writes a reordered row list back, days taken from the headings.
  void _applyRows(List<Object> rows) {
    var currentDay = rows
            .whereType<_DayHeading>()
            .map((heading) => heading.day)
            .fold<int?>(null, (first, value) => first ?? value) ??
        1;

    final rebuilt = <_BookingStopDraft>[];
    for (final row in rows) {
      if (row is _DayHeading) {
        currentDay = row.day;
        continue;
      }
      final stop = row as _BookingStopDraft;
      stop.day = currentDay;
      rebuilt.add(stop);
    }

    setState(() {
      stops
        ..clear()
        ..addAll(rebuilt);
      _normaliseDays();
    });
  }

  /// Offered when a destination is dropped on a day it is already on.
  ///
  /// Two entries for the same place on the same day say nothing that one does
  /// not, so rather than refuse the drop silently, the two are offered as one
  /// stay - and declining puts the card back where it was.
  Future<void> _askMergeStops(
      _BookingStopDraft moved, _BookingStopDraft existing, int day) async {
    final appLanguage = AppLanguageController.instance;
    final name = _selectedItem(existing)?.name ?? "";

    if (!_sameStopSettings(moved, existing)) {
      _snack(_ux(
          'These stops have different settings. Keep them on separate days or edit their settings before merging.'));
      return;
    }

    final merge = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          appLanguage.translateDerivedText("Already on this day"),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        content: Text(
          "$name ${appLanguage.translateDerivedText("is already on day")} $day. "
          "${appLanguage.translateDerivedText("Merge these stops? Both activity lists will be kept.")}",
          style: const TextStyle(fontSize: 14, height: 1.35),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(diagContext, false),
            child: Text(appLanguage.translateDerivedText("Cancel")),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: Globals.swatchColor),
            onPressed: () => Navigator.pop(diagContext, true),
            child: Text(appLanguage.translateDerivedText("Merge"),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (!mounted || merge != true) {
      // Cancelled: the move is undone. There is no third option - the same
      // place twice on one day is the state this prompt exists to prevent, so
      // declining can only mean putting the card back. The list is redrawn from
      // `stops`, which never changed, so that is already where it is.
      setState(() {});
      return;
    }

    setState(() {
      // The activities of both are kept - dropping one would quietly lose what
      // somebody had picked.
      for (final activity in moved.activities) {
        if (!existing.activities.contains(activity)) {
          existing.activities.add(activity);
        }
      }
      stops.remove(moved);
      _normaliseDays();
    });
  }

  /// The itinerary as it is drawn: a heading, then that day's destinations.
  ///
  /// Days come from the destinations themselves, so a day empties out and
  /// disappears on its own once nothing is left on it.
  List<Object> _itineraryRows() {
    final days = stops.map((stop) => stop.day).toSet().toList()..sort();
    final rows = <Object>[];
    for (final day in days) {
      rows.add(_DayHeading(day));
      rows.addAll(stops.where((stop) => stop.day == day));
    }

    // A day that does not exist yet, so there is somewhere to drag to. Days are
    // derived from the destinations, so with everything on day one there was no
    // day two heading and no way to make one by dragging. Only worth showing
    // when there is something to drag.
    if (stops.length > 1) {
      rows.add(_DayHeading(days.isEmpty ? 1 : days.last + 1));
    }
    return rows;
  }

  /// Moves a destination, taking its day from where it was dropped.
  ///
  /// The heading above the drop point is the day now - drag a lodge under
  /// "Day 2" and it is on day two. A place already on that day is a clash
  /// rather than a move, and the merge prompt settles it.
  void _reorderStops(int oldIndex, int newIndex) {
    final rows = _itineraryRows();

    // ReorderableListView reports the target as if the dragged row were still
    // in place.
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= rows.length) return;

    final moved = rows.removeAt(oldIndex);
    // Headings carry no drag handle, so this should not happen - but a list
    // that silently reorders its own headings would be worse than a no-op.
    if (moved is! _BookingStopDraft) return;
    rows.insert(newIndex.clamp(0, rows.length), moved);

    final day = _dayAt(rows, moved);
    for (final other in stops) {
      if (!identical(other, moved) &&
          other.day == day &&
          _sameDestination(other, moved)) {
        _askMergeStops(moved, other, day);
        return;
      }
    }

    _applyRows(rows);
  }

  /// The heading a destination is dropped under.
  Widget _dayHeadingRow(_DayHeading heading) {
    final appLanguage = AppLanguageController.instance;
    final count = stops.where((stop) => stop.day == heading.day).length;
    // The trailing heading has nothing on it yet: it exists to be dropped into.
    final isNewDay = count == 0;

    return Padding(
      key: ValueKey("day-${heading.day}"),
      padding: EdgeInsets.only(top: 6, bottom: isNewDay ? 10 : 4),
      child: Row(
        children: [
          Text(
            "${appLanguage.tr('day')} ${heading.day}",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isNewDay ? Colors.grey.shade500 : Globals.swatchColor,
            ),
          ),
          const SizedBox(width: 8),
          if (isNewDay) ...[
            Expanded(
              child: Text(
                appLanguage.translateDerivedText(
                    "drag a destination here to start this day"),
                style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
              ),
            ),
          ] else ...[
            Expanded(child: Divider(color: Colors.grey.shade300, height: 1)),
            const SizedBox(width: 8),
            Text(
              "$count",
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            ),
          ],
          // Adds a destination to this day: the editor opens with it chosen.
          IconButton(
            key: ValueKey("add-to-day-${heading.day}"),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.add_circle_outline,
                size: 22, color: Globals.swatchColor),
            tooltip: '${_ux('Add a destination to day')} ${heading.day}',
            onPressed: () => _addStop(day: heading.day),
          ),
        ],
      ),
    );
  }

  void _removeStop(int index) {
    if (stops.length == 1) {
      return;
    }
    final removed = stops[index];
    final originalDays = {for (final stop in stops) stop: stop.day};
    // What the stop took up - its drive, the visit and the gap after - is
    // given back to the day: later stops with a fixed time move up by it.
    final built = _plan();
    final row = built.rows[removed];
    final drive = built.drives[removed];
    final freed = (removed.kind == 'hotel' || row == null)
        ? 0
        : row.endMinutes +
            ItineraryPlanner.rules.gap -
            (drive?.startMinutes ?? row.startMinutes);
    var shifted = <_BookingStopDraft, TimeOfDay?>{};
    setState(() {
      if (freed > 0) shifted = _shiftFollowing(removed, -freed);
      stops.removeAt(index);
      _normaliseDays();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_ux('Destination removed')),
      action: SnackBarAction(
          label: _ux('Undo'),
          onPressed: () {
            if (!mounted || _submitted || isSaving || stops.contains(removed))
              return;
            setState(() {
              for (final stop in stops) {
                if (originalDays.containsKey(stop))
                  stop.day = originalDays[stop]!;
              }
              shifted.forEach((stop, time) => stop.startTime = time);
              stops.insert(index.clamp(0, stops.length), removed);
              _normaliseDays();
            });
          }),
    ));
  }

  bool _sameStopSettings(_BookingStopDraft a, _BookingStopDraft b) =>
      HotelRoom.sameRooms(a.rooms, b.rooms) &&
      a.startTime == b.startTime &&
      a.travelMode == b.travelMode &&
      a.destinationTransportMode == b.destinationTransportMode &&
      a.transitRouteId == b.transitRouteId &&
      a.transitOriginId == b.transitOriginId &&
      a.customTransitDuration == b.customTransitDuration &&
      a.durationMinutes == b.durationMinutes &&
      a.durationEdited == b.durationEdited;

  Future<void> _moveStop(_BookingStopDraft stop, String action) async {
    final index = stops.indexOf(stop);
    if (index < 0) return;
    if (action == 'day') {
      final maxDay = stops.map((s) => s.day).reduce((a, b) => a > b ? a : b);
      final day = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
                title: Text(_ux('Move to day')),
                children: List.generate(
                    maxDay + 1,
                    (i) => SimpleDialogOption(
                          onPressed: () => Navigator.pop(context, i + 1),
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text('${_ux('Day')} ${i + 1}')),
                        )),
              ));
      if (!mounted || day == null || !stops.contains(stop)) return;
      for (final other in stops) {
        if (!identical(other, stop) &&
            other.day == day &&
            _sameDestination(stop, other)) {
          await _askMergeStops(stop, other, day);
          return;
        }
      }
      setState(() {
        stop.day = day;
        _normaliseDays();
      });
    } else {
      final siblings = stops.where((s) => s.day == stop.day).toList();
      final next = siblings.indexOf(stop) + (action == 'earlier' ? -1 : 1);
      if (next < 0 || next >= siblings.length) return;
      final target = stops.indexOf(siblings[next]);
      setState(() {
        stops.removeAt(index);
        stops.insert(target, stop);
      });
    }
  }

  String? _validateCustomBookingCompletion() {
    if (planningMode == "assisted") {
      // The brief replaces the stops, so it has to carry enough for someone
      // to plan from. The API enforces the same floor.
      if (_tripDescription.text.trim().length < 20) {
        return "Tell us a little more about the trip you have in mind";
      }
      if (requestedDays < 1) {
        return "How many days should the trip run?";
      }
    } else {
      for (final stop in stops) {
        if (_selectedItem(stop) == null) {
          return "Choose a site or hotel for every destination";
        }
        if (stop.day < 1 || stop.days < 1) {
          return "Days must be at least 1";
        }
      }

      final conflicts = ItineraryPlanner.scheduleConflicts(_plan().plan);
      if (conflicts.isNotEmpty) {
        return '${conflicts.first}. Adjust the start time or duration before requesting a quotation.';
      }
    }

    final manifest = _manifestPayload();
    if (manifest.isEmpty) {
      return "Add at least one traveler";
    }
    for (final person in manifest) {
      if (person["names"].toString().isEmpty ||
          person["nationality"].toString().isEmpty ||
          person["passport"].toString().isEmpty ||
          person["age"].toString().isEmpty) {
        return "Complete every traveler record";
      }
    }

    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.dateOnly(startDate).isBefore(today))
      return 'Choose a current or future start date';
    if (_contact.text.trim().isEmpty) {
      return "Add contact phone number";
    }
    if (arrivalMode == null || departureMode == null) {
      return "Select arrival and departure modes";
    }
    if (needsVehicle &&
        (selectedVehicleType == null || selectedVehicleType!.trim().isEmpty)) {
      return "Select preferred vehicle type";
    }
    final arrivalPoint = arrivalMode == "Flight"
        ? _arrivalLocalAirport.text.trim()
        : _arrivalPickup.text.trim();
    if (arrivalPoint.isEmpty || _departurePickup.text.trim().isEmpty) {
      return "Fill in arrival and departure pickup/airport details";
    }
    return null;
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_draftReady && !_submitted) {
      _draftTimer?.cancel();
      _draftTimer = Timer(const Duration(milliseconds: 700), _saveDraft);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveDraft();
  }

  // Persist planning choices only. Passports, names, contacts and free text
  // stay in memory rather than being written to unencrypted preferences.
  Future<void> _saveDraft() {
    if (!_draftReady || _draftOwner.isEmpty) return _draftWrite;
    final remove = _submitted;
    final value = jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': _fmt(startDate),
      'planning_mode': planningMode,
      'requested_days': requestedDays,
      'needs_vehicle': needsVehicle,
      'vehicle_type': selectedVehicleType,
      'stops': stops
          .map((s) => {
                'kind': s.kind,
                'entity': s.entityId,
                'day': s.day,
                'days': s.days,
                'activities': s.activities,
                'room': s.roomType,
                'board': s.boardingType,
                'rooms': s.rooms.map((r) => r.toDraft()).toList(),
                'time': _hhmm(s.startTime),
                'minutes': s.durationMinutes,
                'edited': s.durationEdited,
                'travel': s.travelMode,
                'transport': s.destinationTransportMode,
                if (_isTransit(s)) 'route': s.transitRouteId,
                if (_isTransit(s)) 'route_origin': s.transitOriginId,
                if (_isTransit(s)) 'route_duration': s.customTransitDuration,
              })
          .toList(),
    });
    _draftWrite = _draftWrite.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = remove
            ? await prefs.remove(_draftKey)
            : await prefs.setString(_draftKey, value);
        if (mounted && _draftSaved != saved)
          super.setState(() => _draftSaved = saved);
      } catch (_) {
        if (mounted) super.setState(() => _draftSaved = false);
      }
    });
    return _draftWrite;
  }

  Future<void> _offerDraft() async {
    if (!mounted || _draftOwner.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw != null && widget.seedEntityId == null && mounted) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        final stamp = DateTime.tryParse('${saved['saved_at']}');
        if (stamp != null && DateTime.now().difference(stamp).inDays < 30) {
          final resume = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                    title: Text(_ux('Resume your plan?')),
                    content: Text(_ux(
                        'Your dates and destination choices are saved on this device. Personal details are not saved.')),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(_ux('Start new'))),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(_ux('Resume plan'))),
                    ],
                  ));
          if (resume == true && mounted) {
            final restored = <_BookingStopDraft>[];
            for (final row in (saved['stops'] as List? ?? [])) {
              if (row is! Map) continue;
              final minutes =
                  ItineraryPlanner.clockToMinutes('${row['time'] ?? ''}');
              final stop = _BookingStopDraft(
                kind: ['hotel', 'site', 'airport', 'sgr_station'].contains(row['kind']) ? row['kind'] as String : 'site',
                transitRouteId: row['route']?.toString(),
                transitOriginId: row['route_origin']?.toString(),
                customTransitDuration: (row['route_duration'] as num?)?.toInt(),
                entityId: row['entity']?.toString(),
                day: (row['day'] as num?)?.toInt() ?? 1,
                days: (row['days'] as num?)?.toInt() ?? 1,
                activities: List<String>.from(row['activities'] ?? []),
                rooms: HotelRoom.fromDraft(row),
                startTime: minutes < 0
                    ? null
                    : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
                travelMode: '${row['travel'] ?? 'Personal means'}',
                destinationTransportMode: '${row['transport'] ?? ''}',
              )
                ..durationMinutes = (row['minutes'] as num?)?.toInt()
                ..durationEdited = row['edited'] == true;
              restored.add(stop);
            }
            setState(() {
              startDate =
                  DateTime.tryParse('${saved['start_date']}') ?? startDate;
              planningMode =
                  saved['planning_mode'] == 'assisted' ? 'assisted' : 'self';
              requestedDays = ((saved['requested_days'] as num?)?.toInt() ?? 5)
                  .clamp(1, 60);
              needsVehicle = saved['needs_vehicle'] == true;
              selectedVehicleType = saved['vehicle_type']?.toString();
              if (restored.isNotEmpty) {
                stops
                  ..clear()
                  ..addAll(restored);
              }
            });
          } else if (resume == false) {
            await prefs.remove(_draftKey);
          }
        }
      }
    } catch (_) {
      // A malformed or unavailable saved plan must not prevent a new request.
    } finally {
      if (mounted) _draftReady = true;
    }
  }

  void _showIncomplete(String message) {
    setState(() => _showValidation = true);
    // In the order the cards sit on the page: travellers, trip details,
    // hotels and sites, their logistics, arrival and departure, then contact.
    final target = !_travellersComplete
        ? _travellersKey
        : DateUtils.dateOnly(startDate)
                .isBefore(DateUtils.dateOnly(DateTime.now()))
            ? _datesKey
            : planningMode == 'assisted' && !_briefComplete ||
                    planningMode == 'self' && !_destinationsComplete
                ? _destinationsKey
                : !_vehicleLogisticsComplete
                    ? _vehicleKey
                    : !_travelLogisticsComplete
                        ? _transportKey
                        : !_contactComplete
                            ? _contactKey
                            : _transportKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sectionContext = target.currentContext;
      if (sectionContext != null)
        Scrollable.ensureVisible(sectionContext,
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 250));
    });
    _snack(_ux(message));
  }

  Future<void> _reviewRequest() async {
    if (isSaving || _submitted || _reviewing) return;
    FocusScope.of(context).unfocus();
    final completion = _validateCustomBookingCompletion();
    if (completion != null) {
      _showIncomplete(completion);
      return;
    }
    _reviewing = true;
    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: Material(
            color: const Color(0xFFF8FAFC),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: Globals.swatchColor,
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 14),
                child: Column(children: [
                  Center(
                      child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                              color: Colors.white54,
                              borderRadius: BorderRadius.circular(8)))),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Icon(Icons.fact_check_outlined, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(_ux('Review request'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold)),
                          Text(_ux('Check the details before sending'),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 13)),
                        ])),
                    IconButton(
                        tooltip: _ux('Edit'),
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context, false)),
                  ]),
                ]),
              ),
              Expanded(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFE8F4EE),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Text(
                                  _ux('Our team will review availability and prepare your quote.'),
                                  style: const TextStyle(height: 1.35))),
                          const SizedBox(height: 12),
                          Card(
                              child: ExpansionTile(
                                  leading: Icon(Icons.groups_outlined,
                                      color: Globals.swatchColor),
                                  title: Text(
                                      '${_ux('Travellers')}: ${_manifest.length}'),
                                  children: [
                                for (final person in _manifest)
                                  ListTile(
                                    title: Text(person.names.text),
                                    subtitle: Text(
                                        '${person.nationality.text} - ${_ux('Age')}: ${person.age.text}\n${_ux(person.documentType)}: ${_maskedPassport(person.passport.text)}'),
                                  )
                              ])),
                          Card(
                              child: ListTile(
                                  leading: Icon(Icons.calendar_month_outlined,
                                      color: Globals.swatchColor),
                                  title: Text(_ux('Travel dates')),
                                  subtitle: Text(_dateSummary()))),
                          const SizedBox(height: 12),
                          if (planningMode == 'assisted')
                            Card(
                                child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(_tripDescription.text)))
                          else ...[
                            Padding(
                                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(_ux('Provisional itinerary'),
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 3),
                                      Text(
                                          _ux(
                                              'Times and travel are estimates. Our team will confirm your itinerary.'),
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700)),
                                    ])),
                            for (final stop in stops)
                              Card(
                                  child: ExpansionTile(
                                title: Text(
                                    '${_ux('Day')} ${stop.day} - ${_selectedItem(stop)?.name ?? _ux('Destination unavailable')}'),
                                subtitle: Text(
                                    '${stop.days} ${_ux(stop.kind == 'hotel' ? 'nights' : 'days')}'),
                                childrenPadding: const EdgeInsets.all(12),
                                expandedCrossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  for (final entry in stop.rooms
                                      .where((r) => !r.isEmpty)
                                      .toList()
                                      .asMap()
                                      .entries)
                                    Text(
                                        '${_ux('Room')}${stop.rooms.length > 1 ? ' ${entry.key + 1}' : ''}: '
                                        '${[
                                      entry.value.type,
                                      entry.value.boarding
                                    ].where((v) => v.isNotEmpty).join(' - ')}'
                                        '${entry.value.guests.isEmpty ? '' : ' (${entry.value.guests.map((g) => g.names.text.trim()).where((n) => n.isNotEmpty).join(', ')})'}'),
                                  if (stop.activities.isNotEmpty)
                                    Text(
                                        '${_ux('Activities')}: ${stop.activities.join(', ')}'),
                                  if (_plan().rows[stop]
                                      case final planned?) ...[
                                    Text(
                                        '${_ux('Start time')}: ${ItineraryPlanner.clock(planned.startMinutes)}'),
                                    if (stop.kind == 'hotel')
                                      Text(
                                          '${_ux('Final checkout')}: ${_fmt(startDate.add(Duration(days: stop.day - 1 + stop.days)))}')
                                    else
                                      Text(
                                          '${_ux('Duration')}: ${ItineraryPlanner.spell(planned.durationMinutes)}'),
                                  ],
                                  Text(
                                      '${_ux('Transport')}: ${_ux(stop.travelMode)}'),
                                  if (stop.destinationTransportMode.isNotEmpty)
                                    Text(_ux(stop.destinationTransportMode)),
                                ],
                              )),
                            _overflowNotice(_plan().plan),
                          ],
                          const SizedBox(height: 12),
                          Card(
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(_ux('Transport'),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 8),
                                        Text(_travelLogisticsSummary()),
                                        const SizedBox(height: 6),
                                        Text(needsVehicle
                                            ? '${_ux('Vehicle needed')}: ${selectedVehicleType ?? ''}'
                                            : _ux('No vehicle needed')),
                                      ]))),
                          Card(
                              child: ListTile(
                                  leading: Icon(Icons.contact_phone_outlined,
                                      color: Globals.swatchColor),
                                  title: Text(_ux('Contact')),
                                  subtitle: Text(
                                      '${_contact.text}\n${_ux('Currency')}: $currency'))),
                          if (_notes.text.trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Card(
                                child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(_notes.text)))
                          ],
                        ],
                      ))),
              SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Globals.swatchColor,
                              minimumSize: const Size.fromHeight(52)),
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(_ux('Request a quote'))))),
            ])),
      ),
    );
    _reviewing = false;
    if (mounted && send == true) await _submit();
  }

  Widget _reviewBar() => SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  '${_manifest.length} ${_ux('Travellers')} · $_tripLength ${_ux('Planned days')}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              if (_draftSaved)
                Text(_ux('Planning choices saved on this device'),
                    style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: isLoading || isSaving || _submitted
                      ? null
                      : _reviewRequest,
                  style: FilledButton.styleFrom(
                      backgroundColor: Globals.swatchColor,
                      minimumSize: const Size.fromHeight(48)),
                  child: isSaving
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white)),
                          const SizedBox(width: 12),
                          Text(_ux('Sending request')),
                        ])
                      : Text(_ux('Review request'))),
            ]),
      ));

  Future<void> _submit() async {
    if (isSaving || _submitted) return;
    final completion = _validateCustomBookingCompletion();
    if (completion != null) {
      _showIncomplete(completion);
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final manifest = _manifestPayload();
      final decoded = await _post({
        "do": "reserve_custom_booking",
        "custom_booking": {
          "planning_mode": planningMode,
          "trip_description":
              planningMode == "assisted" ? _tripDescription.text.trim() : "",
          "days": _tripLength,
          "start_date": _fmt(startDate),
          "residence": residence,
          "currency": currency,
          "country_of_origin": Globals.country_of_residence.trim(),
          "contact": _contact.text.trim(),
          "email": _email.text.trim(),
          "additional_info": _notes.text.trim(),
          "needs_vehicle": needsVehicle ? "1" : "0",
          "prefered_vehicle_type":
              needsVehicle ? (selectedVehicleType ?? "") : "",
          "arrival_mode": arrivalMode ?? "Flight",
          "arrival_mode_details": _modeDetails(arrivalMode ?? "Flight", true),
          "departure_mode": departureMode ?? "Flight",
          "departure_mode_details":
              _modeDetails(departureMode ?? "Flight", false),
          // An assisted request carries no stops - that is the whole point.
          "items": planningMode == "assisted" ? const [] : _itineraryItems(),
          "tourist_manifest": manifest,
        },
      });

      if (!mounted) return;
      setState(() {
        isSaving = false;
      });

      if (decoded == null || decoded["status"] != "Ok") {
        _snack(
            decoded?["statusMessage"]?.toString() ?? "Could not send booking");
        return;
      }

      _submitted = true;
      _draftTimer?.cancel();
      await _saveDraft();
      if (!mounted) return;
      final data = decoded["data"];
      final requestId = data is List && data.isNotEmpty ? '${data.first}' : '';
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: Text(_ux('Request received')),
              content: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    if (requestId.isNotEmpty)
                      SelectableText('${_ux('Request reference')}: $requestId'),
                    const SizedBox(height: 12),
                    Text(_ux(
                        'Our team will review availability and prepare your quote.')),
                    const SizedBox(height: 12),
                    Text(_ux('Awaiting review')),
                    const SizedBox(height: 12),
                    Text(_dateSummary()),
                  ])),
              actions: [
                FilledButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      if (requestId.isEmpty) {
                        goHomePage(context, tabIndex: 1);
                      } else {
                        Navigator.of(context).pushReplacement(MaterialPageRoute(
                            builder: (_) =>
                                BookingDetailScreen(bookingId: requestId)));
                      }
                    },
                    child: Text(_ux('View request')))
              ],
            )),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isSaving = false;
      });
      _snack(_ux(
          'We could not send your request. Your entries are still here. Please try again.'));
    }
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Widget _planningModeOption({
    required String mode,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = planningMode == mode;
    final card = InkWell(
      onTap: () => setState(() => planningMode = mode),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? Globals.swatchColor.withAlpha((0.08 * 255).round())
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Globals.swatchColor : Colors.grey.shade300,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? Globals.swatchColor : Colors.grey.shade600,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Globals.swatchColor : Colors.black87,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                height: 1.3,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
    final stacked = MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    return stacked ? card : Expanded(child: card);
  }

  /// A logistics setting shown as a line, edited behind a tap.
  ///
  /// Both of these are a handful of fields that are set once and then only
  /// glanced at. Left open on the page they are a column of dropdowns to scroll
  /// past; as a line each, the tab says what has been decided.
  /// Arriving or leaving under their own steam, rather than something we book.
  bool _arranged(String? mode) => (mode ?? "Flight") != "Personal means";

  /// The on/off line both logistics dialogs start with.
  Widget _logisticsSwitch({
    required String label,
    required String offLabel,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(label, style: const TextStyle(fontSize: 14)),
          value: value,
          activeColor: Globals.swatchColor,
          onChanged: onChanged,
        ),
        if (!value)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(offLabel,
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
          ),
      ],
    );
  }

  /// The same transport choices used for arrivals, departures and destinations.
  Widget _travelModeChoice({
    required String? mode,
    required ValueChanged<String> onChanged,
    bool allowTourVehicle = true,
  }) {
    final appLanguage = AppLanguageController.instance;
    final modes = <String>[
      "Personal means",
      "Flight",
      if (allowTourVehicle) "Tour vehicle",
    ];

    return DropdownButtonFormField<String>(
      value: modes.contains(mode) ? mode : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: appLanguage.translateDerivedText("Transport means"),
        border: const OutlineInputBorder(),
      ),
      items: modes
          .map((value) => DropdownMenuItem(
                value: value,
                child: Text(appLanguage.translateDerivedText(value)),
              ))
          .toList(),
      onChanged: (value) => onChanged(value ?? "Flight"),
    );
  }

  /// One room of a hotel stop, as a card: which room it is, what it is, how many
  /// are in it, its type and board, and who stays in it - ticked from the
  /// travellers, so the office knows who has which room.
  Widget _roomEditor(
      _BookingStopDraft stop, int index, void Function(VoidCallback) setInner) {
    final appLanguage = AppLanguageController.instance;
    final t = appLanguage.translateDerivedText;
    final room = stop.rooms[index];
    final rooms = _roomsFor(stop.entityId);
    final boards = _boardsFor(stop.entityId);
    final many = stop.rooms.length > 1;
    final summary =
        [room.type, room.boarding].where((v) => v.isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Globals.swatchColor.withValues(alpha: 0.12),
                child: Icon(Icons.king_bed_outlined,
                    size: 17, color: Globals.swatchColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("${t("Room")} ${index + 1}",
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(summary.isEmpty ? t("Choose a room type") : summary,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              roomGuestBadge(
                many || room.guests.isNotEmpty
                    ? room.guests.length
                    : _manifest.length,
                warn: many,
                t: t,
              ),
              if (many)
                IconButton(
                  tooltip: t("Remove room"),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setInner(() {
                    stop.rooms.removeAt(index);
                    _rememberRoomGroups(stop);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: rooms.contains(room.type) ? room.type : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: t("Room type"),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: rooms
                      .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(r, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (value) => setInner(() => room.type = value ?? ""),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: boards.contains(room.boarding) ? room.boarding : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: t("Boarding type"),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: boards
                      .map((b) => DropdownMenuItem(
                          value: b,
                          child: Text(b, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (value) =>
                      setInner(() => room.boarding = value ?? ""),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(t("Who stays in this room"),
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700)),
          if (_manifest.every(
              (p) => p.names.text.trim().isEmpty && p.age.text.trim().isEmpty))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                  t("Add the travellers first, then tick who stays in each room."),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            )
          else
            roomGuestChecklist(
              everyone: _manifest,
              roomGuests: stop.rooms.map((r) => r.guests).toList(),
              index: index,
              setInner: (change) => setInner(() {
                change();
                _rememberRoomGroups(stop);
              }),
              t: t,
            ),
          if (!many && room.guests.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(t("With one room, everyone stays in it."),
                  style:
                      TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
            ),
        ],
      ),
    );
  }

  /// "3 of 4 travellers placed" under a hotel's rooms once there is more than one.
  Widget _roomsPlaced(_BookingStopDraft stop) {
    if (stop.rooms.length < 2) return const SizedBox.shrink();
    final lists = stop.rooms.map((r) => r.guests).toList();
    final total = _manifest.length;
    final placed = total - unplacedGuests(lists, _manifest).length;
    final all = placed == total;
    final t = AppLanguageController.instance.translateDerivedText;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Row(
        children: [
          Icon(all ? Icons.check_circle_outline : Icons.info_outline,
              size: 16,
              color: all ? Colors.green.shade700 : const Color(0xFFB26A00)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              all
                  ? "${t('Everyone has a room')} ($placed/$total)"
                  : "$placed ${t('of')} $total ${t('travellers placed - tick everyone into a room')}",
              style: TextStyle(
                  fontSize: 12.5,
                  color: all ? Colors.green.shade800 : const Color(0xFFB26A00)),
            ),
          ),
        ],
      ),
    );
  }

  /// How a traveller reaches a stop, as a dropdown like "Getting around" below
  /// it. Arrival and departure keep the radio choice, which sits under a switch
  /// that says whether we are arranging them at all.
  Widget _travelModeDropdown({
    required String? mode,
    required ValueChanged<String> onChanged,
  }) {
    final appLanguage = AppLanguageController.instance;
    return DropdownButtonFormField<String>(
      value: _travelModes.contains(mode) ? mode : "Personal means",
      isExpanded: true,
      decoration: InputDecoration(
        labelText: appLanguage.tr('getting_there'),
        helperText: appLanguage.tr('getting_there_help'),
        border: const OutlineInputBorder(),
      ),
      items: _travelModes
          .map((m) => DropdownMenuItem(
              value: m,
              child: Text(appLanguage.translateDerivedText(m),
                  overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: (value) => onChanged(value ?? "Personal means"),
    );
  }

  Widget _logisticsCard({
    required String title,
    required String summary,
    required IconData icon,
    required VoidCallback onEdit,
    bool? complete,
  }) {
    return _sectionCard(
      title: title,
      complete: complete,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: Globals.swatchColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  summary,
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
              Icon(Icons.edit_outlined, size: 20, color: Colors.grey.shade600),
            ],
          ),
        ),
      ),
    );
  }

  /// What the arrival and departure card says without being opened.
  String _travelLogisticsSummary() {
    final appLanguage = AppLanguageController.instance;
    final arrival = _arranged(arrivalMode)
        ? appLanguage.translateDerivedText(arrivalMode ?? "Flight")
        : appLanguage.translateDerivedText("Own means");
    final departure = _arranged(departureMode)
        ? appLanguage.translateDerivedText(departureMode ?? "Flight")
        : appLanguage.translateDerivedText("Own means");
    final from = _arrivalCountry.text.trim();
    final homeAirport = _arrivalPickup.text.trim();
    final localAirport = _arrivalLocalAirport.text.trim();

    final parts = <String>[
      "${appLanguage.translateDerivedText("In")}: $arrival"
          "${from.isEmpty ? "" : " ${appLanguage.translateDerivedText("from")} $from"}"
          "${homeAirport.isEmpty ? "" : " - $homeAirport"}"
          "${arrivalMode == "Flight" && localAirport.isNotEmpty ? " → $localAirport" : ""}",
      "${appLanguage.translateDerivedText("Out")}: $departure"
          "${_departurePickup.text.trim().isEmpty ? "" : " - ${_departurePickup.text.trim()}"}",
    ];
    return parts.join("\n");
  }

  String _destinationLogisticsSummary() {
    final appLanguage = AppLanguageController.instance;
    final parts = <String>[
      needsVehicle
          ? appLanguage.translateDerivedText("Vehicle needed") +
              ((selectedVehicleType ?? "").isEmpty
                  ? ""
                  : " - $selectedVehicleType")
          : appLanguage.translateDerivedText("No vehicle needed"),
    ];
    for (final stop in stops) {
      final destination = _selectedItem(stop);
      if (destination == null) continue;
      final there = appLanguage.translateDerivedText(stop.travelMode);
      final around = stop.destinationTransportMode.isEmpty
          ? appLanguage.tr('not_needed')
          : appLanguage.translateDerivedText(stop.destinationTransportMode);
      parts.add(
          '${destination.name}: ${appLanguage.tr('getting_there')} $there; '
          '${appLanguage.tr('getting_around')} $around');
    }
    return parts.join('\n');
  }

  /// Destination vehicle status comes from the hotel and site choices, so the
  /// shared logistics card always reflects the current itinerary. This only
  /// ever turns the need ON to pick up a stop's own transport choice - it
  /// must never turn it OFF, or a vehicle the traveller explicitly asked for
  /// via the logistics dialog's own switch silently vanishes from the booking.
  void _syncDestinationVehicleNeed() {
    final requestedAtStop = stops.any((stop) =>
        stop.travelMode == "Tour vehicle" ||
        stop.destinationTransportMode == "Tour vehicle");
    if (requestedAtStop) {
      needsVehicle = true;
    }
    if (!needsVehicle) {
      selectedVehicleType = null;
    } else if (selectedVehicleType == null && vehicleBrands.isNotEmpty) {
      selectedVehicleType = vehicleBrands.first;
    }
  }

  /// Wraps a set of fields in the same dialog the rest of this screen uses.
  Future<void> _editLogistics(String title,
      List<Widget> Function(void Function(VoidCallback)) fields) async {
    await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(title,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: fields(setInner),
              ),
            ),
          ),
          actions: <Widget>[
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor),
              onPressed: () => Navigator.pop(diagContext, true),
              child: Text(_ux("Done"),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    // No cancel here: these are switches and dropdowns whose effect is visible
    // as it is made, and there is nothing typed that a revert would rescue.
    if (mounted) setState(() {});
  }

  Future<void> _editVehicleLogistics() async {
    final appLanguage = AppLanguageController.instance;
    await _editLogistics(
      appLanguage.translateDerivedText("Destination logistics"),
      (setInner) => [
        _logisticsSwitch(
          label: appLanguage.translateDerivedText(
              "Do you need a vehicle between destinations?"),
          offLabel: appLanguage
              .translateDerivedText("You will make your own way between them."),
          value: needsVehicle,
          onChanged: (value) => setInner(() {
            needsVehicle = value;
            if (value &&
                selectedVehicleType == null &&
                vehicleBrands.isNotEmpty) {
              selectedVehicleType = vehicleBrands.first;
            }
          }),
        ),
        if (needsVehicle) ...[
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: selectedVehicleType,
            isExpanded: true,
            decoration: InputDecoration(
              labelText:
                  appLanguage.translateDerivedText("Preferred vehicle type"),
              border: const OutlineInputBorder(),
            ),
            items: vehicleBrands
                .map((brand) => DropdownMenuItem(
                      value: brand,
                      child: Text(brand, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (value) => setInner(() => selectedVehicleType = value),
          ),
        ],
        if (planningMode == 'self' && stops.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(appLanguage.translateDerivedText("Destination transport"),
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Globals.swatchColor)),
          const SizedBox(height: 8),
          ...stops.map((stop) {
            final destination = _selectedItem(stop);
            if (destination == null || _isTransit(stop)) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(destination.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _travelModeDropdown(
                    mode: stop.travelMode,
                    onChanged: (value) =>
                        setInner(() => stop.travelMode = value),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _destinationTransportModes
                            .contains(stop.destinationTransportMode)
                        ? stop.destinationTransportMode
                        : "",
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: appLanguage.tr('getting_around'),
                      border: const OutlineInputBorder(),
                    ),
                    items: _destinationTransportModes
                        .map((mode) => DropdownMenuItem(
                            value: mode,
                            child: Text(mode.isEmpty
                                ? appLanguage.tr('not_needed')
                                : appLanguage.translateDerivedText(mode))))
                        .toList(),
                    onChanged: (value) => setInner(
                        () => stop.destinationTransportMode = value ?? ""),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
    if (mounted) setState(_syncDestinationVehicleNeed);
  }

  Future<void> _editTravelLogistics() async {
    final appLanguage = AppLanguageController.instance;
    final allowArrivalDepartureVehicle = residence == "resident";
    if (!allowArrivalDepartureVehicle) {
      if (arrivalMode == "Tour vehicle") arrivalMode = "Flight";
      if (departureMode == "Tour vehicle") departureMode = "Flight";
    }
    _defaultKenyanAirports();
    return _editLogistics(
      appLanguage.translateDerivedText("Arrival and departure logistics"),
      (setInner) => [
        Text(appLanguage.translateDerivedText("Arrival"),
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Globals.swatchColor)),
        _logisticsSwitch(
          label: appLanguage.translateDerivedText(
              "Should we arrange your arrival transport?"),
          offLabel:
              appLanguage.translateDerivedText("You will use your own means."),
          value: _arranged(arrivalMode),
          onChanged: (value) => setInner(() {
            arrivalMode = value ? "Flight" : "Personal means";
            _defaultKenyanAirports();
          }),
        ),
        if (_arranged(arrivalMode))
          _travelModeChoice(
            mode: arrivalMode,
            onChanged: (value) => setInner(() {
              arrivalMode = value;
              _defaultKenyanAirports();
            }),
            allowTourVehicle: allowArrivalDepartureVehicle,
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _arrivalCountry,
          decoration: InputDecoration(
            labelText: appLanguage.translateDerivedText("Home country"),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _arrivalPickup,
          decoration: InputDecoration(
            labelText: arrivalMode == "Flight"
                ? appLanguage.translateDerivedText("Home airport")
                : appLanguage.translateDerivedText("Arrival pickup point"),
            border: const OutlineInputBorder(),
          ),
        ),
        if (arrivalMode == "Flight") ...[
          const SizedBox(height: 12),
          TextField(
            controller: _arrivalLocalAirport,
            decoration: InputDecoration(
              labelText:
                  appLanguage.translateDerivedText("Kenyan arrival airport"),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Text(appLanguage.translateDerivedText("Departure"),
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Globals.swatchColor)),
        _logisticsSwitch(
          label: appLanguage.translateDerivedText(
              "Should we arrange your departure transport?"),
          offLabel:
              appLanguage.translateDerivedText("You will use your own means."),
          value: _arranged(departureMode),
          onChanged: (value) => setInner(() {
            departureMode = value ? "Flight" : "Personal means";
            _defaultKenyanAirports();
          }),
        ),
        if (_arranged(departureMode))
          _travelModeChoice(
            mode: departureMode,
            onChanged: (value) => setInner(() {
              departureMode = value;
              _defaultKenyanAirports();
            }),
            allowTourVehicle: allowArrivalDepartureVehicle,
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _departurePickup,
          decoration: InputDecoration(
            labelText: departureMode == "Flight"
                ? appLanguage.translateDerivedText("Kenyan airport")
                : appLanguage.translateDerivedText("Departure pickup point"),
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  /// [complete] colours a required section: red until it holds what the
  /// booking needs, green once it does. Left null for sections nothing is
  /// demanded of, so red and green keep their meaning.
  /// The same four fields the submit check insists on, asked here so the
  /// answer shows while there is still something to do about it.
  bool _personComplete(ManifestPersonDraft person) =>
      manifestPersonComplete(person);

  String get _defaultDocumentType =>
      residence.trim().toLowerCase() == "resident" ? "ID" : "Passport";

  bool get _travellersComplete =>
      _manifest.isNotEmpty && _manifest.every(_personComplete);

  bool get _contactComplete => _contact.text.trim().isNotEmpty;

  /// Every destination has somewhere to be.
  bool get _destinationsComplete =>
      stops.isNotEmpty &&
      stops.every((stop) =>
          _selectedItem(stop) != null &&
          (!_isTransit(stop) ||
              (stop.transitOriginId != null && stop.transitOriginId != stop.entityId &&
                  (_selectedRoute(stop) != null ||
                      (stop.transitRouteId == 'custom' &&
                          (stop.customTransitDuration ?? 0) > 0 &&
                          (stop.customTransitDuration ?? 0) <= 2880)))) &&
          stop.day >= 1 &&
          stop.days >= 1 &&
          (stop.kind != "hotel" ||
              everyoneHasARoom(
                  stop.rooms.map((r) => r.guests).toList(), _manifest)));

  /// A brief long enough to plan from.
  bool get _briefComplete =>
      _tripDescription.text.trim().length >= 20 && requestedDays >= 1;

  bool get _vehicleLogisticsComplete =>
      !needsVehicle || (selectedVehicleType ?? "").isNotEmpty;

  bool get _travelLogisticsComplete =>
      arrivalMode != null &&
      departureMode != null &&
      (arrivalMode == "Flight"
          ? _arrivalLocalAirport.text.trim().isNotEmpty
          : _arrivalPickup.text.trim().isNotEmpty) &&
      _departurePickup.text.trim().isNotEmpty;

  Widget _sectionCard(
      {required String title,
      required Widget child,
      bool? complete,
      Key? sectionKey}) {
    final done = complete == true;
    final missing = complete == false && _showValidation;
    final accent = done
        ? Colors.green.shade700
        : missing
            ? const Color(0xFFC0392B)
            : Globals.swatchColor;

    return Card(
      key: sectionKey,
      margin: const EdgeInsets.only(left: 20, right: 20, bottom: 16),
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: complete == null
            ? BorderSide(color: Colors.grey.shade200)
            : BorderSide(color: accent.withOpacity(0.55), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            color: accent.withOpacity(complete == null ? 0.1 : 0.12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                if (complete != null) ...[
                  Icon(done ? Icons.check_circle : Icons.error_outline,
                      size: 17, color: accent),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    complete == null
                        ? title
                        : '$title - ${_ux(done ? 'Complete' : 'Needs details')}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: complete == null ? null : accent),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }

  /// One line per stop, with the detail behind a tap.
  ///
  /// The drive that gets them here - shown beside the visit, never folded
  /// into it, and always as an estimate: it comes from how far apart the two
  /// places are, not from a measured road.
  Widget _driveLine(PlannedStop drive) {
    final appLanguage = AppLanguageController.instance;
    final km = drive.distanceKm >= 0 ? " - ${drive.distanceKm.round()} km" : "";
    return Row(
      children: [
        Icon(Icons.directions_car_filled_outlined,
            size: 13, color: Colors.grey.shade600),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            "${drive.name}: ${appLanguage.translateDerivedText('about')} "
            "${ItineraryPlanner.spell(drive.durationMinutes)} "
            "${appLanguage.translateDerivedText('drive')}$km",
            style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }

  /// What this stop means in hours: when it starts, when it ends, how long
  /// that is, and whose figure it is. An overnight stay says so instead,
  /// because it is not a number of hours at all.
  Widget _scheduleLine(_BookingStopDraft stop, PlannedStop planned) {
    final appLanguage = AppLanguageController.instance;

    if (planned.isAccommodation) {
      final nights = planned.nights;
      final stay = nights == 1
          ? appLanguage.translateDerivedText('1 night')
          : "$nights ${appLanguage.translateDerivedText('nights')}";
      final dates = planned.checkIn == null || planned.checkOut == null
          ? ""
          : " - ${_shortDate(planned.checkIn!)} to ${_shortDate(planned.checkOut!)}";
      return Row(
        children: [
          Icon(Icons.nightlight_round, size: 13, color: Globals.swatchColor),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              "${appLanguage.translateDerivedText('Accommodation')} - $stay$dates",
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Globals.swatchColor,
              ),
            ),
          ),
        ],
      );
    }

    final overruns = planned.endMinutes > ItineraryPlanner.rules.siteDayEnd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(Icons.schedule,
                size: 13,
                color: overruns ? Colors.orange.shade800 : Globals.swatchColor),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                "${ItineraryPlanner.clock(planned.startMinutes)} - "
                "${ItineraryPlanner.clock(planned.endMinutes)}",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color:
                      overruns ? Colors.orange.shade900 : Globals.swatchColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              ItineraryPlanner.spell(planned.durationMinutes),
              style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
            ),
            const SizedBox(width: 6),
            Text(
              planned.isUserModified
                  ? appLanguage.translateDerivedText('your choice')
                  : appLanguage.translateDerivedText('suggested'),
              style: TextStyle(
                fontSize: 14,
                fontStyle: FontStyle.italic,
                color: Colors.grey.shade500,
              ),
            ),
            InkWell(
              onTap: () => _changeDuration(stop, planned),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                child: Text(
                  appLanguage.translateDerivedText('change'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Globals.swatchColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _shortDate(DateTime date) => "${date.day} ${const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ][date.month - 1]}";

  /// Said once, at the top, when a day runs past the hour sites normally stop.
  ///
  /// It offers no fix of its own on purpose: shortening a stop, moving it to
  /// another day or simply accepting a late finish are all reasonable, and the
  /// traveller is the one who knows which.
  Widget _overflowNotice(ItineraryPlan plan) {
    if (plan.warnings.isEmpty) return const SizedBox.shrink();
    final appLanguage = AppLanguageController.instance;
    final worst =
        plan.warnings.reduce((a, b) => b.endsMinutes > a.endsMinutes ? b : a);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 17, color: Colors.orange.shade800),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${appLanguage.translateDerivedText('Day')} ${worst.day} "
                  "${appLanguage.translateDerivedText('finishes at')} "
                  "${ItineraryPlanner.clock(worst.endsMinutes)}"
                  "${worst.pastMidnight ? ' ${appLanguage.translateDerivedText('the next morning')}' : ''}",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.orange.shade900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  appLanguage.translateDerivedText(
                      'Sites usually wind up by 6:00 PM. You can shorten a stop, '
                      'move one to another day, or leave it as it is.'),
                  style: TextStyle(fontSize: 14, color: Colors.orange.shade900),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool get _shouldSuggestHotel {
    if (planningMode != 'self' || stops.any((stop) => stop.kind == 'hotel')) {
      return false;
    }
    final selectedSites = stops
        .where((stop) => stop.kind == 'site' && stop.entityId != null)
        .map((stop) => stop.entityId!)
        .toSet();
    return selectedSites.length > 1;
  }

  Widget _hotelSuggestion() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.hotel_outlined, color: Colors.amber.shade900),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_ux('Add an overnight stay'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  _ux('You have selected multiple sites. Adding a hotel helps us schedule a realistic journey between them.'),
                  style: const TextStyle(fontSize: 13, height: 1.3),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => _addStop(kind: 'hotel'),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(_ux('Add hotel')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The same reasoning as the travellers card: a five-stop itinerary rendered
  /// as five open forms is a wall to scroll past when all somebody wants is to
  /// see where they are going.
  Widget _stopRow(int rowIndex, _BookingStopDraft stop) {
    // Editing and removal work on the stop's place in `stops`; the drag needs
    // its place in the drawn list, and the two differ once headings are
    // interleaved.
    final index = stops.indexOf(stop);
    final appLanguage = AppLanguageController.instance;
    _ensureStopEntity(stop);
    final selected = _selectedItem(stop);
    final _p = _plan();
    final planned = _p.rows[stop];
    final drive = _p.drives[stop];
    final unit = stop.kind == "hotel"
        ? appLanguage.tr('nights')
        : appLanguage.tr('days');

    final bits = <String>[
      _isTransit(stop) ? _ux(stop.kind == 'airport' ? 'Air transport' : 'SGR transport') : stop.kind == "hotel" ? appLanguage.tr('hotel') : appLanguage.tr('site'),
      if (stop.kind == "hotel" && stop.rooms.length > 1)
        "${stop.rooms.length} ${appLanguage.translateDerivedText('rooms')}"
      else ...[
        if (stop.kind == "hotel" && stop.roomType.isNotEmpty) stop.roomType,
        if (stop.kind == "hotel" && stop.boardingType.isNotEmpty)
          stop.boardingType,
      ],
      "${stop.days} $unit",
      if (stop.activities.isNotEmpty)
        "${stop.activities.length} ${appLanguage.tr('activities')}",
    ];

    // The card itself, minus the buttons. Built by hand rather than with a
    // ListTile: the tile wraps everything in an ink well, and a drag begun
    // inside that never reaches the reorder listener.
    final body = GestureDetector(
      // Opaque, so the gaps between the icon and the text are draggable and
      // tappable too rather than being dead space.
      behavior: HitTestBehavior.opaque,
      onTap: () => _editStop(index),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
        child: Row(
          children: [
            // The heading above already says which day, so this says what kind
            // of place it is instead of repeating the number.
            CircleAvatar(
              radius: 14,
              backgroundColor: Globals.swatchColor.withOpacity(0.12),
              child: Icon(
                stop.kind == "hotel" ? Icons.hotel : Icons.park_outlined,
                size: 15,
                color: Globals.swatchColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (_isTransit(stop) ? planned?.name : selected?.name) ??
                        (stop.entityId == null
                            ? appLanguage.tr('select_location')
                            : _ux('Destination unavailable')),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      // Nothing picked yet is a prompt, not a place.
                      color: selected == null ? Colors.grey.shade500 : null,
                      fontStyle: selected == null ? FontStyle.italic : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bits.join(" - "),
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  if (drive != null) ...[
                    const SizedBox(height: 6),
                    _driveLine(drive),
                  ],
                  if (planned != null) ...[
                    const SizedBox(height: 6),
                    _scheduleLine(stop, planned),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return KeyedSubtree(
      key: ObjectKey(stop),
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: Column(
          children: [
            // Drag from anywhere on the card. The listener wraps only the body,
            // so the two buttons beside it stay ordinary buttons - a press
            // there edits or removes rather than picking the card up.
            ReorderableDelayedDragStartListener(
              index: rowIndex,
              child: body,
            ),
            Wrap(alignment: WrapAlignment.end, children: [
              if (stops.length > 1) ...[
                ReorderableDragStartListener(
                    index: rowIndex,
                    child: Tooltip(
                        message: _ux('Drag to move'),
                        child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.drag_handle)))),
                PopupMenuButton<String>(
                    tooltip: _ux('Move destination'),
                    onSelected: (action) => _moveStop(stop, action),
                    itemBuilder: (_) => [
                          PopupMenuItem(
                              value: 'day', child: Text(_ux('Move to day'))),
                          PopupMenuItem(
                              value: 'earlier',
                              child: Text(_ux('Move earlier'))),
                          PopupMenuItem(
                              value: 'later', child: Text(_ux('Move later'))),
                        ]),
              ],
              IconButton(
                onPressed: () => _editStop(index),
                icon: const Icon(Icons.edit_outlined, size: 20),
                tooltip: _ux("Edit"),
              ),
              if (stops.length > 1)
                IconButton(
                  onPressed: () => _removeStop(index),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: Colors.redAccent,
                  tooltip: _ux("Remove"),
                ),
            ]),
          ],
        ),
      ),
    );
  }

  /// How a traveller reaches a stop. The words the rest of the system already
  /// speaks - the portal's own transport form offers the same three.
  static const List<String> _travelModes = <String>[
    "Personal means",
    "Tour vehicle",
    "Flight",
  ];

  /// What carries them about once they are there. Empty means none is needed,
  /// which is the common case for a beach or a city hotel.
  static const List<String> _destinationTransportModes = <String>[
    "",
    "Tour vehicle",
    "Walking",
    "Boat",
  ];

  /// "HH:MM" for the server, or empty when the traveller left it to us.
  String _hhmm(TimeOfDay? t) => t == null
      ? ""
      : "${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}";

  /// The stop's kind, place, activities and length, edited in a dialog.
  ///
  /// The controls write straight to the draft, so the values are snapshotted on
  /// open and put back on cancel - otherwise cancelling would keep the edit.
  String _maskedPassport(String value) {
    final passport = value.trim();
    return passport.length <= 4
        ? '****'
        : '****${passport.substring(passport.length - 4)}';
  }

  String _dateSummary() {
    final lines = [
      '${_ux('Dates')}: ${_fmt(startDate)}',
      '${_ux('Last planned day')}: ${_fmt(_estimatedEndDate)}'
    ];
    if (planningMode == 'self') {
      DateTime? checkout;
      for (final stop in stops.where((stop) => stop.kind == 'hotel')) {
        final date = startDate.add(Duration(days: stop.day - 1 + stop.days));
        if (checkout == null || date.isAfter(checkout)) checkout = date;
      }
      if (checkout != null)
        lines.add('${_ux('Final checkout')}: ${_fmt(checkout)}');
    }
    return lines.join('\n');
  }

  Future<AmenityItem?> _chooseDestination(String kind, {int? roomCount}) async {
    final options = _itemsForKind(kind);
    var query = '';
    String? category;
    final categories = options
        .map((item) => item.type)
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return showModalBottomSheet<AmenityItem>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => StatefulBuilder(builder: (context, update) {
              final matches = options
                  .where((item) =>
                      (category == null || item.type == category) &&
                      '${item.name} ${item.subtitle} ${item.type}'
                          .toLowerCase()
                          .contains(query.toLowerCase()))
                  .toList();
              return Padding(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom),
                  child: FractionallySizedBox(
                      heightFactor: 0.85,
                      child: Column(children: [
                        ListTile(
                            title: Text(_ux('Choose destination')),
                            // The room count was settled before the hotel itself, so it stays
                            // in view here rather than being asked again or forgotten.
                            subtitle: roomCount == null
                                ? null
                                : Text(
                                    '$roomCount ${_ux(roomCount == 1 ? 'room' : 'rooms')}'),
                            trailing: IconButton(
                                tooltip: _ux('Close'),
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context))),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                                decoration: InputDecoration(
                                    labelText:
                                        _ux('Search by name or location'),
                                    prefixIcon: const Icon(Icons.search),
                                    border: const OutlineInputBorder()),
                                onChanged: (value) =>
                                    update(() => query = value))),
                        if (categories.isNotEmpty)
                          Padding(
                              padding: const EdgeInsets.all(16),
                              child: DropdownButtonFormField<String>(
                                  value: category,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                      labelText: _ux('Category')),
                                  items: [
                                    DropdownMenuItem<String>(
                                        value: null,
                                        child: Text(_ux('All categories'))),
                                    ...categories.map((value) =>
                                        DropdownMenuItem(
                                            value: value,
                                            child: Text(_ux(value))))
                                  ],
                                  onChanged: (value) =>
                                      update(() => category = value))),
                        Expanded(
                            child: matches.isEmpty
                                ? Center(
                                    child: Text(_ux('No destinations found')))
                                : ListView.builder(
                                    itemCount: matches.length,
                                    itemBuilder: (context, index) {
                                      final item = matches[index];
                                      return ListTile(
                                          title: Text(item.name),
                                          subtitle: Text(
                                              '${_ux(item.type)} - ${item.subtitle}'),
                                          onTap: () =>
                                              Navigator.pop(context, item));
                                    })),
                      ])));
            }));
  }

  /// Who was grouped together at whichever hotel the traveller most recently
  /// set rooms up for. A hotel newly turned to has not usually got a
  /// different party travelling - the same rooming is offered again, though
  /// each hotel still picks its own room type and boarding from what it
  /// sells. Touching one hotel's rooms afterward only ever changes that
  /// hotel; it does not reach back into ones already set up.
  List<List<ManifestPersonDraft>>? _lastRoomGroups;

  void _rememberRoomGroups(_BookingStopDraft stop) {
    if (stop.kind != "hotel") return;
    final meaningful =
        stop.rooms.length > 1 || stop.rooms.any((r) => r.guests.isNotEmpty);
    if (!meaningful) return;
    _lastRoomGroups =
        stop.rooms.map((r) => List<ManifestPersonDraft>.of(r.guests)).toList();
  }

  /// A room is pointless with nobody to put in it: a hotel never carries more
  /// rooms than there are travellers, and once every traveller already has one
  /// no more can be added.
  int _roomCapFor() {
    final travellers = manifestPayload(_manifest).length;
    return travellers > 0 ? travellers : 1;
  }

  bool _canAddMoreRoomTo(_BookingStopDraft stop) {
    if (stop.rooms.length >= 10) return false;
    if (stop.rooms.length >= _roomCapFor()) return false;
    return unplacedGuests(stop.rooms.map((r) => r.guests).toList(), _manifest)
        .isNotEmpty;
  }

  /// The moment a stop becomes a hotel, asks how many rooms it needs and adds
  /// them all at once - each still its own room type, boarding and guests,
  /// filled in afterwards in the editor below.
  void _showRoomRequirements(
    BuildContext dialogContext,
    _BookingStopDraft stop,
    void Function(VoidCallback) setOuter,
  ) {
    final t = AppLanguageController.instance.translateDerivedText;
    final cap = _roomCapFor();
    // A hotel already set up for this trip offers its grouping again, so the
    // question is not asked from nothing every time.
    final template = _lastRoomGroups;
    final starting = template != null
        ? template.length
        : (stop.rooms.isEmpty ? 1 : stop.rooms.length);
    var count = starting > cap ? cap : starting;
    showDialog<void>(
      context: dialogContext,
      builder: (noticeContext) => StatefulBuilder(
        builder: (noticeContext, setNotice) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.king_bed_outlined, color: Globals.swatchColor),
              const SizedBox(width: 10),
              Expanded(child: Text(t("Rooms for this hotel"))),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t("How many rooms do you need? Each one gets its own room "
                    "type and boarding, and the travellers who stay in it, "
                    "ticked from your travellers list."),
                style: const TextStyle(fontSize: 13.5, height: 1.4),
              ),
              if (template != null) ...[
                const SizedBox(height: 8),
                Text(
                  t("Starting from who shared a room at your other hotel - "
                      "change the count or who is in each room below if this "
                      "one should be different."),
                  style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: Colors.grey.shade700),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed:
                        count <= 1 ? null : () => setNotice(() => count--),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        count >= cap ? null : () => setNotice(() => count++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              if (count >= cap)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    manifestPayload(_manifest).isEmpty
                        ? t("Add your travellers first to ask for more than one room.")
                        : t("One room per traveller at most."),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
            ],
          ),
          actions: [
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: Globals.swatchColor),
              onPressed: () {
                setOuter(() {
                  while (stop.rooms.length < count) {
                    stop.rooms.add(stop.rooms.isEmpty
                        ? HotelRoom()
                        : stop.rooms.last.copyEmpty());
                  }
                  while (stop.rooms.length > count && stop.rooms.last.isEmpty) {
                    stop.rooms.removeLast();
                  }
                  // Only who is grouped together carries over - the room type
                  // and boarding stay this hotel's own to choose, since it may
                  // not sell what the other one does.
                  if (template != null) {
                    for (var i = 0;
                        i < stop.rooms.length && i < template.length;
                        i++) {
                      stop.rooms[i].guests
                        ..clear()
                        ..addAll(template[i]);
                    }
                  }
                  _rememberRoomGroups(stop);
                });
                Navigator.of(noticeContext).pop();
              },
              child: Text(
                  '${t("Add")} $count ${count == 1 ? t("room") : t("rooms")}'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transitRouteEditor(_BookingStopDraft stop, StateSetter update) {
    final routes = _routesFor(stop);
    final points = _itemsForKind(stop.kind);
    final custom = stop.transitRouteId == 'custom';
    final selected = custom || routes.any((r) => r.id == stop.transitRouteId)
        ? stop.transitRouteId : null;
    return Column(children: [
      DropdownButtonFormField<String>(
        value: selected, isExpanded: true,
        decoration: InputDecoration(labelText: _ux('Route'), border: const OutlineInputBorder()),
        items: [
          for (final route in routes) DropdownMenuItem(value: route.id, child: Text('${route.origin} → ${route.destination} · ${route.durationMinutes} min', overflow: TextOverflow.ellipsis)),
          DropdownMenuItem(value: 'custom', child: Text(_ux('Custom route'))),
        ],
        onChanged: (value) => update(() {
          stop.transitRouteId = value;
          if (value != 'custom') {
            final route = routes.firstWhere((r) => r.id == value);
            stop.transitOriginId = route.originId;
            stop.entityId = route.destinationId;
            stop.customTransitDuration = null;
          }
        }),
      ),
      if (custom) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: points.any((p) => p.id == stop.transitOriginId) ? stop.transitOriginId : null,
          isExpanded: true, decoration: InputDecoration(labelText: _ux('Source terminal'), border: const OutlineInputBorder()),
          items: [for (final point in points) DropdownMenuItem(value: point.id, child: Text(point.name, overflow: TextOverflow.ellipsis))],
          onChanged: (value) => update(() => stop.transitOriginId = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: points.any((p) => p.id == stop.entityId) ? stop.entityId : null,
          isExpanded: true, decoration: InputDecoration(labelText: _ux('Destination terminal'), border: const OutlineInputBorder()),
          items: [for (final point in points) DropdownMenuItem(value: point.id, child: Text(point.name, overflow: TextOverflow.ellipsis))],
          onChanged: (value) => update(() => stop.entityId = value),
        ),
        const SizedBox(height: 12),
        TextFormField(initialValue: stop.customTransitDuration?.toString() ?? '',
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: _ux('Journey duration (minutes)'), border: const OutlineInputBorder()),
          onChanged: (value) => stop.customTransitDuration = int.tryParse(value)),
      ],
    ]);
  }

  Future<void> _editStop(int index, {bool isNew = false}) async {
    if (index < 0 || index >= stops.length) return;
    final stop = stops[index];
    final appLanguage = AppLanguageController.instance;
    final beforeKind = stop.kind;
    final beforeEntity = stop.entityId;
    final beforeDay = stop.day;
    final beforeDays = stop.days;
    final beforeActivities = List<String>.from(stop.activities);
    final beforeRooms = stop.rooms.map((r) => r.copy()).toList();
    final beforeTime = stop.startTime;
    final beforeTravel = stop.travelMode;
    final beforeDestTransport = stop.destinationTransportMode;
    final beforeRoute = stop.transitRouteId;
    final beforeOrigin = stop.transitOriginId;
    final beforeDuration = stop.customTransitDuration;
    final beforeOrder = List<_BookingStopDraft>.from(stops);
    final beforeEnd = isNew ? null : _plan().rows[stop]?.endMinutes;
    final beforeFollowed = _followedBy(stop);

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) {
          _ensureStopEntity(stop);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              "${appLanguage.tr('day')} ${stop.day}",
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Every day so far, and the one after: the list grows as the
                    // itinerary does, so a trip is built by picking the next day
                    // rather than typing a number.
                    Builder(builder: (_) {
                      // What the others reach decides the choices: this stop's own
                      // day must not stretch the list, or a day could be skipped.
                      final lastDay = _lastDayOfOthers(stop);
                      if (stop.day > lastDay + 1) stop.day = lastDay + 1;
                      if (stop.day < 1) stop.day = 1;
                      return DropdownButtonFormField<int>(
                        value: stop.day,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: appLanguage.tr('day'),
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          for (var d = 1;
                              d <= (lastDay < 1 ? 1 : lastDay + 1);
                              d++)
                            DropdownMenuItem(
                              value: d,
                              child: Text(
                                '${appLanguage.tr('day')} $d · ${_fmt(startDate.add(Duration(days: d - 1)))}'
                                '${lastDay >= 1 && d == lastDay + 1 ? ' (${_ux('next day')})' : ''}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setInner(() {
                          stop.day = value ?? stop.day;
                          // Onto another day it comes last, after what is there.
                          final today = _visitsOn(stop.day, except: stop);
                          _placeAfter(
                              stop,
                              stop.kind == 'hotel' || today.isEmpty
                                  ? null
                                  : today.last);
                          if (stop.kind == 'hotel') {
                            stops.remove(stop);
                            stops.add(stop);
                          }
                        }),
                      );
                    }),
                    const SizedBox(height: 12),
                    if (stop.kind != 'hotel') ...[
                      // Which stop of the day this one comes after, like the staff
                      // editor's "start from": its time follows from that stop, so the
                      // day builds as one timeline and nothing overlaps.
                      DropdownButtonFormField<_BookingStopDraft?>(
                        value: _followedBy(stop),
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: _ux('Comes after'),
                          helperText: _ux(
                              'Its time follows from the stop you choose, so nothing overlaps.'),
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem<_BookingStopDraft?>(
                            value: null,
                            child: Text(_ux('First stop of the day'),
                                overflow: TextOverflow.ellipsis),
                          ),
                          for (final other in _visitsOn(stop.day, except: stop))
                            DropdownMenuItem<_BookingStopDraft?>(
                              value: other,
                              child: Text(
                                '${_ux('After')} ${_selectedItem(other)?.name ?? _ux('another stop')}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (anchor) =>
                            setInner(() => _placeAfter(stop, anchor)),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: stop.kind,
                            decoration: InputDecoration(
                              labelText: appLanguage.tr('stop_type'),
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              DropdownMenuItem(
                                  value: "site",
                                  child: Text(appLanguage.tr('site'))),
                              DropdownMenuItem(
                                  value: "hotel",
                                  child: Text(appLanguage.tr('hotel'))),
                              DropdownMenuItem(
                                  value: "airport",
                                  child: Text(_ux('Air transport'))),
                              DropdownMenuItem(
                                  value: "sgr_station",
                                  child: Text(_ux('SGR transport'))),
                            ],
                            onChanged: (value) {
                              final chosen = value ?? "site";
                              final becameHotel =
                                  chosen == "hotel" && stop.kind != "hotel";
                              setInner(() {
                                stop.kind = chosen;
                                stop.entityId = null;
                                stop.activities = <String>[];
                                stop.transitRouteId = null;
                                stop.transitOriginId = null;
                                stop.customTransitDuration = null;
                                stop.destinationTransportMode = "";
                                _ensureStopEntity(stop);
                              });
                              if (becameHotel && !stop.roomsIntroduced) {
                                stop.roomsIntroduced = true;
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (mounted)
                                    _showRoomRequirements(
                                        context, stop, setInner);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_isTransit(stop)) _transitRouteEditor(stop, setInner),
                    if (!_isTransit(stop)) OutlinedButton.icon(
                      icon: const Icon(Icons.search),
                      label: Text(_selectedItem(stop)?.name ??
                          (stop.entityId == null
                              ? appLanguage.tr('select_location')
                              : _ux('Destination unavailable'))),
                      onPressed: () async {
                        final selected = await _chooseDestination(stop.kind,
                            roomCount:
                                stop.kind == "hotel" && stop.rooms.isNotEmpty
                                    ? stop.rooms.length
                                    : null);
                        if (selected != null && context.mounted)
                          setInner(() {
                            stop.entityId = selected.id;
                            stop.activities = <String>[];
                            stop.transitRouteId = null;
                                stop.transitOriginId = null;
                            stop.customTransitDuration = null;
                          });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_selectedItem(stop) == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _ux('Choose a destination before adding trip details.'),
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade600),
                        ),
                      )
                    else ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          appLanguage.tr('activities'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Globals.swatchColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedActivities(stop).isEmpty
                            ? [Text(appLanguage.tr('no_activities'))]
                            : _selectedActivities(stop).map((activity) {
                                final selected =
                                    stop.activities.contains(activity);
                                return FilterChip(
                                  label: Text(activity),
                                  selected: selected,
                                  onSelected: (value) {
                                    setInner(() {
                                      if (value) {
                                        if (!stop.activities
                                            .contains(activity)) {
                                          stop.activities.add(activity);
                                        }
                                      } else {
                                        stop.activities.remove(activity);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                      ),
                      const SizedBox(height: 12),
                      // Only a hotel has rooms. Each room has its own type and its own board,
                      // offered from what the hotel publishes rather than from its rate
                      // book, so a room it sells but has not priced can still be asked for.
                      if (stop.kind == "hotel") ...[
                        if (stop.rooms.isEmpty) ...[
                          Builder(builder: (_) {
                            stop.rooms.add(HotelRoom());
                            return const SizedBox.shrink();
                          }),
                        ],
                        for (final entry in stop.rooms.asMap().entries) ...[
                          _roomEditor(stop, entry.key, setInner),
                          const SizedBox(height: 10),
                        ],
                        _roomsPlaced(stop),
                        Builder(builder: (_) {
                          final canAdd = _canAddMoreRoomTo(stop);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: canAdd
                                      ? () => setInner(() {
                                            stop.rooms.add(stop.rooms.isEmpty
                                                ? HotelRoom()
                                                : stop.rooms.last.copyEmpty());
                                            _rememberRoomGroups(stop);
                                          })
                                      : null,
                                  icon: const Icon(Icons.add),
                                  label: Text(appLanguage
                                      .translateDerivedText("Add room")),
                                ),
                              ),
                              if (!canAdd)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    manifestPayload(_manifest).length <=
                                            stop.rooms.length
                                        ? _ux('One room per traveller at most.')
                                        : _ux(
                                            'Every traveller already has a room.'),
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.grey.shade600),
                                  ),
                                ),
                            ],
                          );
                        }),
                        const SizedBox(height: 12),
                      ],
                      if (!_isTransit(stop)) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: stop.days.toString(),
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: stop.kind == "hotel"
                                      ? appLanguage.tr('nights')
                                      : appLanguage.tr('days'),
                                  border: const OutlineInputBorder(),
                                ),
                                onChanged: (value) {
                                  setInner(() {
                                    stop.days = int.tryParse(value) ?? 1;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],

                      /* When, and how they get there.

                 The time is deliberately optional. Most travellers know they
                 want two days in Amboseli and have no view on whether the game
                 drive starts at half six or seven, and forcing a time on every
                 stop would collect a lot of numbers nobody meant. Left empty,
                 the office's own day shape schedules it. */
                      InkWell(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: stop.startTime ??
                                const TimeOfDay(hour: 8, minute: 0),
                          );
                          if (picked != null)
                            setInner(() => stop.startTime = picked);
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: appLanguage.tr('start_time'),
                            helperText: stop.kind == 'site'
                                ? ItineraryPlanner.needsTravel(stop.travelMode)
                                    ? _ux(
                                        'Travel time is included before this visit.')
                                    : _ux(
                                        'The first site of a day starts at 8:00 AM; later ones follow the one before.')
                                : null,
                            border: const OutlineInputBorder(),
                            suffixIcon: stop.startTime == null
                                ? const Icon(Icons.schedule)
                                : IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    tooltip: appLanguage.tr('clear'),
                                    onPressed: () =>
                                        setInner(() => stop.startTime = null),
                                  ),
                          ),
                          child: Text(
                            stop.startTime == null
                                ? _plannedNote(stop) != null
                                    ? '${_plannedNote(stop)!.when.split(' - ').first} (${_ux('chosen for you')})'
                                    : appLanguage.tr('we_will_schedule_it')
                                : stop.startTime!.format(context),
                            style: TextStyle(
                              color: stop.startTime == null
                                  ? Colors.grey.shade600
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ),

                      if (_plannedNote(stop) != null) ...[
                        const SizedBox(height: 6),
                        Builder(builder: (_) {
                          final note = _plannedNote(stop)!;
                          final rules = ItineraryPlanner.rules;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${note.when}${note.after != null ? ' · ${_ux('after')} ${note.after}' : ' · ${_ux('first stop of the day')}'}',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.grey.shade700),
                              ),
                              if (note.asked != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${_ux('You asked for')} ${ItineraryPlanner.clock(note.asked!)}, ${_ux('but the stop before is still on. It starts when that ends.')}',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.orange.shade900,
                                      fontWeight: FontWeight.w600),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    icon: const Icon(Icons.auto_fix_high,
                                        size: 16),
                                    label: Text(_ux('Use the suggested time')),
                                    onPressed: () =>
                                        setInner(() => stop.startTime = null),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              _dayTimeline(note.day, note.row, note.drive),
                              if (note.spills) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${_ux('This runs past')} ${ItineraryPlanner.clock(rules.siteDayEnd)}, ${_ux('when sites close.')}',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.orange.shade900,
                                      fontWeight: FontWeight.w600),
                                ),
                                if (stop.day <= _lastDayOfOthers(stop))
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      icon: const Icon(Icons.event_available,
                                          size: 16),
                                      label: Text(
                                          '${_ux('Move to day')} ${stop.day + 1}'),
                                      onPressed: () => setInner(() {
                                        stop.day += 1;
                                        _placeAfter(
                                            stop,
                                            _visitsOn(stop.day, except: stop)
                                                .lastOrNull);
                                      }),
                                    ),
                                  ),
                              ],
                            ],
                          );
                        }),
                      ],

                      const SizedBox(height: 12),
                      _travelModeDropdown(
                        mode: stop.travelMode,
                        onChanged: (value) => setInner(() {
                          stop.travelMode = value;
                          // The planner owns the start time until the traveller chooses
                          // one: a stamp of 8:00 left by an older draft is cleared.
                          if (stop.kind == 'site' &&
                              !stop.durationEdited &&
                              stop.startTime ==
                                  const TimeOfDay(hour: 8, minute: 0)) {
                            stop.startTime = null;
                          }
                        }),
                      ),

                      if (!_isTransit(stop)) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: _destinationTransportModes
                                  .contains(stop.destinationTransportMode)
                              ? stop.destinationTransportMode
                              : "",
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: appLanguage.tr('getting_around'),
                            helperText: appLanguage.tr('getting_around_help'),
                            border: const OutlineInputBorder(),
                          ),
                          items: _destinationTransportModes
                              .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                      m == ""
                                          ? appLanguage.tr('not_needed')
                                          : AppLanguageController.instance
                                              .translateDerivedText(m),
                                      overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (value) => setInner(() =>
                              stop.destinationTransportMode = value ?? ""),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(diagContext, false),
                child: Text(_ux("Cancel")),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor),
                onPressed: () {
                  if (_isTransit(stop) && (stop.transitRouteId == null || stop.transitOriginId == null || stop.entityId == null || stop.transitOriginId == stop.entityId || (stop.transitRouteId == 'custom' && ((stop.customTransitDuration ?? 0) < 1 || (stop.customTransitDuration ?? 0) > 2880)))) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ux('Select a route with different terminals and a duration between 1 and 2880 minutes.')))); return;
                  }
                  Navigator.pop(diagContext, true);
                },
                child: Text(_ux("Done"),
                    style: const TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );

    if (!mounted) return;

    if (saved == true) {
      // A stay of several days becomes one entry per day, so each day can be
      // moved on its own.
      setState(() {
        _splitStopAcrossDays(stop);
        // Ending sooner or later than it did, with its place unchanged, carries
        // the change down the day to the stops whose time was fixed.
        if (beforeEnd != null &&
            stop.day == beforeDay &&
            stop.kind == beforeKind &&
            stop.kind != 'hotel' &&
            identical(_followedBy(stop), beforeFollowed)) {
          final after = _plan().rows[stop];
          if (after != null)
            _shiftFollowing(stop, after.endMinutes - beforeEnd);
        }
        // A day left empty by moving its last stop is closed up.
        _normaliseDays();
        _syncDestinationVehicleNeed();
      });
      return;
    }

    if (isNew) {
      setState(() => stops.remove(stop));
      return;
    }
    setState(() {
      stop.kind = beforeKind;
      stop.entityId = beforeEntity;
      stop.day = beforeDay;
      stop.days = beforeDays;
      stop.activities = beforeActivities;
      stop.rooms = beforeRooms;
      stop.startTime = beforeTime;
      stop.travelMode = beforeTravel;
      stop.destinationTransportMode = beforeDestTransport;
      stop.transitRouteId = beforeRoute;
      stop.transitOriginId = beforeOrigin;
      stop.customTransitDuration = beforeDuration;
      stops
        ..clear()
        ..addAll(beforeOrder);
    });
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(appLanguage.tr('custom_booking')),
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: _reviewBar(),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: const Color(0xFFF5F6F2),
        child: isLoading
            // Centred like every other call site. Without it the parent's
            // constraints reach the animation, the 30x30 box is ignored and
            // the flags render at their full asset size.
            ? Center(child: LoadingAnimation(30))
            : RefreshIndicator(
                onRefresh: _loadLists,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        color: Globals.swatchColor,
                        padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                        child: Text(
                          appLanguage.tr('build_itinerary'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                              _ux(
                                  'Our team will review availability and prepare your quote.'),
                              style:
                                  const TextStyle(fontSize: 16, height: 1.4))),
                      if (error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            error,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      _sectionCard(
                        title: appLanguage.translateDerivedText(
                            'How should we plan this trip?'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // IntrinsicHeight, because stretch needs a bounded
                            // height and this Row sits in a Column inside a
                            // scroll view, where the vertical constraint is
                            // infinite. Without it the two cards ask to be
                            // infinitely tall and the screen fails to lay out.
                            IntrinsicHeight(
                              child: Flex(
                                direction:
                                    MediaQuery.sizeOf(context).width < 380 ||
                                            MediaQuery.textScalerOf(context)
                                                    .scale(14) >
                                                20
                                        ? Axis.vertical
                                        : Axis.horizontal,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _planningModeOption(
                                    mode: "self",
                                    icon: Icons.edit_location_alt_outlined,
                                    title: appLanguage
                                        .translateDerivedText('I will plan it'),
                                    subtitle: appLanguage.translateDerivedText(
                                        'Pick your own sites, hotels and days'),
                                  ),
                                  const SizedBox(width: 10),
                                  _planningModeOption(
                                    mode: "assisted",
                                    icon: Icons.support_agent_rounded,
                                    title: appLanguage
                                        .translateDerivedText('Plan it for me'),
                                    subtitle: appLanguage.translateDerivedText(
                                        'Describe the trip and our team builds it'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      _sectionCard(
                        sectionKey: _travellersKey,
                        title: '${_ux('Travellers')} *',
                        complete: _travellersComplete,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  "${_manifest.length} ${_manifest.length == 1 ? appLanguage.tr('person') : appLanguage.tr('people')}",
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 14,
                                  ),
                                ),
                                // Shown while there is somebody to suggest. Skipping it costs
                                // nothing - Add person still opens a blank form.
                                if (_suggestedTravellers.isNotEmpty)
                                  TextButton.icon(
                                    onPressed: _addSuggestedTravellers,
                                    icon: const Icon(Icons.group_add_outlined,
                                        size: 18),
                                    label: Text(
                                      appLanguage.translateDerivedText(
                                          'Earlier travellers'),
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: _addManifestPerson,
                                  icon: const Icon(Icons.add),
                                  label: Text(appLanguage.tr('add_person')),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Column(
                              children: List.generate(
                                _manifest.length,
                                (index) =>
                                    _manifestRow(index, _manifest[index]),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _sectionCard(
                        sectionKey: _datesKey,
                        title: "${appLanguage.tr('trip_details')} *",
                        child: Column(
                          children: [
                            InkWell(
                              onTap: _pickStartDate,
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: appLanguage.tr('from'),
                                  errorText: _showValidation &&
                                          DateUtils.dateOnly(startDate)
                                              .isBefore(DateUtils.dateOnly(
                                                  DateTime.now()))
                                      ? _ux(
                                          'Choose a current or future start date')
                                      : null,
                                  border: OutlineInputBorder(),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(_fmt(startDate)),
                                    const Icon(Icons.calendar_month),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _dateSummary(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (planningMode == "assisted")
                        _sectionCard(
                          title: appLanguage.translateDerivedText(
                                  'Tell us about your trip') +
                              " *",
                          sectionKey: _destinationsKey,
                          complete: _briefComplete,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                appLanguage.translateDerivedText(
                                    'Where you would like to go, what you want to see and do, the pace you enjoy, and anything we should work around. The more you tell us, the closer the first draft will be.'),
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.35,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _tripDescription,
                                maxLines: 6,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: appLanguage.translateDerivedText(
                                      'We are two adults hoping to see the great migration, and would like a quiet camp rather than a big lodge...'),
                                  hintStyle: const TextStyle(fontSize: 14),
                                  border: const OutlineInputBorder(),
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      appLanguage
                                          .translateDerivedText('Trip length'),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: requestedDays > 1
                                        ? () => setState(() => requestedDays--)
                                        : null,
                                    icon: const Icon(
                                        Icons.remove_circle_outline_rounded),
                                  ),
                                  Text(
                                    "$requestedDays",
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: requestedDays < 60
                                        ? () => setState(() => requestedDays++)
                                        : null,
                                    icon: const Icon(
                                        Icons.add_circle_outline_rounded),
                                  ),
                                  Text(
                                    requestedDays == 1
                                        ? appLanguage
                                            .translateDerivedText('day')
                                        : appLanguage
                                            .translateDerivedText('days'),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        _sectionCard(
                          title: "${appLanguage.tr('sites_hotels')} *",
                          sectionKey: _destinationsKey,
                          complete: _destinationsComplete,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Count and action on one line above the list, the
                              // same shape as the travellers card.
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    "${stops.length} ${stops.length == 1 ? appLanguage.translateDerivedText('destination') : appLanguage.translateDerivedText('destinations')}",
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _addStop,
                                    icon: const Icon(Icons.add),
                                    label: Text(
                                        appLanguage.translateDerivedText(
                                            "Add destination")),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (stops.isEmpty) ...[
                                Text(
                                  _ux('Start with a site or hotel. You can add more destinations and arrange the days afterwards.'),
                                  style: const TextStyle(
                                      fontSize: 14, height: 1.35),
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: _addStop,
                                  icon: const Icon(
                                      Icons.add_location_alt_outlined),
                                  label:
                                      Text(_ux('Add your first destination')),
                                  style: FilledButton.styleFrom(
                                      backgroundColor: Globals.swatchColor),
                                ),
                              ] else ...[
                                // Above the list, not in it: every child of a
                                // ReorderableListView has to be keyed and
                                // draggable, and a warning is neither.
                                Text(
                                    _ux('Times and travel are estimates. Our team will confirm your itinerary.'),
                                    style: const TextStyle(fontSize: 14)),
                                const SizedBox(height: 12),
                                if (_shouldSuggestHotel) _hotelSuggestion(),
                                _overflowNotice(_plan().plan),
                                ReorderableListView(
                                  shrinkWrap: true,
                                  // It sits inside the page's scroll view; it must
                                  // not try to scroll on its own.
                                  physics: const NeverScrollableScrollPhysics(),
                                  buildDefaultDragHandles: false,
                                  onReorder: _reorderStops,
                                  // Without this the dragged card is lifted
                                  // by the default decorator, which draws it
                                  // full width over the section and past the
                                  // card's own edges. Keeping the child as it
                                  // is and only adding a shadow leaves it
                                  // inside its own borders while it moves.
                                  proxyDecorator: (child, index, animation) =>
                                      Material(
                                    color: Colors.transparent,
                                    elevation: 6,
                                    shadowColor: Colors.black45,
                                    borderRadius: BorderRadius.circular(12),
                                    child: child,
                                  ),
                                  children: _itineraryRows()
                                      .asMap()
                                      .entries
                                      .map((entry) => entry.value is _DayHeading
                                          ? _dayHeadingRow(
                                              entry.value as _DayHeading)
                                          : _stopRow(entry.key,
                                              entry.value as _BookingStopDraft))
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      if (planningMode == 'self' && stops.isNotEmpty)
                        KeyedSubtree(
                            key: _vehicleKey,
                            child: _logisticsCard(
                              title: appLanguage.translateDerivedText(
                                  "Destination logistics"),
                              summary: _destinationLogisticsSummary(),
                              icon: Icons.directions_car_filled_outlined,
                              onEdit: _editVehicleLogistics,
                              complete: _vehicleLogisticsComplete,
                            )),
                      KeyedSubtree(
                          key: _transportKey,
                          child: _logisticsCard(
                            title: appLanguage.translateDerivedText(
                                "Arrival and departure logistics"),
                            summary: _travelLogisticsSummary(),
                            icon: Icons.flight_takeoff_rounded,
                            onEdit: _editTravelLogistics,
                            complete: _travelLogisticsComplete,
                          )),
                      _sectionCard(
                          sectionKey: _contactKey,
                          title: _ux('Contact'),
                          complete: _contactComplete,
                          child: Column(children: [
                            TextFormField(
                              controller: _contact,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: _ux('Contact'),
                                errorText: _showValidation && !_contactComplete
                                    ? _ux('Add contact phone number')
                                    : null,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: _ux('Email'),
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _notes,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: _ux('Additional info'),
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ])),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
