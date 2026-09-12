import 'package:flutter/material.dart';
import 'homepage_client.dart';
import '../config.dart';
import '../localization/app_language_controller.dart';

BottomNavigationBar buildClientBottomNavigationBar({
  required BuildContext context,
  required int activeIndex,
}) {
  final appLanguage = AppLanguageController.instance;
  return BottomNavigationBar(
    type: BottomNavigationBarType.fixed,
    backgroundColor: Globals.swatchColor,
    unselectedItemColor: Colors.white70,
    selectedItemColor: Globals.swatchColor2,
    currentIndex: activeIndex,
    onTap: (index) {
      if (index == activeIndex) {
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => ClientHomePage(initialTab: index)),
        (route) => false,
      );
    },
    items: [
      BottomNavigationBarItem(
        icon: Icon(Icons.home),
        label: appLanguage.tr('home'),
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.bookmark),
        label: appLanguage.tr('my_bookings'),
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.person),
        label: appLanguage.tr('profile'),
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.settings),
        label: appLanguage.tr('settings'),
      ),
    ],
  );
}

void goHomePage(BuildContext context, {int tabIndex = 0}) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (context) => ClientHomePage(initialTab: tabIndex)),
    (route) => false,
  );
}

Widget buildReservationDetailsDashboardHeader({
  required String title,
  String? profileImagePath,
  /// Optional: screens that carry no emblem of their own pass nothing, and
  /// the banner is then just the photo and the title.
  String? iconImagePath,
  double? iconHeight,
}) {
  return Container(
    height: 200,
    decoration: BoxDecoration(color: Globals.swatchColor),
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
                child: (profileImagePath != null && profileImagePath.isNotEmpty)
                    ? Image.network(
                        "${Globals.server}$profileImagePath",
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
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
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
        if (iconImagePath != null && iconImagePath.isNotEmpty)
          Positioned(
            top: 80,
            right: 0,
            left: 20,
            child: ClipRRect(
              child: iconHeight == null
                  ? Image.asset(iconImagePath)
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Image.asset(iconImagePath, height: iconHeight),
                    ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            margin: EdgeInsets.only(left: 20, right: 20),
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 25,
                color: Globals.swatchColor,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
