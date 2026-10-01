import 'package:flutter/material.dart';

import '../config.dart';
import 'app_background.dart';
import 'compass_dial.dart';

/// The banner from the traveller homepage, as a header any page can wear.
///
/// Same construction as DashboardHeader() there — swatch ground, wildlife wash
/// at low opacity, and the curved lip that hands over to the page background so
/// the header and the content below read as one surface.
///
/// It carries the page title itself, which means the AppBar above it should be
/// transparent with `extendBodyBehindAppBar: true`. Two titles — one in the bar
/// and one in the banner — is the thing to avoid.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Sits at the right of the title row: an avatar, a count, a button.
  final Widget? trailing;

  /// Taller when the subtitle wraps, or when something big is trailing.
  final double height;

  const PageHeader({
    Key? key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.height = 180,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(color: Globals.swatchColor),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            // Pulled past the bottom so the wash is cut by the lip rather than
            // ending in a visible seam above it.
            bottom: -100,
            child: Opacity(
              opacity: 0.3,
              child: Image.asset("assets/images/wildlife.png",
                  fit: BoxFit.fitHeight),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 30,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.elliptical(40, 20),
                  topRight: Radius.elliptical(40, 20),
                ),
                color: AppBackground.ground,
                image: AppBackground.decoration.image,
                border: Border(
                    top: BorderSide(width: 5, color: Globals.swatchColor)),
              ),
            ),
          ),
          Positioned(
            // Clears the status bar and the transparent AppBar above it.
            top: 90,
            left: 0,
            right: 0,
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w600),
                        ),
                        if (subtitle != null && subtitle!.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              overflow: TextOverflow.fade,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The circular avatar used in the traveller banner, for pages that want it.
class PageHeaderAvatar extends StatelessWidget {
  const PageHeaderAvatar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const CompassDial(size: 88),
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
              side: BorderSide(color: Globals.swatchColor, width: 1.0),
            ),
            elevation: 2,
            child: SizedBox(
              height: 50,
              width: 50,
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(25)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(25)),
                  child: Globals.image != ""
                      ? FadeInImage.assetNetwork(
                          image: Globals.server + Globals.image,
                          fit: BoxFit.cover,
                          height: 50,
                          placeholder: "assets/images/acc_avator.png",
                          imageErrorBuilder: (_, __, ___) =>
                              Image.asset("assets/images/acc_avator.png"),
                        )
                      : Image.asset("assets/images/acc_avator.png",
                          fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
