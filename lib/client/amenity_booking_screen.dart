import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../component/loading.dart';
import '../component/vehicle_seat_map.dart';
import '../age_groups.dart';
import '../config.dart';
import '../httpclient.dart';
import 'amenity_list_screen.dart';
import 'booking_detail_screen.dart';
import 'client_nav.dart';
import 'custom_booking_screen.dart';
import '../localization/app_language_controller.dart';

/// One pickable price line returned by load_amenity_charges.
class _Option {
  final String code;
  final String label;
  final double unitPrice;
  int qty;

  _Option(this.code, this.label, this.unitPrice, {this.qty = 0});
}

/// One room on the booking.
///
/// A room is a thing you add, the way a traveller is - two doubles and a
/// single is three rooms, not three numbers typed into a price list. The
/// server still receives quantities per rate; they are counted from these
/// on the way out.
class _RoomDraft {
  String roomType;
  String boardingType;
  _RoomDraft({this.roomType = "", this.boardingType = ""});

  String get code => "$roomType|$boardingType";
}

class _ManifestPersonDraft {
  final TextEditingController names = TextEditingController();
  final TextEditingController nationality = TextEditingController();
  final TextEditingController passport = TextEditingController();
  final TextEditingController age = TextEditingController();
  String ageGroup = "Adult";
  String documentType = "Passport";

  /// The person doing the booking. Tracked on the draft rather than by
  /// position: rows can be deleted, and index 0 would then label somebody
  /// else as the account holder.
  bool isOwner = false;

  void dispose() {
    names.dispose();
    nationality.dispose();
    passport.dispose();
    age.dispose();
  }
}

/// Books a single hotel / site / vehicle, as opposed to a whole tour package.
/// Everything is priced by the server; this screen only collects the selection.
class AmenityBookingScreen extends StatefulWidget {
  final String entityId;
  final String entityName;
  final AmenityKind kind;
  final String? headerIconPath;

  /// A vehicle's seat plan, carried through from the amenity that was chosen.
  /// Passed rather than fetched: the detail screen already has it, and asking
  /// the server again for a string it has just sent would be a round trip for
  /// nothing. Empty for hotels and sites, and for a vehicle with no plan on
  /// file.
  final String seating;

  /// What each of those seats is doing. Carried through with the plan, for the
  /// same reason: the detail screen already has it.
  final Map<int, String> seatStatus;

  const AmenityBookingScreen({
    Key? key,
    required this.entityId,
    required this.entityName,
    required this.kind,
    this.headerIconPath,
    this.seating = "",
    this.seatStatus = const {},
  }) : super(key: key);

  @override
  State<AmenityBookingScreen> createState() => _AmenityBookingScreenState();
}

class _AmenityBookingScreenState extends State<AmenityBookingScreen> {
  /// Honours the same override the rest of the app uses, so this screen can be
  /// driven by a test at the HttpClient boundary rather than reaching out to
  /// the network.
  final HttpClient httpClient = Globals.httpClientOverride ?? HttpClient();

  final TextEditingController _contact = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  DateTime startDate = DateTime.now().add(const Duration(days: 1));
  DateTime endDate = DateTime.now().add(const Duration(days: 2));
  String residence = "nonresident";
  String currency = "KES";
  List<String> currencies = ["KES"];
  List<_Option> options = [];
  final List<_ManifestPersonDraft> _manifest = [_ManifestPersonDraft()];
  final List<_RoomDraft> _rooms = [];

  /// How the traveller gets here and away. The values the rest of the system
  /// already speaks: "Flight", "Tour vehicle", or "Personal means" when they
  /// are making their own way and there is nothing for us to arrange.
  String? arrivalMode = "Flight";
  String? departureMode = "Flight";
  final TextEditingController _arrivalCountry = TextEditingController();
  final TextEditingController _departureCountry = TextEditingController();
  final TextEditingController _arrivalPickup = TextEditingController();
  final TextEditingController _departurePickup = TextEditingController();

  /// Whether the traveller is standing in Kenya. A tour vehicle is a road
  /// transfer that starts here, so it is offered to somebody inside the country
  /// and to nobody else - the same rule the custom booking applies.
  bool _insideKenya = false;
  bool _locationKnown = false;

  /// Every room type and board this hotel can be asked for, priced or not.
  ///
  /// Sent by the server from the hotel's own room list and the house board
  /// list, not from the rate book - a hotel that has priced nothing still has
  /// rooms, and the office settles the figure when it checks availability.
  List<String> _roomVocabulary = [];
  List<String> _boardVocabulary = [];

  /// What to offer when the hotel names nothing. The same fallback the portal's
  /// rate form uses, and the house board list. An empty dropdown renders
  /// disabled, which reads as a broken screen rather than a silent hotel.
  static const List<String> _defaultRooms = ["single", "double", "twin"];
  static const List<String> _defaultBoards = [
    "Full board",
    "Half board",
    "Bed and breakfast",
    "Bed only"
  ];
  bool perDay = true;
  String season = "";

  /// People this client has booked for before, newest first.
  List<Map<String, String>> _previousTravellers = [];

  bool isLoading = true;
  bool isSaving = false;
  String error = "";

  /// entity_type as the API names it.
  String get _kind {
    switch (widget.kind) {
      case AmenityKind.hotels:
        return "hotel";
      case AmenityKind.sites:
        return "site";
      case AmenityKind.vehicles:
        return "vehicle";
    }
  }

  String get _unitNoun => widget.kind == AmenityKind.hotels ? "night" : "day";

  int get nights {
    final d = endDate.difference(startDate).inDays;
    return d < 1 ? 1 : d;
  }

  int get multiplier => perDay ? nights : 1;

  double get total {
    double sum = 0;
    for (final o in options) {
      sum += o.unitPrice * _qtyFor(o) * multiplier;
    }
    return sum;
  }

