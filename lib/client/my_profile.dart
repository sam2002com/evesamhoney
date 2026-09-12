import 'dart:convert';
import '../log.dart';
import 'dart:io';
import '../sign_up.dart';
import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../component/loading.dart';
import '../component/titled_container.dart';
import 'client_nav.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';

Globals globals = new Globals();
ProfileDetails? profile_details;
bool? monthly = false;
bool? daily = false;
String? str_salarytype = null;
String? employeeid = null;
String? img_cert1 = null;
String? img_cert2 = null;

final txtEmail = TextEditingController();
final txtMobile = TextEditingController();
final txtLanguage = TextEditingController();
final txtSalary = TextEditingController();
final txtCertDesc1 = TextEditingController();
final txtCertDesc2 = TextEditingController();
FocusNode namesFocusNode = FocusNode();
FocusNode emailFocusNode = FocusNode();
FocusNode mobileFocusNode = FocusNode();
FocusNode languageFocusNode = FocusNode();
FocusNode salaryFocusNode = FocusNode();

bool editprofile = false;

HttpClient httpClient = new HttpClient();

String? str_job_category = null;
String? str_job_title = null;
List<List<dynamic>> job_category = [];
List<List<dynamic>> job_title = [];

class MyProfile extends StatefulWidget {
  final bool showBottomNav;
  final bool handleBackToHome;

  const MyProfile({
    Key? key,
    this.showBottomNav = true,
    this.handleBackToHome = true,
  }) : super(key: key);
  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<MyProfile> {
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
    WidgetsBinding.instance.addPostFrameCallback(
      (_) async {
        // Execute callback if page is mounted
        if (mounted) {
          fetchMyProfileDetails();
        }
      },
    );
  }

  int itemIndex = 0;
  @override
  Widget build(BuildContext context) {
    itemIndex = 0;
    final appLanguage = AppLanguageController.instance;
    return PopScope(
      canPop: !widget.handleBackToHome,
      onPopInvokedWithResult: (didPop, result) {
        if (!widget.handleBackToHome) {
          return;
        }
        if (didPop) {
          return;
        }
        goHomePage(context, tabIndex: 0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          leading: BackButton(
            onPressed: () {
              goHomePage(context, tabIndex: 0);
            },
          ),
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
          title: Text(editprofile == false
              ? appLanguage.tr('profile')
              : appLanguage.tr('edit_profile')),
          backgroundColor: Colors.transparent,
        ),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              image: DecorationImage(
                  image: Image.asset("assets/images/bg.png").image,
                  repeat: ImageRepeat.repeat,
                  fit: BoxFit.none)),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildReservationDetailsDashboardHeader(
                    title: editprofile == false
                        ? appLanguage.tr('profile')
                        : appLanguage.tr('edit_profile'),
                    profileImagePath: profile_details?.photo ?? "",
                    iconImagePath: "assets/images/my_bookings.png"),
                SizedBox(height: 10),
                Container(
                  margin: EdgeInsets.only(left: 20, right: 20, bottom: 10),
                  child: Text(editprofile == false
                      ? appLanguage.tr('profile_details')
                      : appLanguage.tr('edit_profile_details')),
                ),
                Card(
                  margin: EdgeInsets.only(left: 20, right: 20, bottom: 20),
                  child: editprofile == false ? profile() : EditProfile(),
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: editprofile == false
            ? FloatingActionButton(
              heroTag: "my_profile_1",
                onPressed: () {
                  setState(() {
                    editprofile = true;
                  });
                },
                child: Icon(Icons.edit),
              )
            : null,
        bottomNavigationBar: widget.showBottomNav
            ? buildClientBottomNavigationBar(
                context: context,
                activeIndex: 2,
              )
            : null,
      ),
    );
  }

  int steps = 0;
  int deleteupload = 0;
  int deletefinancialdata = 0;
  int deletebudget = 0;
  int deletepayments = 0;
  int deleteprofile = 0;
  int deletelocaldata = 0;

