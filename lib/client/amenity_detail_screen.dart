import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../component/vehicle_seat_map.dart';
import '../config.dart';
import '../localization/app_language_controller.dart';
import '../localization/dynamic_translation_cache.dart';
import 'amenity_booking_screen.dart';
import 'amenity_list_screen.dart';
import 'client_nav.dart';

/// Everything known about one hotel, site or vehicle, on a page of its own.
///
/// The list used to answer a tap by expanding the card in place. That put the
/// whole decision - what this place is, what you can do there, what it looks
/// like - into a strip a few lines tall, pushed the rest of the list down the
/// screen, and let two cards be open at once so the thing being compared moved
/// while you compared it. The gallery suffered worst: the API sends every
/// photo and the card had room for one thumbnail, so the others were never
/// seen by anybody.
///
/// Laid out like the booking detail screen, because it is the same kind of
/// page and a traveller moves between the two: the banner header over the
/// tiled background, then white rounded section cards, each headed by a dot
/// and a title. A second visual language for the same job would only make the
/// app feel assembled from parts.
///
/// Kind-agnostic on purpose. Hotels, sites and vehicles differ in what their
/// fields are called, not in how they are shown, so the same page serves all
/// three and there is one layout to keep right instead of three.
class AmenityDetailScreen extends StatefulWidget {
  final AmenityItem item;
  final AmenityKind kind;
  final String? headerIconPath;

  const AmenityDetailScreen({
    Key? key,
    required this.item,
    required this.kind,
    this.headerIconPath,
  }) : super(key: key);

  @override
  State<AmenityDetailScreen> createState() => _AmenityDetailScreenState();
}

class _AmenityDetailScreenState extends State<AmenityDetailScreen> {
  final PageController _gallery = PageController();
  int _page = 0;

  /// The top bar retreats while the list is moving, the way it does on the
  /// booking screen and the amenity list, so the banner is not permanently
  /// half-covered.
  bool _showTopBar = true;

  @override
  void dispose() {
    _gallery.dispose();
    super.dispose();
  }

  /// Vehicles have branding where a hotel has a description. The list screen
  /// makes the same distinction; this keeps the two reading alike.
  String get _detailsLabel => widget.kind == AmenityKind.vehicles
      ? AppLanguageController.instance.tr('branding')
      : AppLanguageController.instance.tr('about');

  IconData get _subtitleIcon => widget.kind == AmenityKind.vehicles
      ? Icons.event_seat_outlined
      : Icons.place_outlined;

  // ---------------------------------------------------------------- chrome

  /// The same banner the booking screen and the amenity list use.
  ///
  /// The amenity's own first photo sits behind the title at the opacity the
  /// helper applies - which is what `profileImagePath` is for - so the header
  /// shows the actual place rather than the stock wildlife plate. It falls
  /// back to that plate when an amenity has no photos.
  Widget DashboardHeader() {
    final item = widget.item;
    return buildReservationDetailsDashboardHeader(
      title: DynamicTranslationCache.instance.get(item.name),
      profileImagePath: item.images.isNotEmpty ? item.images.first : null,
      iconImagePath: widget.headerIconPath,
      // Capped: headerIconPath is a homepage tile, drawn at its natural size
      // by default, which is far taller than the banner.
      iconHeight: widget.headerIconPath == null ? null : 54,
    );
  }

  /// Identical to the booking screen's section card - white, deeply rounded,
  /// hairline border, the same margins.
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

  /// The booking screen's section heading: a swatch dot, a heavy title, an
  /// optional grey line under it.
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
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _cardBody({required Widget child}) => Padding(
        padding: const EdgeInsets.all(14),
        child: child,
      );

  // ---------------------------------------------------------------- gallery

  Widget _placeholder(IconData icon) {
    return Container(
      color: Colors.grey.shade200,
      child: Center(child: Icon(icon, color: Colors.grey.shade500, size: 46)),
    );
  }