  bool get hasSelection => options.any((o) => _qtyFor(o) > 0);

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
                  "document_type": "${p["document_type"] ?? _defaultDocumentType}",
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
    return _manifest
        .any((p) => p.names.text.trim().toLowerCase() == wanted);
  }

  _ManifestPersonDraft _draftFrom(Map<String, String> person) {
    final draft = _ManifestPersonDraft();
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
  }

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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          person["passport"]!,
                      ];
                      return CheckboxListTile(
                        dense: true,
                        value: chosen.contains(name),
                        title: Text(name, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(bits.join(" - "),
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.grey.shade600)),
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
              onPressed: () => Navigator.pop(diagContext, <Map<String, String>>[]),
              child: const Text("Someone new"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Globals.swatchColor),
              onPressed: chosen.isEmpty
                  ? null
                  : () => Navigator.pop(
                        diagContext,
                        available
                            .where((p) => chosen.contains(p["names"]))
                            .toList(),
                      ),
              child: Text("Add ${chosen.length == 0 ? "" : chosen.length}".trim(),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addManifestPerson() async {
    setState(() {
      _manifest.add(_ManifestPersonDraft()
        ..documentType = _defaultDocumentType);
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
      _manifest[index].dispose();
      _manifest.removeAt(index);
    });
  }

  List<Map<String, dynamic>> _manifestPayload() {
    return _manifest
        .where(
          (person) =>
              person.names.text.trim().isNotEmpty ||
              person.nationality.text.trim().isNotEmpty ||
              person.passport.text.trim().isNotEmpty ||
              person.age.text.trim().isNotEmpty,
        )
        .map(
          (person) => {
            "names": person.names.text.trim(),
            "nationality": person.nationality.text.trim(),
            "agegroup": person.ageGroup,
            "age": person.age.text.trim(),
            "passport": person.passport.text.trim(),
            "document_type": person.documentType,
          },
        )
        .toList();
  }

  /// One line per traveller. The detail lives behind a tap.
  ///
  /// A manifest of five people rendered as five expanded forms is a wall of
  /// identical boxes to scroll past when all somebody wants is to check who is
  /// on the booking - so the card lists names, and editing happens in a dialog.
  Widget _manifestRow(int index, _ManifestPersonDraft person) {
    final name = person.names.text.trim();
    final bits = <String>[
      person.ageGroup,
      if (person.nationality.text.trim().isNotEmpty)
        person.nationality.text.trim(),
      if (person.passport.text.trim().isNotEmpty) person.passport.text.trim(),
    ];
    final detail = person.isOwner
        ? "You - " + bits.join(" - ")
        : bits.join(" - ");

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        onTap: () => _editPerson(index),
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: Globals.swatchColor.withOpacity(0.12),
          child: Text(
            "${index + 1}",
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Globals.swatchColor),
          ),
        ),
        title: Text(
          name.isEmpty ? "Tap to add details" : name,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            // A missing name is not a name, and should not read like one.
            color: name.isEmpty ? Colors.grey.shade500 : null,
            fontStyle: name.isEmpty ? FontStyle.italic : null,
          ),
        ),
        subtitle: Text(
          // Which traveller is short of something, rather than a single
          // complaint about the whole list when the booking is refused.
          _personComplete(person)
              ? detail
              : "Details missing - tap to complete",
          style: TextStyle(
            fontSize: 11.5,
            color: _personComplete(person)
                ? Colors.grey.shade600
                : const Color(0xFFC0392B),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: () => _editPerson(index),
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: "Edit",
            ),
            if (_manifest.length > 1)
              IconButton(
                onPressed: () => _removeManifestPerson(index),
                icon: const Icon(Icons.delete_outline, size: 20),
                color: Colors.redAccent,
                tooltip: "Remove",
              ),
          ],
        ),
      ),
    );
  }

  /// The traveller's details, edited in a dialog.
  ///
  /// The fields write straight to the draft's controllers, so the values are
  /// snapshotted on open and put back on cancel - otherwise a cancelled edit
  /// would already have been applied and the button would be lying.
  Future<void> _editPerson(int index, {bool isNew = false}) async {
    if (index < 0 || index >= _manifest.length) return;
    final person = _manifest[index];
    final before = <String, String>{
      "names": person.names.text,
      "nationality": person.nationality.text,
      "passport": person.passport.text,
      "documentType": person.documentType,
      "age": person.age.text,
      "ageGroup": person.ageGroup,
    };

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) {
        return StatefulBuilder(
          builder: (context, setInner) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              person.isOwner
                  ? "Person ${index + 1} (you)"
                  : "Person ${index + 1}",
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: person.ageGroup,
                    decoration: const InputDecoration(
                      labelText: "Age group",
                      border: OutlineInputBorder(),
                    ),
                    items: _ageGroupChoices(person.ageGroup)
                        .map((g) => DropdownMenuItem(
                            value: g,
                            child: Text(AppLanguageController.instance
                                .translateDerivedText(g))))
                        .toList(),
                    // Only reachable when the operator's bands have not loaded.
                    // With bands, the group follows the age and is not chosen.
                    onChanged: AgeGroups.isLoaded
                        ? null
                        : (value) =>
                            setInner(() => person.ageGroup = value ?? "Adult"),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: person.names,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: "Names *",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: person.nationality,
                    decoration: const InputDecoration(
                      labelText: "Nationality *",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: person.documentType,
                    decoration: const InputDecoration(
                      labelText: "Document type",
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: "ID", child: Text("ID")),
                      DropdownMenuItem(
                          value: "Passport", child: Text("Passport")),
                    ],
                    onChanged: (value) => setInner(
                        () => person.documentType = value ?? _defaultDocumentType),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: person.passport,
                    decoration: InputDecoration(
                      labelText: "${person.documentType} number *",
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: person.age,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: "Age *",
                      border: const OutlineInputBorder(),
                      // Says what the age just decided, so the traveller can
                      // see the consequence of typing it rather than having to
                      // trust the field above.
                      helperText: AgeGroups.isLoaded
                          ? (AgeGroups.forAge(person.age.text).isEmpty
                              ? null
                              : AgeGroups.forAge(person.age.text))
                          : null,
                    ),
                    onChanged: (value) {
                      if (!AgeGroups.isLoaded) return;
                      final group = AgeGroups.forAge(value);
                      // An age that falls in no band leaves the group alone
                      // rather than blanking one somebody already has.
                      if (group.isNotEmpty && group != person.ageGroup) {
                        setInner(() => person.ageGroup = group);
                      } else {
                        setInner(() {});
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(diagContext, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: Globals.swatchColor),
                onPressed: () => Navigator.pop(diagContext, true),
                child: const Text("Done", style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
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
    setState(() {
      person.names.text = before["names"]!;
      person.nationality.text = before["nationality"]!;
      person.passport.text = before["passport"]!;
      person.documentType = before["documentType"]!;
      person.age.text = before["age"]!;
      person.ageGroup = before["ageGroup"]!;
    });
  }

  @override
  void initState() {
    super.initState();
    // Repaint as it is typed, so the section turns green on the character
    // that completes it rather than at the next unrelated rebuild.
    _contact.addListener(() {
      if (mounted) setState(() {});
    });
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
    _manifest.first.documentType = _defaultDocumentType;
    for (final field in [_arrivalPickup, _departurePickup]) {
      field.addListener(() {
        if (mounted) setState(() {});
      });
    }
    if (Globals.country_of_residence.trim().isNotEmpty) {
      _arrivalCountry.text = Globals.country_of_residence.trim();
    }
    _loadCharges();
    _loadPreviousTravellers();
    // Read a fix the device already holds. Nothing is prompted here -
    // permission is asked for when the transfer dialog opens, which is
    // where the answer is actually used.
    _resolveInsideKenya();
  }

  @override
  void dispose() {
    for (final person in _manifest) {
      person.dispose();
    }
    _arrivalCountry.dispose();
    _departureCountry.dispose();
    _arrivalPickup.dispose();
    _departurePickup.dispose();
    _contact.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
    body.addAll({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "imei": Globals.deviceid,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final response = await httpClient.postPage(
        Globals.server + "get_tourism.php", "rid=" + jsonEncode(body), headers);
    if (response.isEmpty) {
      return null;
    }
    return jsonDecode(response) as Map<String, dynamic>;
  }

  Future<void> _loadCharges() async {
    setState(() {
      isLoading = true;
      error = "";
    });

    // Keep any quantities the user already chose across a currency change.
    final previous = {for (final o in options) o.code: o.qty};

    try {
      final decoded = await _post({
        "do": "load_amenity_charges",
        "entity_type": _kind,
        "entityid": widget.entityId,
        "residence": residence,
        "currency": currency,
        "travel_date": _fmt(startDate),
      });

      if (decoded == null || decoded["status"] != "Ok") {
        setState(() {
          isLoading = false;
          error = decoded?["statusMessage"]?.toString() ?? "Could not load prices";
        });
        return;
      }

      final data = decoded["data"] as List;
      final loaded = (data[6] as List)
          .map((r) => _Option(r[0].toString(), r[1].toString(),
              double.tryParse(r[2].toString()) ?? 0,
              qty: previous[r[0].toString()] ?? 0))
          .toList();

      final loadedCurrencies =
          (data[7] as List).map((c) => c.toString()).toList();

      setState(() {
        season = data[3].toString();
        perDay = data[8].toString() == "1";
        // Vehicles have no price book yet, so offer a single unpriced line the
        // portal will cost at the amount-payable step.
        options = loaded.isNotEmpty
            ? loaded
            : [_Option("Hire", "Hire", 0, qty: previous["Hire"] ?? 0)];
        // Appended by the server after the per-day flag; absent on an older
        // build, where the published rates stay the only source.
        _roomVocabulary = data.length > 9 && data[9] is List
            ? (data[9] as List).map((e) => e.toString().trim()).toList()
            : <String>[];
        _boardVocabulary = data.length > 10 && data[10] is List
            ? (data[10] as List).map((e) => e.toString().trim()).toList()
            : <String>[];
        currencies = loadedCurrencies.isNotEmpty ? loadedCurrencies : [currency];
        // The client's own currency when this amenity prices in it; otherwise
        // the first the amenity does offer, since there is nothing else to
        // charge in.
        final declared = (Globals.currency ?? "").trim().toUpperCase();
        if (declared.isNotEmpty && currencies.contains(declared)) {
          currency = declared;
        } else if (!currencies.contains(currency)) {
          currency = currencies.first;
        }
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        error = "Error: $e";
      });
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? startDate : endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      if (isStart) {
        startDate = picked;
        if (!endDate.isAfter(startDate)) {
          endDate = startDate.add(const Duration(days: 1));
        }
      } else {
        endDate = picked.isAfter(startDate)
            ? picked
            : startDate.add(const Duration(days: 1));
      }
    });
    // The seasonal price book depends on the travel date.
    _loadCharges();
  }

  Future<void> _submit() async {
    final completion = _validateAmenityBookingCompletion();
    if (completion != null) {
      _snack(completion);
      return;
    }
    final manifest = _manifestPayload();
    setState(() => isSaving = true);

    try {
      final decoded = await _post({
        "do": "reserve_amenity",
        "amenity": {
          "entity_type": _kind,
          "entityid": widget.entityId,
          "country_of_origin": Globals.country_of_residence.trim(),
          "start_date": _fmt(startDate),
          "end_date": _fmt(endDate),
          "residence": residence,
          "currency": currency,
          "contact": _contact.text.trim(),
          "email": _email.text.trim(),
          "additional_info": _notes.text.trim(),
          "items": options
              .where((o) => _qtyFor(o) > 0)
              .map((o) => {"code": o.code, "label": o.label, "qty": _qtyFor(o)})
              .toList(),
          "arrival_mode": arrivalMode ?? "Flight",
          "arrival_mode_details": _modeDetails(arrivalMode ?? "Flight", true),
          "departure_mode": departureMode ?? "Flight",
          "departure_mode_details":
              _modeDetails(departureMode ?? "Flight", false),
          "tourist_manifest": manifest,
        },
      });

      setState(() => isSaving = false);

      if (decoded == null || decoded["status"] != "Ok") {
        _snack(decoded?["statusMessage"]?.toString() ?? "Could not reserve");
        return;
      }
      if (mounted) {
        final data = decoded["data"];
        final newReservationId =
            data is List && data.isNotEmpty ? data[0].toString() : "";
        _showDone(newReservationId);
      }
    } catch (e) {
      setState(() => isSaving = false);
      _snack("Error: $e");
    }
  }

  String? _validateAmenityBookingCompletion() {
    if (isLoading) {
      return "Please wait for booking details to finish loading";
    }
    if (!hasSelection) {
      return "Choose at least one item";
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
    if (_contact.text.trim().isEmpty) {
      return "Add contact phone number";
    }
    // A transfer we were asked to arrange with nowhere to collect from is a
    // request the office cannot act on.
    if (!_transfersComplete) {
      return "Say where we should meet you for arrival and departure";
    }
    return null;
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _showDone(String reservationId) {
    final appLanguage = AppLanguageController.instance;
    final outerContext = context;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(appLanguage.translateDerivedText("Reservation sent")),
        content: Text(
          appLanguage.translateDerivedText("Your request for ${widget.entityName} has been received. Our team will confirm availability and the final amount, then send you an invoice."),
        ),
        actions: [
          if (reservationId.isNotEmpty)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(outerContext).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => BookingDetailScreen(bookingId: reservationId),
                  ),
                  (route) => route.isFirst,
                );
              },
              child: Text(appLanguage.translateDerivedText("View booking")),
            ),
          TextButton(
            onPressed: () => goHomePage(context, tabIndex: 1),
            child: Text(appLanguage.tr('my bookings')),
          ),
          TextButton(
            onPressed: () => goHomePage(context, tabIndex: 0),
            child: Text(appLanguage.tr('done')),
          ),
        ],
      ),
    );
  }

  /// [complete] colours a required section: red until it holds what the
  /// booking needs, green once it does. Left null for sections nothing is
  /// demanded of, which keep the ordinary heading.
  /// A traveller the booking can actually be made for.
  ///
  /// The same four fields the submit check insists on, asked here so the
  /// answer shows while there is still something to do about it.
  bool _personComplete(_ManifestPersonDraft person) =>
      person.names.text.trim().isNotEmpty &&
      person.nationality.text.trim().isNotEmpty &&
      person.passport.text.trim().isNotEmpty &&
      person.age.text.trim().isNotEmpty;

  bool get _travellersComplete =>
      _manifest.isNotEmpty && _manifest.every(_personComplete);

  bool get _contactComplete => _contact.text.trim().isNotEmpty;

  Widget _sectionCard(
      {required String title, required Widget child, bool? complete}) {
    final done = complete == true;
    final missing = complete == false;
    final accent = done
        ? Colors.green.shade700
        : missing
            ? const Color(0xFFC0392B)
            : Globals.swatchColor;

    return Card(
      margin: const EdgeInsets.only(left: 20, right: 20, bottom: 16),
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      // A coloured edge, so the state reads down the page without having to
      // look at each heading in turn.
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
                  child: Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: complete == null ? null : accent)),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }

  Widget _dateTile(String label, DateTime value, bool isStart) {
    return Expanded(
      child: InkWell(
        onTap: () => _pickDate(isStart: isStart),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today,
                    size: 14, color: Globals.swatchColor),
                const SizedBox(width: 6),
                Text(_fmt(value),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Price lines grouped by the thing they are a variant of.
  ///
  /// The server sends a hotel's prices as one line per room-and-board pair,
  /// coded "Double|Full board". Flattened, that is a list of near-identical
  /// labels to read through; grouped, it is what a traveller is actually
  /// choosing - the room first, then how it is catered. Sites group the same
  /// way, by age group and fee type.
  Map<String, List<_Option>> _groupedOptions() {
    final grouped = <String, List<_Option>>{};
    for (final option in options) {
      final cut = option.code.indexOf("|");
      final group = cut > 0 ? option.code.substring(0, cut) : "";
      grouped.putIfAbsent(group, () => <_Option>[]).add(option);
    }
    return grouped;
  }

  /// The variant on its own - "Full board" rather than "Double - Full board",
  /// since the heading above already said which room it is.
  String _variantLabel(_Option option) {
    final cut = option.label.indexOf(" - ");
    return cut > 0 ? option.label.substring(cut + 3) : option.label;
  }

  Widget _optionGroup(String room, List<_Option> lines) {
    final chosen = lines.fold<int>(0, (sum, o) => sum + o.qty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (room.isNotEmpty) ...[
          Row(
            children: [
              Text(room,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Globals.swatchColor)),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: Colors.grey.shade300, height: 1)),
              if (chosen > 0) ...[
                const SizedBox(width: 8),
                Text("$chosen",
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ],
            ],
          ),
          const SizedBox(height: 6),
        ],
        ...lines.map(_optionRow),
        const SizedBox(height: 6),
      ],
    );
  }

  /// Hands this booking over to the itinerary planner.
  ///
  /// A second destination is what separates the two: one hotel is an amenity
  /// booking, a hotel and a park is an itinerary. Rather than grow this screen
  /// into a planner, it passes what has been entered to the screen that already
  /// is one - the amenity becomes day one and the traveller carries on.
  Future<void> _addAnotherDestination() async {
    final appLanguage = AppLanguageController.instance;

    final go = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(appLanguage.translateDerivedText("Plan a trip around this"),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: Text(
          appLanguage.translateDerivedText(
              "Adding another destination turns this into a custom trip, where "
              "you can set which day each place falls on and how you travel "
              "between them. Your dates and travellers come with you."),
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
            child: Text(appLanguage.translateDerivedText("Continue"),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (go != true || !mounted) return;

    // Replaces this screen rather than stacking on it: what is being planned is
    // the trip now, and leaving a half-finished amenity booking underneath
    // would give two places to submit the same stay from.
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (context) => CustomBookingScreen(
        seedKind: _kind,
        seedEntityId: widget.entityId,
        seedStart: startDate,
        seedDays: nights,
        seedTravellers: _manifest
            .where((person) => person.names.text.trim().isNotEmpty)
            .map((person) => {
                  "names": person.names.text.trim(),
                  "nationality": person.nationality.text.trim(),
                  "passport": person.passport.text.trim(),
                  "age": person.age.text.trim(),
                  "agegroup": person.ageGroup,
                })
            .toList(),
      ),
    ));
  }

  /// Hotels are booked by adding rooms rather than by counting rates.
  bool get _roomsAreListed => widget.kind == AmenityKind.hotels;

  /// The room types this hotel publishes, in the order it published them.
  List<String> get _roomTypes {
    // The hotel's own list first: a room it sells but has not priced is
    // still a room somebody can ask for.
    if (_roomVocabulary.isNotEmpty) return _roomVocabulary;
    final types = <String>[];
    for (final option in options) {
      final cut = option.code.indexOf("|");
      if (cut <= 0) continue;
      final type = option.code.substring(0, cut);
      if (!types.contains(type)) types.add(type);
    }
    return types.isNotEmpty ? types : _defaultRooms;
  }

  /// What that room type can be catered as.
  List<String> _boardingTypesFor(String roomType) {
    // A house list, so it does not vary by room once the rate book is no
    // longer what limits the choice.
    if (_boardVocabulary.isNotEmpty) return _boardVocabulary;
    final boards = <String>[];
    for (final option in options) {
      final cut = option.code.indexOf("|");
      if (cut <= 0) continue;
      if (option.code.substring(0, cut) != roomType) continue;
      final board = option.code.substring(cut + 1);
      if (!boards.contains(board)) boards.add(board);
    }
    return boards.isNotEmpty ? boards : _defaultBoards;
  }

  _Option? _optionForCode(String code) {
    for (final option in options) {
      if (option.code == code) return option;
    }
    return null;
  }

  void _addRoom() {
    final types = _roomTypes;
    if (types.isEmpty) return;
    final room = _RoomDraft(
      roomType: types.first,
      boardingType: _boardingTypesFor(types.first).isEmpty
          ? ""
          : _boardingTypesFor(types.first).first,
    );
    setState(() => _rooms.add(room));
    _editRoom(_rooms.length - 1, isNew: true);
  }

  /// One line per room, the detail behind a tap.
  Widget _roomRow(int index, _RoomDraft room) {
    final option = _optionForCode(room.code);
    final price = option == null || option.unitPrice <= 0
        ? AppLanguageController.instance
            .translateDerivedText("Priced on confirmation")
        : "$currency ${option.unitPrice.toStringAsFixed(2)}"
            "${perDay ? " per $_unitNoun" : ""}";

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        onTap: () => _editRoom(index),
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: Globals.swatchColor.withOpacity(0.12),
          child: Icon(Icons.king_bed_outlined,
              size: 15, color: Globals.swatchColor),
        ),
        title: Text(
          room.roomType.isEmpty ? "Tap to choose" : room.roomType,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          room.boardingType.isEmpty ? price : "${room.boardingType} - $price",
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
        ),
        trailing: IconButton(
          onPressed: () => setState(() => _rooms.removeAt(index)),
          icon: const Icon(Icons.delete_outline, size: 20),
          color: Colors.redAccent,
          tooltip: "Remove",
        ),
      ),
    );
  }

  /// Room type and board, chosen in a dialog.
  ///
  /// The board list follows the room, because a hotel prices the pair together
  /// and offering a combination it does not sell would be a rate we cannot
  /// honour.
  Future<void> _editRoom(int index, {bool isNew = false}) async {
    if (index < 0 || index >= _rooms.length) return;
    final room = _rooms[index];
    final appLanguage = AppLanguageController.instance;
    final beforeType = room.roomType;
    final beforeBoard = room.boardingType;

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) {
          final boards = _boardingTypesFor(room.roomType);
          final option = _optionForCode(room.code);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(appLanguage.translateDerivedText("Room"),
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    value: room.roomType.isEmpty ? null : room.roomType,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: appLanguage.translateDerivedText("Room type"),
                      border: const OutlineInputBorder(),
                    ),
                    items: _roomTypes
                        .map((type) => DropdownMenuItem(
                            value: type,
                            child:
                                Text(type, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) => setInner(() {
                      room.roomType = value ?? "";
                      // The old board may not be sold with the new room.
                      final allowed = _boardingTypesFor(room.roomType);
                      if (!allowed.contains(room.boardingType)) {
                        room.boardingType =
                            allowed.isEmpty ? "" : allowed.first;
                      }
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value:
                        boards.contains(room.boardingType) ? room.boardingType : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          appLanguage.translateDerivedText("Boarding type"),
                      border: const OutlineInputBorder(),
                    ),
                    items: boards
                        .map((board) => DropdownMenuItem(
                            value: board,
                            child:
                                Text(board, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) =>
                        setInner(() => room.boardingType = value ?? ""),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    option == null || option.unitPrice <= 0
                        ? appLanguage
                            .translateDerivedText("Priced on confirmation")
                        : "$currency ${option.unitPrice.toStringAsFixed(2)}"
                            "${perDay ? " per $_unitNoun" : ""}",
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Globals.swatchColor),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(diagContext, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor),
                onPressed: () => Navigator.pop(diagContext, true),
                child: const Text("Done",
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );

    if (!mounted) return;
    if (saved == true) {
      setState(() {});
      return;
    }
    if (isNew) {
      setState(() => _rooms.removeAt(index));
      return;
    }
    setState(() {
      room.roomType = beforeType;
      room.boardingType = beforeBoard;
    });
  }

  static const double _kenyaMinLat = -4.72;
  static const double _kenyaMaxLat = 5.51;
  static const double _kenyaMinLng = 33.90;
  static const double _kenyaMaxLng = 41.92;

  bool _inKenyaBox(Position fix) =>
      fix.latitude >= _kenyaMinLat &&
      fix.latitude <= _kenyaMaxLat &&
      fix.longitude >= _kenyaMinLng &&
      fix.longitude <= _kenyaMaxLng;

  /// Resolves the geofence.
  ///
  /// [ask] is false on screen load - reading a fix the device already has costs
  /// nothing and prompts nobody. It is true when the transfer dialog opens,
  /// which is the moment the answer matters and the only fair moment to ask.
  Future<void> _resolveInsideKenya({bool ask = false}) async {
    var inside = false;
    var known = false;

    try {
      var permission = await Geolocator.checkPermission();
      if (ask &&
          (permission == LocationPermission.denied ||
              permission == LocationPermission.unableToDetermine)) {
        permission = await Geolocator.requestPermission();
      }

      final granted = permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;

      if (granted) {
        var fix = await Geolocator.getLastKnownPosition();
        if (fix == null && ask && await Geolocator.isLocationServiceEnabled()) {
          fix = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
            timeLimit: const Duration(seconds: 12),
          );
        }
        if (fix != null) {
          inside = _inKenyaBox(fix);
          known = true;
        }
      }
    } catch (_) {
      // Denied, switched off, or timed out. Without a position there is no way
      // to honour the rule, so the option stays shut.
    }

    if (!mounted) return;
    setState(() {
      _insideKenya = inside;
      _locationKnown = known;
      if (!inside) {
        if (arrivalMode == "Tour vehicle") arrivalMode = "Flight";
        if (departureMode == "Tour vehicle") departureMode = "Flight";
      }
    });
  }

  /// Travelling under their own steam, rather than on something we book.
  bool _arranged(String? mode) => (mode ?? "Flight") != "Personal means";

  String get _defaultDocumentType =>
      residence.trim().toLowerCase() == "resident" ? "ID" : "Passport";

  /// A transfer we are asked to arrange needs somewhere to collect them from.
  bool get _transfersComplete =>
      (!_arranged(arrivalMode) || _arrivalPickup.text.trim().isNotEmpty) &&
      (!_arranged(departureMode) || _departurePickup.text.trim().isNotEmpty);

  /// The same detail shape the custom booking sends, so one reader on the
  /// server serves both.
  Map<String, String> _modeDetails(String mode, bool isArrival) {
    final country = isArrival
        ? _arrivalCountry.text.trim()
        : _departureCountry.text.trim();
    final pickup =
        isArrival ? _arrivalPickup.text.trim() : _departurePickup.text.trim();
    if (mode == "Flight") {
      return {
        "country": country.isEmpty ? "Kenya" : country,
        "home_airport": pickup,
        "local_airport": "",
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

  /// What the card says without being opened.
  String _transferSummary() {
    final appLanguage = AppLanguageController.instance;
    String leg(String? mode, TextEditingController pickup) {
      final name = _arranged(mode)
          ? appLanguage.translateDerivedText(mode ?? "Flight")
          : appLanguage.translateDerivedText("Own means");
      final where = pickup.text.trim();
      return where.isEmpty ? name : "$name - $where";
    }

    final from = _arrivalCountry.text.trim();
    return "${appLanguage.translateDerivedText("Arrival")}: ${leg(arrivalMode, _arrivalPickup)}"
        "${from.isEmpty ? "" : " (${appLanguage.translateDerivedText("from")} $from)"}"
        "\n${appLanguage.translateDerivedText("Departure")}: ${leg(departureMode, _departurePickup)}";
  }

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
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
          ),
      ],
    );
  }

  /// Flight or tour vehicle, once a transfer has been asked for.
  ///
  /// Tour vehicle is greyed rather than hidden where it does not apply: an
  /// option that is silently absent reads as a missing feature, while a
  /// disabled one carrying its reason answers the question.
  Widget _travelModeChoice({
    required String? mode,
    required ValueChanged<String> onChanged,
  }) {
    final appLanguage = AppLanguageController.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: "Personal means",
          groupValue: mode,
          activeColor: Globals.swatchColor,
          title: Text(appLanguage.translateDerivedText("Personal means"),
              style: const TextStyle(fontSize: 14)),
          onChanged: (value) => onChanged(value ?? "Personal means"),
        ),
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: "Flight",
          groupValue: mode,
          activeColor: Globals.swatchColor,
          title: Text(appLanguage.translateDerivedText("Flight"),
              style: const TextStyle(fontSize: 14)),
          onChanged: (value) => onChanged(value ?? "Flight"),
        ),
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: "Tour vehicle",
          groupValue: mode,
          activeColor: Globals.swatchColor,
          title: Text(
            appLanguage.translateDerivedText("Tour vehicle"),
            style: TextStyle(
                fontSize: 14,
                color: _insideKenya ? null : Colors.grey.shade500),
          ),
          subtitle: _insideKenya
              ? null
              : Text(
                  _locationKnown
                      ? appLanguage.translateDerivedText(
                          "Available while you are inside Kenya")
                      : appLanguage.translateDerivedText(
                          "Turn on location to check whether this is available"),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
          onChanged:
              _insideKenya ? (value) => onChanged(value ?? "Flight") : null,
        ),
      ],
    );
  }

  /// The transfer card: two lines saying what has been decided, edited on a tap.
  Widget _transferCard() {
    final appLanguage = AppLanguageController.instance;
    return _sectionCard(
      title: "${appLanguage.translateDerivedText("Arrival and departure")} *",
      complete: _transfersComplete,
      child: InkWell(
        onTap: _editTransfers,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(Icons.flight_takeoff_rounded,
                  size: 20, color: Globals.swatchColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(_transferSummary(),
                    style: const TextStyle(fontSize: 13, height: 1.35)),
              ),
              Icon(Icons.edit_outlined, size: 20, color: Colors.grey.shade600),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editTransfers() async {
    final appLanguage = AppLanguageController.instance;
    // The geofence decides whether tour vehicle can be picked, so it is settled
    // before the choice is put in front of anybody.
    await _resolveInsideKenya(ask: true);
    if (!mounted) return;

    await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(appLanguage.translateDerivedText("Arrival and departure"),
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(appLanguage.translateDerivedText("Arrival"),
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Globals.swatchColor)),
                  _logisticsSwitch(
                    label: appLanguage.translateDerivedText(
                        "Should we arrange your arrival transport?"),
                    offLabel: appLanguage
                        .translateDerivedText("You will make your own way."),
                    value: _arranged(arrivalMode),
                    onChanged: (value) => setInner(() {
                      arrivalMode = value ? "Flight" : "Personal means";
                    }),
                  ),
                  if (_arranged(arrivalMode))
                    _travelModeChoice(
                      mode: arrivalMode,
                      onChanged: (value) => setInner(() => arrivalMode = value),
                    ),
                  const SizedBox(height: 8),
                  _field(_arrivalCountry,
                      appLanguage.translateDerivedText("Travelling from")),
                  if (_arranged(arrivalMode))
                    _field(
                        _arrivalPickup,
                        arrivalMode == "Flight"
                            ? appLanguage.translateDerivedText("Arrival airport")
                            : appLanguage
                                .translateDerivedText("Arrival pickup point"),
                        required: true),
                  const SizedBox(height: 14),
                  Text(appLanguage.translateDerivedText("Departure"),
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Globals.swatchColor)),
                  _logisticsSwitch(
                    label: appLanguage.translateDerivedText(
                        "Should we arrange your departure transport?"),
                    offLabel: appLanguage
                        .translateDerivedText("You will make your own way."),
                    value: _arranged(departureMode),
                    onChanged: (value) => setInner(() {
                      departureMode = value ? "Flight" : "Personal means";
                    }),
                  ),
                  if (_arranged(departureMode))
                    _travelModeChoice(
                      mode: departureMode,
                      onChanged: (value) =>
                          setInner(() => departureMode = value),
                    ),
                  const SizedBox(height: 8),
                  if (_arranged(departureMode))
                    _field(
                        _departurePickup,
                        departureMode == "Flight"
                            ? appLanguage
                                .translateDerivedText("Departure airport")
                            : appLanguage.translateDerivedText(
                                "Departure drop-off point"),
                        required: true),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor),
              onPressed: () => Navigator.pop(diagContext, true),
              child: Text(appLanguage.translateDerivedText("Done"),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    // No cancel: every control here shows its effect as it is used, and there
    // is nothing a revert would rescue.
    if (mounted) setState(() {});
  }

  /// A site is priced per visitor, and the visitors are the travellers.
  ///
  /// Entering them twice is two chances to disagree, and it is the manifest the
  /// gate is checked against - so for a site the counts are read from the
  /// travellers card rather than typed here.
  bool get _visitorsFollowTravellers => widget.kind == AmenityKind.sites;

  /// Age groups are free text set by whoever entered the park's rates, so this
  /// is deliberately loose - "adult" matches "Adult", "child" matches
  /// "Children". A label nobody can match is left to the note below the card
  /// rather than being silently attached to the nearest rate.
  /// What the dropdown may offer.
  ///
  /// Once the operator's bands are loaded the group is worked out from the age,
  /// so the control is left showing that one value and disabled - a list of
  /// alternatives would invite somebody to contradict the age they just typed.
  List<String> _ageGroupChoices(String current) {
    if (AgeGroups.isLoaded) {
      return <String>[current.isEmpty ? AgeGroups.names.first : current];
    }
    final fallback = <String>["Adult", "Child", "Infant"];
    if (current.isNotEmpty && !fallback.contains(current)) {
      fallback.insert(0, current);
    }
    return fallback;
  }

  bool _ageGroupMatches(String rate, String traveller) {
    final r = rate.trim().toLowerCase();
    final t = traveller.trim().toLowerCase();
    if (r.isEmpty || t.isEmpty) return false;
    return r == t || r.contains(t) || t.contains(r);
  }

  /// How many of this rate are being booked.
  int _qtyFor(_Option option) {
    if (_roomsAreListed) {
      return _rooms.where((room) => room.code == option.code).length;
    }
    if (!_visitorsFollowTravellers) return option.qty;
    return _manifest
        .where((person) => _ageGroupMatches(option.code, person.ageGroup))
        .length;
  }

  /// Travellers whose age group matches none of the park's rates.
  int get _unratedTravellers {
    if (!_visitorsFollowTravellers) return 0;
    return _manifest
        .where((person) => !options
            .any((option) => _ageGroupMatches(option.code, person.ageGroup)))
        .length;
  }

  Widget _optionRow(_Option option) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_variantLabel(option),
            style: const TextStyle(fontSize: 13)),
                Text(
                  option.unitPrice > 0
                      ? "$currency ${option.unitPrice.toStringAsFixed(2)}"
                          "${perDay ? ' per $_unitNoun' : ' each'}"
                      : "Priced on confirmation",
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          if (_visitorsFollowTravellers)
            // Read only: change the travellers and this follows.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                "${_qtyFor(option)}",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _qtyFor(option) > 0 ? null : Colors.grey.shade400,
                ),
              ),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: option.qty > 0
                  ? () => setState(() => option.qty--)
                  : null,
            ),
            Text(option.qty.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => setState(() => option.qty++),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label,
      {int lines = 1, bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: lines,
        decoration: InputDecoration(
          // The asterisk is the convention and costs no space; the legend at
          // the top of the form says what it means.
          labelText: required ? "$label *" : label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  /// True once the traveller has typed anything worth losing, so the back
  /// gesture/button can warn before it silently drops a filled-out manifest.
  bool _hasUnsavedInput() {
    for (final person in _manifest) {
      if (person.names.text.trim().isNotEmpty ||
          person.nationality.text.trim().isNotEmpty ||
          person.passport.text.trim().isNotEmpty ||
          person.age.text.trim().isNotEmpty) {
        return true;
      }
    }
    return _rooms.isNotEmpty;
  }

  Future<bool> _confirmDiscard(BuildContext context) async {
    if (!_hasUnsavedInput()) return true;
    final appLanguage = AppLanguageController.instance;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(appLanguage.translateDerivedText("Discard this booking?")),
        content: Text(appLanguage.translateDerivedText(
            "The traveller details you entered will be lost.")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(appLanguage.translateDerivedText("Keep editing")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(appLanguage.translateDerivedText("Discard")),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (!await _confirmDiscard(context)) return;
        if (navigator.canPop()) {
          navigator.pop();
        }
      },
      child: Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        title: Text(appLanguage.tr('book')),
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
        child: isLoading
            ? Center(child: LoadingAnimation(30))
            : ListView(
                padding: EdgeInsets.zero,
                children: [
                  buildReservationDetailsDashboardHeader(
                    title: widget.entityName,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                    child: Text(
                      appLanguage.translateDerivedText(
                          "* Required. We need a room, every traveller's details, a phone number, and where to meet you."),
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ),
                  if (error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(error,
                          style: const TextStyle(color: Colors.red)),
                    ),
                  /* What is being booked, before when and for whom.

                     The plan was recorded against every vehicle and shown
                     nowhere, so "20 seats" was the whole description a
                     traveller had to go on - it could not tell five rows of
                     four from a minibus with a gangway down one side, and it
                     is the first thing anyone hiring a vehicle wants to see. */
                  if (widget.kind == AmenityKind.vehicles &&
                      VehicleSeatMap.hasPlan(widget.seating))
                    _sectionCard(
                      title: appLanguage.tr('seat_plan'),
                      child: VehicleSeatMap(
                        plan: widget.seating,
                        status: seatStatusOf(widget.seatStatus),
                      ),
                    ),
                  _sectionCard(
                    title: appLanguage.tr('dates'),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _dateTile(appLanguage.tr('from'), startDate, true),
                            _dateTile(appLanguage.tr('to'), endDate, false),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            perDay
                                ? "$nights ${_unitNoun}${nights == 1 ? '' : 's'}"
                                    "${season.isEmpty ? '' : '  •  $season'}"
                                : season,
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
                _sectionCard(
                  title: appLanguage.tr('rate'),
                  // Stated, not chosen. The rate a traveller qualifies for is a
                  // fact about them that the office already holds, and a picker
                  // here invited someone to select the cheaper one - or to pick
                  // a currency their card cannot settle. Both now follow the
                  // profile, and the profile is where they get changed.
                  child: Row(
                    children: [
                      Icon(Icons.verified_user_outlined,
                          size: 20, color: Globals.swatchColor),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          "${residence == "resident" ? appLanguage.translateDerivedText("Resident") : appLanguage.translateDerivedText("Non-resident")}"
                          " - $currency",
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
                  _sectionCard(
                    title: "${appLanguage.tr('travelers')} *",
                    complete: _travellersComplete,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "${_manifest.length} ${_manifest.length == 1 ? appLanguage.tr('person') : appLanguage.tr('people')}",
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                              ),
                            ),
                            // Shown while there is somebody to suggest. Skipping it costs
                            // nothing - Add person still opens a blank form.
                            if (_suggestedTravellers.isNotEmpty)
                              TextButton.icon(
                                onPressed: _addSuggestedTravellers,
                                icon: const Icon(Icons.group_add_outlined, size: 18),
                                label: Text(
                                  appLanguage.translateDerivedText('Earlier travellers'),
                                  style: const TextStyle(fontSize: 12.5),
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
                            (index) => _manifestRow(index, _manifest[index]),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _sectionCard(
                    // Required, and there is no field here to hang an asterisk on.
                    complete: hasSelection,
                    title: (widget.kind == AmenityKind.hotels
                            ? appLanguage.tr('rooms')
                            : widget.kind == AmenityKind.sites
                                ? appLanguage.tr('visitors')
                                : appLanguage.tr('vehicle')) +
                        " *",
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_roomsAreListed) ...[
                        // Count and action on one line, the same shape as the
                        // travellers card.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "${_rooms.length} ${_rooms.length == 1 ? appLanguage.translateDerivedText("room") : appLanguage.translateDerivedText("rooms")}",
                              style: TextStyle(
                                  color: Colors.grey.shade700, fontSize: 12),
                            ),
                            OutlinedButton.icon(
                              onPressed: _roomTypes.isEmpty ? null : _addRoom,
                              icon: const Icon(Icons.add),
                              label: Text(appLanguage
                                  .translateDerivedText("Add room")),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ..._rooms
                            .asMap()
                            .entries
                            .map((entry) => _roomRow(entry.key, entry.value)),
                        // A hotel with nothing published for this rate type
                        // and currency leaves nothing to add, and a button
                        // that simply will not press explains none of that.
                        if (_roomTypes.isEmpty)
                          Text(
                            appLanguage.translateDerivedText(
                                "This hotel has not published room rates for your rate type in this currency yet. Send the booking and the office will price it, or choose another hotel."),
                            style: TextStyle(
                                fontSize: 11.5,
                                height: 1.35,
                                color: Colors.orange.shade800),
                          )
                        else if (_rooms.isEmpty)
                          Text(
                            appLanguage.translateDerivedText(
                                "No rooms yet. Add one to see the price."),
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                      ] else if (_visitorsFollowTravellers) ...[
                        Text(
                          appLanguage.translateDerivedText(
                              "Counted from your travellers. Add or remove people there."),
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (!_roomsAreListed)
                        ..._groupedOptions()
                            .entries
                            .map((group) =>
                                _optionGroup(group.key, group.value)),
                      if (_unratedTravellers > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            "$_unratedTravellers ${appLanguage.translateDerivedText("travellers do not match a published rate. The office will confirm what they pay.")}",
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.orange.shade800),
                          ),
                        ),
                    ],
                    ),
                  ),
                  _transferCard(),
                  _sectionCard(
                    title: appLanguage.translateDerivedText("Going elsewhere too?"),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            appLanguage.translateDerivedText(
                                "Add another destination and we will plan the days around it."),
                            style: const TextStyle(fontSize: 12.5, height: 1.3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _addAnotherDestination,
                          icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                          label: Text(appLanguage.translateDerivedText("Add destination")),
                        ),
                      ],
                    ),
                  ),
                  _sectionCard(
                    title: "${appLanguage.tr('contact')} *",
                    complete: _contactComplete,
                    child: Column(
                      children: [
                        _field(_contact, appLanguage.tr('phone'),
                            required: true),
                        _field(_email, appLanguage.tr('email_address')),
                        _field(_notes, appLanguage.tr('notes_optional'), lines: 3),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(appLanguage.tr('estimated_total'),
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text(
                              "$currency ${total.toStringAsFixed(2)}",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Globals.swatchColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Availability and the final amount are confirmed by our team before an invoice is issued.",
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Globals.swatchColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: isSaving ? null : _submit,
                            child: Text(isSaving ? appLanguage.tr('sending') : appLanguage.tr('reserve')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar:
          buildClientBottomNavigationBar(context: context, activeIndex: 0),
      ),
    );
  }
}
