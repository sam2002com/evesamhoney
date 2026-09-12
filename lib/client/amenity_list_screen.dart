import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../component/loading.dart';
import '../config.dart';
import '../httpclient.dart';
import 'amenity_detail_screen.dart';
import 'client_nav.dart';
import '../localization/app_language_controller.dart';
import '../localization/dynamic_translation_cache.dart';

/// Shape of a row returned by load_hotels / load_sites / load_vehicles.
/// Hotels and sites share a layout; vehicles are narrower, so each variant
/// declares how to read itself rather than the widget guessing.
enum AmenityKind { hotels, sites, vehicles }

class AmenityItem {
  final String id;
  final String name;
  final String type;
  final String subtitle;
  final String details;
  final List<String> images;
  final List<String> tags;

  /// The hotel's or site's own web page. Sent by the API and, until there was a
  /// detail screen to put it on, discarded here - a card had nowhere for it.
  /// Vehicles have none.
  final String website;

  /// A vehicle's seat plan, as `vehicle.seating` stores it: one row per line,
  /// '0' a passenger seat, 'x' the space between seats, '3' the driver.
  /// Hotels and sites have none. See VehicleSeatMap, which draws it.
  final String seating;

  /// What each seat is doing, by seat number: 'booked' from the moment a
  /// booking is confirmed, 'occupied' once that tour is under way. Seats with
  /// neither are absent from the map and draw as available - the plan alone
  /// could never say more than that.
  final Map<int, String> seatStatus;

  /// "lat,lng" as the server holds it. Read so the itinerary planner can work
  /// out how long the drive between two stops is likely to take, instead of
  /// allowing the same two hours for every leg.
  final String latlng;

  AmenityItem({
    this.latlng = "",
    required this.id,
    required this.name,
    required this.type,
    required this.subtitle,
    required this.details,
    required this.images,
    required this.tags,
    this.website = "",
    this.seating = "",
    this.seatStatus = const {},
  });

  /// The server sends the status map keyed by seat number as a string, because
  /// JSON object keys always are. Anything unparseable is dropped rather than
  /// throwing: a seat whose state cannot be read is better drawn available than
  /// not drawn at all.
  static Map<int, String> _seatStatusFrom(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <int, String>{};
    raw.forEach((key, value) {
      final seat = int.tryParse(key.toString());
      if (seat != null) out[seat] = value.toString();
    });
    return out;
  }

  factory AmenityItem.fromArray(List data, AmenityKind kind) {
    if (kind == AmenityKind.vehicles) {
      // 0 id, 1 regno, 2 vehicle_type, 3 capacity, 4 branding, 5 images[]
      final capacity = data[3].toString();
      return AmenityItem(
        id: data[0].toString(),
        name: data[1].toString(),
        type: data[2].toString(),
        subtitle: capacity.isEmpty ? "" : "$capacity seats",
        details: data[4].toString(),
        images: List<String>.from(data[5] ?? []),
        tags: const [],
        // Appended by the server at 6 and 7. Read defensively: a device
        // running against an older build of the API gets a shorter row and must
        // simply show no plan rather than crash on the index.
        seating: data.length > 6 ? data[6].toString() : "",
        seatStatus: data.length > 7 ? _seatStatusFrom(data[7]) : const {},
      );
    }
    // 0 id, 1 name, 2 county, 3 location, 4 details, 5 website,
    // 6 type, 7 latlng, 8 images[], 9 activities[]
    final county = data[2].toString();
    final location = data[3].toString();
    final parts = [location, county].where((p) => p.trim().isNotEmpty).toList();
    return AmenityItem(
      id: data[0].toString(),
      name: data[1].toString(),
      type: data[6].toString(),
      subtitle: parts.join(", "),
      details: data[4].toString(),
      images: List<String>.from(data[8] ?? []),
      tags: List<String>.from(data[9] ?? []),
      website: data[5].toString(),
      // Defensively: an older API build returns a shorter row.
      latlng: data.length > 7 ? data[7].toString() : "",
    );
  }
}

class AmenityListScreen extends StatefulWidget {
  final String title;
  final AmenityKind kind;

  /// Optional server-side filter, e.g. site_type = "Game park".
  final String? filterKey;
  final String? filterValue;

  /// Artwork for the dashboard header. Defaults to the matching homepage tile.
  final String? headerIconPath;

  const AmenityListScreen({
    Key? key,
    required this.title,
    required this.kind,
    this.filterKey,
    this.filterValue,
    this.headerIconPath,
  }) : super(key: key);

