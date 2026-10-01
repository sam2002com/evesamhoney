import 'dart:convert';
import '../age_groups.dart';
import '../log.dart';
import 'traveller_manifest.dart';

import 'package:geolocator/geolocator.dart';
import 'dart:developer';
import 'dart:ui';
import 'package:LaQuete/component/titled_container.dart';
import 'package:LaQuete/sign_up.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
//import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:readmore/readmore.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../component/loading.dart';
import '../component/safe_state.dart';
import 'package:expansion_tile_card/expansion_tile_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../component/numbertextfield.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import 'client_nav.dart';
import 'booking_detail_screen.dart';
import 'dart:math' as math;

class Tourist {
  static Charges? charges;
}

Globals globals = Globals();
String currentyearmonth = "";
String support_mobile = "";
bool displayAnalysis = false;
List<GlobalKey<ExpansionTileCardState>> analysisCardKey = [];
String year = "";
String month = "";
List<double> value = [];
bool busy = false;

class TourPackageReservation extends StatefulWidget {
  String packageid;
  String package_name;
  String rating;
  List<String> profile_image;
  TourPackageReservation(
      {required this.packageid,
      required this.package_name,
      required this.profile_image,
      required this.rating});
  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<TourPackageReservation>
    with TickerProviderStateMixin, SafeStateMixin {
  late final HttpClient httpClient = Globals.httpClientOverride ?? HttpClient();

  // This data belongs to one reservation screen. Keeping it on the State
  // instance prevents a later package from inheriting a previous package's
  // details, loading state, or submitted reservation.
  PackageDetails? packageDetails;
  PackageReservation? packageReservation;
  bool loaded = false;

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: Globals.swatchColor,
        systemNavigationBarIconBrightness:
            Brightness.light, // or Brightness.dark
      ),
    );
    _resolveInsideKenya();
    _loadPrevTravellers();
    _resetBookingDraft();
    txtAdditionRequest.text = "";
    txtAirport.text = "";
    txtKenyanArrivalAirport.text = "";
    txtCountry.text = Globals.country_of_residence.trim();
    FAB_visibility = true;
    txtContactPhone.text = Globals.mobile;
    txtContactEmail.text = Globals.email;
    fetchPackageDetails();
  }

  bool FAB_visibility = true;

  /// Start every reservation with an empty party and room plan, so room
  /// assignments from an earlier draft cannot disable the Rooming next button.
  void _resetBookingDraft() {
    final charges = packageDetails?.charges;
    if (charges != null) {
      for (final group in [...charges.resident, ...charges.nonresident]) {
        group.persons.clear();
      }
      charges.room_order.clear();
    }
    Tourist.charges = null;
    packageReservation = null;
    residence = null;
    roompersons = <Person>[];
    nopeople = 0;
    nopeople_withroom = 0;
    activeStep = 0;
    selected_hotel_type = null;
    selected_vehicle_type = null;
    arrival_mode = null;
    departure_mode = null;
  }

  /// True once the traveller has added anyone to the manifest/rooming plan,
  /// so leaving the screen can warn before it silently drops that work.
  bool _hasUnsavedBookingDraft() => nopeople > 0 || roompersons.isNotEmpty;

  Future<bool> _confirmDiscardBooking(BuildContext context) async {
    if (!_hasUnsavedBookingDraft()) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Discard this reservation?"),
        content: const Text(
            "The traveller and room details you entered will be lost."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Keep editing"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Discard"),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _leavingScreen) {
          return;
        }
        // Anything on top of this page - a dropdown menu, a dialog - owns the
        // back press first. Tearing the whole stack down from under it is what
        // left the app looking frozen.
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop();
          return;
        }
        if (!await _confirmDiscardBooking(context)) return;
        if (!mounted) return;
        // Once, and once only: goHomePage removes every route, so a second
        // press would run it again against a context that no longer has one.
        _leavingScreen = true;
        goHomePage(context, tabIndex: 0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.white,
        appBar: AppBar(
          systemOverlayStyle: SystemUiOverlayStyle(
            // Status bar color
            statusBarColor: Colors.transparent,
            // Status bar brightness (optional)
            statusBarIconBrightness:
                Brightness.light, // For Android (dark icons)
            statusBarBrightness: Brightness.light, // For iOS (dark icons)
          ),

          elevation: 0,
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          //leading:  Image.asset("assets/images/white_kebs_logo.png", height: 20,  ) ,
          title: Row(
            children: [
              Text(""),
            ],
          ),
        ),
        bottomNavigationBar: buildClientBottomNavigationBar(
          context: context,
          activeIndex: 0,
        ),
        body: Container(
          height: double.infinity,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              image: DecorationImage(
                  image: Image.asset("assets/images/bg.png").image,
                  repeat: ImageRepeat.repeat,
                  fit: BoxFit.none)),
          child: RefreshIndicator(
            onRefresh: () async {
              // Sequential, not concurrent: both set the shared Globals.busy
              // flag on entry/exit, so running them at once let whichever
              // finished first clear busy - and re-enable "make reservation" -
              // while the other fetch, and packageDetails, were still stale.
              await fetchPackageDetails();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  DashboardHeader(),
                  // ElevatedButton(onPressed: () => _onActionSheetPress(context), child: Text("text")),
                  SizedBox(
                    height: 10,
                  ),
                  packageDetails != null ? ReservationPanel() : Container(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget DashboardHeader() {
    return Container(
      height: 200,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: Globals.swatchColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.22,
              child: widget.profile_image.isNotEmpty
                  ? Image.network(
                      "${Globals.server}${widget.profile_image[0]}",
                      fit: BoxFit.cover,
                    )
                  : Image.asset(
                      "assets/images/wildlife.png",
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.elliptical(40, 20),
                  topRight: Radius.elliptical(40, 20),
                ),
                color: Colors.grey.shade300,
                image: DecorationImage(
                  image: Image.asset("assets/images/bg.png").image,
                  fit: BoxFit.none,
                  repeat: ImageRepeat.repeat,
                ),
                border: Border(
                  top: BorderSide(width: 5, color: Globals.swatchColor2),
                ),
              ),
            ),
          ),
          Positioned(
            top: 84,
            right: 20,
            left: 20,
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: const Text(
                    "Package booking",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 14,
            left: 20,
            right: 20,
            child: Text(
              AppLanguageController.instance
                  .translateDerivedText(widget.package_name),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 24,
                color: Colors.white,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Everyone already on the manifest, across the age groups.
  int get _manifestCount {
    final groups = residence;
    if (groups == null) return 0;
    var total = 0;
    for (final group in groups) {
      total += group.persons.length;
    }
    return total;
  }

  /// Loads earlier travellers. Silent on failure - it is a shortcut, and a
  /// booking must never be blocked because a convenience could not be fetched.
  Future<void> _loadPrevTravellers() async {
    try {
      String param = "rid=" +
          json.encode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "get_tourism",
            "do": "load_previous_travellers",
            "imei": Globals.deviceid,
          });
      Map<String, String> headers = {
        "Content-Type": "application/x-www-form-urlencoded"
      };
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);
      final decoded = json.decode(response);
      if (decoded is! Map || decoded["status"] != "Ok") return;
      final data = decoded["data"];
      if (data is! List || !mounted) return;

      setState(() {
        _prevTravellers = data
            .whereType<Map>()
            .map((p) => {
                  "names": "${p["names"] ?? ""}",
                  "nationality": "${p["nationality"] ?? ""}",
                  "passport": "${p["passport"] ?? ""}",
                  "document_type": "${p["document_type"] ?? "Passport"}",
                  "agegroup": "${p["agegroup"] ?? ""}",
                  "age": "${p["age"] ?? ""}",
                })
            .where((p) => (p["names"] ?? "").trim().isNotEmpty)
            .toList();
      });
    } catch (_) {
      // Offline, or an older server. Nothing to offer.
    }
  }

  /// The package's own age group for a remembered traveller, or null.
  ///
  /// Age groups here are whatever the package published - "adult", "infant",
  /// "below 5 Yrs" - so matching is deliberately loose. A traveller who matches
  /// nothing is NOT placed in the nearest group: the group sets the price, and
  /// guessing it would quietly charge the wrong fare. They are reported as
  /// skipped instead, to be added by hand.
  String? _bucketFor(String travellerGroup, [List<AgeGroup>? from]) {
    final groups = from ?? residence;
    if (groups == null) return null;
    final t = travellerGroup.trim().toLowerCase();
    if (t.isEmpty) return null;
    for (final group in groups) {
      final g = group.agegroup.trim().toLowerCase();
      if (g == t || g.contains(t) || t.contains(g)) return group.agegroup;
    }
    return null;
  }

  /// Puts everyone not yet in a room into one, so a party is not ticked into
  /// rooms a person at a time. Each adult goes with a child while there are
  /// any, the rest of the adults in pairs, and whoever is left has a single
  /// room. Every room it makes can still be edited or deleted.
  void _arrangeRoomsForMe() {
    final charges = packageDetails?.charges;
    if (charges == null) return;
    charges.room_boarding_type ??= [
      "Full board",
      "Half board",
      "Bed and breakfast",
      "Bed only"
    ];
    final placed = <String>{
      for (final room in charges.room_order)
        for (final p in room.persons) p.passport,
    };
    final adults = <Person>[];
    final children = <Person>[];
    for (final group in residence ?? const <AgeGroup>[]) {
      for (final person in group.persons) {
        if (placed.contains(person.passport)) continue;
        (group.agegroup.toLowerCase().contains('adult') ? adults : children)
            .add(person);
      }
    }
    if (adults.isEmpty && children.isEmpty) return;

    final types =
        (charges.room_types ?? <Room>[]).map((r) => r.room_type).toList();
    String roomType(List<String> wanted) {
      for (final w in wanted) {
        for (final t in types) {
          if (t.toLowerCase().contains(w)) return t;
        }
      }
      return types.isNotEmpty ? types.first : wanted.first;
    }

    final boarding = charges.room_order.isNotEmpty
        ? charges.room_order.last.room_boarding_type
        : charges.room_boarding_type!.first;
    final rooms = pairUpForRooms(adults, children);

    setState(() {
      for (final party in rooms) {
        charges.room_order.add(Room(
          room_type: party.length == 1
              ? roomType(['single'])
              : roomType(['double', 'twin']),
          persons: party,
          room_boarding_type: boarding,
        ));
      }
      nopeople_withroom = charges.room_order
          .fold<int>(0, (sum, room) => sum + room.persons.length);
      Tourist.charges = charges;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AppLanguageController.instance
          .translateDerivedText('Rooms arranged. Change any of them below.')),
    ));
  }

  /// The package price tier a chosen band is booked under. The traveller
  /// picks from the operator's bands, which a package does not have to
  /// price under the same names - "child" against infant/below 5 Yrs/adult,
  /// say - so this matches loosely first (_bucketFor) and, failing that,
  /// falls back to whichever tier sits at roughly the same place in the age
  /// order: the band's position among all the operator's bands (youngest to
  /// oldest), carried over to the same relative position among this
  /// package's tiers. It is the closest tier the package actually charges
  /// for, not a promise it is the right one.
  AgeGroup? _residenceGroupFor(String? selected, List<AgeGroup> groups) {
    if (selected == null || groups.isEmpty) return null;
    final byName = _bucketFor(selected, groups);
    final allBands =
        AgeGroups.names.map((n) => n.trim().toLowerCase()).toList();
    final idx = allBands.indexOf(selected.trim().toLowerCase());
    String resolved;
    if (byName != null) {
      resolved = byName;
    } else if (idx < 0) {
      resolved = groups.first.agegroup;
    } else {
      final ratio = allBands.length > 1 ? idx / (allBands.length - 1) : 0.0;
      final pos =
          (ratio * (groups.length - 1)).round().clamp(0, groups.length - 1);
      resolved = groups[pos].agegroup;
    }
    for (final g in groups) {
      if (g.agegroup == resolved) return g;
    }
    return groups.first;
  }

  /// Adds a traveller through the same dialog custom and amenity bookings
  /// use (traveller_manifest.dart) - age first, group worked out from the
  /// operator's settings bands, everything else after. The result is then
  /// filed into the package's own price tier closest to that band; see
  /// _residenceGroupFor.
  Future<void> _addPerson() async {
    final groups = residence;
    if (groups == null || groups.isEmpty) return;
    final draft = ManifestPersonDraft()
      ..documentType = Globals.residence == "resident" ? "ID" : "Passport";
    // The first traveller is the account holder. The age group is still
    // theirs to pick - it sets the fare, and the profile does not say which
    // band they are in.
    if (_manifestCount == 0) {
      draft.names.text = Globals.names;
      draft.nationality.text = Globals.country_of_residence.trim();
    }
    final saved = await showTravellerDialog(
      context: context,
      person: draft,
      index: _manifestCount,
      defaultDocumentType: draft.documentType,
      t: AppLanguageController.instance.translateDerivedText,
    );
    if (saved == true && manifestPersonComplete(draft)) {
      final bucket = _residenceGroupFor(draft.ageGroup, groups) ?? groups.first;
      setState(() {
        bucket.persons.add(Person(
          names: draft.names.text,
          nationality: draft.nationality.text,
          passport: draft.passport.text,
          age: draft.age.text,
          agegroup: bucket.agegroup,
          documentType: draft.documentType,
        ));
        Tourist.charges = packageDetails!.charges;
      });
    }
    _disposeTravellerDraftAfterDialog(draft);
  }

  /// Edits a traveller already on the manifest, through the same dialog. A
  /// changed age can move them to a different price tier - the bucket they
  /// are stored under moves with them.
  Future<void> _editPerson(AgeGroup bucket, Person person) async {
    final groups = residence;
    if (groups == null) return;
    final startingBand = AgeGroups.isLoaded && AgeGroups.forAge(person.age).isNotEmpty
        ? AgeGroups.forAge(person.age)
        : person.agegroup;
    final draft = ManifestPersonDraft()
      ..names.text = person.names
      ..nationality.text = person.nationality
      ..passport.text = person.passport
      ..age.text = person.age
      ..documentType = person.documentType
      ..ageGroup = startingBand;
    final saved = await showTravellerDialog(
      context: context,
      person: draft,
      index: groups.expand((g) => g.persons).toList().indexOf(person),
      defaultDocumentType: person.documentType,
      t: AppLanguageController.instance.translateDerivedText,
    );
    if (saved == true) {
      final newBucket = _residenceGroupFor(draft.ageGroup, groups) ?? bucket;
      setState(() {
        person.names = draft.names.text;
        person.nationality = draft.nationality.text;
        person.passport = draft.passport.text;
        person.age = draft.age.text;
        person.documentType = draft.documentType;
        person.agegroup = newBucket.agegroup;
        if (!identical(newBucket, bucket)) {
          bucket.persons.remove(person);
          newBucket.persons.add(person);
        }
        Tourist.charges = packageDetails!.charges;
      });
    }
    _disposeTravellerDraftAfterDialog(draft);
  }

  /// A dialog's result is delivered before its exit animation has unmounted
  /// its text fields. Disposing their controllers immediately makes Flutter
  /// rebuild the fading dialog with disposed controllers, which freezes this
  /// screen after tapping Done.
  void _disposeTravellerDraftAfterDialog(ManifestPersonDraft draft) {
    Future<void>.delayed(const Duration(milliseconds: 300), draft.dispose);
  }

  /// Adds people from earlier bookings into their matching age groups.
  Future<void> _addPreviousTravellers() async {
    final already = <String>{};
    for (final group in (residence ?? <AgeGroup>[])) {
      for (final person in group.persons) {
        already.add(person.names.trim().toLowerCase());
      }
    }

    final available = _prevTravellers
        .where(
            (p) => !already.contains((p["names"] ?? "").trim().toLowerCase()))
        .toList();
    final matchable = available
        .where((p) => _bucketFor(p["agegroup"] ?? "") != null)
        .toList();
    final skipped = available.length - matchable.length;

    if (matchable.isEmpty) {
      if (!mounted) return;
      _paperDialog(
          "Nobody to add",
          skipped > 0
              ? "The people on your earlier bookings do not match this package's age groups, so they have to be added by hand."
              : "There is nobody from an earlier booking to add.");
      return;
    }

    final chosen = <String>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext diagContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text("Travelled with you before",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: matchable.map((person) {
                      final name = person["names"] ?? "";
                      final bucket = _bucketFor(person["agegroup"] ?? "") ?? "";
                      return CheckboxListTile(
                        dense: true,
                        value: chosen.contains(name),
                        title: Text(name, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(
                          "$bucket${(person["passport"] ?? "").isEmpty ? "" : " - â€¢â€¢â€¢â€¢${(person["passport"] ?? "").toString().length > 4 ? (person["passport"] ?? "").toString().substring((person["passport"] ?? "").toString().length - 4) : ''}"}",
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.grey.shade600),
                        ),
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
                if (skipped > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      "$skipped more do not match this package's age groups and have to be added by hand.",
                      style: TextStyle(
                          fontSize: 11.5, color: Colors.orange.shade800),
                    ),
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
              onPressed: chosen.isEmpty
                  ? null
                  : () => Navigator.pop(diagContext, true),
              child: Text("Add ${chosen.length}",
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      for (final person in matchable) {
        final name = person["names"] ?? "";
        if (!chosen.contains(name)) continue;
        final bucket = _bucketFor(person["agegroup"] ?? "");
        if (bucket == null) continue;

        residence!.where((g) => g.agegroup == bucket).toList()[0].persons.add(
              Person(
                names: name,
                nationality: person["nationality"] ?? "",
                passport: person["passport"] ?? "",
                documentType:
                    person["document_type"] == "ID" ? "ID" : "Passport",
                age: person["age"] ?? "",
                agegroup: bucket,
              ),
            );
      }
      // The same two lines the add dialog ends on, so the costs follow.
      packageDetails!.charges!.nonresident = residence!;
      Tourist.charges = packageDetails!.charges;
    });
  }

  /// A plain message, in the same shape as the rest of this screen's dialogs.
  void _paperDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (BuildContext diagContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content:
            Text(message, style: const TextStyle(fontSize: 14, height: 1.35)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(diagContext),
            child: const Text("Ok"),
          ),
        ],
      ),
    );
  }

  Future<void> _resolveInsideKenya() async {
    var inside = false;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        final fix = await Geolocator.getLastKnownPosition();
        if (fix != null) {
          inside = fix.latitude >= -4.72 &&
              fix.latitude <= 5.51 &&
              fix.longitude >= 33.90 &&
              fix.longitude <= 41.92;
        }
      }
    } catch (_) {
      // No fix to read. Without one there is no way to honour the rule, so the
      // option stays shut rather than being offered on trust.
    }

    if (!mounted) return;
    setState(() {
      _insideKenya = inside;
      // A choice already sitting on it has to give way: somebody abroad cannot
      // be met at the roadside.
      if (!inside && arrival_mode == "Tour vehicle") arrival_mode = "Flight";
      if (!inside && departure_mode == "Tour vehicle")
        departure_mode = "Flight";
    });
  }

  /// Arrival modes on offer. Tour vehicle appears only inside Kenya.
  List<String> get _arrivalModes => <String>[
        "Flight",
        if (_insideKenya) "Tour vehicle",
        "Personal means",
      ];

  bool _transportArranged(String? mode) => mode != "Personal means";

  Widget _arrivalDepartureModeChoice({
    required String? mode,
    required ValueChanged<String> onChanged,
  }) {
    final translate = AppLanguageController.instance.translateDerivedText;
    return Column(
      children: _arrivalModes
          .map((option) => RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: option,
                groupValue: mode,
                activeColor: Globals.swatchColor,
                title: Text(translate(option)),
                onChanged: (value) => onChanged(value ?? "Flight"),
              ))
          .toList(),
    );
  }

  String _arrivalDepartureSummary() {
    final translate = AppLanguageController.instance.translateDerivedText;
    final arrival = _transportArranged(arrival_mode)
        ? translate(arrival_mode ?? "Flight")
        : translate("Personal means");
    final departure = _transportArranged(departure_mode)
        ? translate(departure_mode ?? "Flight")
        : translate("Personal means");
    return "${translate('Arrival')}: $arrival"
        "${txtAirport.text.trim().isEmpty ? '' : ' - ${txtAirport.text.trim()}'}\n"
        "${arrival_mode == 'Flight' && txtKenyanArrivalAirport.text.trim().isNotEmpty ? ' → ${txtKenyanArrivalAirport.text.trim()}\n' : ''}"
        "${translate('Departure')}: $departure"
        "${txtDeparturePoint.text.trim().isEmpty ? '' : ' - ${txtDeparturePoint.text.trim()}'}";
  }

  Future<void> _editArrivalDeparture() async {
    final translate = AppLanguageController.instance.translateDerivedText;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(translate('Arrival and departure logistics')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(translate('Arrival'),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Globals.swatchColor)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        translate('Should we arrange your arrival transport?')),
                    value: _transportArranged(arrival_mode),
                    activeColor: Globals.swatchColor,
                    onChanged: (arranged) => setInner(() {
                      arrival_mode = arranged ? "Flight" : "Personal means";
                      if (!arranged) {
                        txtAirport.clear();
                        txtKenyanArrivalAirport.clear();
                      }
                    }),
                  ),
                  if (_transportArranged(arrival_mode))
                    _arrivalDepartureModeChoice(
                      mode: arrival_mode,
                      onChanged: (value) =>
                          setInner(() => arrival_mode = value),
                    ),
                  const SizedBox(height: 8),
                  if (arrival_mode == "Flight") ...[
                    TextField(
                        controller: txtCountry,
                        decoration: InputDecoration(
                            labelText: translate('Home country'),
                            border: const OutlineInputBorder())),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: txtAirport,
                    decoration: InputDecoration(
                      labelText: arrival_mode == "Flight"
                          ? translate('Home airport')
                          : translate('Arrival pickup point'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (arrival_mode == "Flight") ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: txtKenyanArrivalAirport,
                      decoration: InputDecoration(
                        labelText: translate('Kenyan arrival airport'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(translate('Departure'),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Globals.swatchColor)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(translate(
                        'Should we arrange your departure transport?')),
                    value: _transportArranged(departure_mode),
                    activeColor: Globals.swatchColor,
                    onChanged: (arranged) => setInner(() {
                      departure_mode = arranged ? "Flight" : "Personal means";
                      if (!arranged) txtDeparturePoint.clear();
                    }),
                  ),
                  if (_transportArranged(departure_mode))
                    _arrivalDepartureModeChoice(
                      mode: departure_mode,
                      onChanged: (value) =>
                          setInner(() => departure_mode = value),
                    ),
                  if (departure_mode == "Flight") ...[
                    const SizedBox(height: 8),
                    TextField(
                        controller: txtDepartureCountry,
                        decoration: InputDecoration(
                            labelText: translate('Departure country'),
                            border: const OutlineInputBorder())),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: txtDeparturePoint,
                    decoration: InputDecoration(
                      labelText: departure_mode == "Flight"
                          ? translate('Kenyan airport')
                          : translate('Departure pickup point'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor),
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(translate('Done'),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (mounted) setState(() {});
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

  int activeStep = 0;

  /// Travellers entered so far.
  ///
  /// Counted from `residence` rather than the `nopeople` field, which is only
  /// recomputed when Rooming or Reservation builds and so still reads 0 while
  /// the manifest step is open - exactly when the step guards need it.
  int get _travellerCount {
    final groups = residence;
    if (groups == null) return 0;
    var total = 0;
    for (final group in groups) {
      total += group.persons.length;
    }
    return total;
  }

  /// Why a step cannot be opened yet, or null when it can.
  ///
  /// Delegates to [_validateBookingCompletion] rather than repeating its rules,
  /// so the wizard blocks on exactly what the Reserve button would refuse, and
  /// says it in the same words. That validator reports the first step still
  /// incomplete; anything past it is unreachable.
  /// The colour a step number is drawn in.
  ///
  /// Green once that step has what it needs, red on the one that is holding
  /// the booking up, grey on the steps beyond it. Read from the same check
  /// that gates the buttons, so the colour can never disagree with whether
  /// the step will actually let you through.
  Color _stepColour(int step, [Map<String, dynamic>? known]) {
    final completion = known ?? _validateBookingCompletion();
    if (completion["complete"] == true) return Colors.green;
    final blockedAt = completion["step"] as int;
    if (step < blockedAt) return Colors.green;
    if (step == blockedAt) return const Color(0xFFC0392B);
    return Colors.grey;
  }

  String? _stepBlockedReason(int step) {
    final completion = _validateBookingCompletion();
    if (completion["complete"] == true) return null;
    final blockedAt = completion["step"] as int;
    if (step <= blockedAt) return null;
    return AppLanguageController.instance
        .translateDerivedText(completion["message"] as String);
  }

  /// Moves to [step], or explains why it is not reachable yet.
  void _goToStep(int step) {
    final blocked = _stepBlockedReason(step);
    if (blocked != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    setState(() => activeStep = step);
  }

  /// A line above the button saying what is still outstanding, so a greyed out
  /// button is never the only signal.
  Widget _stepHint(int nextStep) {
    final blocked = _stepBlockedReason(nextStep);
    if (blocked == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.info_outline_rounded,
              size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              blocked,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
            ),
          ),
        ],
      ),
    );
  }

  int samplestep = 0;

  Widget ReservationPanel() {
    final completion = _validateBookingCompletion();
    // nopeople=0;
    // residence!.forEach((e) {nopeople+= e.persons.length;});
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 0, 5, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(
                    "Booking steps",
                    subtitle: "Complete the reservation in three guided steps",
                  ),
                  const SizedBox(height: 6),
                  EasyStepper(
                    activeStep: activeStep,
                    lineStyle: const LineStyle(
                      lineLength: 30,
                      lineType: LineType.normal,
                      lineThickness: 2,
                      lineSpace: 1,
                      lineWidth: 10,
                      unreachedLineType: LineType.dashed,
                      unreachedLineColor: Color(0x55999999),
                      finishedLineColor: Color(0x5555BA55),
                      activeLineColor: Color(0x55999999),
                    ),
                    stepShape: StepShape.rRectangle,
                    stepBorderRadius: 30,
                    borderThickness: 2,
                    internalPadding: 6,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 20,
                      vertical: 2,
                    ),
                    stepRadius: 18,
                    finishedStepBorderColor: const Color(0x22000000),
                    finishedStepTextColor: const Color(0x22000000),
                    finishedStepBackgroundColor: const Color(0x2255BA55),
                    unreachedStepBackgroundColor: const Color(0x22999999),
                    activeStepIconColor: Colors.green[100],
                    activeStepBorderColor: Globals.swatchColor,
                    showLoadingAnimation: false,
                    steps: [
                      EasyStep(
                        customStep: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Opacity(
                            opacity: activeStep == 0 ? 1 : 0.5,
                            child: Text(
                              "1",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: _stepColour(0, completion),
                              ),
                            ),
                          ),
                        ),
                        customTitle: Text(
                            AppLanguageController.instance
                                .translateDerivedText('manifest'),
                            textAlign: TextAlign.center),
                      ),
                      EasyStep(
                        customStep: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Opacity(
                            opacity: activeStep == 1 ? 1 : 0.5,
                            child: Text(
                              "2",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: _stepColour(1, completion),
                              ),
                            ),
                          ),
                        ),
                        customTitle: Text(
                            AppLanguageController.instance
                                .translateDerivedText('rooming'),
                            textAlign: TextAlign.center),
                      ),
                      EasyStep(
                        customStep: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Opacity(
                            opacity: activeStep == 2 ? 1 : 0.5,
                            child: Text(
                              "3",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: _stepColour(2, completion),
                              ),
                            ),
                          ),
                        ),
                        customTitle: Text(
                            AppLanguageController.instance
                                .translateDerivedText('reserve'),
                            textAlign: TextAlign.center),
                      ),
                    ],
                    onStepReached: _goToStep,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          activeStep == 0
              ? packageDetails!.charges != null
                  ? Manifest()
                  : Container()
              : activeStep == 1
                  ? Rooming()
                  : Reservation(),
        ],
      ),
    );
  }

  String? selected_hotel_type;
  String? selected_vehicle_type;
  String? arrival_mode;
  String? departure_mode;

  /// Whether the traveller is inside Kenya.
  ///
  /// A tour vehicle is a road transfer that starts here, so it is offered to
  /// somebody standing in the country and to nobody else - the same rule the
  /// custom booking applies, and the same box the server uses.
  /// True once we have started leaving, so the back handler cannot run
  /// twice and push a second home page over a dismantled stack.
  bool _leavingScreen = false;

  bool _insideKenya = false;

  /// People this client has booked for before, newest first.
  List<Map<String, String>> _prevTravellers = [];

  List<String>? hotel_type;
  List<VehicleType>? vehicle_type;

  final txtAdditionRequest = TextEditingController();
  String? txtRoomType;
  final txtPersons = TextEditingController();
  final persons = TextEditingController();
  String? room_type;
  String? room_boarding_type;

  List<Person> roompersons = [];
  Widget obj_addroom(
      BuildContext buildContext, Function setMyState, List<Person> tempP) {
    var width = MediaQuery.of(context).size.width;
    if (Globals.residence == "resident") {
      residence = packageDetails!.charges!.resident;
    } else {
      residence = packageDetails!.charges!.nonresident;
    }
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonHideUnderline(
            child: DropdownButton2(
              isExpanded: true,
              hint: Row(
                children: [
                  Icon(
                    Icons.list,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(
                    width: 4,
                  ),
                  Expanded(
                    child: Text(
                      AppLanguageController.instance
                          .translateDerivedText('select room type'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              items: packageDetails!.charges!.room_types!
                  .map((item) => DropdownMenuItem<String>(
                        value: item.room_type.toString(),
                        child: Text(
                          item.room_type.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              value: room_type,
              onChanged: (value) {
                setMyState(() {
                  room_type = value!;
                });
              },
              buttonStyleData: ButtonStyleData(
                height: 50,
                width: 160,
                padding: const EdgeInsets.only(left: 14, right: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black26,
                  ),
                  color: Globals.swatchColor,
                ),
                elevation: 2,
              ),
              iconStyleData: const IconStyleData(
                icon: Icon(
                  Icons.arrow_forward_ios_outlined,
                ),
                iconSize: 14,
                iconEnabledColor: Colors.white,
                iconDisabledColor: Colors.grey,
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                padding: null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Globals.swatchColor,
                ),
                elevation: 8,
                offset: const Offset(0, 0),
                scrollbarTheme: ScrollbarThemeData(
                  radius: const Radius.circular(40),
                  thickness: MaterialStateProperty.all<double>(6),
                  thumbVisibility: MaterialStateProperty.all<bool>(true),
                ),
              ),
              menuItemStyleData: const MenuItemStyleData(
                height: 40,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
            ),
          ),
          SizedBox(
            height: 10,
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton2(
              isExpanded: true,
              hint: Row(
                children: [
                  Icon(
                    Icons.list,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(
                    width: 4,
                  ),
                  Expanded(
                    child: Text(
                      AppLanguageController.instance
                          .translateDerivedText('select boarding type'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              items: packageDetails!.charges!.room_boarding_type!
                  .map((item) => DropdownMenuItem<String>(
                        value: item.toString(),
                        child: Text(
                          item.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              value: room_boarding_type,
              onChanged: (value) {
                setMyState(() {
                  room_boarding_type = value!;
                });
              },
              buttonStyleData: ButtonStyleData(
                height: 50,
                width: 160,
                padding: const EdgeInsets.only(left: 14, right: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black26,
                  ),
                  color: Globals.swatchColor,
                ),
                elevation: 2,
              ),
              iconStyleData: const IconStyleData(
                icon: Icon(
                  Icons.arrow_forward_ios_outlined,
                ),
                iconSize: 14,
                iconEnabledColor: Colors.white,
                iconDisabledColor: Colors.grey,
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                padding: null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Globals.swatchColor,
                ),
                elevation: 8,
                offset: const Offset(0, 0),
                scrollbarTheme: ScrollbarThemeData(
                  radius: const Radius.circular(40),
                  thickness: MaterialStateProperty.all<double>(6),
                  thumbVisibility: MaterialStateProperty.all<bool>(true),
                ),
              ),
              menuItemStyleData: const MenuItemStyleData(
                height: 40,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
            ),
          ),
          room_type != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 20,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                            "${AppLanguageController.instance.translateDerivedText('persons sharing')}: ${roompersons!.length}"),
                      ],
                    ),
                    Divider(
                      height: 2,
                      thickness: 0.5,
                    ),
                    Column(
                      children: [
                        Container(
                          margin: EdgeInsets.only(bottom: 10, top: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('names'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              SizedBox(
                                width: 100,
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('age group'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              SizedBox(
                                width: 50,
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('select'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        )
                      ]..addAll(tempP != null
                          ? tempP!.map((i) {
                              int index = tempP!.indexOf(i);
                              return Column(
                                children: [
                                  Container(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${i.names.toUpperCase()}',
                                            style: TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Text("${i.agegroup}",
                                              style: TextStyle(
                                                  color: Colors.black,
                                                  fontWeight: FontWeight.bold)),
                                        ),
                                        SizedBox(
                                            width: 50,
                                            child: Checkbox(
                                                value:
                                                    roompersons.indexOf(i) >= 0,
                                                onChanged: (value) {
                                                  if (value == true) {
                                                    setMyState(() {
                                                      roompersons.add(i);
                                                    });
                                                  } else {
                                                    setMyState(() {
                                                      roompersons.remove(i);
                                                    });
                                                  }
                                                })),
                                      ],
                                    ),
                                  ),
                                  Divider(
                                    height: 0,
                                    thickness: 0.2,
                                  )
                                ],
                              );
                            }).toList()
                          : []),
                    ),
                  ],
                )
              : Container(),
          SizedBox(
            height: 30,
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop(false);
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText('cancel'))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: roompersons.length == 0 ||
                            room_type == null ||
                            room_boarding_type == null
                        ? null
                        : () async {
                            packageDetails!.charges!.room_order.add(Room(
                                room_type: room_type!,
                                persons: roompersons,
                                room_boarding_type: room_boarding_type!));
                            nopeople_withroom = 0;
                            packageDetails!.charges!.room_order.forEach((e) {
                              if (e.persons.length > 0) {
                                nopeople_withroom += e.persons.length;
                              }
                            });
                            Tourist.charges = packageDetails!.charges;
                            Navigator.of(buildContext).pop(true);
                          },
                    child: Globals.busy == false
                        ? Text(AppLanguageController.instance
                            .translateDerivedText('ok'))
                        : LoadingAnimation(20)),
              ),
              SizedBox(width: 20),
            ],
          )
        ],
      ),
    );
  }

  Widget obj_editroom(
      BuildContext buildContext, Function setMyState, List<Person> tempP) {
    var width = MediaQuery.of(context).size.width;
    if (Globals.residence == "resident") {
      residence = packageDetails!.charges!.resident;
    } else {
      residence = packageDetails!.charges!.nonresident;
    }
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonHideUnderline(
            child: DropdownButton2(
              isExpanded: true,
              hint: Row(
                children: [
                  Icon(
                    Icons.list,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(
                    width: 4,
                  ),
                  Expanded(
                    child: Text(
                      AppLanguageController.instance
                          .translateDerivedText('select room type'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              items: packageDetails!.charges!.room_types!
                  .map((item) => DropdownMenuItem<String>(
                        value: item.room_type.toString(),
                        child: Text(
                          item.room_type.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              value: room_type,
              onChanged: (value) {
                setMyState(() {
                  room_type = value!;
                });
              },
              buttonStyleData: ButtonStyleData(
                height: 50,
                width: 160,
                padding: const EdgeInsets.only(left: 14, right: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black26,
                  ),
                  color: Globals.swatchColor,
                ),
                elevation: 2,
              ),
              iconStyleData: const IconStyleData(
                icon: Icon(
                  Icons.arrow_forward_ios_outlined,
                ),
                iconSize: 14,
                iconEnabledColor: Colors.white,
                iconDisabledColor: Colors.grey,
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                padding: null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Globals.swatchColor,
                ),
                elevation: 8,
                offset: const Offset(0, 0),
                scrollbarTheme: ScrollbarThemeData(
                  radius: const Radius.circular(40),
                  thickness: MaterialStateProperty.all<double>(6),
                  thumbVisibility: MaterialStateProperty.all<bool>(true),
                ),
              ),
              menuItemStyleData: const MenuItemStyleData(
                height: 40,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
            ),
          ),
          SizedBox(
            height: 10,
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton2(
              isExpanded: true,
              hint: Row(
                children: [
                  Icon(
                    Icons.list,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(
                    width: 4,
                  ),
                  Expanded(
                    child: Text(
                      AppLanguageController.instance
                          .translateDerivedText('select boarding type'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              items: packageDetails!.charges!.room_boarding_type!
                  .map((item) => DropdownMenuItem<String>(
                        value: item.toString(),
                        child: Text(
                          item.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              value: room_boarding_type,
              onChanged: (value) {
                setMyState(() {
                  room_boarding_type = value!;
                });
              },
              buttonStyleData: ButtonStyleData(
                height: 50,
                width: 160,
                padding: const EdgeInsets.only(left: 14, right: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black26,
                  ),
                  color: Globals.swatchColor,
                ),
                elevation: 2,
              ),
              iconStyleData: const IconStyleData(
                icon: Icon(
                  Icons.arrow_forward_ios_outlined,
                ),
                iconSize: 14,
                iconEnabledColor: Colors.white,
                iconDisabledColor: Colors.grey,
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                padding: null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Globals.swatchColor,
                ),
                elevation: 8,
                offset: const Offset(0, 0),
                scrollbarTheme: ScrollbarThemeData(
                  radius: const Radius.circular(40),
                  thickness: MaterialStateProperty.all<double>(6),
                  thumbVisibility: MaterialStateProperty.all<bool>(true),
                ),
              ),
              menuItemStyleData: const MenuItemStyleData(
                height: 40,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
            ),
          ),
          room_type != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 20,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                            "${AppLanguageController.instance.translateDerivedText('persons sharing')}: ${roompersons!.length}"),
                      ],
                    ),
                    Divider(
                      height: 2,
                      thickness: 0.5,
                    ),
                    Column(
                      children: [
                        Container(
                          margin: EdgeInsets.only(bottom: 10, top: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('names'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              SizedBox(
                                width: 100,
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('age group'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              SizedBox(
                                width: 50,
                                child: Text(
                                  AppLanguageController.instance
                                      .translateDerivedText('select'),
                                  style: TextStyle(
                                      color: Color(0xFF62839B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        )
                      ]..addAll(tempP != null
                          ? tempP!.map((i) {
                              int index = tempP!.indexOf(i);
                              return Column(
                                children: [
                                  Container(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${i.names.toUpperCase()}',
                                            style: TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Text("${i.agegroup}",
                                              style: TextStyle(
                                                  color: Colors.black,
                                                  fontWeight: FontWeight.bold)),
                                        ),
                                        SizedBox(
                                            width: 50,
                                            child: Checkbox(
                                                value:
                                                    roompersons.indexOf(i) >= 0,
                                                onChanged: (value) {
                                                  if (value == true) {
                                                    setMyState(() {
                                                      roompersons.add(i);
                                                    });
                                                  } else {
                                                    setMyState(() {
                                                      roompersons.remove(i);
                                                    });
                                                  }
                                                })),
                                      ],
                                    ),
                                  ),
                                  Divider(
                                    height: 0,
                                    thickness: 0.2,
                                  )
                                ],
                              );
                            }).toList()
                          : []),
                    ),
                  ],
                )
              : Container(),
          SizedBox(
            height: 30,
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop(false);
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText('cancel'))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: roompersons.length == 0 ||
                            room_boarding_type == null ||
                            room_type == null
                        ? null
                        : () async {
                            Navigator.of(buildContext).pop(true);
                          },
                    child: Globals.busy == false
                        ? Text(AppLanguageController.instance
                            .translateDerivedText('ok'))
                        : LoadingAnimation(20)),
              ),
              SizedBox(width: 20),
            ],
          )
        ],
      ),
    );
  }

  var key = GlobalKey();
  Size? redboxSize;

  Widget Itinerary() {
    return Card(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black12,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppLanguageController.instance
                        .translateDerivedText('travel itinerary'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 25),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  height: 72,
                  child: Stack(
                    children: [
                      Positioned(
                        right: 16,
                        top: 0,
                        child: Transform.rotate(
                          angle: 0.5 / math.pi,
                          child: Card(
                            elevation: 5,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(2, 2, 2, 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F1EC),
                                borderRadius:
                                    const BorderRadius.all(Radius.circular(2)),
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    const BorderRadius.all(Radius.circular(2)),
                                child: packageDetails!.images.isNotEmpty
                                    ? FadeInImage.assetNetwork(
                                        image: Globals.server +
                                            packageDetails!.images[0],
                                        fit: BoxFit.cover,
                                        placeholder:
                                            "assets/images/acc_avator.png",
                                        imageErrorBuilder:
                                            (BuildContext, Object, StackTrace) {
                                          return Image.asset(
                                              "assets/images/acc_avator.png");
                                        },
                                        height: 44,
                                        width: 52,
                                      )
                                    : Image.asset(
                                        "assets/images/acc_avator.png",
                                        height: 44,
                                        width: 52,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 10,
                        child: Transform.rotate(
                          angle: -0.5 / math.pi,
                          child: Card(
                            shape: const RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.all(Radius.circular(2)),
                            ),
                            elevation: 5,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(2, 2, 2, 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F1EC),
                                borderRadius:
                                    const BorderRadius.all(Radius.circular(2)),
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    const BorderRadius.all(Radius.circular(2)),
                                child: packageDetails!.images.isNotEmpty
                                    ? FadeInImage.assetNetwork(
                                        image: Globals.server +
                                            packageDetails!.images[0],
                                        fit: BoxFit.cover,
                                        placeholder:
                                            "assets/images/acc_avator.png",
                                        imageErrorBuilder:
                                            (BuildContext, Object, StackTrace) {
                                          return Image.asset(
                                              "assets/images/acc_avator.png");
                                        },
                                        height: 36,
                                        width: 52,
                                      )
                                    : Image.asset(
                                        "assets/images/acc_avator.png",
                                        height: 36,
                                        width: 52,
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
          ),
          Divider(
            height: 10,
            color: Colors.black,
          ),
          Wrap(
            children: [
              Stack(
                key: key,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 50,
                          height: double.infinity,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: List.generate(
                                    int.parse(packageDetails!.days),
                                    (i) => i + 1)
                                .map((e) => Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Container(
                                                alignment: Alignment.center,
                                                width: 20,
                                                child: Icon(
                                                  Icons.circle,
                                                  color: Colors
                                                      .greenAccent.shade200,
                                                  size: 20,
                                                )),
                                            SizedBox(
                                              width: 20,
                                            ),
                                            SizedBox(
                                                width: 50,
                                                child: Text(
                                                  "${AppLanguageController.instance.translateDerivedText('day')} ${e}",
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold),
                                                )),
                                            SizedBox(
                                              width: 20,
                                            ),
                                            Expanded(
                                                child: Text(
                                              packageDetails!.destinations
                                                          .where((i) =>
                                                              i.day == "${e}")
                                                          .toList()
                                                          .length >
                                                      0
                                                  ? "${packageDetails!.destinations.where((i) => i.day == "${e}").toList()[0].day_description}"
                                                  : "",
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ))
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            SizedBox(
                                              height: 5,
                                            )
                                          ],
                                        )
                                      ]
                                        ..addAll(packageDetails!.destinations
                                            .where((i) => i.day == "${e}")
                                            .toList()
                                            .map((e) => IntrinsicHeight(
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.start,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .center,
                                                    children: [
                                                      Container(
                                                          width: 20,
                                                          alignment:
                                                              Alignment.center,
                                                          child:
                                                              VerticalDivider(
                                                            width: 3,
                                                            color: Globals
                                                                .swatchColor,
                                                            thickness: 2,
                                                          )),
                                                      SizedBox(
                                                        width: 20,
                                                      ),
                                                      SizedBox(
                                                          width: 50,
                                                          child: Text(
                                                            "${e.travel_endtime}",
                                                            style: TextStyle(),
                                                          )),
                                                      SizedBox(
                                                        width: 20,
                                                      ),
                                                      Expanded(
                                                          child: Text(
                                                        e.destination_type ==
                                                                "Arrival"
                                                            ? "Arrival"
                                                            : (e.destination_type ==
                                                                    "Departure"
                                                                ? "Departure"
                                                                : e.itinerary),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(),
                                                      )),
                                                      SizedBox(
                                                        width: 10,
                                                      )
                                                    ],
                                                  ),
                                                )))
                                        ..add(Row(
                                          children: [
                                            SizedBox(
                                              height: 5,
                                            )
                                          ],
                                        )),
                                    ))
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ]..addAll(
                    List.generate(int.parse(packageDetails!.days), (i) => i + 1)
                        .map((e) {
                      int index = List.generate(
                              int.parse(packageDetails!.days), (i) => i + 1)
                          .indexOf(e);
                      int counter = int.parse(packageDetails!.days);
                      double boxHeight = 200;
                      return packageDetails!.destinations
                                  .where((d) => d.day == "${e}")
                                  .toList()
                                  .length >
                              0
                          ? Positioned(
                              left: 0,
                              top: index * (boxHeight / counter),
                              child: Transform.rotate(
                                angle: List.from([
                                      0.5,
                                      0.7,
                                      -0.3,
                                      -0.5,
                                    ]).toList()[
                                        math.Random().nextInt(List.from([
                                      0.5,
                                      0.7,
                                      -0.3,
                                      -0.5,
                                    ]).toList().length)] /
                                    math.pi,
                                child: Card(
                                  elevation: 1,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(2)),
                                  ),
                                  child: Container(
                                    height: 40,
                                    width: 40,
                                    padding: EdgeInsets.fromLTRB(2, 2, 2, 5),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFF2F1EC),
                                      borderRadius:
                                          BorderRadius.all(Radius.circular(2)),
                                    ),
                                    child: ClipRRect(
                                        borderRadius: BorderRadius.all(
                                            Radius.circular(2)),
                                        child: packageDetails!.destinations
                                                    .where(
                                                        (d) => d.day == "${e}")
                                                    .toList()[0]
                                                    .images
                                                    .length >
                                                0
                                            ? FadeInImage.assetNetwork(
                                                image: Globals.server +
                                                    "" +
                                                    packageDetails!.destinations
                                                        .where((d) =>
                                                            d.day == "${e}")
                                                        .toList()[0]
                                                        .images[0],
                                                fit: BoxFit.cover,
                                                placeholder:
                                                    "assets/images/acc_avator.png",
                                                imageErrorBuilder:
                                                    (BuildContext, Object,
                                                        StackTrace) {
                                                  return Image.asset(
                                                      "assets/images/acc_avator.png");
                                                },
                                                height: 50,
                                                width: 60,
                                              )
                                            : Image.network(
                                                "${Globals.server + "" + widget.profile_image[0]}",
                                                height: 40,
                                                width: 60,
                                              )),
                                  ),
                                ),
                              ),
                            )
                          : Container();
                    }).toList(),
                  ),
              )
            ],
          ),
          SizedBox(
            height: 20,
          )
        ],
      ),
    );
  }

  List<AgeGroup>? residence;
  Season? season;

  int nopeople = 0;
  int nopeople_withroom = 0;
  Map<String, dynamic> _validateBookingCompletion() {
    if (packageDetails == null || packageDetails!.charges == null) {
      return {
        "complete": false,
        "step": 0,
        "message": "Package details are not ready yet."
      };
    }

    final selectedResidence = Globals.residence == "resident"
        ? packageDetails!.charges!.resident
        : packageDetails!.charges!.nonresident;
    final manifestCount = selectedResidence.fold<int>(
      0,
      (sum, group) => sum + group.persons.length,
    );
    final roomedCount = packageDetails!.charges!.room_order.fold<int>(
      0,
      (sum, room) => sum + room.persons.length,
    );

    for (final group in selectedResidence) {
      for (final person in group.persons) {
        if (person.names.trim().isEmpty ||
            person.nationality.trim().isEmpty ||
            person.passport.trim().isEmpty ||
            person.age.trim().isEmpty) {
          return {
            "complete": false,
            "step": 0,
            "message":
                "Complete every traveller's name, nationality, document number and age."
          };
        }
      }
    }

    if (manifestCount == 0) {
      return {
        "complete": false,
        "step": 0,
        "message": "Add at least one person to the manifest."
      };
    }
    if (roomedCount != manifestCount) {
      return {
        "complete": false,
        "step": 1,
        "message": "Assign all manifest persons to rooms before continuing."
      };
    }
    if (season == null) {
      return {
        "complete": false,
        "step": 2,
        "message": "Select the reservation season/date."
      };
    }
    if (txtContactPhone.text.trim().isEmpty) {
      return {
        "complete": false,
        "step": 2,
        "message": "Add a contact phone number."
      };
    }
    if (arrival_mode == null || arrival_mode!.trim().isEmpty) {
      return {
        "complete": false,
        "step": 2,
        "message": "Select an arrival mode."
      };
    }
    if (selected_vehicle_type == null ||
        selected_vehicle_type!.trim().isEmpty) {
      return {
        "complete": false,
        "step": 2,
        "message": "Select a preferred tour vehicle type."
      };
    }
    if (arrival_mode == "Flight") {
      if (txtCountry.text.trim().isEmpty ||
          txtAirport.text.trim().isEmpty ||
          txtKenyanArrivalAirport.text.trim().isEmpty) {
        return {
          "complete": false,
          "step": 2,
          "message": "Fill in country and airport for flight arrival."
        };
      }
    } else if (arrival_mode == "Tour vehicle" ||
        arrival_mode == "Personal means") {
      if (txtAirport.text.trim().isEmpty) {
        return {
          "complete": false,
          "step": 2,
          "message": "Fill in the pickup point."
        };
      }
    }
    if (departure_mode == "Flight") {
      if (txtDepartureCountry.text.trim().isEmpty ||
          txtDeparturePoint.text.trim().isEmpty) {
        return {
          "complete": false,
          "step": 2,
          "message": "Fill in country and airport for flight departure."
        };
      }
    } else if (departure_mode == "Tour vehicle" ||
        departure_mode == "Personal means") {
      if (txtDeparturePoint.text.trim().isEmpty) {
        return {
          "complete": false,
          "step": 2,
          "message": "Fill in the departure pickup point."
        };
      }
    }
    return {"complete": true, "step": 2, "message": ""};
  }

  Future<bool> _reviewPackageRequest() async {
    final people = <Person>[];
    for (final group in residence ?? const <AgeGroup>[]) {
      people.addAll(group.persons);
    }
    final rooms = packageDetails?.charges?.room_order ?? const <Room>[];
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(children: [
          ListTile(
            title: const Text('Review package request',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            subtitle: const Text(
                'Our team will confirm availability and prepare your quotation.'),
            trailing: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context, false),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(widget.package_name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                    'Dates: ${season?.date ?? ''} to ${season == null ? '' : DateFormat('yyyy-MM-dd').format(_packageEndDate(season!))}'),
                Text(
                    '${people.length} traveller${people.length == 1 ? '' : 's'} Â· ${rooms.length} room${rooms.length == 1 ? '' : 's'}'),
                const Divider(height: 32),
                const Text('Travellers',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                for (final person in people)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(person.names),
                    subtitle: Text(
                        '${person.agegroup} Â· ${person.documentType}: ${person.passport.length > 4 ? 'â€¢â€¢â€¢â€¢${person.passport.substring(person.passport.length - 4)}' : 'â€¢â€¢â€¢â€¢'}'),
                  ),
                const Divider(height: 32),
                const Text('Travel logistics',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Text('Arrival: ${arrival_mode ?? 'To be confirmed'}'),
                Text('Departure: ${departure_mode ?? 'To be confirmed'}'),
                if ((selected_vehicle_type ?? '').isNotEmpty)
                  Text('Preferred vehicle: $selected_vehicle_type'),
                if (txtAdditionRequest.text.trim().isNotEmpty) ...[
                  const Divider(height: 32),
                  const Text('Additional request',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  Text(txtAdditionRequest.text.trim()),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    minimumSize: const Size.fromHeight(52)),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Request a quotation'),
              ),
            ),
          ),
        ]),
      ),
    );
    return accepted == true;
  }

  Widget Manifest() {
    if (Globals.residence == "resident") {
      residence = packageDetails!.charges!.resident;
    } else {
      residence = packageDetails!.charges!.nonresident;
    }
    return SingleChildScrollView(
      child: Column(
        children: [
          Card(
            elevation: 1,
            shadowColor: Colors.black12,
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    margin: EdgeInsets.fromLTRB(10, 20, 5, 20),
                    child: packageDetails!.charges != null
                        ? Text(
                            AppLanguageController.instance
                                .translateDerivedText('tourist manifest'),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                color: Color(0xFF62839B)),
                          )
                        : Container()),
                Divider(
                  height: 2,
                  thickness: 0.5,
                ),
                Column(
                  children: [
                    Container(
                      margin: EdgeInsets.only(
                          top: 20, left: 20, right: 10, bottom: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText('tourist names'),
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          SizedBox(
                            width: 50,
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText('age'),
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          SizedBox(
                            width: 50,
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText('passport'),
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              ' ',
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    )
                  ]..addAll(residence!.map((e) {
                      if (e.persons.isNotEmpty) {
                        List<Widget> persons = [];
                        e.persons.forEach((i) {
                          persons.add(Container(
                            margin: EdgeInsets.only(
                                top: 1, left: 10, right: 10, bottom: 1),
                            child: Card(
                              surfaceTintColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                  side: BorderSide(
                                      color: Color(0xFF62839B), width: 0.01),
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(10))),
                              child: Container(
                                margin: EdgeInsets.only(
                                    top: 15, left: 10, right: 0, bottom: 15),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${i.names}',
                                        style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 50,
                                      child: Text(
                                        '${i.age}',
                                        style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 50,
                                      child: Text(
                                        '${i.passport}',
                                        style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    Container(
                                      width: 40,
                                      child: PopupMenuButton<int>(
                                        child: const SizedBox(
                                          height: 20,
                                          width: 40,
                                          child: Icon(Icons.more_vert),
                                        ),
                                        onSelected: (value) {
                                          // Handle the selection from the PopupMenuButton
                                          if (value == 0) {
                                            _editPerson(e, i);
                                          } else if (value == 1) {
                                            showDialog(
                                              context: context,
                                              builder:
                                                  (BuildContext thisContext) {
                                                return AlertDialog(
                                                  title: Text(
                                                      AppLanguageController
                                                          .instance
                                                          .translateDerivedText(
                                                              'confirm delete')),
                                                  content: StatefulBuilder(
                                                      builder:
                                                          (context, setState) {
                                                    return SizedBox(
                                                      height: 100,
                                                      child: Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(AppLanguageController
                                                              .instance
                                                              .translateDerivedText(
                                                                  'are you sure you want to delete this manifest?')),
                                                          SizedBox(
                                                            height: 20,
                                                          ),
                                                          Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              OutlinedButton(
                                                                child: Text(AppLanguageController
                                                                    .instance
                                                                    .translateDerivedText(
                                                                        'no')),
                                                                onPressed: () {
                                                                  Navigator.of(
                                                                          thisContext)
                                                                      .pop(
                                                                          false);
                                                                },
                                                              ),
                                                              SizedBox(
                                                                width: 20,
                                                              ),
                                                              ElevatedButton(
                                                                child: Text(AppLanguageController
                                                                    .instance
                                                                    .translateDerivedText(
                                                                        'yes')),
                                                                onPressed:
                                                                    () async {
                                                                  setState(() {
                                                                    e.persons
                                                                        .remove(
                                                                            i);
                                                                  });
                                                                  Navigator.of(
                                                                          thisContext)
                                                                      .pop(
                                                                          true);
                                                                },
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }),
                                                );
                                              },
                                            ).then((value) {
                                              nopeople_withroom = 0;
                                              packageDetails!
                                                  .charges!.room_order
                                                  .forEach((e) {
                                                if (e.persons != "") {
                                                  nopeople_withroom +=
                                                      e.persons.length;
                                                }
                                              });
                                              Tourist.charges =
                                                  packageDetails!.charges;
                                              setState(() {});
                                            });
                                          }
                                        },
                                        itemBuilder: (BuildContext context) {
                                          // Define the menu items for the PopupMenuButton
                                          return <PopupMenuEntry<int>>[
                                            PopupMenuItem<int>(
                                              value: 0,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.edit,
                                                    color: Colors.blue,
                                                  ),
                                                  SizedBox(
                                                    width: 10,
                                                  ),
                                                  Text(AppLanguageController
                                                      .instance
                                                      .translateDerivedText(
                                                          'edit')),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<int>(
                                              value: 1,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.delete,
                                                    color: Colors.red,
                                                  ),
                                                  SizedBox(
                                                    width: 10,
                                                  ),
                                                  Text(AppLanguageController
                                                      .instance
                                                      .translateDerivedText(
                                                          'delete')),
                                                ],
                                              ),
                                            ),
                                          ];
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ));
                        });
                        return Column(
                          children: persons,
                        );
                      } else {
                        return Column();
                      }
                    }).toList()),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Offered while there is somebody to offer. Families come
                    // back, and retyping four passport numbers every visit is
                    // how a manifest ends up wrong.
                    // Left standing rather than hidden after one use: a family
                    // is added a person at a time, and the shortcut is worth as
                    // much on the third as on the first.
                    if (_prevTravellers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                  width: 2, color: Globals.swatchColor),
                              foregroundColor: Globals.swatchColor),
                          onPressed: residence == null || residence!.isEmpty
                              ? null
                              : _addPreviousTravellers,
                          icon: const Icon(Icons.group_add_outlined, size: 18),
                          label: Text(AppLanguageController.instance
                              .translateDerivedText('add from earlier trip')),
                        ),
                      ),
                    OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                width: 2, color: Globals.swatchColor),
                            foregroundColor: Globals.swatchColor),
                        onPressed: residence == null
                            ? null
                            : residence!.isEmpty
                                ? null
                                : _addPerson,
                        child: Row(
                          children: [
                            Icon(Icons.person_add),
                            SizedBox(
                              width: 10,
                            ),
                            Text(AppLanguageController.instance
                                .translateDerivedText('add person')),
                          ],
                        )),
                  ],
                ),
                SizedBox(
                  height: 10,
                )
              ],
            ),
          ),
          SizedBox(
            height: 30,
          ),
          _stepHint(1),
          SizedBox(
            width: 150,
            child: FloatingActionButton.extended(
              heroTag: "tour_package_reservation_1",
              backgroundColor:
                  _travellerCount == 0 ? Colors.grey : Globals.swatchColor,
              foregroundColor: Colors.white,
              // Always tappable: a dead button tells the traveller nothing, so
              // this reports what is missing instead of refusing silently.
              onPressed: () => _goToStep(1),
              label: Row(
                children: [
                  Text(AppLanguageController.instance
                      .translateDerivedText('next')),
                  SizedBox(
                    width: 10,
                  ),
                  Icon(Icons.arrow_forward_ios),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget Rooming() {
    nopeople = 0;
    if (residence != null) {
      residence!.forEach((e) {
        nopeople += e.persons.length;
      });
    }
    return SingleChildScrollView(
      child: Column(
        children: [
          Card(
            elevation: 1,
            shadowColor: Colors.black12,
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: EdgeInsets.fromLTRB(10, 20, 5, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance
                                  .translateDerivedText('preferred hotel'),
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                  color: Color(0xFF62839B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.only(left: 20, right: 20),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton2(
                      isExpanded: true,
                      hint: Row(
                        children: [
                          Icon(
                            Icons.list,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(
                            width: 4,
                          ),
                          Expanded(
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText(
                                      'select preferred hotel category'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      items: (hotel_type ?? <String>[])
                          .map((item) => DropdownMenuItem<String>(
                                value: item.toString(),
                                child: Text(
                                  item.toString(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      // A value absent from items throws on rebuild, and the
                      // list is reloaded when the package changes - so the
                      // previous choice has to be checked, not trusted.
                      value: (hotel_type ?? <String>[])
                              .contains(selected_hotel_type)
                          ? selected_hotel_type
                          : null,
                      onChanged: (value) {
                        setState(() {
                          selected_hotel_type = value!;
                        });
                      },
                      buttonStyleData: ButtonStyleData(
                        height: 50,
                        width: 160,
                        padding: const EdgeInsets.only(left: 14, right: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.black26,
                          ),
                          color: Globals.swatchColor,
                        ),
                        elevation: 2,
                      ),
                      iconStyleData: const IconStyleData(
                        icon: Icon(
                          Icons.arrow_forward_ios_outlined,
                        ),
                        iconSize: 14,
                        iconEnabledColor: Colors.white,
                        iconDisabledColor: Colors.grey,
                      ),
                      dropdownStyleData: DropdownStyleData(
                        maxHeight: 200,
                        padding: null,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: Globals.swatchColor,
                        ),
                        elevation: 8,
                        offset: const Offset(0, 0),
                        scrollbarTheme: ScrollbarThemeData(
                          radius: const Radius.circular(40),
                          thickness: MaterialStateProperty.all<double>(6),
                          thumbVisibility:
                              MaterialStateProperty.all<bool>(true),
                        ),
                      ),
                      menuItemStyleData: const MenuItemStyleData(
                        height: 40,
                        padding: EdgeInsets.only(left: 14, right: 14),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 10,
                ),
                Container(
                  margin: EdgeInsets.fromLTRB(10, 20, 5, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance
                                  .translateDerivedText('rooms to reserve'),
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                  color: Color(0xFF62839B)),
                            ),
                            Text(
                              "${AppLanguageController.instance.translateDerivedText('number of people')}: ${nopeople}",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Color(0xFF62839B)),
                            ),
                            Text(
                              "${AppLanguageController.instance.translateDerivedText('people assigned room')}: ${nopeople_withroom}",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Color(0xFF62839B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 2,
                  thickness: 0.5,
                ),
                Column(
                  children: [
                    Container(
                      margin: EdgeInsets.only(
                          top: 20, left: 20, right: 10, bottom: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText('room type'),
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          SizedBox(
                            width: 100,
                            child: Text(
                              AppLanguageController.instance
                                  .translateDerivedText('persons'),
                              style: TextStyle(
                                  color: Color(0xFF62839B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    )
                  ]..addAll(packageDetails!.charges!.room_order != null
                      ? packageDetails!.charges!.room_order!.map((i) {
                          int index =
                              packageDetails!.charges!.room_order!.indexOf(i);

                          return Column(
                            children: [
                              Container(
                                margin: EdgeInsets.only(left: 20, right: 20),
                                child: Row(
                                  children: [
                                    Text("${index + 1}."),
                                    SizedBox(
                                      width: 10,
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${i.room_type.toUpperCase()}',
                                        style: TextStyle(
                                            color: Colors.black,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 50,
                                      child: Text("${i.persons.length}",
                                          style: TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.bold)),
                                    ),
                                    Container(
                                      width: 40,
                                      child: PopupMenuButton<int>(
                                        child: const SizedBox(
                                          height: 20,
                                          width: 40,
                                          child: Icon(Icons.more_vert),
                                        ),
                                        onSelected: (value) {
                                          // Handle the selection from the PopupMenuButton
                                          if (value == 0) {
                                            persons.text =
                                                "${i.persons.length}";
                                            room_type = i.room_type;
                                            nopeople_withroom = 0;
                                            packageDetails!.charges!.room_order
                                                .where((e) => e != i)
                                                .forEach((e) {
                                              if (e.persons != "") {
                                                nopeople_withroom +=
                                                    e.persons!.length;
                                              }
                                            });
                                            roompersons = i.persons;
                                            List<Person> tempP = [];

                                            List<Person> listP = [];
                                            packageDetails!.charges!.room_order
                                                .forEach((k) {
                                              k.persons.forEach((l) {
                                                listP.add(l);
                                              });
                                            });
                                            residence!.forEach((e) {
                                              e.persons.forEach((j) {
                                                if (roompersons.length > 0) {
                                                  if (listP!.indexWhere((p) =>
                                                              p.passport ==
                                                              j.passport) <
                                                          0 ||
                                                      (i.persons!.indexWhere(
                                                              (p) =>
                                                                  p.passport ==
                                                                  j.passport) >=
                                                          0)) {
                                                    tempP.add(j);
                                                  }
                                                } else {
                                                  tempP.add(j);
                                                }
                                              });
                                            });
                                            showDialog(
                                              useSafeArea: true,
                                              barrierDismissible: false,
                                              context: context,
                                              builder: (context) {
                                                return AlertDialog(
                                                  insetPadding: EdgeInsets.zero,
                                                  backgroundColor: Colors.white,
                                                  surfaceTintColor:
                                                      Colors.white,
                                                  title: Text(
                                                      AppLanguageController
                                                          .instance
                                                          .translateDerivedText(
                                                              'edit room')),
                                                  content: StatefulBuilder(
                                                      builder: (diagContext,
                                                          setState) {
                                                    return SingleChildScrollView(
                                                        child: obj_editroom(
                                                            diagContext,
                                                            setState,
                                                            tempP));
                                                  }),
                                                );
                                              },
                                            ).then((value) {
                                              if (value == true) {
                                                packageDetails!.charges!
                                                        .room_order[index] =
                                                    Room(
                                                        room_type: room_type!,
                                                        persons: roompersons!,
                                                        room_boarding_type:
                                                            room_boarding_type!);
                                              }
                                              nopeople_withroom = 0;
                                              packageDetails!
                                                  .charges!.room_order
                                                  .forEach((e) {
                                                if (e.persons != "") {
                                                  nopeople_withroom +=
                                                      e.persons.length;
                                                }
                                              });
                                              Tourist.charges =
                                                  packageDetails!.charges;
                                              setState(() {});
                                            });
                                          } else if (value == 1) {
                                            showDialog(
                                              context: context,
                                              builder:
                                                  (BuildContext thisContext) {
                                                return AlertDialog(
                                                  title: Text(
                                                      AppLanguageController
                                                          .instance
                                                          .translateDerivedText(
                                                              'confirm delete')),
                                                  content: StatefulBuilder(
                                                      builder:
                                                          (context, setState) {
                                                    return SizedBox(
                                                      height: 100,
                                                      child: Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(AppLanguageController
                                                              .instance
                                                              .translateDerivedText(
                                                                  'are you sure you want to delete this room?')),
                                                          SizedBox(
                                                            height: 20,
                                                          ),
                                                          Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              OutlinedButton(
                                                                child: Text(AppLanguageController
                                                                    .instance
                                                                    .translateDerivedText(
                                                                        'no')),
                                                                onPressed: () {
                                                                  Navigator.of(
                                                                          thisContext)
                                                                      .pop(
                                                                          false);
                                                                },
                                                              ),
                                                              SizedBox(
                                                                width: 20,
                                                              ),
                                                              ElevatedButton(
                                                                child: Text(AppLanguageController
                                                                    .instance
                                                                    .translateDerivedText(
                                                                        'yes')),
                                                                onPressed:
                                                                    () async {
                                                                  setState(() {
                                                                    packageDetails!
                                                                        .charges!
                                                                        .room_order!
                                                                        .remove(
                                                                            i);
                                                                  });
                                                                  Navigator.of(
                                                                          thisContext)
                                                                      .pop(
                                                                          true);
                                                                },
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }),
                                                );
                                              },
                                            ).then((value) {
                                              nopeople_withroom = 0;
                                              packageDetails!
                                                  .charges!.room_order
                                                  .forEach((e) {
                                                if (e.persons != "") {
                                                  nopeople_withroom +=
                                                      e.persons.length;
                                                }
                                              });
                                              Tourist.charges =
                                                  packageDetails!.charges;
                                              setState(() {});
                                            });
                                          }
                                        },
                                        itemBuilder: (BuildContext context) {
                                          // Define the menu items for the PopupMenuButton
                                          return <PopupMenuEntry<int>>[
                                            PopupMenuItem<int>(
                                              value: 0,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.edit,
                                                    color: Colors.blue,
                                                  ),
                                                  SizedBox(
                                                    width: 10,
                                                  ),
                                                  Text(AppLanguageController
                                                      .instance
                                                      .translateDerivedText(
                                                          'edit')),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<int>(
                                              value: 1,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.delete,
                                                    color: Colors.red,
                                                  ),
                                                  SizedBox(
                                                    width: 10,
                                                  ),
                                                  Text(AppLanguageController
                                                      .instance
                                                      .translateDerivedText(
                                                          'delete')),
                                                ],
                                              ),
                                            ),
                                          ];
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(
                                height: 20,
                                thickness: 0.2,
                              )
                            ],
                          );
                        }).toList()
                      : []),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          side:
                              BorderSide(width: 2, color: Globals.swatchColor),
                          foregroundColor: Globals.swatchColor),
                      onPressed:
                          residence == null || nopeople_withroom >= nopeople
                              ? null
                              : _arrangeRoomsForMe,
                      icon: const Icon(Icons.auto_fix_high),
                      label: Text(AppLanguageController.instance
                          .translateDerivedText('Arrange rooms for me')),
                    ),
                    OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                width: 2, color: Globals.swatchColor),
                            foregroundColor: Globals.swatchColor),
                        onPressed: residence == null ||
                                nopeople_withroom >= nopeople
                            ? null
                            : residence!.isEmpty
                                ? null
                                : () {
                                    persons.text = "0";

                                    if (packageDetails!
                                            .charges!.room_boarding_type ==
                                        null) {
                                      packageDetails!
                                          .charges!.room_boarding_type = [
                                        "Full board",
                                        "Half board",
                                        "Bed and breakfast",
                                        "Bed only"
                                      ];
                                    }
                                    roompersons = [];
                                    List<Person> listP = [];
                                    packageDetails!.charges!.room_order
                                        .forEach((k) {
                                      k.persons.forEach((l) {
                                        listP.add(l);
                                      });
                                    });
                                    List<Person> tempP = [];
                                    residence!.forEach((e) {
                                      e.persons.forEach((j) {
                                        if (listP.isNotEmpty) {
                                          if (listP.indexWhere((p) =>
                                                  p.passport == j.passport) <
                                              0) {
                                            tempP.add(j);
                                          }
                                        } else {
                                          tempP.add(j);
                                        }
                                      });
                                    });
                                    showDialog(
                                      useSafeArea: true,
                                      barrierDismissible: false,
                                      context: context,
                                      builder: (context) {
                                        return AlertDialog(
                                          insetPadding: EdgeInsets.zero,
                                          backgroundColor: Colors.white,
                                          surfaceTintColor: Colors.white,
                                          title: Text(AppLanguageController
                                              .instance
                                              .translateDerivedText(
                                                  'add room')),
                                          content: StatefulBuilder(
                                              builder: (diagContext, setState) {
                                            return SingleChildScrollView(
                                                child: obj_addroom(diagContext,
                                                    setState, tempP));
                                          }),
                                        );
                                      },
                                    ).then((value) {
                                      setState(() {});
                                    });
                                  },
                        child: Row(
                          children: [
                            Icon(Icons.bed),
                            SizedBox(
                              width: 10,
                            ),
                            Text(AppLanguageController.instance
                                .translateDerivedText('add room')),
                          ],
                        )),
                  ],
                ),
                SizedBox(
                  height: 10,
                )
              ],
            ),
          ),
          SizedBox(
            height: 16,
          ),
          _stepHint(2),
          SizedBox(
            height: 10,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 150,
                height: 50,
                child: FloatingActionButton.extended(
                  heroTag: "tour_package_reservation_2",
                  backgroundColor: Globals.swatchColor,
                  foregroundColor: Colors.white,
                  onPressed: () {
                    setState(() {
                      activeStep = 0;
                    });
                  },
                  label: Row(
                    children: [
                      Icon(Icons.arrow_back_ios_new),
                      SizedBox(
                        width: 10,
                      ),
                      Text(AppLanguageController.instance
                          .translateDerivedText('previous')),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 20,
              ),
              Container(
                width: 150,
                height: 50,
                child: FloatingActionButton.extended(
                  heroTag: "tour_package_reservation_3",
                  backgroundColor: nopeople_withroom == nopeople
                      ? Globals.swatchColor
                      : Colors.grey,
                  foregroundColor: Colors.white,
                  onPressed: () => _goToStep(2),
                  label: Row(
                    children: [
                      Text(AppLanguageController.instance
                          .translateDerivedText('next')),
                      SizedBox(
                        width: 10,
                      ),
                      Icon(Icons.arrow_forward_ios),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  final txtAirport = TextEditingController();
  final txtKenyanArrivalAirport = TextEditingController();
  final txtCountry = TextEditingController();
  final txtDepartureCountry = TextEditingController();
  final txtContactPhone = TextEditingController();
  final txtContactEmail = TextEditingController();

  /// Where the traveller comes from: what they typed, else their profile.
  String _arrivalCountry() => txtCountry.text.trim().isEmpty
      ? Globals.country_of_residence.trim()
      : txtCountry.text.trim();
  final txtDeparturePoint = TextEditingController();

  DateTime _packageEndDate(Season selected) => DateTime.parse(selected.date)
      .add(Duration(days: int.parse(packageDetails!.days) - 1));

  /// The season a date falls in: the first High, then Mid, then Low window that
  /// holds it. A package can publish several windows under one name, so every
  /// one is checked. A date no window covers still gets a season - an unnamed
  /// one - because the traveller must always be able to choose a date.
  Season _seasonOn(DateTime day) => seasonOn(packageDetails!.seasons, day);

  Widget Reservation() {
    nopeople = 0;
    if (residence != null) {
      residence!.forEach((e) {
        nopeople += e.persons.length;
      });
    }
    if (vehicle_type != null) {
      if (vehicle_type!.length == 1) {
        selected_vehicle_type = vehicle_type![0].brand;
      }
    }
    return Column(
      children: [
        Card(
          elevation: 1,
          shadowColor: Colors.black12,
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: InkWell(
            onTap: _editArrivalDeparture,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.flight_takeoff_outlined,
                      color: Globals.swatchColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguageController.instance.translateDerivedText(
                              'arrival & departure modes'),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Color(0xFF62839B)),
                        ),
                        const SizedBox(height: 6),
                        Text(_arrivalDepartureSummary(),
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade700)),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined),
                ],
              ),
            ),
          ),
        ),
        Container(
          margin: EdgeInsets.fromLTRB(10, 20, 5, 20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLanguageController.instance
                          .translateDerivedText('prefered tour vehicle type'),
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: Color(0xFF62839B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          margin: EdgeInsets.only(left: 20, right: 20),
          child: DropdownButtonHideUnderline(
            child: DropdownButton2(
              isExpanded: true,
              hint: Row(
                children: [
                  Icon(
                    Icons.list,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(
                    width: 4,
                  ),
                  Expanded(
                    child: Text(
                      'Select prefered vehicle',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              items: vehicle_type!
                  .map((item) => DropdownMenuItem<String>(
                        value: item.brand.toString(),
                        child: Text(
                          item.brand.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              value: selected_vehicle_type,
              onChanged: (value) {
                setState(() {
                  selected_vehicle_type = value!;
                });
              },
              buttonStyleData: ButtonStyleData(
                height: 50,
                width: 160,
                padding: const EdgeInsets.only(left: 14, right: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black26,
                  ),
                  color: Globals.swatchColor,
                ),
                elevation: 2,
              ),
              iconStyleData: const IconStyleData(
                icon: Icon(
                  Icons.arrow_forward_ios_outlined,
                ),
                iconSize: 14,
                iconEnabledColor: Colors.white,
                iconDisabledColor: Colors.grey,
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                padding: null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Globals.swatchColor,
                ),
                elevation: 8,
                offset: const Offset(0, 0),
                scrollbarTheme: ScrollbarThemeData(
                  radius: const Radius.circular(40),
                  thickness: MaterialStateProperty.all<double>(6),
                  thumbVisibility: MaterialStateProperty.all<bool>(true),
                ),
              ),
              menuItemStyleData: const MenuItemStyleData(
                height: 40,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 10,
        ),
        Container(
          margin: EdgeInsets.fromLTRB(10, 20, 5, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLanguageController.instance
                          .translateDerivedText('reservation'),
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: Color(0xFF62839B)),
                    ),
                    season != null && season!.season.isNotEmpty
                        ? Text(
                            "${AppLanguageController.instance.translateDerivedText('season')}: ${season!.season}",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: Color(0xFF62839B)),
                          )
                        : Container(),
                  ],
                ),
              ),
              // Was a bare 40px calendar icon beside an untappable date -
              // the most consequential field on the screen and the least
              // discoverable thing on it. Now one labelled target that
              // shows the date and says it can be changed.
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Globals.swatchColor,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                ),
                onPressed: () async {
                  DateTime? pickedDate = await showDatePicker(
                    context: context,
                    initialDate:
                        DateUtils.dateOnly(DateTime.parse(season!.date))
                                .isBefore(DateUtils.dateOnly(DateTime.now()))
                            ? DateUtils.dateOnly(DateTime.now())
                            : DateTime.parse(season!.date),
                    firstDate: DateTime
                        .now(), //DateTime.now() - not to allow to choose before today.
                    lastDate: DateTime.now().add(Duration(days: 730)),
                  );
                  if (pickedDate != null) {
                    setState(() => season = _seasonOn(pickedDate));
                  }
                },
                icon: const Icon(Icons.calendar_month, size: 18),
                label: Text(
                  "${season!.date}  Â·  ${AppLanguageController.instance.translateDerivedText('change')}",
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                ),
              )
            ],
          ),
        ),
        Divider(
          height: 2,
          thickness: 0.5,
        ),
        SizedBox(
          height: 10,
        ),
        Container(
          margin: EdgeInsets.only(left: 20),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                      width: 100,
                      child: Text(
                          "${AppLanguageController.instance.translateDerivedText('start date')}:")),
                  SizedBox(
                    width: 10,
                  ),
                  Text("${season!.date}"),
                ],
              ),
              Row(
                children: [
                  SizedBox(
                      width: 100,
                      child: Text(
                          "${AppLanguageController.instance.translateDerivedText('end date')}:")),
                  SizedBox(
                    width: 10,
                  ),
                  Text(
                      "${DateFormat('yyyy-MM-dd').format(_packageEndDate(season!))}"),
                ],
              ),
              Row(
                children: [
                  SizedBox(
                      width: 100,
                      child: Text(
                          "${AppLanguageController.instance.translateDerivedText('duration')}:")),
                  SizedBox(
                    width: 10,
                  ),
                  Text(
                      "${packageDetails!.days} ${AppLanguageController.instance.translateDerivedText('days')}"),
                ],
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  AppLanguageController.instance
                      .translateDerivedText('contact'),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Color(0xFF62839B))),
              const SizedBox(height: 10),
              TextFormField(
                controller: txtContactPhone,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    border: OutlineInputBorder(), labelText: 'Contact phone *'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: txtContactEmail,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    border: OutlineInputBorder(), labelText: 'Email'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 10,
        ),
        Container(
          margin: EdgeInsets.all(20),
          child: TextFormField(
            validator: (value) {
              if (value == null || value.isEmpty) {
                return '';
              }
              return null;
            },
            controller: txtAdditionRequest,
            decoration: InputDecoration(
              border: OutlineInputBorder(),
              labelText: AppLanguageController.instance
                  .translateDerivedText('additional booking request'),
            ),
            keyboardType: TextInputType.multiline,
            minLines: 3, //Normal textInputField will be displayed
            maxLines: null,
          ),
        ),
        SizedBox(
          height: 10,
        ),
        SizedBox(
          height: 30,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 150,
              height: 50,
              child: FloatingActionButton.extended(
                heroTag: "tour_package_reservation_4",
                backgroundColor: Globals.swatchColor,
                foregroundColor: Colors.white,
                onPressed: () {
                  setState(() {
                    activeStep = 1;
                  });
                },
                label: Row(
                  children: [
                    Icon(Icons.arrow_back_ios_new),
                    SizedBox(
                      width: 10,
                    ),
                    Text(AppLanguageController.instance
                        .translateDerivedText('previous')),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 20,
            ),
            Container(
              width: 150,
              height: 50,
              child: FloatingActionButton.extended(
                heroTag: "tour_package_reservation_5",
                backgroundColor:
                    Globals.busy == true ? Colors.grey : Globals.swatchColor,
                foregroundColor: Colors.white,
                onPressed: Globals.busy == true
                    ? null
                    : () async {
                        final completion = _validateBookingCompletion();
                        if (completion["complete"] != true) {
                          setState(() {
                            activeStep = completion["step"] as int;
                          });
                          if (mounted) {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(
                                  title: Text(AppLanguageController.instance
                                      .translateDerivedText('error')),
                                  content: Text(AppLanguageController.instance
                                      .translateDerivedText(
                                          completion["message"] as String)),
                                  actions: <Widget>[
                                    ElevatedButton(
                                      child: Text(AppLanguageController.instance
                                          .translateDerivedText('ok')),
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                      },
                                    ),
                                  ],
                                );
                              },
                            );
                          }
                          return;
                        }
                        if (!await _reviewPackageRequest() || !mounted) {
                          return;
                        }
                        setState(() {
                          Globals.busy = true;
                        });
                        List<Person> persons = [];
                        residence!.forEach((e) {
                          persons.addAll(e.persons);
                        });

                        packageReservation = PackageReservation(
                            packageid: widget.packageid,
                            package: widget.package_name,
                            residence: Globals.residence,
                            start_date: season!.date,
                            end_date:
                                "${DateFormat('yyyy-MM-dd').format(_packageEndDate(season!))}",
                            currency: Globals.currency!,
                            tourist_manifest: persons,
                            entity_type: "package",
                            additional_info: txtAdditionRequest.text,
                            room_order: packageDetails!.charges!.room_order);
                        await makeReservation(packageReservation!)
                            .then((value) {
                          if (value == true) {
                            Navigator.of(context).pop(true);
                          }
                        });
                      },
                label: Row(
                  children: [
                    Text(AppLanguageController.instance
                        .translateDerivedText('make reservation')),
                    SizedBox(
                      width: 10,
                    ),
                    Globals.busy == true ? LoadingAnimation(20) : Container(),
                  ],
                ),
              ),
            ),
          ],
        )
      ],
    );
  }

  Future<void> fetchPackageDetails() async {
    setState(() {
      Globals.busy = true;
      loaded = false;
    });
    String param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "load_package_details",
          "imei": Globals.deviceid,
          "packageid": widget.packageid
        });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    String response = await httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if (response != "") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        List<dynamic> e = List.from(http_response["data"]);
        applyState(() {
          packageDetails = PackageDetails(
            id: e[0].toString(),
            package: e[1].toString(),
            description: e[2].toString(),
            days: e[3].toString(),
            rating: e[4].toString(),
            images: List.from(e[5]),
            sites: e[6].toString(),
            destinations: List.from(e[7])
                .map((e) => Destination(
                      id: e[0],
                      packageid: e[1],
                      day: e[2],
                      day_description: e[3],
                      itinerary: e[4],
                      trip_type: e[5],
                      origin_type: e[6],
                      origin: e[7],
                      origin_latlng: e[8],
                      originid: e[9],
                      destination_type: e[10],
                      destination: e[11],
                      destination_latlng: e[12],
                      destinationid: e[13],
                      travel_mode: e[14],
                      travel_distance: e[15],
                      travel_duration: e[16],
                      travel_starttime: e[17],
                      travel_endtime: e[18],
                      destination_starttime: e[19],
                      destination_endtime: e[20],
                      destination_activities: List.from(e[21])
                          .where((activity) =>
                              activity is List && activity.length >= 5)
                          .map((e) => DestinationActivities(
                                id: e[0],
                                name: e[1],
                                county: e[2],
                                details: e[3],
                                images: List.from(e[4]),
                              ))
                          .toList(),
                      destination_transport_mode: e[22],
                      destination_index: e[23],
                      images: List.from(e[24]),
                      site_details: List.from(e[25]).isNotEmpty
                          ? SiteDetails(
                              id: e[25][0],
                              name: e[25][1],
                              county: e[25][2],
                              contact: e[25][3],
                              details: e[25][4],
                              latlng: List.from(e[25][5]).isNotEmpty
                                  ? LatLng(double.parse(e[25][5][0]),
                                      double.parse(e[25][5][1]))
                                  : null,
                              geofence: List.from(e[25][6]).isNotEmpty
                                  ? List.from(e[25][6])
                                      .map((i) => LatLng(i[0], i[1]))
                                      .toList()
                                  : null,
                              website: e[25][7],
                              location: e[25][8],
                              site_type: e[25][9])
                          : null,
                    ))
                .toList(),
            charges: e[8].length > 0
                ? Charges(
                    resident: () {
                      //log(json.encode(e));

                      return List.from(e[8]["resident"])
                          .map((j) => AgeGroup(
                                agegroup: j["age_group"],
                                costs: List.from(j["charges"])
                                    .map((k) => Cost(
                                        currency: k["currency"],
                                        amount: k["amount"]))
                                    .toList(),
                              ))
                          .toList();
                    }(),
                    nonresident: List.from(e[8]["nonresident"])
                        .map((j) => AgeGroup(
                            agegroup: j["age_group"],
                            costs: List.from(j["charges"])
                                .map((k) => Cost(
                                    currency: k["currency"],
                                    amount: k["amount"]))
                                .toList()))
                        .toList())
                : null,
            seasons: List.from(e[9]).length > 0
                ? List.from(e[9])
                    .where((j) => List.from(j).isNotEmpty)
                    .map((j) => Season(
                        season: j[0],
                        start: j[1],
                        end: j[2],
                        date: http_response["dated"]))
                    .toList()
                : [],
          );
          // Keeps a date already chosen (a pull to refresh must not undo it) and
          // never a date in the past.
          final serverDay = DateTime.parse(http_response["dated"]);
          final chosenDay = season == null
              ? serverDay
              : DateTime.tryParse(season!.date) ?? serverDay;
          season =
              _seasonOn(chosenDay.isBefore(serverDay) ? serverDay : chosenDay);
          if (Globals.residence == "resident") {
            residence = packageDetails!.charges!.resident;
          } else {
            residence = packageDetails!.charges!.nonresident;
          }
          if (packageDetails!.charges!.room_types == null) {
            packageDetails!.charges!.room_types = [
              "single",
              "double",
              "twin",
              "triple",
              "junior suite",
              "executive suite",
              "presidential suite"
            ]
                .map((e) => Room(
                    room_type: "${e}", persons: [], room_boarding_type: ""))
                .toList();
          }

          if (Tourist.charges != null) {
            packageDetails!.charges = Tourist.charges;
          }

          List<dynamic> i = List.from(http_response["hotel_type"]);
          if (i.length > 0) {
            hotel_type = List.from(http_response["hotel_type"]);
          }
          List<dynamic> j = List.from(http_response["vehicle_type"]);
          if (j.length > 0) {
            vehicle_type = List.from(http_response["vehicle_type"])
                .map((e) => VehicleType(brand: e[0], type: List.from(e[1])))
                .toList();
          }
        });
      } else {
        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text(AppLanguageController.instance
                    .translateDerivedText('error')),
                content: Text("${http_response["statusMessage"]}"),
                actions: <Widget>[
                  TextButton(
                    child: Text(AppLanguageController.instance
                        .translateDerivedText('Retry')),
                    onPressed: () {
                      Navigator.of(context).pop();
                      fetchPackageDetails();
                    },
                  ),
                  ElevatedButton(
                    child: Text(AppLanguageController.instance
                        .translateDerivedText('ok')),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              );
            },
          );
        }
      }
    }
    applyState(() {
      Globals.busy = false;
      loaded = true;
    });
  }

  Future<bool> makeReservation(PackageReservation pr) async {
    setState(() {
      Globals.busy = true;
      loaded = false;
    });

    String param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "reserve_package",
          "package": {
            "packageid": pr.packageid,
            "package": pr.package,
            "residence": pr.residence,
            "currency": pr.currency,
            "country_of_origin": Globals.country_of_residence.trim(),
            "additional_info": pr.additional_info,
            "end_date": pr.end_date,
            "entity_type": pr.entity_type,
            "start_date": pr.start_date,
            "room_order": pr.room_order
                .map((e) => {
                      "room_type": e.room_type,
                      "persons": e.persons
                          .map((e) => {
                                "names": e.names,
                                "nationality": e.nationality,
                                "agegroup": e.agegroup,
                                "age": e.age,
                                "passport": e.passport,
                                "document_type": e.documentType,
                              })
                          .toList(),
                      "boarding_type": e.room_boarding_type
                    })
                .toList(),
            "tourist_manifest": pr.tourist_manifest
                .map((e) => {
                      "names": e.names,
                      "nationality": e.nationality,
                      "agegroup": e.agegroup,
                      "age": e.age,
                      "passport": e.passport,
                      "document_type": e.documentType,
                    })
                .toList(),
            "contact": txtContactPhone.text.trim(),
            "email": txtContactEmail.text.trim(),
            "prefered_vehicle_type": selected_vehicle_type,
            "prefered_hotel_type": selected_hotel_type,
            "arrival_mode": arrival_mode,
            "arrival_mode_details": {
              "country": txtCountry.text == ""
                  ? Globals.country_of_residence.trim()
                  : txtCountry.text,
              "home_airport": arrival_mode == "Flight" ? txtAirport.text : "",
              "local_airport": arrival_mode == "Flight"
                  ? txtKenyanArrivalAirport.text
                  : txtAirport.text,
              "airline": "",
            },
            "departure_mode": departure_mode ?? "",
            "departure_mode_details": {
              "country": txtDepartureCountry.text.trim().isEmpty
                  ? _arrivalCountry()
                  : txtDepartureCountry.text.trim(),
              "home_airport":
                  departure_mode == "Flight" ? txtDeparturePoint.text : "",
              "local_airport":
                  departure_mode != "Flight" ? txtDeparturePoint.text : "",
              "airline": "",
            },
          },
          "imei": Globals.deviceid
        });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    String response = await httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");

    // Released on every path below. Leaving it set left the reserve button
    // permanently disabled - Globals.busy is a global, so it leaked into every
    // other screen that reads it too.
    if (mounted) {
      applyState(() {
        Globals.busy = false;
        loaded = true;
      });
    } else {
      Globals.busy = false;
      loaded = true;
    }

    if (response == "") {
      // Empty body means the request never reached the API, or the API
      // answered with nothing. Either way the reservation did not happen and
      // the user has to be told, rather than left looking at a dead button.
      await _reservationErrorDialog(
        AppLanguageController.instance.translateDerivedText(
            'could not reach the server. check your connection and try again'),
      );
      return false;
    }

    Map<String, dynamic> http_response;
    try {
      http_response = json.decode(response);
    } catch (_) {
      await _reservationErrorDialog(
        AppLanguageController.instance
            .translateDerivedText('the server returned an unexpected response'),
      );
      return false;
    }

    if (http_response["status"] == "Ok") {
      if (mounted) {
        // The new reservation's id, so a successful submit can open straight
        // into it instead of leaving the traveller to go find it themselves.
        final responseData = http_response["data"];
        final newReservationId = responseData is List && responseData.isNotEmpty
            ? responseData[0].toString()
            : "";
        final outerContext = context;
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(AppLanguageController.instance
                  .translateDerivedText("successful reservation")),
              content: Text(AppLanguageController.instance.translateDerivedText(
                  "reservation was completed successfuly")),
              actions: <Widget>[
                if (newReservationId.isNotEmpty)
                  TextButton(
                    child: Text(AppLanguageController.instance
                        .translateDerivedText('view booking')),
                    onPressed: () {
                      Navigator.of(context).pop();
                      // Clears the reservation form and package screens off
                      // the stack; any of their own pending pop(true) calls
                      // complete harmlessly with null once removed this way.
                      Navigator.of(outerContext).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) =>
                              BookingDetailScreen(bookingId: newReservationId),
                        ),
                        (route) => route.isFirst,
                      );
                    },
                  ),
                ElevatedButton(
                  child: Text(AppLanguageController.instance
                      .translateDerivedText('ok')),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      }
      return true;
    }

    await _reservationErrorDialog("${http_response["statusMessage"]}");
    return false;
  }

  Future<void> _reservationErrorDialog(String message) async {
    if (!mounted) {
      return;
    }
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
              AppLanguageController.instance.translateDerivedText('error')),
          content: Text(message),
          actions: <Widget>[
            ElevatedButton(
              child: Text(
                  AppLanguageController.instance.translateDerivedText('ok')),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }
}

class Package {
  String id;
  String package;
  String description;
  String days;
  String rating;
  String sites;
  Charges? charges;
  List<String> images;
  Package(
      {required this.id,
      required this.package,
      required this.description,
      required this.days,
      required this.rating,
      required this.images,
      required this.sites,
      required this.charges});
}

class PackageDetails {
  String id;
  String package;
  String description;
  String days;
  String rating;
  String sites;
  Charges? charges;
  List<String> images;
  List<Destination> destinations;
  List<Season> seasons;
  PackageDetails(
      {required this.id,
      required this.package,
      required this.description,
      required this.days,
      required this.rating,
      required this.images,
      required this.sites,
      required this.destinations,
      required this.charges,
      required this.seasons});
}

class Destination {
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
  List<DestinationActivities> destination_activities;
  String destination_transport_mode;
  String destination_index;
  List<String> images;
  SiteDetails? site_details;
  Destination(
      {required this.id,
      required this.packageid,
      required this.day,
      required this.day_description,
      required this.itinerary,
      required this.trip_type,
      required this.origin_type,
      required this.origin,
      required this.origin_latlng,
      required this.originid,
      required this.destination_type,
      required this.destination,
      required this.destination_latlng,
      required this.destinationid,
      required this.travel_mode,
      required this.travel_distance,
      required this.travel_duration,
      required this.travel_starttime,
      required this.travel_endtime,
      required this.destination_starttime,
      required this.destination_endtime,
      required this.destination_activities,
      required this.destination_transport_mode,
      required this.destination_index,
      required this.images,
      required this.site_details});
}

class DestinationActivities {
  String id;
  String name;
  String county;
  String details;
  List<String> images;
  DestinationActivities({
    required this.id,
    required this.name,
    required this.county,
    required this.details,
    required this.images,
  });
}

class SiteDetails {
  String id;
  String name;
  String county;
  String contact;
  String details;
  LatLng? latlng;
  List<LatLng>? geofence;
  String website;
  String location;
  String site_type;
  SiteDetails(
      {required this.id,
      required this.name,
      required this.county,
      required this.contact,
      required this.details,
      required this.latlng,
      required this.geofence,
      required this.website,
      required this.location,
      required this.site_type});
}

class Charges {
  List<AgeGroup> resident;
  List<AgeGroup> nonresident;
  List<Room>? room_types;
  List<String>? room_boarding_type = null;
  List<Room> room_order = [];
  Charges({required this.resident, required this.nonresident});
}

class AgeGroup {
  String agegroup;
  String count = "0";
  List<Person> persons = [];
  List<Cost> costs;
  AgeGroup({required this.agegroup, required this.costs});
}

class Cost {
  String currency;
  String amount;
  Cost({required this.currency, required this.amount});
}

class PackageReservation {
  String packageid;
  String package;
  String residence;
  String start_date;
  String end_date;
  String currency;
  List<Person> tourist_manifest;
  List<Room> room_order = [];
  String entity_type;
  String additional_info;
  PackageReservation(
      {required this.packageid,
      required this.package,
      required this.residence,
      required this.start_date,
      required this.end_date,
      required this.currency,
      required this.tourist_manifest,
      required this.entity_type,
      required this.additional_info,
      required this.room_order});
}

class Person {
  String names;
  String nationality;
  String passport;
  String age;
  String agegroup;
  String documentType;
  Person(
      {required this.names,
      required this.nationality,
      required this.passport,
      required this.age,
      required this.agegroup,
      this.documentType = "Passport"});
}

class Room {
  String room_type;
  String room_boarding_type;
  List<Person> persons;
  Room({
    required this.room_type,
    required this.persons,
    required this.room_boarding_type,
  });
}

/// The season a date falls in: the first High, then Mid, then Low window that
/// holds it. A package can publish several windows under one name, so every one
/// is checked. A date no window covers still gets a season - an unnamed one -
/// because the traveller must always be able to choose a date.
Season seasonOn(List<Season> windows, DateTime day) {
  final timed = int.parse(DateFormat('yyyyMMdd').format(day));
  final date = DateFormat('yyyy-MM-dd').format(day);
  for (final name in const ['High', 'Mid', 'Low']) {
    for (final window in windows) {
      if (window.season == name &&
          window.start <= timed &&
          window.end >= timed) {
        return Season(
            season: window.season,
            start: window.start,
            end: window.end,
            date: date);
      }
    }
  }
  return Season(season: '', start: 0, end: 0, date: date);
}

/// How a party is split into rooms: each adult with a child while there are
/// any, the remaining adults in pairs, then a single for an odd adult, then any
/// children left over in pairs. One or two people to a room, never more.
List<List<Person>> pairUpForRooms(List<Person> adults, List<Person> children) {
  final a = List<Person>.of(adults);
  final c = List<Person>.of(children);
  final rooms = <List<Person>>[];
  while (a.isNotEmpty && c.isNotEmpty) {
    rooms.add([a.removeAt(0), c.removeAt(0)]);
  }
  while (a.length >= 2) {
    rooms.add([a.removeAt(0), a.removeAt(0)]);
  }
  if (a.isNotEmpty) rooms.add([a.removeAt(0)]);
  while (c.length >= 2) {
    rooms.add([c.removeAt(0), c.removeAt(0)]);
  }
  if (c.isNotEmpty) rooms.add([c.removeAt(0)]);
  return rooms;
}

class Season {
  int start;
  int end;
  String date;
  String season;
  Season(
      {required this.season,
      required this.start,
      required this.end,
      required this.date});
}

class VehicleType {
  String brand;
  List<String> type;
  VehicleType({required this.brand, required this.type});
}
