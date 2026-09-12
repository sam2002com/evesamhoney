import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:LaQuete/config.dart';
import 'package:url_launcher/url_launcher.dart';

import '../guide/guide_itinerary_screen.dart';
import 'client_nav.dart';
import '../localization/app_language_controller.dart';

class OperationsHomeScreen extends StatefulWidget {
  final String role;

  OperationsHomeScreen({Key? key, required this.role}) : super(key: key);

  @override
  State<OperationsHomeScreen> createState() => _OperationsHomeScreenState();
}

class _OperationsHomeScreenState extends State<OperationsHomeScreen> {
  final TextEditingController bookingIdController = TextEditingController();

  @override
  void dispose() {
    bookingIdController.dispose();
    super.dispose();
  }

  Future<void> _openAdminPortal() async {
    final uri = Uri.parse("${Globals.server}booking_admin.php");
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted) {
      return;
    }
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLanguageController.instance.translateDerivedText("Unable to open admin portal"))),
      );
    }
  }

  void _openGuideBooking() {
    final bookingId = bookingIdController.text.trim();
    if (bookingId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLanguageController.instance.translateDerivedText("Enter a booking ID first"))),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => GuideItineraryScreen(bookingId: bookingId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role.toLowerCase();
    final isAdmin = role == 'director' || role == 'staff';
    final isGuide = role == 'guide' || role == 'driver';
    final appLanguage = AppLanguageController.instance;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.light,
        ),
        elevation: 0,
        foregroundColor: Colors.white,
        title: Text(appLanguage.translateDerivedText("Operations")),
        backgroundColor: Colors.transparent,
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
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildReservationDetailsDashboardHeader(title: appLanguage.translateDerivedText("Operations"),iconImagePath: "assets/images/my_bookings.png"),
              SizedBox(height: 10),
              Container(
                margin: EdgeInsets.only(left: 20, right: 20, bottom: 10),
                child: Text(appLanguage.translateDerivedText("Operations tools")),
              ),
              Card(
                margin: EdgeInsets.only(left: 20, right: 20, bottom: 20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appLanguage.translateDerivedText("Signed in as ${widget.role.toUpperCase()}"),
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 20),
                      TextField(
                        controller: bookingIdController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: appLanguage.translateDerivedText("Booking ID"),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _openGuideBooking,
                        icon: Icon(Icons.route),
                        label: Text(isGuide ? appLanguage.translateDerivedText("Open Guide Itinerary") : appLanguage.translateDerivedText("Open Booking")),
                      ),
                      if (isAdmin) ...[
                        SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _openAdminPortal,
                          icon: Icon(Icons.admin_panel_settings),
                          label: Text(appLanguage.translateDerivedText("Open Admin Portal")),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange),
                        ),
                      ],
                      SizedBox(height: 20),
                      Text(
                        isAdmin
                            ? appLanguage.translateDerivedText("Use the portal to confirm payment, update booking status, and upload tickets.")
                            : appLanguage.translateDerivedText("Use the booking ID to track destination progress in real time."),
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
