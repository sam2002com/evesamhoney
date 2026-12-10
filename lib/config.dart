import 'dart:convert';
import 'log.dart';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'component/loading.dart';
import 'package:flutter/material.dart';
import 'db_helper.dart';
import 'httpclient.dart';
import 'package:uuid/uuid.dart';

HttpClient configHttpClient = HttpClient();
var format_amount = NumberFormat("###,###,###,###.##", "en_US");

class Device {
  static const String _storageKey = "device_id";

  final Uuid _uuid = const Uuid();

  Future<String> getId() async {
    final prefs = await SharedPreferences.getInstance();

    var deviceId = (prefs.getString(_storageKey) ?? "").trim();

    if (deviceId.isEmpty) {
      deviceId = _uuid.v4().toUpperCase();

      await prefs.setString(_storageKey, deviceId);
    }

    return deviceId;
  }
}

/// Widest the app's content is ever laid out. Past this the layout is
/// centred and letterboxed rather than stretched: this is a phone app, and
/// a tablet should show it phone-shaped rather than pulled apart.
/// The widest a single column of text or form fields is allowed to get.
///
/// Past roughly this, a line of text stops being comfortable to read and a
/// form starts looking like a spreadsheet - so screens fill a tablet, but
/// their reading column does not stretch with it.
const double kAppReadableWidth = 720.0;

/// A dialog or form body width that behaves on both a phone and a tablet.
///
/// These bodies were written as "screen width minus [inset]", which on a
/// tablet gives a 900dp-wide dialog. The subtraction still applies on a phone;
/// the cap is what stops it running away on a larger screen.
double appBoundedWidth(BuildContext context, double inset,
        {double cap = kAppReadableWidth}) =>
    min(MediaQuery.of(context).size.width - inset, cap);

/// List padding that keeps the content column readable on a wide screen.
///
/// The app fills the whole display, which is right for the screen but not for
/// a list: a card stretched across a tablet puts its title at one edge and its
/// date at the other. The extra width is given to the padding instead, so the
/// list still scrolls the full height and fills the page while the cards stay
/// the shape they were designed to be. Below the cap this adds nothing, so a
/// phone lays out exactly as before.
EdgeInsets appListPadding(BuildContext context,
    {double left = 0, double top = 0, double right = 0, double bottom = 0}) {
  final width = MediaQuery.of(context).size.width;
  final side =
      width > kAppReadableWidth ? (width - kAppReadableWidth) / 2 : 0.0;
  return EdgeInsets.fromLTRB(left + side, top, right + side, bottom);
}

class Globals {
  static DBHelper dbcon = DBHelper("evesamhoney.db");
  static String deviceid = "";
  static String htdocs = "evesamhoney/appi";
  static String htdocs_live = "evesamhoney/appi";
  static String http_proto = "http";
  static String https_proto = "https";

  /// Server host for the debug API. The default reaches the XAMPP on this PC from an Android emulator.
  /// On a real device pass the PC's LAN address: flutter run --dart-define=EHMS_HOST=192.168.x.x
  static String host_ip = const String.fromEnvironment('EHMS_HOST', defaultValue: '10.0.2.2');

  static String host_url = "supersoko.co.ke";
  //static String host_url="laquetesafaris.supersoko.co.ke";

  static bool useLiveServer = false;
  static String server = useLiveServer
      ? "$https_proto://$host_url/$htdocs_live/"
      : "$http_proto://$host_ip/$htdocs/";

  static String? currencydetails;
  static String? currency;
  static String id = "";
  static String names = "";
  static String email = "";
  static String mobile = "";
  static String image = "";
  static String client_type = "";
  static String idnumber = "";
  static String qrcode = "";
  static String residence = "";
  static String country_of_residence = "";
  static String terminal = "";
  static String? destination;
  static String route = "";
  static String routeid = "";
  static List<List<dynamic>> stops = [];
  static List<dynamic> vehicle_types = [];
  static String? vehicle_type;
  static String vehicleid = "";
  static String regno = "";
  static String myLatlng = "";
  static String rushhour = "";
  static String express = "0";
  static bool canpaycash = false;
  static bool loggedin = false;
  static bool has_account = false;
  static Color swatchColor = Color(0xFF6B4308);
  static Color swatchColor2 = Color(0xFFE0A42A);
  static String subscription_fee = "";
  static String daily_subscription_fee = "";
  static double exchange_rate = 1.0;
  static String swap_employeeid = "";
  static int? myPoints;
  static double? wallet;
  static String title = "Evesam Honey";
  static bool vehicle_moved = false;
  static SubcriptionLicense? subcriptionLicense;
  static HttpClient? httpClientOverride;