  Widget profile() {
    return profile_details != null
        ? Scrollbar(
            child: Container(
              margin: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                children: [
                  Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    Globals.swatchColor.withValues(alpha: 0.22),
                                width: 3,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(48),
                              child: profile_details!.photo != ""
                                  ? FadeInImage.assetNetwork(
                                      image: Globals.server +
                                          profile_details!.photo,
                                      fit: BoxFit.cover,
                                      placeholder:
                                          "assets/images/acc_avator.png",
                                      imageErrorBuilder:
                                          (BuildContext, Object, StackTrace) {
                                        return Image.asset(
                                            "assets/images/acc_avator.png");
                                      },
                                    )
                                  : Image.asset("assets/images/acc_avator.png"),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            profile_details!.names.toUpperCase(),
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile_details!.email,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              _profileBadge(Globals.client_type.toUpperCase(),
                                  Globals.swatchColor),
                              _profileBadge(
                                  "Verified profile", Colors.green.shade700),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Contact information",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.grey.shade900,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _profileInfoTile(
                            icon: Icons.phone_android,
                            label: "Mobile",
                            value: profile_details!.mobile,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () {
                      steps = 0;
                      showDialog(
                        useSafeArea: true,
                        barrierDismissible: false,
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            insetPadding: EdgeInsets.zero,
                            title: Text(AppLanguageController.instance
                                .translateDerivedText("Account deletion")),
                            content: StatefulBuilder(
                              builder: (context, setState) {
                                return SingleChildScrollView(
                                    child:
                                        obj_remove_account(context, setState));
                              },
                            ),
                          );
                        },
                      );
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Remove my account")),
                  )
                ],
              ),
            ),
          )
        : Center(
            child: Container(
              height: 100,
              margin: EdgeInsets.only(top: 200),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Text(AppLanguageController.instance
                      .translateDerivedText("Loading tourist details...")),
                  SizedBox(
                    height: 20,
                  ),
                  LoadingAnimation(40),
                ],
              ),
            ),
          );
  }

  Widget obj_remove_account(BuildContext buildContext, StateSetter setMyState) {
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
              margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
              child: steps == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguageController.instance.translateDerivedText(
                              "You are about to permanently delete your LaQuete Personal Finance & Family Wealth Management account. Please note that all profile data, payments history and any other information related to this account will be permanently deleted."),
                          textAlign: TextAlign.justify,
                        ),
                        SizedBox(
                          height: 10,
                        ),
                        Text(AppLanguageController.instance.translateDerivedText(
                            "If you wish to continue, please click on the link below")),
                        SizedBox(
                          height: 10,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                                onPressed: () {
                                  setMyState(() {
                                    steps = 1;
                                  });
                                },
                                child: Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Delete my account"))),
                          ],
                        ),
                        SizedBox(
                          height: 10,
                        ),
                      ],
                    )
                  : steps == 1
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance.translateDerivedText(
                                  "By clicking on the button below you have choosen to permanently delete your account. All information linked to your profile will be destroyed."),
                              textAlign: TextAlign.justify,
                            ),
                            SizedBox(
                              height: 10,
                            ),
                            Text(AppLanguageController.instance
                                .translateDerivedText(
                                    "It is sad to see you go...")),
                            SizedBox(
                              height: 10,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ElevatedButton(
                                    onPressed: () async {
                                      setMyState(() {
                                        steps = 2;
                                      });
                                      showDialog(
                                        context: context,
                                        builder: (BuildContext thiscontext) {
                                          return AlertDialog(
                                            title: Text(AppLanguageController
                                                .instance
                                                .translateDerivedText(
                                                    "Profile delete confirmation")),
                                            content: Text(AppLanguageController
                                                .instance
                                                .translateDerivedText(
                                                    "Are you sure you want to delete this account?")),
                                            actions: <Widget>[
                                              ElevatedButton(
                                                child: Text(
                                                    AppLanguageController
                                                        .instance
                                                        .translateDerivedText(
                                                            'Yes')),
                                                onPressed: () {
                                                  Navigator.of(thiscontext)
                                                      .pop(true);
                                                },
                                              ),
                                              ElevatedButton(
                                                child: Text(
                                                    AppLanguageController
                                                        .instance
                                                        .translateDerivedText(
                                                            'No')),
                                                onPressed: () {
                                                  Navigator.of(thiscontext)
                                                      .pop(false);
                                                },
                                              ),
                                            ],
                                          );
                                        },
                                      ).then((value) async {
                                        if (value == true) {
                                          await deleteAccount(
                                              "deleteupload", setMyState);
                                          await deleteAccount(
                                              "deletefinancial", setMyState);
                                          await deleteAccount(
                                              "deletebudget", setMyState);
                                          await deleteAccount(
                                              "deletepayments", setMyState);
                                          await deleteAccount(
                                              "deleteprofile", setMyState);
                                          setMyState(() {
                                            deletelocaldata = 1;
                                          });
                                          await Globals.dbcon.del_db();
                                          setMyState(() {
                                            deletelocaldata = 2;
                                          });
                                          showDialog(
                                            context: context,
                                            builder:
                                                (BuildContext thiscontext) {
                                              return AlertDialog(
                                                title: Text(
                                                    AppLanguageController
                                                        .instance
                                                        .translateDerivedText(
                                                            "Account deleted")),
                                                content: Text(AppLanguageController
                                                    .instance
                                                    .translateDerivedText(
                                                        "Your account has been removed successfully")),
                                                actions: <Widget>[
                                                  ElevatedButton(
                                                    child: Text(
                                                        AppLanguageController
                                                            .instance
                                                            .translateDerivedText(
                                                                'Ok')),
                                                    onPressed: () {
                                                      SystemNavigator.pop();
                                                    },
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        } else {
                                          Navigator.of(buildContext).pop();
                                        }
                                      });
                                    },
                                    child: Text(AppLanguageController.instance
                                        .translateDerivedText(
                                            "Delete my account"))),
                              ],
                            ),
                            SizedBox(
                              height: 10,
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Row(
                              children: [
                                deleteupload == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deleteupload == 1
                                        ? LoadingAnimation(12)
                                        : deleteupload == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Deleting uploaded profile photo")),
                              ],
                            ),
                            Row(
                              children: [
                                deletefinancialdata == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deletefinancialdata == 1
                                        ? LoadingAnimation(12)
                                        : deletefinancialdata == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Deleting financial data")),
                              ],
                            ),
                            Row(
                              children: [
                                deletebudget == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deletebudget == 1
                                        ? LoadingAnimation(12)
                                        : deletebudget == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText("Deleting budget")),
                              ],
                            ),
                            Row(
                              children: [
                                deletepayments == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deletepayments == 1
                                        ? LoadingAnimation(12)
                                        : deletepayments == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Deleting payment information")),
                              ],
                            ),
                            Row(
                              children: [
                                deleteprofile == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deleteprofile == 1
                                        ? LoadingAnimation(12)
                                        : deleteprofile == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Deleting profile data")),
                              ],
                            ),
                            Row(
                              children: [
                                deletelocaldata == 0
                                    ? Icon(
                                        Icons.label,
                                        size: 12,
                                      )
                                    : deletelocaldata == 1
                                        ? LoadingAnimation(12)
                                        : deletelocaldata == 2
                                            ? Icon(
                                                Icons.check_circle,
                                                size: 12,
                                                color: Color(0xFF009900),
                                              )
                                            : Icon(
                                                Icons.question_mark,
                                                size: 12,
                                                color: Colors.red,
                                              ),
                                SizedBox(
                                  width: 10,
                                ),
                                Text(AppLanguageController.instance
                                    .translateDerivedText(
                                        "Deleting local settings")),
                              ],
                            ),
                          ],
                        )),
          SizedBox(
            height: 10,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                  onPressed: deleteupload != 1 &&
                          deletefinancialdata != 1 &&
                          deletebudget != 1 &&
                          deletepayments != 1 &&
                          deleteprofile != 1 &&
                          deletelocaldata != 1
                      ? () {
                          Navigator.of(buildContext).pop();
                        }
                      : null,
                  child: Text(AppLanguageController.instance
                      .translateDerivedText("Close"))),
              SizedBox(width: 20),
            ],
          )
        ],
      ),
    );
  }

  Widget EditProfile() {
    return Container(
      margin: const EdgeInsets.all(20),
      child: Center(
        child: profile_details != null
            ? Scrollbar(
                child: Column(
                  children: [
                    Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Stack(
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Globals.swatchColor
                                          .withValues(alpha: 0.22),
                                      width: 3,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(48),
                                    child: profile_details!.photo != ""
                                        ? FadeInImage.assetNetwork(
                                            image: Globals.server +
                                                profile_details!.photo,
                                            fit: BoxFit.cover,
                                            placeholder:
                                                "assets/images/acc_avator.png",
                                            imageErrorBuilder: (BuildContext,
                                                Object, StackTrace) {
                                              return Image.asset(
                                                  "assets/images/acc_avator.png");
                                            },
                                          )
                                        : Image.asset(
                                            "assets/images/acc_avator.png"),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: InkWell(
                                    onTap: () async {
                                      showDialog(
                                        useSafeArea: true,
                                        barrierDismissible: false,
                                        context: context,
                                        builder: (context) {
                                          return AlertDialog(
                                            insetPadding: EdgeInsets.zero,
                                            title: Text(AppLanguageController
                                                .instance
                                                .translateDerivedText(
                                                    "Profile photo")),
                                            content: StatefulBuilder(
                                              builder: (context, setState) {
                                                return SingleChildScrollView(
                                                    child: editProfilePhoto(
                                                        context, setState));
                                              },
                                            ),
                                          );
                                        },
                                      ).then((value) {
                                        setState(() {
                                          fetchMyProfileDetails();
                                        });
                                      });
                                    },
                                    child: Card(
                                      color: Globals.swatchColor,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(30.0),
                                      ),
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.edit,
                                            color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              profile_details!.names.toUpperCase(),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile_details!.email,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Globals.swatchColor
                                          .withValues(alpha: 0.10),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.tune_rounded,
                                        color: Globals.swatchColor),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppLanguageController.instance
                                              .translateDerivedText(
                                                  "Tap a field to update it"),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.grey.shade900,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppLanguageController.instance
                                              .translateDerivedText(
                                                  "Your changes will be saved instantly after confirmation."),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance
                                  .translateDerivedText("Edit profile details"),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.grey.shade900,
                              ),
                            ),
                            const SizedBox(height: 14),
                            EditMyDetails(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            editprofile = false;
                            fetchMyProfileDetails();
                          });
                        },
                        child: Text(AppLanguageController.instance
                            .translateDerivedText("Close")),
                      ),
                    )
                  ],
                ),
              )
            : Column(
                children: [
                  Text(AppLanguageController.instance
                      .translateDerivedText("Loading operator details...")),
                  SizedBox(
                    height: 20,
                  ),
                  LoadingAnimation(40),
                ],
              ),
      ),
    );
  }

  Widget _profileBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _profileInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Globals.swatchColor.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Globals.swatchColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget editProfilePhoto(BuildContext buildContext, Function setMyState) {
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
            alignment: Alignment.center,
            margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
            child: Stack(
              children: [
                Center(
                    child: Stack(
                  children: [
                    Card(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      elevation: 5,
                      child: Container(
                        height: 200,
                        width: 200,
                        child: Container(
                          margin: EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.all(Radius.circular(5)),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.all(Radius.circular(5)),
                            child: img_profile_photo != null &&
                                    img_profile_photo != ""
                                ? Image.file(
                                    File.fromUri(Uri.parse(img_profile_photo!)),
                                  )
                                : profile_details!.photo != ""
                                    ? FadeInImage.assetNetwork(
                                        image: Globals.server +
                                            "" +
                                            profile_details!.photo,
                                        fit: BoxFit.cover,
                                        placeholder:
                                            "assets/images/acc_avator.png",
                                        imageErrorBuilder:
                                            (BuildContext, Object, StackTrace) {
                                          return Image.asset(
                                              "assets/images/acc_avator.png");
                                        },
                                        height: 50,
                                      )
                                    : Image.asset(
                                        "assets/images/acc_avator.png"),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 80,
                      right: 80,
                      child: InkWell(
                        onTap: () async {
                          takeProfilePhoto(setMyState);
                        },
                        child: Card(
                          elevation: 5,
                          color: Globals.swatchColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30.0),
                          ),
                          child: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                              )),
                        ),
                      ),
                    ),
                  ],
                ))
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop();
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Cancel"))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: img_profile_photo != null
                        ? () async {
                            if (img_profile_photo != null) {
                              await httpClient
                                  .siteUploadProfileImage(
                                      Globals.server + "send_profile_photo.php",
                                      File(img_profile_photo!),
                                      context)
                                  .then((value) {
                                File(img_profile_photo!).delete();
                                setState(() {
                                  appLog("$value");
                                  Globals.image = value;
                                  profile_details!.photo = value;
                                  img_profile_photo = null;
                                });
                                Navigator.of(buildContext).pop();
                                return value;
                              });
                            } else {
                              showDialog(
                                context: context,
                                builder: (BuildContext dialogContext) {
                                  return AlertDialog(
                                    title: Text(AppLanguageController.instance
                                        .translateDerivedText(
                                            "Profile photo error")),
                                    content: Text(AppLanguageController.instance
                                        .translateDerivedText(
                                            "Please take valid profile photo")),
                                    actions: <Widget>[
                                      ElevatedButton(
                                        child: Text(AppLanguageController
                                            .instance
                                            .translateDerivedText('Ok')),
                                        onPressed: () {
                                          Navigator.of(dialogContext).pop();
                                          //Navigator.push (context, MaterialPageRoute( builder:  (context) => Account_settings() ) );
                                        },
                                      ),
                                    ],
                                  );
                                },
                              );
                            }
                          }
                        : null,
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Ok"))),
              )
            ],
          )
        ],
      ),
    );
  }

  String? img_profile_photo;
  Future<void> takeProfilePhoto(Function setMyState) async {
    String timestamp() => DateTime.now().millisecondsSinceEpoch.toString();
    final Directory appDir = await getApplicationDocumentsDirectory();
    final String dirPath = '${appDir.path}/Pictures/ikali';
    await Directory(dirPath).create(recursive: true);
    final String filePath = '$dirPath/${timestamp()}.jpg';

    await ImagePicker()
        .pickImage(
            source: ImageSource.camera,
            maxHeight: 600,
            maxWidth: 600,
            imageQuality: 100)
        .then((recordedImage) {
      if (recordedImage != null) {
        File(recordedImage.path).copy(filePath).then((value) async {
          //String img= await httpClient.profilePhotoUpload(Globals.server+"send_profile_photo.php" ,File(filePath));
          setState(() {
            img_profile_photo = filePath;
          });
        }).then((value) {
          setMyState(() {
            img_profile_photo = filePath;
          });
        });
      }
    });
  }

  Widget EditMyDetails() {
    return TitledContainer(
      title: Text(
        AppLanguageController.instance.translateDerivedText('Bio data'),
        style:
            TextStyle(color: Globals.swatchColor, fontWeight: FontWeight.bold),
      ),
      bordercolor: Globals.swatchColor,
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          _editableProfileField(
            label: AppLanguageController.instance.translateDerivedText("Names"),
            value: profile_details!.names,
            icon: Icons.badge_outlined,
            onTap: () {
              txtNames.text = profile_details!.names;
              showDialog(
                useSafeArea: true,
                barrierDismissible: true,
                context: context,
                builder: (context) {
                  return AlertDialog(
                    insetPadding: EdgeInsets.zero,
                    title: Text(AppLanguageController.instance
                        .translateDerivedText("Update names")),
                    content: StatefulBuilder(
                      builder: (context, setState) {
                        return SingleChildScrollView(
                            child: obj_editNames(context, setState));
                      },
                    ),
                  );
                },
              ).then((value) {
                setState(() {});
              });
            },
          ),
          const SizedBox(height: 10),
          _editableProfileField(
            label: AppLanguageController.instance.translateDerivedText("Email"),
            value: profile_details!.email,
            icon: Icons.email_outlined,
            onTap: () {
              txtEmail.text = profile_details!.email;
              showDialog(
                useSafeArea: true,
                barrierDismissible: true,
                context: context,
                builder: (context) {
                  return AlertDialog(
                    insetPadding: EdgeInsets.zero,
                    title: Text(AppLanguageController.instance
                        .translateDerivedText("Update email")),
                    content: StatefulBuilder(
                      builder: (context, setState) {
                        return SingleChildScrollView(
                            child: obj_editEmail(context, setState));
                      },
                    ),
                  );
                },
              ).then((value) {
                setState(() {});
              });
            },
          ),
          const SizedBox(height: 10),
          _editableProfileField(
            label:
                AppLanguageController.instance.translateDerivedText("Mobile"),
            value: profile_details!.mobile,
            icon: Icons.phone_android_rounded,
            onTap: () {
              txtMobile.text = profile_details!.mobile;
              showDialog(
                useSafeArea: true,
                barrierDismissible: true,
                context: context,
                builder: (context) {
                  return AlertDialog(
                    insetPadding: EdgeInsets.zero,
                    title: Text(AppLanguageController.instance
                        .translateDerivedText("Update mobile")),
                    content: StatefulBuilder(
                      builder: (context, setState) {
                        return SingleChildScrollView(
                            child: obj_editMobile(context, setState));
                      },
                    ),
                  );
                },
              ).then((value) {
                setState(() {});
              });
            },
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _editableProfileField({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Globals.swatchColor.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Globals.swatchColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Globals.swatchColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.edit_outlined,
                  color: Globals.swatchColor, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget obj_editEmail(BuildContext buildContext, Function setMyState) {
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
              alignment: Alignment.center,
              margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
              child: Column(
                children: [
                  TextFormField(
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return AppLanguageController.instance
                            .translateDerivedText('Search');
                      }
                      return null;
                    },
                    controller: txtEmail,
                    focusNode: emailFocusNode,
                    decoration: InputDecoration(
                      contentPadding:
                          EdgeInsets.only(top: 0, bottom: 0, left: 5),
                      border: OutlineInputBorder(),
                      labelText: AppLanguageController.instance
                          .translateDerivedText('Email'),
                    ),
                  )
                ],
              )),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop();
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Cancel"))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: () async {
                      if (EmailValidator.validate(txtEmail.text.trim()) ==
                              false &&
                          txtEmail.text.trim() != "") {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance
                                  .translateDerivedText("Invalid email")),
                              content: Text(AppLanguageController.instance
                                  .translateDerivedText(
                                      "Please enter correct email address")),
                              actions: <Widget>[
                                ElevatedButton(
                                  child: Text(AppLanguageController.instance
                                      .translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    emailFocusNode.requestFocus();
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        globals.showProgressDialogue(context, true);
                        String param = "rid=" +
                            json.encode({
                              "HTTP_USER_AGENT": "ANDROID",
                              "act": "update_email",
                              "imei": Globals.deviceid,
                              "email": txtEmail.text,
                            });
                        Map<String, String> headers = {
                          "Content-Type": "application/x-www-form-urlencoded"
                        };

                        await httpClient
                            .postPage(Globals.server + "profile_update.php",
                                param, headers)
                            .then((value) {
                          appLog(value);
                          setMyState(() {
                            profile_details!.email = txtEmail.text;
                          });
                          return value;
                        });
                        globals.showProgressDialogue(context, false);
                        Navigator.of(context).pop();
                      }
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Update"))),
              )
            ],
          )
        ],
      ),
    );
  }

  Widget obj_editNames(BuildContext buildContext, Function setMyState) {
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
              alignment: Alignment.center,
              margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
              child: Column(
                children: [
                  TextFormField(
                    controller: txtNames,
                    focusNode: namesFocusNode,
                    decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: AppLanguageController.instance
                            .translateDerivedText('Names'),
                        labelStyle: TextStyle(color: Colors.grey)),
                  )
                ],
              )),
          SizedBox(
            height: 10,
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop();
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Cancel"))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: () async {
                      if (txtNames.text == "") {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance
                                  .translateDerivedText("Invalid names")),
                              content: Text(AppLanguageController.instance
                                  .translateDerivedText(
                                      "Please enter correct names")),
                              actions: <Widget>[
                                ElevatedButton(
                                  child: Text(AppLanguageController.instance
                                      .translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    namesFocusNode.requestFocus();
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        globals.showProgressDialogue(context, true);
                        String param = "rid=" +
                            json.encode({
                              "HTTP_USER_AGENT": "ANDROID",
                              "act": "update_names",
                              "imei": Globals.deviceid,
                              "names": txtNames.text,
                            });
                        Map<String, String> headers = {
                          "Content-Type": "application/x-www-form-urlencoded"
                        };

                        await httpClient
                            .postPage(Globals.server + "profile_update.php",
                                param, headers)
                            .then((value) {
                          appLog(value);
                          setMyState(() {
                            profile_details!.names = txtNames.text;
                          });
                          return value;
                        });
                        globals.showProgressDialogue(context, false);
                        Navigator.of(context).pop();
                      }
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Update"))),
              )
            ],
          )
        ],
      ),
    );
  }

  Color txtMobileColor = Colors.black;
  Widget obj_editMobile(BuildContext buildContext, Function setMyState) {
    var width = MediaQuery.of(context).size.width;
    //txtIDNumber.text=Globals.driver.idnumber;
    return Container(
      width: appBoundedWidth(context, 100),
      child: Column(
        children: [
          Container(
              alignment: Alignment.center,
              margin: EdgeInsets.fromLTRB(0, 10, 0, 10),
              child: Column(
                children: [
                  TextFormField(
                    style: TextStyle(color: txtMobileColor),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return AppLanguageController.instance
                            .translateDerivedText('Search');
                      }
                      return null;
                    },
                    controller: txtMobile,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: AppLanguageController.instance
                            .translateDerivedText('Mobile'),
                        prefix: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            txtMobile.text.length > 3
                                ? txtMobile.text.substring(0, 3) == "254"
                                    ? Image.asset(
                                        "assets/images/kenya.png",
                                        height: 15,
                                      )
                                    : Container()
                                : Container(),
                            txtMobile.text.length > 3
                                ? txtMobile.text.substring(0, 3) == "254"
                                    ? SizedBox(
                                        width: 10,
                                      )
                                    : Container()
                                : Container(),
                            Text("+"),
                          ],
                        )),
                    focusNode: mobileFocusNode,
                    maxLength: 12,
                    onChanged: (value) {
                      setMyState(() {
                        if (txtMobile.text.length > 0) {
                          if (txtMobile.text.trim() != "" &&
                              txtMobile.text.length >= 12) {
                            txtMobileColor = Colors.black;
                            if (txtMobile.text.substring(0, 3) != "254") {
                              otpValid = true;
                              otpConfirmed = true;
                            } else {
                              otpValid = false;
                              otpConfirmed = false;
                            }
                          } else {
                            txtMobileColor = Colors.red;
                          }
                        }
                      });
                    },
                  )
                ],
              )),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(buildContext).pop();
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Cancel"))),
              ),
              SizedBox(width: 20),
              Expanded(
                child: ElevatedButton(
                    onPressed: () async {
                      if (Globals.validateMobile(txtMobile.text) == false) {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: Text(AppLanguageController.instance
                                  .translateDerivedText("Invalid mobile")),
                              content: Text(AppLanguageController.instance
                                  .translateDerivedText(
                                      "Please enter correct mobile number")),
                              actions: <Widget>[
                                ElevatedButton(
                                  child: Text(AppLanguageController.instance
                                      .translateDerivedText('Ok')),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    mobileFocusNode.requestFocus();
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        globals.showProgressDialogue(context, true);
                        String param = "rid=" +
                            json.encode({
                              "HTTP_USER_AGENT": "ANDROID",
                              "act": "update_mobile",
                              "imei": Globals.deviceid,
                              "mobile": txtMobile.text,
                            });
                        Map<String, String> headers = {
                          "Content-Type": "application/x-www-form-urlencoded"
                        };

                        await httpClient
                            .postPage(Globals.server + "profile_update.php",
                                param, headers)
                            .then((value) {
                          appLog(value);
                          setMyState(() {
                            profile_details!.mobile = txtMobile.text;
                          });
                          return value;
                        });
                        globals.showProgressDialogue(context, false);
                        Navigator.of(context).pop();
                      }
                    },
                    child: Text(AppLanguageController.instance
                        .translateDerivedText("Update"))),
              )
            ],
          )
        ],
      ),
    );
  }

  Future<void> fetchMyProfileDetails() async {
    globals.showProgressDialogue(context, true);
    String param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_employee_details",
          "imei": Globals.deviceid,
        });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    appLog(param);
    String response = await httpClient.postPage(
        Globals.server + "get_my_profile_details.php", param, headers);
    appLog(Globals.server + "get_my_profile_details.php -->" + response);
    // String response=await  httpCLient.postPage("https://www.google.com", param);
    Map<String, dynamic> http_response = json.decode(response);
    globals.showProgressDialogue(context, false);
    if (http_response["status"] == "Ok") {
      if (List.from(http_response["data"]).length > 0) {
        setState(() {
          appLog("${job_category}");
          profile_details = ProfileDetails(
            id: http_response["data"][0],
            names: http_response["data"][1],
            email: http_response["data"][2],
            mobile: http_response["data"][3],
            photo: http_response["data"][4],
          );
        });
      }
    }
  }

  Future<bool> deleteAccount(String action, StateSetter setMyState) async {
    setMyState(() {
      if (action == "deleteupload") {
        deleteupload = 1;
      } else if (action == "deletefinancial") {
        deletefinancialdata = 1;
      } else if (action == "deletebudget") {
        deletebudget = 1;
      } else if (action == "deletepayments") {
        deletepayments = 1;
      } else if (action == "deleteprofile") {
        deleteprofile = 1;
      }
    });

    String param = "rid=" +
        json.encode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "delete_profile",
          "do": action,
          "imei": Globals.deviceid,
        });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    appLog(param);
    String response = await httpClient.postPage(
        Globals.server + "profile_update.php", param, headers);
    appLog(Globals.server + "profile_update.php -->" + response);
    Map<String, dynamic> http_response = json.decode(response);
    if (http_response["status"] == "Ok") {
      setMyState(() {
        if (action == "deleteupload") {
          deleteupload = 2;
        } else if (action == "deletefinancial") {
          deletefinancialdata = 2;
        } else if (action == "deletebudget") {
          deletebudget = 2;
        } else if (action == "deletepayments") {
          deletepayments = 2;
        } else if (action == "deleteprofile") {
          deleteprofile = 2;
        }
      });
      return true;
    } else {
      return false;
    }
  }
}

class ProfileDetails {
  ProfileDetails({
    required this.id,
    required this.names,
    required this.mobile,
    required this.email,
    required this.photo,
  });
  String id;
  String names;
  String mobile;
  String email;
  String photo;
}
