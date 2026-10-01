import 'dart:convert';
import '../log.dart';
import 'dart:ui';
import 'package:LaQuete/client/tour_package_reservation.dart';
import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
//import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:readmore/readmore.dart';
import '../component/loading.dart';
import '../component/safe_state.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../component/numbertextfield.dart';
import '../config.dart';
import '../httpclient.dart';
import 'client_nav.dart';
import '../localization/app_language_controller.dart';
import '../features/translator/services/api_translation_service.dart';

/// One tourist's review of a package, as returned by load_package_reviews.
/// Row: 0 id, 1 rating, 2 feedback, 3 reviewed_at, 4 reviewer first name.
class PackageReview {
  final String id;
  final int rating;
  final String feedback;
  final String reviewedAt;
  final String reviewer;

  PackageReview({
    required this.id,
    required this.rating,
    required this.feedback,
    required this.reviewedAt,
    required this.reviewer,
  });

  factory PackageReview.fromArray(List data) {
    return PackageReview(
      id: "${data[0]}",
      rating: int.tryParse("${data[1]}") ?? 0,
      feedback: "${data[2]}",
      reviewedAt: "${data[3]}",
      reviewer: data.length > 4 ? "${data[4]}" : "Traveller",
    );
  }
}

class Tourist {
  static Charges? charges;
}

Globals globals = Globals();
String currentyearmonth = "";
String support_mobile = "";
bool displayAnalysis = false;

String year = "";
String month = "";
List<double> value = [];
bool busy = false;