  static bool busy = false;
  static List<String> ke_counties = [
    "Mombasa",
    "Kwale",
    "Kilifi",
    "Tana River",
    "Lamu",
    "Taita-Taveta",
    "Garissa",
    "Wajir",
    "Mandera",
    "Marsabit",
    "Isiolo",
    "Meru",
    "Tharaka-Nithi",
    "Embu",
    "Kitui",
    "Machakos",
    "Makueni",
    "Nyandarua",
    "Nyeri",
    "Kirinyaga",
    "Muranga",
    "Kiambu",
    "Turkana",
    "West Pokot",
    "Samburu",
    "Trans-Nzoia",
    "Uasin Gishu",
    "Elgeyo-Marakwet",
    "Nandi",
    "Baringo",
    "Laikipia",
    "Nakuru",
    "Narok",
    "Kajiado",
    "Kericho",
    "Bomet",
    "Kakamega",
    "Vihiga",
    "Bungoma",
    "Busia",
    "Siaya",
    "Kisumu",
    "Homa Bay",
    "Migori",
    "Kisii",
    "Nyamira",
    "Nairobi"
  ];

  HttpClient httpClient = new HttpClient();

  /// Resolve the device identity before anything tries to use it.
  ///
  /// Must be awaited. `deviceid` is sent as `imei` on every API call and is
  /// how the backend identifies the client, so anything that runs before this
  /// completes goes out with an empty identity and comes back "Unknown client".
  static Future<void> getDeviceId() async {
    Globals.deviceid = await Device().getId();
    dbcon.open_db();
  }

  static Future<String> getSettings(String settings) async {
    String? value = await Globals.dbcon.fetchValue_query(
            "SELECT value FROM settings where settings='$settings' ",
            "value") ??
        "";
    return value;
  }

  /// True when [value] could be a phone number.
  ///
  /// The previous version crashed twice and passed junk once:
  ///   - `value!` threw on a null receiver rather than returning false;
  ///   - `"".substring(0, 1)` threw a RangeError, so clearing the field and
  ///     saving crashed the screen instead of showing a validation message;
  ///   - any short string beginning with "0" fell through to `return true`,
  ///     so "0712" was accepted as a valid number.
  ///
  /// Deliberately permissive about country. This validates the profile and
  /// sign-up contact number, and the app signs up inbound tourists, so a
  /// German or American number has to be accepted. E.164 caps a number at 15
  /// digits and 7 is the shortest plausible national number.
  ///
  /// The Kenyan-format rule belongs to the M-Pesa paying number, which is a
  /// separate field checked against mpesa_normalise_msisdn() on the server.
  static bool validateMobile(String? value) {
    final digits = (value ?? "").replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length >= 7 && digits.length <= 15;
  }

  Future<String> http_get_String(String url, String param) async {
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    final client = httpClientOverride ?? httpClient;
    String response = await client.postPage(url, param, headers);

    if (response != "") {
      //return response;
      if (response.indexOf("statusMessage\":\"Connection error") > 0) {
        return "";
      } else {
        return response;
      }
    } else {
      return "";
    }
  }

  BuildContext? progressDialogue = null;

  Future showProgressDialogue(BuildContext context, bool show) async {
    if (show == true) {
      progressDialogue = null;
      showDialog(
        context: context,
        barrierDismissible: false,
        useRootNavigator: false,
        builder: (BuildContext progressD) {
          progressDialogue = progressD;
          return Dialog(
            child: Container(
                height: 100,
                child: Center(
                  child: Wrap(
                    children: [
                      //CircularProgressIndicator(),
                      LoadingAnimation(30),
                    ],
                  ),
                )),
          );
        },
      );
    } else {
      if (progressDialogue != null) {
        if (progressDialogue!.mounted == true) {
          SchedulerBinding.instance.addPostFrameCallback((_) {
            if (progressDialogue != null) {
              Navigator.of(progressDialogue!).pop();
            }
          });
        }
      }
    }
  }