  /// The photos, all of them, swipeable. Sits inside its own section card so
  /// it carries the same rounded edge as everything else on the page.
  Widget _galleryView() {
    final images = widget.item.images;
    if (images.isEmpty) {
      return SizedBox(height: 200, child: _placeholder(Icons.image_not_supported_outlined));
    }
    return SizedBox(
      height: 220,
      child: Stack(
        children: [
          PageView.builder(
            controller: _gallery,
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => Image.network(
              "${Globals.server}${images[i]}",
              fit: BoxFit.cover,
              width: double.infinity,
              errorBuilder: (context, error, stack) =>
                  _placeholder(Icons.broken_image_outlined),
            ),
          ),
          // Only worth drawing when there is more than one photo to move
          // between - a single dot tells the reader nothing.
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          if (images.length > 1)
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "${_page + 1}/${images.length}",
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- pieces

  /// The identity card: name, where it is, what type it is. Mirrors the block
  /// the booking screen opens with - a tinted round icon, then the text.
  Widget _identityCard() {
    final item = widget.item;
    return _sectionCard(
      child: _cardBody(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Globals.swatchColor.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.kind == AmenityKind.vehicles
                    ? Icons.directions_car_rounded
                    : Icons.place_rounded,
                color: Globals.swatchColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DynamicTranslationCache.instance.get(item.name),
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(_subtitleIcon, size: 14, color: Colors.grey.shade700),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.subtitle,
                            style: TextStyle(
                                fontSize: 12.5, color: Colors.grey.shade700),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (item.type.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Globals.swatchColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.type,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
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

  Widget _body(String text) => Text(
        text,
        style: TextStyle(fontSize: 13, height: 1.45, color: Colors.grey.shade800),
      );

  /// Activities read as a list of things rather than a comma-run of words.
  Widget _tagWrap(List<String> tags) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: tags
          .map((t) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Globals.swatchColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: Globals.swatchColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  DynamicTranslationCache.instance.get(t),
                  style: TextStyle(fontSize: 12, color: Globals.swatchColor),
                ),
              ))
          .toList(),
    );
  }

  Future<void> _openWebsite(String raw) async {
    // Hotels type their website by hand, so most arrive without a scheme.
    final trimmed = raw.trim();
    final withScheme =
        trimmed.startsWith("http://") || trimmed.startsWith("https://")
            ? trimmed
            : "https://$trimmed";
    final uri = Uri.tryParse(withScheme);
    if (uri == null) return;
    // A device with no browser, or a malformed address, must not throw its way
    // out of a button press.
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final appLanguage = AppLanguageController.instance;
    final details = item.details.trim();
    final hasDetails = details.isNotEmpty && details.toLowerCase() != 'null';
    final website = item.website.trim();
    final hasWebsite = website.isNotEmpty && website.toLowerCase() != 'null';
    final hasAnything = hasDetails || item.tags.isNotEmpty || hasWebsite;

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
              title: Text(appLanguage.tr('details')),
              backgroundColor: Colors.transparent,
            )
          : null,
      body: Container(
        // The tiled ground the booking screen and the amenity list both stand
        // on. The page used to sit on flat grey, which read as a different app.
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          image: DecorationImage(
            image: Image.asset("assets/images/bg.png").image,
            repeat: ImageRepeat.repeat,
            fit: BoxFit.none,
          ),
        ),
        child: NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            final shouldShow = notification.direction == ScrollDirection.idle;
            if (shouldShow != _showTopBar) {
              setState(() {
                _showTopBar = shouldShow;
              });
            }
            return false;
          },
          child: ListView(
            padding: appListPadding(context),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              DashboardHeader(),
              const SizedBox(height: 10),
              _identityCard(),
              if (item.images.isNotEmpty)
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                        child: _sectionTitle(
                          appLanguage.tr('photos'),
                          subtitle: item.images.length > 1
                              ? "${item.images.length}"
                              : null,
                        ),
                      ),
                      _galleryView(),
                    ],
                  ),
                ),
              // The seat plan sits above the description: on a vehicle it is
              // the thing being chosen, and it was stored and never shown, so a
              // traveller booking a twenty-seater could not tell five rows of
              // four from a minibus with a gangway down one side.
              if (VehicleSeatMap.hasPlan(item.seating))
                _sectionCard(
                  child: _cardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(appLanguage.tr('seat_plan')),
                        const SizedBox(height: 14),
                        VehicleSeatMap(
                          plan: item.seating,
                          capacity: item.subtitle,
                          status: seatStatusOf(item.seatStatus),
                        ),
                      ],
                    ),
                  ),
                ),
              if (hasDetails)
                _sectionCard(
                  child: _cardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(_detailsLabel),
                        const SizedBox(height: 10),
                        _body(DynamicTranslationCache.instance.get(details)),
                      ],
                    ),
                  ),
                ),
              if (item.tags.isNotEmpty)
                _sectionCard(
                  child: _cardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(appLanguage.tr('activities')),
                        const SizedBox(height: 12),
                        _tagWrap(item.tags),
                      ],
                    ),
                  ),
                ),
              if (hasWebsite)
                _sectionCard(
                  child: _cardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(appLanguage.tr('website')),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: () => _openWebsite(website),
                          child: Row(
                            children: [
                              Icon(Icons.link, size: 16, color: Globals.swatchColor),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  website,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Globals.swatchColor,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!hasAnything)
                _sectionCard(
                  child: _cardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(appLanguage.tr('details')),
                        const SizedBox(height: 10),
                        _body(appLanguage.tr('no_further_details')),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      // Booking is the point of the page, so the button stays put rather than
      // waiting at the end of however much description a hotel has written.
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Globals.swatchColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: const Icon(Icons.event_available, size: 18),
              label: Text(appLanguage.tr('book')),
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => AmenityBookingScreen(
                    entityId: item.id,
                    entityName: item.name,
                    kind: widget.kind,
                    headerIconPath: widget.headerIconPath,
                    seating: item.seating,
                    seatStatus: item.seatStatus,
                  ),
                ));
              },
            ),
          ),
        ),
      ),
    );
  }
}
