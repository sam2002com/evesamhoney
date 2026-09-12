import 'dart:convert';
import 'log.dart';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_onboarding_slider/flutter_onboarding_slider.dart';
import 'package:flutter_otp_text_field/flutter_otp_text_field.dart';
import 'package:flutter_pw_validator/flutter_pw_validator.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'sign_up.dart';
import 'component/loading.dart';
import 'config.dart';
import 'httpclient.dart';
import 'client/operations_home_screen.dart';
import 'client/homepage_client.dart';
import 'driver/driver_home_screen.dart';
import 'localization/language_picker.dart';
import 'localization/app_language_controller.dart';

int step=0;
bool terms=false;
int steps=0;
String otpCode="";
bool otpValid=false;
bool passwordValid=false;
bool btnClicked=false;

final txtUsername = TextEditingController();
final txtPassword = TextEditingController();
final txtConfirm = TextEditingController();
Globals globals=Globals();

bool passwordVisible=false;
int result=99;
bool con=false;
bool forcelogin=false;

HttpClient httpClient=new HttpClient();
void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      primarySwatch: createMaterialColor(Globals.swatchColor),
    ),
    home: Login(loginopt: false),
  ));
}

class Login extends StatelessWidget {

  Login({bool loginopt=false,Key? key}) {
    forcelogin=loginopt;
  }

  static const String _title = 'Login';

  @override
  Widget build(BuildContext context) {
    //Globals.dbcon.del_db();
    // Rebuilds the sign-in tree when the language changes. MyApp listens to
    // the same controller, but it sits above MaterialApp - rebuilding it does
    // not re-run the build of a route already pushed onto the Navigator, which
    // is how this screen is reached. Listening here is what makes the labels
    // change under the picker rather than on the next screen.
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) => Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      // Language belongs here, not only in settings: a traveller who does not
      // read English cannot reach settings, because settings sit behind this
      // screen.
      //
      // It used to be floated at the top right of the whole screen, which is
      // exactly where the onboarding slider draws Skip - and Login on the last
      // page - so the picker sat on top of them. Each branch of the screen now
      // places it where that branch has room: the nav bar's leading slot on the
      // intro, the free top-right corner on the sign-in form.
      body: MyStatefulWidget(),
    ),
    );
  }
}

class MyStatefulWidget extends StatefulWidget {
  const MyStatefulWidget({Key? key}) : super(key: key);

  @override
  State<MyStatefulWidget> createState() => _MyStatefulWidgetState();
}

