
import 'dart:async';
import 'log.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';

import 'component/loading.dart';
import 'config.dart';
import 'component/motion_logo.dart';
import 'httpclient.dart';
import 'age_groups.dart';
import 'localization/app_language_controller.dart';
import 'login.dart';
import 'client/homepage_client.dart';
import 'client/operations_home_screen.dart';
import 'driver/driver_home_screen.dart';
String deviceid="";
String APP_VERSION="1.0.0";
String NEW_APP_VERSION="";
final txtAppCode = TextEditingController();
HttpClient httpClient=new HttpClient();
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLanguageController.instance.load();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) {
        return MaterialApp(
          /* Every surface now uses the whole display, tablets included.

             This used to letterbox the traveller screens into a 600dp column,
             because those screens size themselves off the *reported* width -
             my_profile used `width - 100`, a chat bubble `width * 0.78` - and
             on a tablet that produced a 900dp-wide dialog. Those sites are now
             bounded individually (see appBoundedWidth), so the cap has nothing
             left to protect and the app fills the screen it is given. */
          theme:ThemeData(
            primarySwatch: createMaterialColor( Globals.swatchColor),
          ),
          locale: AppLanguageController.instance.locale,
          supportedLocales: AppLanguageController.supportedLanguages
              .map((item) => Locale(item.localeCode))
              .toList(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: splash(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}

class splash extends StatefulWidget {
  @override

  SplashScreenState createState() => SplashScreenState();
}
class SplashScreenState extends State<splash> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Awaited: everything below identifies the client by this value, and the
    // version check and auto-login fire within milliseconds. Left unawaited,
    // those requests raced the plugin and went out with an empty imei.
    await Globals.getDeviceId();
    appLog(Globals.deviceid);

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    (() async {await getOption("currency" );await getOption("currencydetails" );})();

    await AppLanguageController.instance.load();
    /* The operator's age bands, fetched once on the way in. They decide which
       group a traveller's age puts them in, and the rate cards are priced
       against those groups - so the app asks rather than assuming. A failure
       here is not fatal: the manifest falls back to choosing a group by hand,
       which is what it always did. */
    await AgeGroups.load();
    if (!mounted) {
      return;
    }
    final hasSavedLanguage = await AppLanguageController.instance.hasSavedLanguage();
    if (!hasSavedLanguage) {
      await _showFirstTimeLanguagePicker();
    }

    if (!mounted) {
      return;
    }

    Globals.dbcon.open_db().then((value) async {
      //String accoung_type=await getSettings("account_type");
      await checkVersion().then((value) async {
       if(value==true){
         await profile_check_imei().then((value)
         async {
           if(value=="Ok"){
             String logged_in=await Globals.getSettings("logged_in");
             appLog("Logged in ${logged_in}");
             if(logged_in=="1") {
               await autoLogin();
             }
             if(Globals.loggedin==true) {
               Timer(Duration(milliseconds: 100), () {
                 if(Globals.client_type=="client" || Globals.client_type=="tourist"){
                   Navigator.of(context).pushReplacement(MaterialPageRoute(
                     builder: (context) => ClientHomePage(),));
                 }else if(Globals.client_type=="driver" || Globals.client_type=="guide" || Globals.client_type=="host"){
                     Navigator.of(context).pushReplacement(MaterialPageRoute(
                       builder: (context) => DriverHomeScreen(role: Globals.client_type),));
                 }else{
                   Navigator.of(context).pushReplacement(MaterialPageRoute(
                     builder: (context) => OperationsHomeScreen(role: Globals.client_type),));
                 }
               });
             }else{
               Timer(Duration(milliseconds: 100), () =>
                 Navigator.of(context).pushReplacement(MaterialPageRoute(
                   builder: (context) => Login(loginopt: false),)));
             }
           }else{
             Timer(Duration(milliseconds: 100), () => Navigator.of(context).pushReplacement(MaterialPageRoute( builder: (context) => Login(loginopt: false),)));

           }
         });
       }
      });
    });
    //Globals.dbcon.del_db();
  }

  Future<void> _showFirstTimeLanguagePicker() async {
    final controller = AppLanguageController.instance;
    String selectedCode = controller.defaultLanguageCodeForDevice();
    await controller.setLanguage(selectedCode);

    final selected = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
       return StatefulBuilder(
         builder: (context, setDialogState) {
           return Dialog(
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(20),
             ),
             child: Padding(
               padding: const EdgeInsets.all(20),
               child: Column(
                 mainAxisSize: MainAxisSize.min,
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   Text(
                     controller.tr('select_language'),
                     style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                   ),
                   const SizedBox(height: 8),
                   Text(
                     controller.tr('app_language_subtitle'),
                     style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                   ),
                   const SizedBox(height: 16),
                   Flexible(
                     child: ConstrainedBox(
                       constraints: const BoxConstraints(maxHeight: 360),
                       child: SingleChildScrollView(
                         child: Column(
                           children: AppLanguageController.supportedLanguages.map((item) {
                             final isSelected = selectedCode == item.code;
                             return ListTile(
                               contentPadding: EdgeInsets.zero,
                               leading: Container(
                                 width: 38,
                                 height: 38,
                                 decoration: BoxDecoration(
                                   color: isSelected ? Globals.swatchColor.withValues(alpha: 0.10) : Colors.grey.shade100,
                                   borderRadius: BorderRadius.circular(10),
                                 ),
                                 alignment: Alignment.center,
                                 child: Text(item.flag, style: const TextStyle(fontSize: 20)),
                               ),
                               title: Text(controller.languageLabel(item.code)),
                               trailing: isSelected
                                   ? Icon(Icons.check, color: Globals.swatchColor)
                                   : null,
                               onTap: () {
                                 setDialogState(() {
                                   selectedCode = item.code;
                                 });
                               },
                             );
                           }).toList(),
                         ),
                       ),
                     ),
                   ),
                   const SizedBox(height: 16),
                   SizedBox(
                     width: double.infinity,
                     child: ElevatedButton(
                       style: ElevatedButton.styleFrom(
                         backgroundColor: Globals.swatchColor,
                         foregroundColor: Colors.white,
                         shape: RoundedRectangleBorder(
                           borderRadius: BorderRadius.circular(12),
                         ),
                         padding: const EdgeInsets.symmetric(vertical: 14),
                       ),
                       onPressed: () async {
                         await controller.setLanguage(selectedCode);
                         if (Navigator.of(dialogContext).canPop()) {
                           Navigator.of(dialogContext).pop(selectedCode);
                         }
                       },
                       child: Text(controller.tr('continue')),
                     ),
                   ),
                 ],
               ),
             ),
           );
         },
       );
      },
    );

    if (selected != null && selected.isNotEmpty) {
      await controller.setLanguage(selected);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.light,
    ));
    // Only what the splash looks like changes here. _initializeApp and every
    // route it takes are untouched: the emblem plays while that work runs and
    // gets out of the way the moment it finishes.
    return Container(
      color: Globals.swatchColor,
      child: Column(
        children: [
          Expanded(
            child: Center(
                child:  Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MotionLogo(size: 260),
                    SizedBox(height: 24,),
                    LoadingAnimation(30)
                  ],
                )
            ),
          ),
          SizedBox(
            child: Image.asset( 'assets/images/samware_powered.png'),
            height: 100,
          ),
        ],
      ),
    );
  }

  Future <String> profile_check_imei() async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"profile_check_imei",
      "imei":Globals.deviceid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"profile_check_imei.php";
    appLog("$url --> $param");
    String response=await  httpClient.postPage(url, param,headers);
    appLog("Response --> $response");

    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        appLog("Has account");
        Globals.has_account = true;
        return "Ok";
      } else {
        Globals.has_account = false;
        return "Error";
      }
    }else{
      Globals.has_account = false;
      return "Error";
    }
  }
  Future<void> autoLogin() async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"profile_login",
      "imei":Globals.deviceid,
      "email": "",
      "password": "",
      "auto": "1",
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"profile_login.php";
    //print("$url --> $param");
    String response=await  httpClient.postPage(url, param,headers);
    appLog("Response --> $response");

    Map<String, dynamic> http_response = json.decode(response);
    if(http_response["status"] =="Ok") {
      if (http_response["statusCode"] =="1") {
        Globals.names=http_response["data"][0];
        Globals.email=http_response["data"][1];
        Globals.mobile=http_response["data"][2];
        Globals.client_type=http_response["data"][3];
        Globals.image=http_response["data"][7];
        Globals.qrcode=http_response["data"][8];
        if(Globals.currency==null) {
          Globals.currency = http_response["data"][9];
          Globals.currencydetails = http_response["data"][10];
          (() async {
            await saveOption("currency", Globals.currency!);
            await saveOption("currencydetails", Globals.currencydetails!);
          })();
        }
        Globals.residence=http_response["data"][11];
        Globals.country_of_residence=http_response["data"][12];
        Globals.loggedin=true;
      }
    }
  }
  Future<bool> checkVersion() async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"profile_login",
      "imei":Globals.deviceid,
      "APP_VERSION": APP_VERSION
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"app_version.php";
    appLog("$url --> $param");
    String response=await  httpClient.postPage(url, param,headers);
    appLog("Response --> $response");

    Map<String, dynamic> http_response = json.decode(response);
    if(http_response["status"] =="Ok") {

      return true;

    }else if(http_response["status"] =="Old_version"){
      String msg =http_response["data"][0];
      String days =http_response["data"][1];
      String close_app =http_response["data"][2];
      String app_store =http_response["data"][3];
      String NEW_APP_VERSION=http_response["data"][4];
      final MediaQueryData data = MediaQuery.of(context);
      showDialog(
        barrierDismissible: false,
        context: context,
        builder: (BuildContext diag_context) {
          return MediaQuery(
            data: data.copyWith(
                textScaleFactor: data.textScaleFactor> 1.0 ? 1.0 : data.textScaleFactor
            ),
            child: Center(
              child: Container(
                margin: EdgeInsets.fromLTRB(20, 0, 20, 0),
                padding: EdgeInsets.fromLTRB(0, 0, 0, 0),
                color:  Colors.white ,
                child: Wrap(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                            padding: EdgeInsets.fromLTRB(20, 20, 20,20),
                            color: Color(0xFF006600),
                            margin: EdgeInsets.fromLTRB(0, 0, 0, 20),
                            child: Center(child: Text("New update available", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 20, decoration: TextDecoration.none ),))),
                        Container(
                          margin: EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: Wrap(
                            children: [
                              Text(msg, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 15, decoration: TextDecoration.none )),
                            ],
                          ),),
                        Container(
                          margin: EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: Column(children: [
                            Row(children: [
                              Text("Current version : ", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 15, decoration: TextDecoration.none )),
                              Expanded(child: Container()),
                              Container( alignment: Alignment.centerRight,child: Text(APP_VERSION, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 15, decoration: TextDecoration.none ))),
                            ],),
                            Row(children: [
                              Text("New version : ", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 15, decoration: TextDecoration.none )),
                              Expanded(child: Container()),
                              Container( alignment: Alignment.centerRight, child: Text(NEW_APP_VERSION, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 15, decoration: TextDecoration.none ))),
                            ],),
                          ],),
                        ),
                        Container(
                          margin: EdgeInsets.fromLTRB(20, 20, 20, 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              ElevatedButton(child: Text('Update Instructions'),
                                onPressed: () async {
                                  //update system
                                  showDialog(
                                    context: context,
                                    builder: (BuildContext context) {
                                      return AlertDialog(
                                        title: Text("App Update"),
                                        content:  Text("Contact LaQuete system administrator for update"),
                                        actions: <Widget>[
                                          TextButton(child: Text('Ok'),
                                            onPressed: () {
                                              SystemNavigator.pop();
                                            },
                                          ),
                                        ],
                                      );
                                    },);
                                },
                              ),
                              Expanded(child: Container()),
                              OutlinedButton(child: Text(close_app=="1"?"Close":"Skip"),
                                onPressed: () async {
                                  if(close_app=="1"){
                                    SystemNavigator.pop();
                                  }else {
                                    Navigator.of(diag_context).pop();

                                    Timer(Duration(seconds: 5), () =>
                                        Navigator.pushReplacement(context,
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    Login(loginopt: false))));
                                  }
                                },
                              ),
                            ],),
                        )
                      ],),
                  ],
                ),
              ),
            ),


          );
        },);
      return false;
    }else{
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text("Internet connection error"),
            content:  Text("Check your internet connection"),
            actions: <Widget>[
              TextButton(child: Text('Ok'),
                onPressed: () {
                  SystemNavigator.pop();
                },
              ),
            ],
          );
        },);
      return false;
    }
  }
}
