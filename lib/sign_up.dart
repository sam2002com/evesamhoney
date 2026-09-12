
import 'dart:convert';
import 'log.dart';
import 'dart:io';
import 'dart:math';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:email_validator/email_validator.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_otp_text_field/flutter_otp_text_field.dart';
import 'package:flutter_pw_validator/flutter_pw_validator.dart';
import '../component/loading.dart';
import '../config.dart';
import '../httpclient.dart';
import 'login.dart';
import 'localization/app_language_controller.dart';

final txtUsername = TextEditingController();
final txtEmail = TextEditingController();
final txtPassword = TextEditingController();
final txtNames = TextEditingController();
final txtConfirm = TextEditingController();
final txtMobile = TextEditingController();

Globals globals=Globals();
int itemIndex=0;
int step=0;
bool terms=false;
int steps=0;
String otpCode="";
bool ?otpValid=false;
bool passwordValid=false;
bool btnClicked=false;
bool otpConfirmed=false;

FocusNode emailFocusNode=FocusNode();


bool passwordVisible=false;
bool cpasswordVisible=false;
int result=99;
bool con=false;
HttpClient httpClient=new HttpClient();


class SignUp extends StatefulWidget  {
  SignUp();
  @override
  _SignUpState createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> with TickerProviderStateMixin {

  @override
  void initState() {
    super.initState();
    passwordValid=false;
    txtPassword.text="";
    txtNames.text="";
    txtEmail.text="";
    txtMobile.text="";
    txtConfirm.text="";
    terms=false;
    con=false;
    passwordVisible=false;
    cpasswordVisible=false;
    otpConfirmed=false;

  }

  Color txtMobileColor=Colors.black;

  /// Rebuilds when the language changes. Without this the labels only change
  /// on the next screen, because this route is already on the Navigator by
  /// the time the picker fires.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) => _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text(AppLanguageController.instance.translateDerivedText('Create Account')),
          foregroundColor: Colors.white,
          backgroundColor: Globals.swatchColor,
        ),
        body:   Scrollbar(

          child: SingleChildScrollView(
            child: Container(
              margin: EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  Container(
                    padding:   EdgeInsets.all(10),
                    child: Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton2(
                              isExpanded: true,
                              hint: Row(
                                children: [
                                  Icon(
                                    Icons.list,
                                    size: 16,
                                    color: Colors.black,
                                  ),
                                  SizedBox(
                                    width: 4,
                                  ),
                                  Expanded(
                                    child: Text(
                                      AppLanguageController.instance.translateDerivedText('Select currency'),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              items: [
                                {
                                  "display": "US Dollars (USD)",
                                  "value": "USD",
                                },
                                {
                                  "display": "Kenya Shillings (KES)",
                                  "value": "KES",
                                },
                              ] .map((item) => DropdownMenuItem<String>(
                                value: item["value"].toString(),
                                child: Text(
                                  item["display"].toString(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )) .toList(),
                              value: Globals.currency,
                              onChanged: (value) {
                                setState(() {
                                  Globals.currency = value!;
                                  Globals.currencydetails=[
                                    {
                                      "display": "US Dollars (USD)",
                                      "value": "USD",
                                    },
                                    {
                                      "display": "Kenya Shillings (KES)",
                                      "value": "KES",
                                    },
                                  ].firstWhere((e) => e["value"]!.toString()==value!.toString())["display"].toString();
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
                                  color: Colors.white,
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
                                  color: Colors.white,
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
                      ],
                    ),
                  ),

                  Globals.currency!=null? Column(
                    children: [
                      Container(
                        padding:   EdgeInsets.all(10),
                        child: TextField(
                          controller: txtNames,
                          decoration:   InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: AppLanguageController.instance.translateDerivedText('Names'),
                          ),
                          onChanged: (value){
                            setState(() {

                            });
                          },
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(10),
                        child: TextField(
                          controller: txtMobile,
                          maxLength: 12 ,
                          keyboardType: TextInputType.phone,
                          decoration:   InputDecoration(
                              border: OutlineInputBorder(),
                              labelText: AppLanguageController.instance.translateDerivedText('Mobile '),
                              prefix:Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  txtMobile.text.length>3? txtMobile.text.substring(0, 3) ==  "254"? Image.asset("assets/images/kenya.png", height: 15, ):Container():Container(),
                                  txtMobile.text.length>3? txtMobile.text.substring(0, 3) ==  "254"? SizedBox(width: 10,):Container():Container(),
                                  txtMobile.text.length>3? txtMobile.text.substring(0, 1) !=  "0"?Text("+"):Container():Container(),
                                ],
                              )
                          ),
                          style: TextStyle(color: txtMobileColor),
                          onChanged: (value){
                            setState(() {
                              if(  (txtMobile.text.trim()!="" && txtMobile.text.length>=12) || (txtMobile.text.length ==10 && txtMobile.text.substring(0,1)=="0")  ) {
                                txtMobileColor=Colors.black;
                                if (txtMobile.text.substring(0, 3) !=  "254") {
                                  otpValid = true;
                                  otpConfirmed = true;
                                } else {
                                  otpValid = false;
                                  otpConfirmed = false;
                                }
                              }else{
                                txtMobileColor=Colors.red;
                              }
                            });
                          },
                        ),
                      ),
                      otpConfirmed==false?
                      ElevatedButton(onPressed: txtMobile.text=="" || txtNames.text==""  ?null: () {
                        steps=0;
                        otpCode="";
                        otpValid=null;
                        showDialog(
                          useSafeArea: true,
                          barrierDismissible: true,
                          context: context,
                          builder: (context) {
                            return AlertDialog(
                              insetPadding: EdgeInsets.zero,
                              title: Text(AppLanguageController.instance.translateDerivedText('Verify Mobile')),
                              content: StatefulBuilder(
                                  builder: (context, setState) {
                                    return SingleChildScrollView(
                                        child: verifyMobile(context, setState));
                                  }
                              ),
                            );
                          },);
                      },
                        child: Text(AppLanguageController.instance.translateDerivedText('Verify Mobile'),  ),
                      )
                          :Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            child: TextField(
                              controller: txtEmail,
                              focusNode: emailFocusNode,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(),
                                labelText: AppLanguageController.instance.translateDerivedText('Email'),
                              ),
                            ),
                          ),

                          Container(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                TextField(
                                  onSubmitted: (value){signUp();} ,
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
                                ),
                                SizedBox(height: 5,),
                                FlutterPwValidator(
                                  controller: txtPassword,
                                  minLength: 6,
                                  //uppercaseCharCount: 2,
                                  //numericCharCount: 3,
                                  //specialCharCount: 1,
                                  width: 400,
                                  height: 30,
                                  onSuccess: (){ setState(() {
                                    passwordValid=true;
                                  }); },
                                  onFail: (){ setState(() {
                                    passwordValid=false;
                                  });},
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
                                onSubmitted: (value){signUp();} ,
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
                                      setState(() {
                                        cpasswordVisible = !cpasswordVisible;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),

                          Container(
                            padding:   EdgeInsets.all(10),
                            child: CheckboxListTile(
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(AppLanguageController.instance.translateDerivedText('I agree to the Terms of Service and Privacy Policy.')) ,
                              value: terms , onChanged: (bool? value) {  setState(() {
                              terms = value!;
                            }); }, activeColor: Globals.swatchColor    ,
                            ),
                          ),

                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                    height: 50,
                                    padding:   EdgeInsets.fromLTRB(10, 0, 10, 0),
                                    child: ElevatedButton(
                                      child:  Globals.busy==false? Text(AppLanguageController.instance.translateDerivedText('Create')):LoadingAnimation(20),
                                      onPressed: passwordValid==false || Globals.busy==true  || txtNames.text==""?null: () {
                                        if(terms==true) {
                                          if(txtPassword.text==txtConfirm.text) {
                                            setState(() {
                                              txtEmail.text=txtEmail.text.trim();
                                            });
                                            if(EmailValidator.validate(txtEmail.text)==false && txtEmail.text!=""){
                                              showDialog(
                                                context: context,
                                                builder: (BuildContext context) {
                                                  return AlertDialog(
                                                    title: Text(AppLanguageController.instance.translateDerivedText('Invalid email')),
                                                    content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct email address')),
                                                    actions: <Widget>[
                                                      ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                                        onPressed: () {
                                                          Navigator.of(context).pop();
                                                          emailFocusNode.requestFocus();
                                                        },
                                                      ),
                                                    ],
                                                  );
                                                },);
                                            }
                                            else {
                                              if(Globals.validateMobile(txtMobile.text)==false){
                                                showDialog(
                                                  context: context,
                                                  builder: (BuildContext context) {
                                                    return AlertDialog(
                                                      title: Text(AppLanguageController.instance.translateDerivedText('Invalid mobile')),
                                                      content:  Text(AppLanguageController.instance.translateDerivedText('Please enter correct mobile number')),
                                                      actions: <Widget>[
                                                        ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                                          onPressed: () {
                                                            Navigator.of(context).pop();
                                                            emailFocusNode.requestFocus();
                                                          },
                                                        ),
                                                      ],
                                                    );
                                                  },);
                                              }else {
                                                signUp();
                                              }

                                            }
                                          }else{
                                            showDialog(
                                              context: context,
                                              builder: (BuildContext context) {
                                                return AlertDialog(
                                                  title: Text(AppLanguageController.instance.translateDerivedText('Password error')),
                                                  content:  Text(AppLanguageController.instance.translateDerivedText('Password and password confirmation did not match')),
                                                  actions: <Widget>[
                                                    TextButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                                      onPressed: () {
                                                        Navigator.of(context).pop ();
                                                      },
                                                    ),
                                                  ],
                                                );
                                              },);
                                          }
                                        }else{
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              return AlertDialog(
                                                title: Text(AppLanguageController.instance.translateDerivedText('Terms of Service')),
                                                content:  Text(AppLanguageController.instance.translateDerivedText('To create an account, you must agree to the terms of service and the privacy policy')),
                                                actions: <Widget>[
                                                  TextButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                                                    onPressed: () {
                                                      Navigator.of(context).pop ();
                                                    },
                                                  ),
                                                ],
                                              );
                                            },);
                                        }
                                      },
                                    )
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ):Container(),

                  Container(
                    padding: const EdgeInsets.fromLTRB(10,50,10,10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(child: Text(AppLanguageController.instance.translateDerivedText('Have an account?'),style: TextStyle(color:Color(0xFF999999),fontWeight: FontWeight.bold ),),),
                        Container(child: TextButton( child: Text(AppLanguageController.instance.translateDerivedText('Sign In'),style: TextStyle(color:Globals.swatchColor, fontWeight: FontWeight.bold ),) , onPressed: () {
                          Navigator.pushReplacement (context, MaterialPageRoute( builder:  (context) => Login(loginopt: true,) ) );
                        },),)
                      ],),
                  ),


                ],
              ),
            ),
          ),
        ),

    );
  }

  Widget verifyMobile( BuildContext buildContext , Function setMyState){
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
                controller: txtMobile,
                decoration: InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: AppLanguageController.instance.translateDerivedText('Mobile'),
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
                      setMyState(() {
                        otpCode=generateOTP();
                      });
                      await sendOTP(otpCode,setMyState);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ):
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
                    disabledBorderColor:Color(0xFF512DA8),
                    enabledBorderColor: Color(0xFF512DA8),
                    focusedBorderColor: Color(0xFF512DA8),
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
                      }else
                      {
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
                    child:   Text(AppLanguageController.instance.translateDerivedText('Complete')),
                    onPressed: otpValid==false?null: () {
                        setMyState(() {
                          otpConfirmed=true;
                          Navigator.of(buildContext).pop ();
                        });

                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      )    ,
    );
  }
  String generateOTP(){
    return "${Random().nextInt(9)}${Random().nextInt(9)}${Random().nextInt(9)}${Random().nextInt(9)}";
  }
  Future <void> sendOTP( String otpCode,Function setMyState ) async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"get_opt",
      "do":"verify_mobile",
      "mobile":txtMobile.text,
      "otp":"Your account setup OTP is: "+otpCode,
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
      }else{
        setState(() {
          otpCode="";
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(AppLanguageController.instance.translateDerivedText('Error')),
              content:  Text(AppLanguageController.instance.translateDerivedText('Invalid email or ID number')),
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
    }
  }
  Future<void> signUp() async {
    setState(() {
      Globals.busy=true;
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"profile_setup",
      "imei":Globals.deviceid,
      "email": txtEmail.text,
      "password": txtPassword.text,
      "mobile": txtMobile.text,
      "names": txtNames.text,
      "currency":Globals.currency,
      "currencydetails":Globals.currencydetails,

    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    appLog(param);
    String response=await  httpClient.postPage(Globals.server+"profile_setup.php", param,headers);
    appLog(Globals.server+"profile_setup.php -->"+response);
    // String response=await  httpCLient.postPage("https://www.google.com", param);
    appLog("---> $response");
    Map<String, dynamic> http_response = json.decode(response);
    if(http_response["status"] =="Ok") {
      if (http_response["statusCode"] =="1") {
        //names,email,mobile,idnumber,'v'
        setState(()  {
          con = false;
          result = 1;
        });

        await Globals.dbcon.deleteRow_query("delete from settings where settings='account_type'").then((value){
          Globals.dbcon.insertValue_query('INSERT INTO settings (id,settings, value) VALUES(NULL,\'account_type\',  \'client\' )');
        });
        showDialog(
          context: context,
          builder: (BuildContext thisContext) {
            return AlertDialog(
              title: Text(AppLanguageController.instance.translateDerivedText('Account Created')),
              content:  Text(AppLanguageController.instance.translateDerivedText('You have created your account, please login')),
              actions: <Widget>[
                ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                  onPressed: () {
                    Navigator.of(thisContext).pop();
                    Navigator.of(context).pop (
                        MaterialPageRoute(
                          builder: (context) =>   Login(loginopt: false),
                        ));
                  },
                ),
              ],
            );
          },);

      }else {
        setState(() {
          con = false;
          result = 0;
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(AppLanguageController.instance.translateDerivedText('Sign-up failed')),
              content:  Text(http_response["statusMessage"]),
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
    }
    else if(http_response["status"] =="Error") {
      setState(() {
        con = false;
        result = 0;
      });
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(AppLanguageController.instance.translateDerivedText('Sign-up failed')),
            content:  Text(http_response["statusMessage"]),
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
    else{
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(AppLanguageController.instance.translateDerivedText('Internet connection error')),
            content:  Text(AppLanguageController.instance.translateDerivedText('Check your internet connection')),
            actions: <Widget>[
              ElevatedButton(child: Text(AppLanguageController.instance.translateDerivedText('Ok')),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },);
      setState(() {
        result = 0;
      });
    }
    setState(() {
      Globals.busy=false;
    });

  }


}