class _MyStatefulWidgetState extends State<MyStatefulWidget> {
  final Color kDarkBlueColor = const Color(0xFF053149);
  final introKey = GlobalKey<IntroductionScreenState>();
  PageDecoration pageDecoration = PageDecoration(
    titleTextStyle: TextStyle(fontSize: 28.0, fontWeight: FontWeight.w700),
    bodyTextStyle: TextStyle(fontSize: 19.0),
    bodyPadding: EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 16.0),
    pageColor: Colors.white,
    imagePadding: EdgeInsets.zero,
  );

  @override
  void initState() {
    

    profile_check_imei();
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: Globals.swatchColor,
        systemNavigationBarIconBrightness: Brightness.light, // or Brightness.dark
      ),
    );
    txtUsername.text="";
    txtPassword.text="";
    passwordVisible=false;
    appLog("Here");
    btnClicked=false;
    (() async {await getOption("currency" );})();
  }



  @override
  Widget build(BuildContext context) {
    if (Globals.has_account==true || forcelogin==true) {
      return Stack(
      children: [
        // Anchored to both side edges rather than drawn at their intrinsic
        // 500px width, which left a bare strip down one side on anything wider
        // than the artwork. fitWidth keeps its proportions and lets the height
        // fall where it may.
        Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Image.asset(
              'assets/images/top_bg.png',
              fit: BoxFit.fitWidth,
            )
        ),
        Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Image.asset(
              'assets/images/bottom_bg.png',
              fit: BoxFit.fitWidth,
            )
        ),

        Container(
          margin: const EdgeInsets.all(20),
          child: Center(
            child: SingleChildScrollView (
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Image.asset( 'assets/images/splash_screen.png',height: 100,),
                    ],
                  ),
                  SizedBox(height: 20,),
                  Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        AppLanguageController.instance.translateDerivedText('Sign in'),
                        style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 30),
                      )),
                  Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        AppLanguageController.instance.translateDerivedText('Hi there! welcome to LaQuete Safaris'),
                      )),
                  Container(
                    padding: const EdgeInsets.all(10),
                    child: TextField(
                      controller: txtUsername,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: AppLanguageController.instance.translateDerivedText('Email'),
                      ),
                      onChanged: (value){setState(() {

                      });},
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(10),
                    child: TextField(
                      onSubmitted: (value){login();} ,
                      controller: txtPassword,
                      keyboardType: TextInputType.visiblePassword,
                      obscureText: !passwordVisible,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration:  InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: AppLanguageController.instance.translateDerivedText('Password'),
                        hintText: AppLanguageController.instance.translateDerivedText('Enter your password'),
                        // Here is key idea
                        suffixIcon: IconButton(
                          icon: Icon( passwordVisible==true ? Icons.visibility : Icons.visibility_off  ),
                          onPressed: () {
                            setState(() {
                              passwordVisible = !passwordVisible;
                            });
                          },
                        ),
                      ),
                      onChanged: (value){setState(() {

                      });},
                    ),
                  ),
                  Container(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: () {
                          steps=0;
                          otpCode="";
                          showDialog(
                            useSafeArea: true,
                            barrierDismissible: true,
                            context: context,
                            builder: (context) {
                              return AlertDialog(
                                insetPadding: EdgeInsets.zero,
                                title: Text(AppLanguageController.instance.translateDerivedText('Reset password')),
                                content: StatefulBuilder(
                                    builder: (context, setState) {
                                      return SingleChildScrollView(
                                          child: resetPassword(context, setState));
                                    }
                                ),
                              );
                            },);
                        },child: Text(AppLanguageController.instance.translateDerivedText('Forgot password?'), style: TextStyle(color: Colors.blue),),

                        ),

                      ],),
                  ),
                  Container(
                      padding:   EdgeInsets.fromLTRB(10, 0, 10, 0),
                      child: ElevatedButton(
                        child:   Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(AppLanguageController.instance.translateDerivedText('Log In')),
                            SizedBox(width: 10,),
                            btnClicked==true?LoadingAnimation(20) :Container(),
                          ],
                        ),
                        onPressed: txtPassword.text=="" || txtUsername.text==""?null:  () async {
                          setState(() {
                            btnClicked=true;
                          });

                          await login() ;
                          if(mounted) {
                            setState(() {
                              btnClicked = false;
                            });
                          }
                        },
                      )
                  ),
                  SizedBox(height: 20,),

                  Container(
                    padding: const EdgeInsets.fromLTRB(10,50,10,10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton(onPressed: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => SignUp(),));
                        },child: Text(AppLanguageController.instance.translateDerivedText('New User? Create Account'), style: TextStyle(color: Colors.blue),),

                        ),

                      ],),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Last child, so it draws over the artwork. Top right is free on this
        // branch - the logo sits top left and there is no Skip here.
        Positioned(
          top: 0,
          right: 12,
          child: SafeArea(
            child: LanguagePickerButton(foreground: Color(0xFF053149)),
          ),
        ),
      ],
    );
    }
    else if (busy==false) {
      return Container(
        margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
        child:
          OnBoardingSlider(
            finishButtonText: 'Register',
            centerBackground: false,
            controllerColor: kDarkBlueColor,
            totalPage: 5,
            speed: 1.8,
            headerBackgroundColor: Colors.white,
            pageBackgroundColor: Colors.white,


            onFinish: () {
              Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) =>   SignUp(),
                ),
              );
            },
            finishButtonStyle: FinishButtonStyle(
              backgroundColor: kDarkBlueColor,
            ),
            // The nav bar lays leading and trailing out for us, so the
            // picker and Skip/Login can no longer land on the same corner.
            leading: LanguagePickerButton(foreground: kDarkBlueColor),
            skipTextButton: Text(
              AppLanguageController.instance.translateDerivedText('Skip'),
              style: TextStyle(
                fontSize: 16,
                color: kDarkBlueColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: Text(
              AppLanguageController.instance.translateDerivedText('Login'),
              style: TextStyle(
                fontSize: 16,
                color: kDarkBlueColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailingFunction: () {
              Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) =>   Login(loginopt: true,),
                ),
              );
            },


            background: [
              Container(width: MediaQuery.of(context).size.width,  alignment: Alignment.center, child: Image.asset('assets/images/intro_bg.png', height: 380,)),
              Container(width: MediaQuery.of(context).size.width,  alignment: Alignment.center,child: Image.asset('assets/images/intro_bg1.png', height: 380,)),
              Container(width: MediaQuery.of(context).size.width,  alignment: Alignment.center,child: Image.asset('assets/images/intro_bg2.png', height: 380,)),
              Container(width: MediaQuery.of(context).size.width,  alignment: Alignment.center,child: Image.asset('assets/images/intro_bg3.png', height: 380,)),
              Container(width: MediaQuery.of(context).size.width,  alignment: Alignment.center,child: Image.asset('assets/images/intro_bg4.png', height: 380,)),
          ],
            pageBodies: [
            Container(
              alignment: Alignment.center,
              width: MediaQuery.of(context).size.width ,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(
                    height: 380,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Welcome to global La Quete Safaris'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Globals.swatchColor,
                      fontSize: 30.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                    SizedBox(
                    height: 10,
                  ),
                    Text(
                    AppLanguageController.instance.translateDerivedText('Your tour and travel companion'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              alignment: Alignment.center,
              width: MediaQuery.of(context).size.width,
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(
                    height: 380,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Your dream holiday is waiting'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Globals.swatchColor,
                      fontSize: 30.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                    SizedBox(
                    height: 10,
                  ),
                    Text(
                    AppLanguageController.instance.translateDerivedText('Explore the beauty of untamed African wilderness.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              alignment: Alignment.center,
              width: MediaQuery.of(context).size.width,
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(
                    height: 380,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Your dream holiday is waiting'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Globals.swatchColor,
                      fontSize: 30.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                    Text(
                    AppLanguageController.instance.translateDerivedText('Luxury accommodation and breathtaking views.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              alignment: Alignment.center,
              width: MediaQuery.of(context).size.width,
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(
                    height: 380,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Your dream holiday is waiting'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Globals.swatchColor,
                      fontSize: 30.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Seamless booking and personalized experiences.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              alignment: Alignment.center,
              width: MediaQuery.of(context).size.width,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(
                    height: 380,
                  ),
                  Text(
                    AppLanguageController.instance.translateDerivedText('Get started!'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Globals.swatchColor,
                      fontSize: 30.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                    Text(
                    AppLanguageController.instance.translateDerivedText('Join us for an unforgettable journey.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        )
        ,
      );
    }
    else{
      return Container(
        color: Colors.white,
        child: Column(
          children: [
            Expanded(
              child: Center(
                  child:  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        child: Image.asset( 'assets/images/splash_screen.png'),
                        height: 80,
                      ),
                      SizedBox(height: 20,),
                      LoadingAnimation(30)
                    ],
                  )
              ),
            ),
          ],
        ),
      );
    }
  }

  bool cpasswordVisible=false;
  bool busy=false;
  Widget resetPassword( BuildContext buildContext , Function setMyState){
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 60),
      child: steps==0? Container(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              child: TextField(
                controller: txtUsername,
                decoration: InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: AppLanguageController.instance.translateDerivedText('Email'),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: OutlinedButton(
                    child:   Text(AppLanguageController.instance.translateDerivedText('Cancel')),
                    onPressed: () {
                      Navigator.of(buildContext).pop();

                    },
                  ),
                ),
                SizedBox(width: 10,),
                Expanded(
                  child: ElevatedButton(
                    child:   Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(AppLanguageController.instance.translateDerivedText('Send OTP')),
                        otpCode!=""? SizedBox(width: 10,):Container(),
                        otpCode!=""? LoadingAnimation(20):Container(),
                      ],
                    ),
                    onPressed:otpCode!=""?null: () async {
                      if(txtUsername.text!="" ) {
                        setMyState(() {
                          otpCode=generateOTP();
                        });
                        bool otpSent=await sendOTP(otpCode,setMyState);
                          if(otpSent==false){
                            setMyState(() {
                              otpCode="";
                            });
                          }
                      }else
                      {
                        setMyState((){
                          otpCode="";
                        });
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance.translateDerivedText('Details error')),
                              content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct mobile number')),
                              actions: <Widget>[
                                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop ();
                                  },
                                ),
                              ],
                            );
                          },);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ): steps==1?
      Container(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              alignment: Alignment.center,
              child: Text(AppLanguageController.instance.translateDerivedText('Enter OTP Code'), style: TextStyle(fontWeight: FontWeight.bold),),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              child:  Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OtpTextField(
                    numberOfFields:4,
                    borderColor: Color(0xFF512DA8),
                    //set to true to show as box or false to show as dash
                    showFieldAsBox: true,
                    //runs when a code is typed in
                    onCodeChanged: (String code) {
                      //handle validation or checks here

                    },
                    //runs when every textfield is filled
                    onSubmit: (String verificationCode){
                      if(verificationCode==otpCode){
                        setMyState(() {
                          otpValid=true;
                        });
                      }else{
                        setMyState(() {
                          otpValid=false;
                        });
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance.translateDerivedText('Invalid OTP')),
                              content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct OTP code')),
                              actions: <Widget>[
                                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop ();
                                  },
                                ),
                              ],
                            );
                          },);
                      }
                    }, // end onSubmit
                  ),
                  Container(
                      width: 10,
                      child: otpValid!=null?otpValid==true?
                      Icon( Icons.check,color: Color(0xFF00AA00) ):
                      Icon( Icons.cancel_outlined,color: Color(0xFFFF0000) ):
                      Container()
                  ),
                ],
              ),

            )
            ,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: OutlinedButton(
                    child:   Text(AppLanguageController.instance.translateDerivedText('Previous')),
                    onPressed: () {
                      setMyState(() {
                        steps=0;
                        otpCode="";
                      });
                    },
                  ),
                ),
                SizedBox(width: 10,),
                Expanded(
                  child: ElevatedButton(
                    child:   Text(AppLanguageController.instance.translateDerivedText('Next')),
                    onPressed: () {
                      if(otpValid==true) {
                        setMyState(() {
                          steps=2;
                        });

                      }else
                      {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance.translateDerivedText('Invalid')),
                              content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct OTP')),
                              actions: <Widget>[
                                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop ();
                                  },
                                ),
                              ],
                            );
                          },);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      )
          :Column(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    TextField(
                      onChanged: (value){
                        setMyState(() {

                        });
                      },
                      controller: txtPassword,
                      keyboardType: TextInputType.visiblePassword,
                      obscureText: !passwordVisible,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration:  InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: AppLanguageController.instance.translateDerivedText('Password'),
                        hintText: AppLanguageController.instance.translateDerivedText('Enter your password'),
                        // Here is key idea
                        suffixIcon: IconButton(
                          icon: Icon( passwordVisible==true ? Icons.visibility : Icons.visibility_off  ),
                          onPressed: () {
                            setMyState(() {
                              passwordVisible = !passwordVisible;
                            });
                          },
                        ),
                      ),
                    ),
                    SizedBox(height: 5,),
                    new FlutterPwValidator(
                        controller: txtPassword,
                        minLength: 6,
                        //uppercaseCharCount: 2,
                        //numericCharCount: 3,
                        //specialCharCount: 1,
                        width: 400,
                        height: 30,
                        onSuccess: (){ setMyState(() {
                          passwordValid=true;
                        }); },
                        onFail: (){ setMyState(() {
                          passwordValid=false;
                        });}
                    )
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                child: Focus(
                  onFocusChange:(hasFocus) {
                    if (hasFocus==false) {
                      cpasswordVisible = false;
                    }
                  },
                  child: TextField(
                    onChanged: (value){
                      setMyState(() {

                      });
                    },
                    controller: txtConfirm,
                    keyboardType: TextInputType.visiblePassword,
                    obscureText: !cpasswordVisible,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration:  InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: AppLanguageController.instance.translateDerivedText('Password Confirmation'),
                      hintText: AppLanguageController.instance.translateDerivedText('Confirm password'),
                      // Here is key idea
                      suffixIcon: IconButton(
                        icon: Icon( cpasswordVisible==true ? Icons.visibility : Icons.visibility_off  ),
                        onPressed: () {
                          setMyState(() {
                            cpasswordVisible = !cpasswordVisible;
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      child:   Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.arrow_left_rounded),
                          Text(AppLanguageController.instance.translateDerivedText('Previous')),
                        ],
                      ),
                      onPressed:  () {
                        setMyState(() {
                          step =0;
                          otpCode="";
                        });
                      },
                    ),
                  ),
                  SizedBox(width: 10,),
                  Expanded(
                    child: ElevatedButton(
                      child:   Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(AppLanguageController.instance.translateDerivedText('Submit')),
                          SizedBox(width: 10,),
                          Globals.busy==false?Icon(Icons.send, size: 15,):LoadingAnimation(15)
                        ],
                      ),
                      onPressed: txtPassword.text=="" || txtConfirm.text=="" || passwordValid==false || Globals.busy==true  ?null: () async {

                        if(txtPassword.text==txtConfirm.text && txtPassword.text!="" && txtConfirm.text!="") {
                          setMyState((){
                            Globals.busy=true;
                          });

                            globals.showProgressDialogue(context, true);
                            String param = "rid=" + json.encode({
                              "HTTP_USER_AGENT": "ANDROID",
                              "act": "update_password",
                              "imei": Globals.deviceid,
                              "password": txtPassword.text,
                              "idnumber": txtUsername.text,
                            });
                            Map<String, String> headers = {
                              "Content-Type": "application/x-www-form-urlencoded"
                            };

                            await httpClient.postPage(
                                Globals.server + "profile_update.php",
                                param, headers).then((value) {
                              return value;
                            });
                            globals.showProgressDialogue(context, false);
                            Navigator.of(buildContext).pop();
                            setState(()   {
                            });
                        }else
                        {
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return AlertDialog(
                                title: Text(AppLanguageController.instance.translateDerivedText('Password error ')),
                                content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct Password and Confirmation')),
                                actions: <Widget>[
                                  ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                    onPressed: () {
                                      Navigator.of(context).pop ();
                                    },
                                  ),
                                ],
                              );
                            },);
                        }

                      },

                    ),
                  ),
                ],
              )
            ],
          ),
    );
  }

  Future<void> login() async {
    con = true;
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"profile_login",
      "imei":Globals.deviceid,
      "email": txtUsername.text,
      "password": txtPassword.text,
      "auto": "0",
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"profile_login.php";
    appLog("$url --> $param");
    String response=await  httpClient.postPage(url, param,headers);
    appLog("Response --> $response");

    Map<String, dynamic> http_response = json.decode(response);
    if(http_response["status"] =="Ok") {
      if (http_response["statusCode"] =="1") {
        //names,email,mobile,idnumber,'v'
        Globals.names=http_response["data"][0];
        Globals.email=http_response["data"][1];
        Globals.mobile=http_response["data"][2];
        Globals.client_type=http_response["data"][3];
        Globals.image=http_response["data"][7];
        Globals.qrcode=http_response["data"][8];
        //if(Globals.currency==null) {
          Globals.currency = http_response["data"][9];
          Globals.currencydetails = http_response["data"][10];
          (() async {
            await saveOption("currency", Globals.currency!);
            await saveOption("currencydetails", Globals.currencydetails!);
          })();
        //}
        Globals.residence=http_response["data"][11];
        Globals.country_of_residence=http_response["data"][12];
        Globals.loggedin=true;

        String logged_in=await Globals.dbcon.fetchValue_query( "SELECT value FROM settings where settings='logged_in' ", "value")??"";
        if(logged_in==""){
          Globals.dbcon.insertValue_query('INSERT INTO settings (id,settings, value) VALUES(NULL,\'logged_in\',  \'1\' )');
        }else if(logged_in!="1"){
          Globals.dbcon.updateRow_query("update settings set value=? where settings=\'logged_in\'", ["1"]);
        }
        String uname=await Globals.dbcon.fetchValue_query( "SELECT value FROM settings where settings='uname' ", "value")??"";
        if(uname==""){
          Globals.dbcon.insertValue_query('INSERT INTO settings (id,settings, value) VALUES(NULL,\'uname\',  \'${txtUsername.text}\' )');
        }else if(logged_in!="1"){
          Globals.dbcon.updateRow_query("update settings set value=? where settings=\'uname\'", ["${txtUsername.text}"]);
        }
        String passwd=await Globals.dbcon.fetchValue_query( "SELECT value FROM settings where settings='passwd' ", "value")??"";
        if(passwd==""){
          Globals.dbcon.insertValue_query('INSERT INTO settings (id,settings, value) VALUES(NULL,\'passwd\',  \'${txtPassword.text}\' )');
        }else if(logged_in!="1"){
          Globals.dbcon.updateRow_query("update settings set value=? where settings=\'passwd\'", ["${txtPassword.text}"]);
        }

        if(mounted) {
          setState(() {
            con = false;
            result = 1;
          });
        }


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



      }else {
        setState(() {
          con = false;
          result = 0;
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(AppLanguageController.instance.translateDerivedText('Login failed')),
              content:  Text("${http_response["statusMessage"]}"),
              actions: <Widget>[
                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },);
      }
    }else if(http_response["status"] =="Error") {
      setState(() {
        con = false;
        result = 0;
      });
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(AppLanguageController.instance.translateDerivedText('Login failed')),
            content:  Text("${http_response["statusMessage"]}"),
            actions: <Widget>[
              ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },);
    }else{
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(AppLanguageController.instance.translateDerivedText('Internet connection error')),
            content:  Text(AppLanguageController.instance.translateDerivedText('Check your internet connection')),
            actions: <Widget>[
              TextButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },);
      setState(() {
        con = false;
        result = 0;
      });
    }

  }
  Future <bool> sendOTP( String otpCode,Function setMyState ) async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"get_otp",
      "idnumber":txtUsername.text,
      "otp":"Your password reset OTP "+otpCode,
      "imei":Globals.deviceid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"otp.php";
    appLog("$url --> $param");
    String response=await  httpClient.postPage(url, param,headers);
    appLog("Response --> $response");
    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        setMyState(() {
          steps=1;
        });
        return true;
      }else{
        setMyState(() {
          otpCode="";
        });
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(AppLanguageController.instance.translateDerivedText('Error')),
              content:  Text(AppLanguageController.instance.translateDerivedText('Invalid email')),
              actions: <Widget>[
                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                  onPressed: () {
                    Navigator.of(context).pop ();
                  },
                ),
              ],
            );
          },);
        return false;
      }
    }else{
      return false;
    }
  }
  String generateOTP(){
    return "${Random().nextInt(9)}${Random().nextInt(9)}${Random().nextInt(9)}${Random().nextInt(9)}";
  }
  Future <void> profile_check_imei() async {
    setState(() {
      busy=true;
    });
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
      } else {
        Globals.has_account = false;
      }
    }else{
      Globals.has_account = false;
    }
    setState(() {
      busy=false;
    });

  }
}