class TourPackage extends StatefulWidget {
  String packageid;
  String package_name;
  String rating;
  List<String> profile_image;
  TourPackage(
      {required this.packageid,
      required this.package_name,
      required this.profile_image,
      required this.rating});
  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<TourPackage>
    with TickerProviderStateMixin, SafeStateMixin {
  late final HttpClient httpClient = Globals.httpClientOverride ?? HttpClient();
  List<Package>? package;
  PackageDetails? packageDetails;
  bool loaded = false;
  String? _translatedDescription;
  List<PackageReview> _reviews = [];
  String _reviewAverage = "";
  int _reviewCount = 0;
  bool _reviewsLoading = false;
  final ApiTranslationService _apiTranslationService = ApiTranslationService();
  final Map<String, String> _translatedDynamicValues = {};
  String _dynamicTranslationLanguage = 'en';

  @override
  void dispose() {
    AppLanguageController.instance.removeListener(_onLanguageChanged);
    super.dispose();
  }

  /// Descriptions are translated once per language and cached, so a language
  /// switch has to invalidate that cache and re-translate. Without this the
  /// page kept showing the previous language until it was refetched.
  void _onLanguageChanged() {
    if (!mounted || packageDetails == null) {
      return;
    }
    setState(() {
      _translatedDescription = null;
      _translatedDynamicValues.clear();
      _dynamicTranslationLanguage = AppLanguageController.instance.languageCode;
    });
    _translateDescription(packageDetails!.description);
    _translateItineraryDynamicValues();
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
    FAB_visibility = true;
    AppLanguageController.instance.addListener(_onLanguageChanged);
    () async {
      support_mobile = await fetchSettings("contact_us");
    }();
    () async {
      fetchPackage();
      fetchPackageDetails();
      fetchPackageReviews();
    }();
  }

  bool FAB_visibility = true;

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
          title: Text(
            AppLanguageController.instance
                .translateDerivedText(widget.package_name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          SafeArea(
            top: false,
            bottom: false,
            child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                color: Colors.white,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Globals.swatchColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _openReservation,
                    icon: const Icon(Icons.event_available_rounded),
                    label: Text(appLanguage.tr('reserve_now')),
                  ),
                ),
              ),
            ),
            buildClientBottomNavigationBar(
              context: context,
              activeIndex: 0,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _translatedDescription = null;
              _translatedDynamicValues.clear();
            });
            fetchPackageDetails();
            fetchPackage();
            fetchPackageReviews();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Container(
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  image: DecorationImage(
                      image: Image.asset("assets/images/bg.png").image,
                      repeat: ImageRepeat.repeat,
                      fit: BoxFit.none)),
              child: Column(
                children: [
                  DashboardHeader(),
                  // ElevatedButton(onPressed: () => _onActionSheetPress(context), child: Text("text")),
                  packageDetails != null ? PackagePanel() : Container(),
                  packageDetails != null ? Itinerary() : Container(),
                  Reviews(),
                  Packages(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openReservation() {
    if (packageDetails == null) return;
    Navigator.of(context)
        .push(MaterialPageRoute(
      builder: (context) => TourPackageReservation(
        packageid: packageDetails!.id,
        package_name: packageDetails!.package,
        profile_image: packageDetails!.images,
        rating: packageDetails!.rating,
      ),
    ))
        .then((value) {
      if (value == true && mounted) Navigator.of(context).pop(true);
    });
  }

  Widget DashboardHeader() {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: Globals.swatchColor,
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            bottom: 0,
            child: Opacity(
              opacity: 0.3,
              child: ClipRRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: widget.profile_image.isNotEmpty
                      ? Image.network(
                          "${Globals.server}${widget.profile_image[0]}",
                          fit: BoxFit.fitHeight,
                        )
                      : Image.asset(
                          "assets/images/wildlife.png",
                          fit: BoxFit.fitHeight,
                        ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 18,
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
        ],
      ),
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

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _itineraryStopTile(Destination stop) {
    final bool isArrival = stop.destination_type == "Arrival";
    final bool isDeparture = stop.destination_type == "Departure";
    final String stopTitle = isArrival
        ? "Arrival"
        : (isDeparture
            ? "Departure"
            : (stop.destination.isNotEmpty ? stop.destination : stop.itinerary));
    final String stopSubtitle = (isArrival || isDeparture)
        ? (stop.destination.isNotEmpty ? stop.destination : stop.itinerary)
        : stop.itinerary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: Globals.swatchColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              stop.travel_endtime.isNotEmpty
                  ? _translatedOrOriginal(stop.travel_endtime)
                  : AppLanguageController.instance.translateDerivedText("Plan"),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Globals.swatchColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _translatedOrOriginal(stopTitle),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _translatedOrOriginal(stopSubtitle),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What other tourists said about this package.
  ///
  /// The star rating on the package card is the mean of these; without them a
  /// prospective customer sees a number with nothing behind it.
  Widget Reviews() {
    final appLanguage = AppLanguageController.instance;

    if (_reviewsLoading && _reviews.isEmpty) {
      return _sectionCard(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Center(child: LoadingAnimation(20)),
        ),
      );
    }

    if (_reviews.isEmpty) {
      return _sectionCard(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(Icons.rate_review_outlined,
                  color: Colors.grey.shade500, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  appLanguage.translateDerivedText(
                      'no reviews yet. travellers can rate this package after their trip'),
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade700, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  appLanguage.translateDerivedText('traveller reviews'),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                if (_reviewAverage.isNotEmpty) ...[
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    _reviewAverage,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    "($_reviewCount)",
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            ..._reviews.map((review) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor:
                              Globals.swatchColor.withValues(alpha: 0.12),
                          child: Text(
                            review.reviewer.isNotEmpty
                                ? review.reviewer.substring(0, 1).toUpperCase()
                                : "?",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Globals.swatchColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            review.reviewer,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        for (final star in [1, 2, 3, 4, 5])
                          Icon(
                            star <= review.rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber,
                            size: 14,
                          ),
                      ],
                    ),
                    if (review.feedback.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        // Free text from another traveller, so it needs the
                        // translation API rather than the phrase map.
                        _translatedOrOriginal(review.feedback),
                        style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade800,
                            height: 1.45),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      review.reviewedAt,
                      style: TextStyle(
                          fontSize: 10.5, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> fetchPackageReviews() async {
    applyState(() {
      _reviewsLoading = true;
    });

    final param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "load_package_reviews",
          "imei": Globals.deviceid,
          "packageid": widget.packageid,
        });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};

    try {
      final response = await httpClient.postPage(
          Globals.server + "get_tourism.php", param, headers);
      if (response.isEmpty) {
        applyState(() {
          _reviewsLoading = false;
        });
        return;
      }
      final decoded = json.decode(response);
      if (decoded["status"] != "Ok") {
        applyState(() {
          _reviewsLoading = false;
        });
        return;
      }

      final rows = List.from(decoded["data"] ?? []);
      final summary = decoded["summary"];
      applyState(() {
        _reviews =
            rows.map((e) => PackageReview.fromArray(List.from(e))).toList();
        _reviewCount =
            int.tryParse("${summary?["count"] ?? rows.length}") ?? rows.length;
        _reviewAverage = "${summary?["average"] ?? ""}";
        _reviewsLoading = false;
      });
    } catch (_) {
      applyState(() {
        _reviewsLoading = false;
      });
    }
  }

  Widget PackagePanel() {
    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAF6),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: Globals.swatchColor.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Globals.swatchColor.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.emoji_nature_rounded,
                            color: Globals.swatchColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance
                                  .translateDerivedText('trip overview'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppLanguageController.instance
                                  .translateDerivedText('about this package'),
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ReadMoreText(
                              _translatedDescription ??
                                  packageDetails!.description,
                              trimMode: TrimMode.Line,
                              trimLines: 5,
                              colorClickableText: Globals.swatchColor,
                              trimCollapsedText: AppLanguageController.instance
                                  .translateDerivedText('read more'),
                              trimExpandedText: AppLanguageController.instance
                                  .translateDerivedText('show less'),
                              style: TextStyle(
                                color: Colors.grey.shade800,
                                fontSize: 13.5,
                                height: 1.55,
                              ),
                              moreStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Globals.swatchColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill("Kenya", Globals.swatchColor),
                      _pill(
                          "${packageDetails!.days} ${AppLanguageController.instance.translateDerivedText('days')}",
                          Colors.teal),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (packageDetails!.images.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${AppLanguageController.instance.translateDerivedText('photos')} (${packageDetails!.images.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Swipe to view',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade600),
                            ),
                            Icon(Icons.arrow_forward_rounded,
                                size: 16, color: Colors.grey.shade600),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 96,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: packageDetails!.images.length > 4
                                ? 4
                                : packageDetails!.images.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final image = packageDetails!.images[index];
                              final isLast = index == 3 &&
                                  packageDetails!.images.length > 4;
                              return SizedBox(
                                width: 110,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    final multiImageProvider =
                                        MultiImageProvider(
                                      packageDetails!.images
                                          .map((img) => NetworkImage(
                                              "${Globals.server}$img"))
                                          .toList(),
                                      initialIndex: index,
                                    );
                                    showImageViewerPager(
                                      context,
                                      multiImageProvider,
                                    );
                                  },
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Card(
                                        elevation: 2,
                                        shadowColor: Colors.black12,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Image.network(
                                          "${Globals.server}$image",
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Container(
                                        alignment: Alignment.bottomLeft,
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black
                                                  .withValues(alpha: 0.28),
                                            ],
                                          ),
                                        ),
                                        child: Text(
                                          AppLanguageController.instance
                                              .translateDerivedText('view'),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (isLast)
                                        Container(
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.35),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          child: Text(
                                            "+${packageDetails!.images.length - 4}",
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 22,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _sectionTitle(
              AppLanguageController.instance
                  .translateDerivedText('sites & attraction'),
              subtitle: AppLanguageController.instance.translateDerivedText(
                  'tap an attraction to view details, map, and photos'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: packageDetails!.destinations
                  .where((j) =>
                      j.destination_type == "Site" && j.destination != "")
                  .map((e) {
                int index = packageDetails!.destinations
                    .where((j) =>
                        j.destination_type == "Site" && j.destination != "")
                    .toList()
                    .indexOf(e);
                return Column(
                  children: [
                    SizedBox(
                      height: 80,
                      child: Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.all(Radius.circular(12))),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: Globals.swatchColor2, width: 0.1),
                                borderRadius:
                                    BorderRadius.all(Radius.circular(12)),
                                color: Colors.grey.shade300,
                              ),
                              padding: EdgeInsets.all(2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 5,
                                  ),
                                  Container(
                                    margin: EdgeInsets.all(1),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius:
                                          BorderRadius.all(Radius.circular(2)),
                                    ),
                                    child: ClipRRect(
                                        borderRadius: BorderRadius.all(
                                            Radius.circular(2)),
                                        child: e.images.length > 0
                                            ? FadeInImage.assetNetwork(
                                                image: Globals.server +
                                                    "" +
                                                    e.images[0],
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
                                                width: 50,
                                              )
                                            : Image.asset(
                                                "assets/images/acc_avator.png",
                                                height: 50,
                                                width: 50,
                                              )),
                                  ),
                                  SizedBox(
                                    width: 10,
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "${e.destination}",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          "${e.destination_activities.length} ${AppLanguageController.instance.translateDerivedText('activities')}",
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  )
                                ],
                              ),
                            ),
                            Positioned.fill(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  splashColor:
                                      Globals.swatchColor.withOpacity(0.4),
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(12)),
                                  onTap: () {
                                    showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        enableDrag: true,
                                        backgroundColor: Globals.swatchColor2,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadiusDirectional.only(
                                            topEnd: Radius.circular(25),
                                            topStart: Radius.circular(25),
                                          ),
                                        ),
                                        builder: (BuildContext context) =>
                                            StatefulBuilder(builder: (BuildContext
                                                    context,
                                                StateSetter
                                                    setState /*You can rename this!*/) {
                                              return Container(
                                                padding:
                                                    EdgeInsets.only(top: 3),
                                                decoration: BoxDecoration(
                                                    color: Globals.swatchColor,
                                                    borderRadius:
                                                        BorderRadius.only(
                                                      topLeft:
                                                          Radius.circular(25),
                                                      topRight:
                                                          Radius.circular(25),
                                                    )),
                                                height: MediaQuery.of(context)
                                                        .size
                                                        .height -
                                                    200,
                                                child: Container(
                                                  width: MediaQuery.of(context)
                                                      .size
                                                      .width,
                                                  decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius:
                                                          BorderRadius.only(
                                                        topLeft:
                                                            Radius.circular(25),
                                                        topRight:
                                                            Radius.circular(25),
                                                      )),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: <Widget>[
                                                      Container(
                                                        height: 88,
                                                        width: double.infinity,
                                                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                                                        decoration: BoxDecoration(
                                                          color: Globals.swatchColor,
                                                          borderRadius: const BorderRadius.only(
                                                            topLeft: Radius.circular(25),
                                                            topRight: Radius.circular(25),
                                                          ),
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Center(
                                                              child: Container(
                                                                width: 36,
                                                                height: 4,
                                                                decoration: BoxDecoration(
                                                                  color: Colors.white.withValues(alpha: 0.65),
                                                                  borderRadius: BorderRadius.circular(99),
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(height: 12),
                                                            Row(
                                                              children: const [
                                                                Icon(Icons.explore_rounded, color: Colors.white),
                                                                SizedBox(width: 10),
                                                                Text(
                                                                  'Destination details',
                                                                  style: TextStyle(
                                                                    color: Colors.white,
                                                                    fontSize: 18,
                                                                    fontWeight: FontWeight.w700,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: Container(
                                                            margin:
                                                                EdgeInsets.all(
                                                                    20),
                                                            child:
                                                                SingleChildScrollView(
                                                              child: Column(
                                                                crossAxisAlignment:
                                                                    CrossAxisAlignment
                                                                        .start,
                                                                children: [
                                                                  Text(
                                                                      "${e.destination}",
                                                                      style: TextStyle(
                                                                          fontWeight: FontWeight
                                                                              .bold,
                                                                          fontSize:
                                                                              20)),
                                                                  Text(
                                                                      _translatedOrOriginal(e
                                                                          .site_details!
                                                                          .site_type),
                                                                      style: TextStyle(
                                                                          fontStyle: FontStyle
                                                                              .italic,
                                                                          color:
                                                                              Colors.grey)),
                                                                  SizedBox(
                                                                    height: 10,
                                                                  ),
                                                                  Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment
                                                                            .start,
                                                                    children: [
                                                                      ClipRRect(
                                                                        borderRadius: BorderRadius.circular(16),
                                                                        child: SizedBox(
                                                                          height: 190,
                                                                          child: FlutterMap(
                                                                          options: MapOptions(
                                                                              initialCenter: e.site_details!.latlng!,
                                                                              initialCameraFit: CameraFit.coordinates(coordinates: e.site_details!.geofence!)),
                                                                          children: [
                                                                            TileLayer(
                                                                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                                                              userAgentPackageName: 'com.laquetesafaris.safarisapp',
                                                                            ),
                                                                            PolygonLayer(polygons: [
                                                                              Polygon(points: e.site_details!.geofence!, isFilled: true, color: Color(0x55FF0000))
                                                                            ])
                                                                          ],
                                                                          ),
                                                                        ),
                                                                      ),
                                                                      SizedBox(
                                                                        height:
                                                                            10,
                                                                      ),
                                                                      Container(
                                                                        width: double.infinity,
                                                                        padding: const EdgeInsets.all(12),
                                                                        decoration: BoxDecoration(
                                                                          color: Globals.swatchColor.withValues(alpha: 0.08),
                                                                          borderRadius: BorderRadius.circular(14),
                                                                        ),
                                                                        child: Row(
                                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                                          children: [
                                                                            Icon(Icons.auto_awesome_rounded, size: 18, color: Globals.swatchColor),
                                                                            const SizedBox(width: 8),
                                                                            Expanded(
                                                                              child: Text(
                                                                                "${AppLanguageController.instance.translateDerivedText('activities to enjoy')}: ${e.destination_activities.map((i) => _translatedOrOriginal(i.name)).toList().join(", ")}",
                                                                                style: TextStyle(
                                                                                  fontWeight: FontWeight.w600,
                                                                                  color: Globals.swatchColor,
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                      SizedBox(
                                                                        height:
                                                                            10,
                                                                      ),
                                                                      Text(
                                                                          AppLanguageController.instance.translateDerivedText(
                                                                              'details'),
                                                                          style: TextStyle(
                                                                              fontWeight: FontWeight.bold,
                                                                              fontSize: 15)),
                                                                      Container(
                                                                        width: double
                                                                            .infinity,
                                                                        margin: const EdgeInsets
                                                                            .only(
                                                                            top:
                                                                                8),
                                                                        padding: const EdgeInsets
                                                                            .all(
                                                                            14),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color: Colors
                                                                              .grey
                                                                              .shade50,
                                                                          borderRadius:
                                                                              BorderRadius.circular(14),
                                                                          border:
                                                                              Border.all(color: Colors.grey.shade200),
                                                                        ),
                                                                        child:
                                                                            ReadMoreText(
                                                                          _translatedOrOriginal(e
                                                                              .site_details!
                                                                              .details),
                                                                          style:
                                                                              TextStyle(
                                                                            fontSize:
                                                                                14.5,
                                                                            height:
                                                                                1.6,
                                                                            color:
                                                                                Colors.grey.shade800,
                                                                          ),
                                                                          trimMode:
                                                                              TrimMode.Line,
                                                                          trimLines:
                                                                              3,
                                                                          colorClickableText:
                                                                              Globals.swatchColor,
                                                                          trimCollapsedText: AppLanguageController
                                                                              .instance
                                                                              .translateDerivedText('read more'),
                                                                          trimExpandedText: AppLanguageController
                                                                              .instance
                                                                              .translateDerivedText('show less'),
                                                                          moreStyle:
                                                                              TextStyle(
                                                                            fontSize:
                                                                                13,
                                                                            fontWeight:
                                                                                FontWeight.bold,
                                                                            color:
                                                                                Globals.swatchColor,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                      SizedBox(
                                                                        height:
                                                                            80,
                                                                        child:
                                                                            Row(
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.center,
                                                                          children: e.images.isNotEmpty
                                                                              ? e.images.where((i) => e.images.indexOf(i) < 4).toList().map((i) {
                                                                                  int x = e.images.indexOf(i);
                                                                                  return SizedBox(
                                                                                    height: 60,
                                                                                    child: Stack(
                                                                                      children: [
                                                                                        Card(
                                                                                          elevation: 5,
                                                                                          child: ClipRRect(
                                                                                            borderRadius: const BorderRadius.all(Radius.circular(12)),
                                                                                            child: Container(
                                                                                              padding: EdgeInsets.all(1),
                                                                                              decoration: BoxDecoration(
                                                                                                color: Colors.white,
                                                                                              ),
                                                                                              child: ClipRRect(
                                                                                                borderRadius: const BorderRadius.all(Radius.circular(12)),
                                                                                                child: Stack(
                                                                                                  children: [
                                                                                                    Row(
                                                                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                                                                      children: [
                                                                                                        Container(
                                                                                                          height: 60,
                                                                                                          width: 80,
                                                                                                          child: ClipRRect(
                                                                                                            child: FittedBox(
                                                                                                              fit: BoxFit.cover,
                                                                                                              child: Image.network(
                                                                                                                "${Globals.server}${i}",
                                                                                                              ),
                                                                                                            ),
                                                                                                          ),
                                                                                                        ),
                                                                                                      ],
                                                                                                    ),
                                                                                                    x == 3
                                                                                                        ? Positioned(
                                                                                                            top: 0,
                                                                                                            left: 0,
                                                                                                            bottom: 0,
                                                                                                            right: 0,
                                                                                                            child: Container(
                                                                                                                alignment: Alignment.center,
                                                                                                                color: Color(0x90AAAAAA),
                                                                                                                child: Text(
                                                                                                                  "+${e.images.length - 4}",
                                                                                                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 30),
                                                                                                                )),
                                                                                                          )
                                                                                                        : Container(),
                                                                                                    Positioned.fill(
                                                                                                        child: Material(
                                                                                                      color: Colors.transparent,
                                                                                                      child: InkWell(
                                                                                                        splashColor: Globals.swatchColor.withOpacity(0.4),
                                                                                                        onTap: () {
                                                                                                          MultiImageProvider multiImageProvider = MultiImageProvider([
                                                                                                            NetworkImage("${Globals.server}${i}")
                                                                                                          ]..addAll(e.images.where((i) => i != e).map((e) => NetworkImage("${Globals.server}${e}")).toList()));

                                                                                                          showImageViewerPager(
                                                                                                            context,
                                                                                                            multiImageProvider,
                                                                                                            onPageChanged: (page) {
                                                                                                              appLog("page changed to $page");
                                                                                                            },
                                                                                                            onViewerDismissed: (page) {
                                                                                                              appLog("dismissed while on page $page");
                                                                                                            },
                                                                                                          );
                                                                                                        },
                                                                                                      ),
                                                                                                    ))
                                                                                                  ],
                                                                                                ),
                                                                                              ),
                                                                                            ),
                                                                                          ),
                                                                                        ),
                                                                                      ],
                                                                                    ),
                                                                                  );
                                                                                }).toList()
                                                                              : [],
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                  SizedBox(
                                                                    height: 40,
                                                                  ),
                                                                ],
                                                              ),
                                                            )),
                                                      )
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }));
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    //index<packageDetails!.destinations.where((j) => j.destination_type=="Site" && j.destination!="").toList().length-1? Divider( height: 5,):Container()
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  final List<TextEditingController> txtAgeGroup = [];
  Widget obj_addpeople(BuildContext buildContext, Function setMyState) {
    var width = MediaQuery.of(context).size.width;
    txtAgeGroup.clear();
    if (Globals.residence == "resident") {
      residence = packageDetails!.charges!.resident;
    } else {
      residence = packageDetails!.charges!.nonresident;
    }
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
              alignment: Alignment.center,
              margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
              child: Column(
                  children: residence!.map((e) {
                int index = residence!.indexOf(e);
                txtAgeGroup.add(TextEditingController());
                txtAgeGroup[index].text = e.count;
                return Container(
                  padding: const EdgeInsets.all(2),
                  child: Row(
                    children: [
                      Container(
                        width: 100,
                        alignment: Alignment.centerRight,
                        child: Text(
                          "${e.agegroup}",
                          style: TextStyle(fontSize: 20),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: NumberTextField(
                          controller: txtAgeGroup[index],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList())),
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
                    onPressed: () async {
                      txtAgeGroup.forEach((i) {
                        int index = txtAgeGroup.indexOf(i);
                        if (i.text != "" && int.tryParse(i.text) != null) {
                          residence![index].count = i.text;
                        }
                      });
                      if (Globals.residence == "resident") {
                        packageDetails!.charges!.resident = residence!;
                      } else {
                        packageDetails!.charges!.nonresident = residence!;
                      }
                      Tourist.charges = packageDetails!.charges;
                      Navigator.of(buildContext).pop(false);
                    },
                    child: Globals.busy == false
                        ? Text(AppLanguageController.instance
                            .translateDerivedText('ok'))
                        : LoadingAnimation(20)),
              )
            ],
          )
        ],
      ),
    );
  }

  Widget Packages() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        package == null && loaded == true
            ? Container()
            : Container(
                margin: EdgeInsets.only(left: 20),
                child: Row(
                  children: [
                    Expanded(
                        child: Text(
                      AppLanguageController.instance
                          .translateDerivedText('explore more'),
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                    )),
                    TextButton(
                      onPressed: () => goHomePage(context, tabIndex: 0),
                      child: Text(AppLanguageController.instance
                          .translateDerivedText('see all')),
                    )
                  ],
                )),
        package == null && loaded == true
            ? Container()
            : SizedBox(
                height: 400,
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: package != null
                      ? Column(
                          children: [
                          Container(
                            child: SizedBox(
                              width: 10,
                            ),
                          )
                        ]
                            ..addAll(package!
                                .where((i) => i.id != widget.packageid)
                                .map((e) => Container(
                                      margin: EdgeInsets.all(5),
                                      child: SizedBox(
                                        height: 80,
                                        child: Card(
                                          elevation: 5,
                                          child: ClipRRect(
                                            borderRadius:
                                                const BorderRadius.all(
                                                    Radius.circular(12)),
                                            child: Container(
                                              padding: EdgeInsets.all(1),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    const BorderRadius.all(
                                                        Radius.circular(12)),
                                                child: Stack(
                                                  children: [
                                                    Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Container(
                                                          height: 80,
                                                          width: 100,
                                                          child: ClipRRect(
                                                            child: FittedBox(
                                                              fit: BoxFit.cover,
                                                              child: e.images
                                                                          .length >
                                                                      0
                                                                  ? Image
                                                                      .network(
                                                                      "${Globals.server}${e.images[0]}",
                                                                    )
                                                                  : Image.asset(
                                                                      "assets/images/pending_doc_due.png",
                                                                    ),
                                                            ),
                                                          ),
                                                        ),
                                                        SizedBox(
                                                          width: 10,
                                                        ),
                                                        Expanded(
                                                          child: Container(
                                                            margin:
                                                                EdgeInsets.all(
                                                                    5),
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  "${e.package}",
                                                                  style: TextStyle(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      fontSize:
                                                                          15,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis),
                                                                ),
                                                                Row(
                                                                  children: [
                                                                    Expanded(
                                                                      child:
                                                                          Column(
                                                                        crossAxisAlignment:
                                                                            CrossAxisAlignment.start,
                                                                        children: [
                                                                          Text(
                                                                              "${e.days} days tour",
                                                                              style: TextStyle(fontSize: 12)),
                                                                          Text(
                                                                              "${e.sites.length} Sites",
                                                                              style: TextStyle(fontSize: 12)),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                    SizedBox(
                                                                      width: 60,
                                                                      child: Row(
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.spaceEvenly,
                                                                          children: [
                                                                            e.rating == "1" || e.rating == "2" || e.rating == "3" || e.rating == "4" || e.rating == "5"
                                                                                ? Icon(
                                                                                    Icons.star,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  )
                                                                                : Icon(
                                                                                    Icons.star_border,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  ),
                                                                            e.rating == "2" || e.rating == "3" || e.rating == "4" || e.rating == "5"
                                                                                ? Icon(
                                                                                    Icons.star,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  )
                                                                                : Icon(
                                                                                    Icons.star_border,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  ),
                                                                            e.rating == "3" || e.rating == "4" || e.rating == "5"
                                                                                ? Icon(
                                                                                    Icons.star,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  )
                                                                                : Icon(
                                                                                    Icons.star_border,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  ),
                                                                            e.rating == "4" || e.rating == "5"
                                                                                ? Icon(
                                                                                    Icons.star,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  )
                                                                                : Icon(
                                                                                    Icons.star_border,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  ),
                                                                            e.rating == "5"
                                                                                ? Icon(
                                                                                    Icons.star,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  )
                                                                                : Icon(
                                                                                    Icons.star_border,
                                                                                    color: Colors.amber,
                                                                                    size: 12,
                                                                                  ),
                                                                          ]),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    Positioned.fill(
                                                        child: Material(
                                                      color: Colors.transparent,
                                                      child: InkWell(
                                                        splashColor: Globals
                                                            .swatchColor
                                                            .withOpacity(0.4),
                                                        onTap: () {
                                                          Navigator.of(context)
                                                              .pushReplacement(
                                                                  MaterialPageRoute(
                                                            builder:
                                                                (context) =>
                                                                    TourPackage(
                                                              packageid: e.id,
                                                              package_name:
                                                                  e.package,
                                                              profile_image:
                                                                  e.images,
                                                              rating: e.rating,
                                                            ),
                                                          ));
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
                                    ))
                                .toList())
                            ..add(Container(
                              child: SizedBox(
                                height: 40,
                              ),
                            )))
                      : Container(
                          child: Center(child: LoadingAnimation(20)),
                        ),
                ),
              ),
      ],
    );
  }

  var key = GlobalKey();
  Size? redboxSize;

  Widget Itinerary() {
    final days = List.generate(int.parse(packageDetails!.days), (i) => i + 1);
    final plannedDays = days
        .map((day) => MapEntry(
            day,
            packageDetails!.destinations
                .where((d) => d.day == "$day")
                .toList()))
        .where((entry) => entry.value.isNotEmpty)
        .toList();

    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              AppLanguageController.instance
                  .translateDerivedText('travel itinerary'),
              subtitle: AppLanguageController.instance.translateDerivedText(
                  'a clean day-by-day plan of the package'),
            ),
            const SizedBox(height: 14),
            ...plannedDays.map((entry) {
              final day = entry.key;
              final dayStops = entry.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCFCFA),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  initiallyExpanded: day == 1,
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor:
                        Globals.swatchColor.withValues(alpha: 0.10),
                    child: Text(
                      "$day",
                      style: TextStyle(
                        color: Globals.swatchColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  title: Text(
                    "${AppLanguageController.instance.translateDerivedText('day')} $day",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    _translatedOrOriginal(dayStops.first.day_description),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 12,
                    ),
                  ),
                  children: [
                    ...dayStops.map(_itineraryStopTile),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  List<AgeGroup>? residence;
  double grandtotal = 0;
  int nopeople = 0;

  Widget MyOrder() {
    if (Globals.residence == "resident") {
      residence = packageDetails!.charges!.resident;
    } else {
      residence = packageDetails!.charges!.nonresident;
    }
    grandtotal = 0;
    nopeople = 0;
    return Card(
      elevation: 5,
      child: Container(
        margin: EdgeInsets.all(0),
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.all(Radius.circular(12)),
            border: Border.all(color: Globals.swatchColor, width: 0.1)),
        child: Table(
            border: TableBorder.symmetric(
                //inside: BorderSide  (width: 1, color: Globals.swatchColor  ),
                //outside: BorderSide(width: 3, color: Globals.swatchColor)
                ),
            columnWidths: {
              0: FlexColumnWidth(),
              1: FixedColumnWidth(50),
              2: FixedColumnWidth(100),
            },
            children: () {
              List<TableRow> prows = [];
              prows.add(TableRow(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                          bottom: BorderSide(
                            color: Globals.swatchColor,
                            width: 2.0,
                          ),
                          top: BorderSide(
                            color: Globals.swatchColor,
                            width: 2.0,
                          ))),
                  children: [
                    Container(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.all(5),
                        child: Text(
                          AppLanguageController.instance
                              .translateDerivedText('age group')
                              .toUpperCase(),
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        )),
                    Container(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.all(5),
                        child: Text(
                          AppLanguageController.instance
                              .translateDerivedText('no'),
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        )),
                  ]..addAll(residence![0]
                      .costs
                      .where((e) => e.currency == Globals.currency)
                      .toList()
                      .map((i) => Container(
                          padding: EdgeInsets.all(5),
                          alignment: Alignment.centerRight,
                          child: Text(
                            "${i.currency}  ",
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          )))
                      .toList())));

              residence!.forEach((e) {
                int index = residence!.indexOf(e);
                prows.add(TableRow(
                    decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(
                          bottom: BorderSide(
                            color: Globals.swatchColor,
                            width: 1.0,
                          ),
                        )),
                    children: [
                      Container(
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.fromLTRB(20, 5, 5, 5),
                          child: Text(
                            '${e.agegroup}',
                            style: TextStyle(
                                color: Colors.black,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                          )),
                      Container(
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.fromLTRB(5, 5, 5, 5),
                          child: Text(
                            '${e.count}',
                            style: TextStyle(
                                color: Colors.black,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                          )),
                    ]..addAll(e.costs
                          .where((e) => e.currency == Globals.currency)
                          .toList()
                          .map((i) {
                        appLog("${i.amount}---${e.count}");
                        if (i.amount == "") {
                          i.amount = "0";
                        }
                        double total =
                            double.parse(i.amount) * double.parse(e.count);

                        grandtotal += total;
                        nopeople += int.parse(e.count);
                        setState(() {});
                        return Container(
                            padding: EdgeInsets.all(5),
                            alignment: Alignment.centerRight,
                            child: Text(
                              "${total}  ",
                              style: TextStyle(
                                fontSize: 12,
                              ),
                            ));
                      }).toList())));
              });
              prows.add(TableRow(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                          bottom: BorderSide(
                            color: Globals.swatchColor,
                            width: 2.0,
                          ),
                          top: BorderSide(
                            color: Globals.swatchColor,
                            width: 2.0,
                          ))),
                  children: [
                    Container(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.all(5),
                        child: Text(
                          AppLanguageController.instance
                              .translateDerivedText('total'),
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        )),
                    Container(
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.all(5),
                        child: Text(
                          '',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        )),
                  ]..addAll(residence![0]
                      .costs
                      .where((e) => e.currency == Globals.currency)
                      .toList()
                      .map((i) => Container(
                          padding: EdgeInsets.all(5),
                          alignment: Alignment.centerRight,
                          child: Text(
                            "${grandtotal}  ",
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          )))
                      .toList())));
              return prows;
            }()),
      ),
    );
  }

  Future<void> fetchPackage() async {
    setState(() {
      Globals.busy = true;
      loaded = false;
    });
    String param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "load_package",
          "imei": Globals.deviceid
        });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    String response = await httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if (response != "") {
      try {
        Map<String, dynamic> http_response = json.decode(response);
        if (http_response["status"] == "Ok") {
          applyState(() {
            package = List.from(http_response["data"])
                .map((e) => Package(
                      id: e[0],
                      package: e[1],
                      description: e[2],
                      days: e[3],
                      rating: e[4],
                      images: List.from(e[5]),
                      sites: e[6],
                      charges: e[7].length > 0
                          ? Charges(
                              resident: List.from(e[7]["resident"])
                                  .map((j) => AgeGroup(
                                      agegroup: j["age_group"],
                                      costs: List.from(j["charges"])
                                          .map((k) => Cost(
                                              currency: k["currency"],
                                              amount: k["amount"]))
                                          .toList()))
                                  .toList(),
                              nonresident: List.from(e[7]["nonresident"])
                                  .map((j) => AgeGroup(
                                      agegroup: j["age_group"],
                                      costs: List.from(j["charges"])
                                          .map((k) => Cost(
                                              currency: k["currency"],
                                              amount: k["amount"]))
                                          .toList()))
                                  .toList())
                          : null,
                    ))
                .toList();
          });
        } else {
          if (mounted) {
            showDialog(
              context: context,
              builder: (BuildContext context) {
                return AlertDialog(
                  title: Text(AppLanguageController.instance
                      .translateDerivedText("Error")),
                  content: Text("${http_response["statusMessage"]}"),
                  actions: <Widget>[
                    TextButton(
                      child: Text(AppLanguageController.instance
                          .translateDerivedText('Retry')),
                      onPressed: () {
                        Navigator.of(context).pop();
                        fetchPackage();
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
      } catch (e, st) {
        // A malformed row anywhere in the full package list must not leave
        // this screen loading forever with nothing on it - it only feeds the
        // "other packages" strip, so the details above can still show.
        appLog("fetchPackage: could not read the response - $e\n$st");
      }
    }
    applyState(() {
      Globals.busy = false;
      loaded = true;
    });
  }

  Future<void> _translateDescription(String description) async {
    final lang = AppLanguageController.instance.languageCode;
    if (lang == 'en' || description.trim().isEmpty) {
      if (mounted)
        setState(() {
          _translatedDescription = description;
        });
      return;
    }
    try {
      final translated = await _apiTranslationService.translate(
        text: description,
        sourceLanguage: 'en',
        targetLanguage: lang,
      );
      // A language switch while this was in flight supersedes it; applying a
      // late result would show the previous language's text.
      if (mounted && AppLanguageController.instance.languageCode == lang) {
        setState(() {
          _translatedDescription = translated;
        });
      }
    } catch (_) {
      if (mounted && AppLanguageController.instance.languageCode == lang) {
        setState(() {
          _translatedDescription = description;
        });
      }
    }
  }

  String _translatedOrOriginal(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return value;
    }
    // A curated phrase wins over machine output where one exists - the map
    // returns the input unchanged when it has no entry, which is how we tell
    // the two apart. Everything else falls back to the API translation, then
    // to the original text.
    final curated =
        AppLanguageController.instance.translateDerivedText(trimmed);
    if (curated != trimmed) {
      return curated;
    }
    return _translatedDynamicValues[trimmed] ?? trimmed;
  }

  bool _skipDynamicTranslation(String value) {
    return RegExp(r'^[\d\s:./-]+$').hasMatch(value.trim());
  }

  Future<void> _translateItineraryDynamicValues() async {
    if (packageDetails == null) return;
    final lang = AppLanguageController.instance.languageCode;
    if (lang == 'en') return;

    if (_dynamicTranslationLanguage != lang) {
      _translatedDynamicValues.clear();
      _dynamicTranslationLanguage = lang;
    }

    final uniqueValues = <String>{};
    void collect(String? value) {
      final trimmed = (value ?? "").trim();
      if (trimmed.isNotEmpty) {
        uniqueValues.add(trimmed);
      }
    }

    for (final stop in packageDetails!.destinations) {
      collect(stop.day_description);
      collect(stop.itinerary);
      collect(stop.destination);
      collect(stop.travel_endtime);

      // Site prose and activity names are free text from the database, so the
      // static phrase map can never match them - they have to go through the
      // translation API like the itinerary text above.
      collect(stop.site_details?.details);
      collect(stop.site_details?.name);
      collect(stop.site_details?.location);
      collect(stop.site_details?.site_type);
      for (final activity in stop.destination_activities) {
        collect(activity.name);
        collect(activity.details);
      }
    }

    final pending = uniqueValues
        .where((value) => !_translatedDynamicValues.containsKey(value))
        .where((value) => !_skipDynamicTranslation(value))
        .toList();
    if (pending.isEmpty) return;

    // One request per string, so a package with several stops adds up. Run
    // them in small batches rather than strictly one after another - serial
    // calls left the screen showing English for many seconds.
    final translated = <String, String>{};
    const batchSize = 6;
    for (var i = 0; i < pending.length; i += batchSize) {
      final batch = pending.skip(i).take(batchSize).toList();
      final results = await Future.wait(
        batch.map((value) async {
          try {
            return MapEntry(
              value,
              await _apiTranslationService.translate(
                text: value,
                sourceLanguage: 'en',
                targetLanguage: lang,
              ),
            );
          } catch (_) {
            return MapEntry(value, value);
          }
        }),
      );
      translated.addEntries(results);

      // Publish each batch as it lands so the page fills in progressively
      // instead of staying English until every string is back.
      if (!mounted) return;
      setState(() {
        _translatedDynamicValues.addAll(Map.fromEntries(results));
      });

      // A later language switch supersedes this run; drop its results.
      if (AppLanguageController.instance.languageCode != lang) return;
    }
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
      try {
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
                              images: List.from(e[4])))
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
          );
          if (Tourist.charges != null) {
            packageDetails!.charges = Tourist.charges;
            //Tourist.charges=null;
          }
        });
        _translateDescription(packageDetails!.description);
        _translateItineraryDynamicValues();
      } else {
        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text(AppLanguageController.instance
                    .translateDerivedText("Error")),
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
      } catch (e, st) {
        // A row this screen did not expect must not leave it loading
        // forever with nothing on it - it shows the retry dialog instead.
        appLog("fetchPackageDetails: could not read the response - $e\n$st");
        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text(AppLanguageController.instance
                    .translateDerivedText("Error")),
                content: Text(AppLanguageController.instance
                    .translateDerivedText(
                        "Could not load this package. Please try again.")),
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
  PackageDetails(
      {required this.id,
      required this.package,
      required this.description,
      required this.days,
      required this.rating,
      required this.images,
      required this.sites,
      required this.destinations,
      required this.charges});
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
  Charges({required this.resident, required this.nonresident});
}

class AgeGroup {
  String agegroup;
  String count = "0";
  List<Cost> costs;
  AgeGroup({required this.agegroup, required this.costs});
}

class Cost {
  String currency;
  String amount;
  Cost({required this.currency, required this.amount});
}