  @override
  State<AmenityListScreen> createState() => _AmenityListScreenState();
}

class _AmenityListScreenState extends State<AmenityListScreen> {
  /// Honours the same override the rest of the app uses, so this screen can be
  /// driven by a test at the HttpClient boundary rather than reaching the
  /// network. It built its own client and was therefore untestable.
  final HttpClient httpClient = Globals.httpClientOverride ?? HttpClient();
  List<AmenityItem> items = [];
  bool isLoading = true;
  bool _showTopBar = true;
  String error = "";

  /// When the traveller is going, for vehicles.
  ///
  /// A vehicle is picked for particular days, and a list that offers one
  /// already out on those days is offering something it cannot deliver. Both
  /// dates are needed before the question can be asked, so nothing is filtered
  /// until the second one is chosen.
  DateTime? _from;
  DateTime? _to;

  /// How many vehicles the server held back because they are already out. Kept
  /// so an empty list can say which kind of empty it is.
  int _unavailable = 0;

  /// Dates are only meaningful where availability is: a hotel is not booked out
  /// by one guest, and a park does not fill up.
  bool get _datesApply => widget.kind == AmenityKind.vehicles;

  String _ymd(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-"
      "${d.month.toString().padLeft(2, '0')}-"
      "${d.day.toString().padLeft(2, '0')}";

  String get _action {
    switch (widget.kind) {
      case AmenityKind.hotels:
        return "load_hotels";
      case AmenityKind.sites:
        return "load_sites";
      case AmenityKind.vehicles:
        return "load_vehicles";
    }
  }

  /// Label above the list, mirroring "Reservation details" on the booking screen.
  String get _sectionLabel {
    final count = items.length;
    if (count == 0) {
      return widget.title;
    }
    return "$count ${count == 1 ? 'listing' : 'listings'}";
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      isLoading = true;
      error = "";
    });

    final Map<String, dynamic> body = {
      "HTTP_USER_AGENT": "ANDROID",
      "act": "get_tourism",
      "do": _action,
      "imei": Globals.deviceid,
    };
    if (widget.filterKey != null && widget.filterValue != null) {
      body[widget.filterKey!] = widget.filterValue;
    }
    // Both or neither. Sending one date would ask a question the server cannot
    // answer, and it correctly ignores a half-open window.
    if (_datesApply && _from != null && _to != null) {
      body["travel_from"] = _ymd(_from!);
      body["travel_to"] = _ymd(_to!);
    }