  show_delayedProgressDialogue(BuildContext context, bool show) {
    if (show == true) {
      progressDialogue = null;
      showDialog(
        context: context,
        barrierDismissible: false,
        useRootNavigator: false,
        builder: (BuildContext progressD) {
          progressDialogue = progressD;
          return Dialog(
            child: Container(
                height: 100,
                child: Center(
                  child: Wrap(
                    children: [
                      CircularProgressIndicator(),
                    ],
                  ),
                )),
          );
        },
      );
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        Navigator.pop(progressDialogue!);
      });
    }
  }
}

Future<String> fetchSettings(String settings) async {
  String strData = await Globals().http_get_String(
      Globals.server + "get_settings.php",
      "rid=" +
          json.encode({
            "HTTP_USER_AGENT": "ANDROID",
            "settings": settings,
            "act": "get_settings",
            "imei": Globals.deviceid,
          }));
  appLog(strData);
  return strData;
}

Future<String> fetchValue_query(String strTable, List<String> idColumn,
    List<String> strIdValue, String strField) async {
  appLog("Result is here");
  String result = await Globals().http_get_String(
      Globals.server + "fetchValue_query.php",
      "rid=" +
          json.encode({
            "HTTP_USER_AGENT": "ANDROID",
            "act": "fetchValue_query",
            "strTable": strTable,
            "idColumn": idColumn,
            "strIdValue": strIdValue,
            "strField": strField,
            "imei": Globals.deviceid,
          }));
  appLog("resultx---> $result");
  return result;
}

MaterialColor createMaterialColor(Color color) {
  List strengths = <double>[.05];
  final swatch = <int, Color>{};
  final int r = color.red, g = color.green, b = color.blue;

  for (int i = 1; i < 10; i++) {
    strengths.add(0.1 * i);
  }
  strengths.forEach((strength) {
    final double ds = 0.5 - strength;
    swatch[(strength * 1000).round()] = Color.fromRGBO(
      r + ((ds < 0 ? r : (255 - r)) * ds).round(),
      g + ((ds < 0 ? g : (255 - g)) * ds).round(),
      b + ((ds < 0 ? b : (255 - b)) * ds).round(),
      1,
    );
  });
  return MaterialColor(color.value, swatch);
}

String hexToString(String hex) {
  // initialize the ASCII code string as empty.
  if (hex != "") {
    var ascii = "";

    for (var i = 0; i < hex.length; i += 2) {
      var part = hex.substring(i, i + 2);
      var ch = String.fromCharCode(int.parse(part, radix: 16));

      ascii = ascii + ch;
    }
    return ascii;
  } else {
    return "";
  }
}

String stringToHex(String str) {
  // initialize the ASCII code string as empty.
  if (str != "") {
    var ascii = "";

    for (var i = 0; i < str.length; i++) {
      var part = str.substring(i, i + 1);
      int ch = part.codeUnitAt(0);
      ascii = ascii + ch.toRadixString(16).padLeft(2, '0');
    }
    return ascii;
  } else {
    return "";
  }
}

bool isNumeric(String s) {
  // `s` is non-nullable, so the old null check was dead and `parse(s) != null`
  // was always true; the result came entirely from the catch.
  return double.tryParse(s) != null;
}

double calculateDistanceM(lat1, lon1, lat2, lon2) {
  //in meters
  var p = 0.017453292519943295;
  var a = 0.5 -
      cos((lat2 - lat1) * p) / 2 +
      cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
  return (12742 * asin(sqrt(a))) * 1000;
}

Future<Null> saveOption(String param, String value) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  prefs.setString(param, value);
}

Future<String?> getOption(String param) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(param);
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

class SubcriptionLicense {
  String invoice_no;
  String issue_date;
  String expiry_date;
  String status;
  SubcriptionLicense(
      {required this.invoice_no,
      required this.issue_date,
      required this.expiry_date,
      required this.status});
}

Image IndexedImage(String assetimage, int imagescount, int index) {
  return Image.asset(
    assetimage,
    alignment: Alignment(-1.00 + ((2.00 / imagescount) * index), 0),
    fit: BoxFit.fitHeight,
    scale: 1.0,
  );
}