    try {
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php", "rid=" + jsonEncode(body), headers);

      if (response.isEmpty) {
        setState(() {
          isLoading = false;
          error = "No response from server";
        });
        return;
      }

      final Map<String, dynamic> decoded = jsonDecode(response);
      if (decoded["status"] != "Ok") {
        setState(() {
          isLoading = false;
          error = decoded["statusMessage"]?.toString() ?? "Could not load";
        });
        return;
      }

      final List rows = decoded["data"] ?? [];
      final loaded = rows
          .whereType<List>()
          .map((r) => AmenityItem.fromArray(r, widget.kind))
          .toList();
      setState(() {
        items = loaded;
        _unavailable = int.tryParse(
                decoded["unavailable_count"]?.toString() ?? "0") ??
            0;
        isLoading = false;
      });

      // Names, descriptions and activity tags are free text from the database,
      // so the phrase map can never match them - they go through the
      // translation API and the page rebuilds when the results land.
      final phrases = <String>{};
      for (final item in loaded) {
        phrases.add(item.name);
        phrases.add(item.details);
        phrases.add(item.subtitle);
        phrases.addAll(item.tags);
      }
      DynamicTranslationCache.instance.warm(phrases).then((changed) {
        if (changed && mounted) {
          setState(() {});
        }
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        error = "Error: $e";
      });
    }
  }

  /// The date bar. One control, not two: a traveller thinks in trips, and
  /// picking a range in one gesture is fewer taps than two separate pickers.
  Future<void> _pickDates() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, 12, 31),
      // Opens on a proposed trip rather than an empty calendar: with no range
      // selected the picker's Save does nothing, so a traveller who opens it
      // and taps Save gets no answer and no explanation.
      initialDateRange: (_from != null && _to != null)
          ? DateTimeRange(start: _from!, end: _to!)
          : DateTimeRange(
              start: DateTime(now.year, now.month, now.day),
              end: DateTime(now.year, now.month, now.day)
                  .add(const Duration(days: 1)),
            ),
      helpText: AppLanguageController.instance.tr('travel_dates'),
    );
    if (picked == null) return;
    setState(() {
      _from = picked.start;
      _to = picked.end;
    });
    await _load();
  }

  Future<void> _clearDates() async {
    setState(() {
      _from = null;
      _to = null;
      _unavailable = 0;
    });
    await _load();
  }

  Widget _dateBar() {
    final appLanguage = AppLanguageController.instance;
    final chosen = _from != null && _to != null;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.date_range, size: 18, color: Globals.swatchColor),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: _pickDates,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Both lines are held to one line and clipped rather than
                  // allowed to grow: a long translation, or a narrow phone,
                  // must not push the clear button off the edge of the bar.
                  Text(
                    appLanguage.tr('travel_dates'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    chosen
                        ? "${_ymd(_from!)}  ${String.fromCharCode(0x2192)}  ${_ymd(_to!)}"
                        : appLanguage.tr('any_dates'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          if (chosen)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: appLanguage.tr('clear'),
              onPressed: _clearDates,
            ),
        ],
      ),
    );
  }

  Widget _placeholder(IconData icon) {
    return Container(
      width: 84,
      height: 84,
      color: Colors.grey.shade200,
      child: Icon(icon, color: Colors.grey.shade500, size: 30),
    );
  }

  Widget _thumbnail(AmenityItem item) {
    final Widget image = item.images.isEmpty
        ? _placeholder(Icons.image_not_supported_outlined)
        : Image.network(
            "${Globals.server}${item.images.first}",
            width: 84,
            height: 84,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) =>
                _placeholder(Icons.broken_image_outlined),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: image,
    );
  }

  /// Same pill the booking screen uses for its status chips.
  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _openDetail(AmenityItem item) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => AmenityDetailScreen(
        item: item,
        kind: widget.kind,
        headerIconPath: widget.headerIconPath,
      ),
    ));
  }

  /// A card is a summary and a way in, not a container for the whole record.
  ///
  /// It used to be an ExpansionTile: tapping unfolded the description, the
  /// activities and a Book button inside the list itself. That squeezed the
  /// decision into a few lines, pushed everything below it down the page, let
  /// two amenities be open at once so the thing being compared moved while you
  /// compared it, and left every photo but the first thumbnail unreachable.
  ///
  /// Tapping now opens the amenity's own page, which has room for all of it.
  /// Written against widget.kind rather than hotels alone, so sites and
  /// vehicles behave the same way without a second copy of this.
  Widget _card(AmenityItem item) {
    return Card(
      margin: const EdgeInsets.only(left: 20, right: 20, bottom: 16),
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _thumbnail(item),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DynamicTranslationCache.instance.get(item.name),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (item.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            widget.kind == AmenityKind.vehicles
                                ? Icons.event_seat_outlined
                                : Icons.place_outlined,
                            size: 14,
                            color: Colors.grey.shade700,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.subtitle,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (item.type.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _pill(item.type, Globals.swatchColor),
                    ],
                  ],
                ),
              ),
              // Says the row leads somewhere. ExpansionTile drew its own
              // chevron; a plain InkWell has to say so itself.
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade700),
        ),
      ),
    );
  }

  List<Widget> _content() {
    final appLanguage = AppLanguageController.instance;
    if (error.isNotEmpty) {
      return [_message(error)];
    }
    if (items.isEmpty) {
      // "Nothing here" and "nothing free on those days" are very different
      // things to somebody planning a trip, and only one of them is solved by
      // choosing other dates.
      if (_datesApply && _from != null && _to != null && _unavailable > 0) {
        return [_message(appLanguage.tr('none_free_on_those_dates'))];
      }
      return [_message(appLanguage.tr('nothing_listed'))];
    }
    return items.map(_card).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _showTopBar
          ? AppBar(
              systemOverlayStyle: const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.light,
              ),
              elevation: 0,
              foregroundColor: Colors.white,
              title: Text(widget.title),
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
            : NotificationListener<UserScrollNotification>(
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
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: appListPadding(context),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      buildReservationDetailsDashboardHeader(
                        title: widget.title,
                      ),
                      const SizedBox(height: 10),
                      if (_datesApply) _dateBar(),
                      Container(
                        margin: const EdgeInsets.only(
                            left: 20, right: 20, bottom: 10),
                        child: Text(_sectionLabel),
                      ),
                      ..._content(),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
      ),
      bottomNavigationBar: buildClientBottomNavigationBar(
        context: context,
        activeIndex: 0,
      ),
    );
  }
}