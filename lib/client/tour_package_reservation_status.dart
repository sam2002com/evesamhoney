
import 'dart:convert';
import '../log.dart';
import 'dart:developer';
import 'dart:ui';
import 'package:LaQuete/component/titled_container.dart';
import 'package:LaQuete/sign_up.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
//import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:readmore/readmore.dart';
import 'package:step_progress/step_progress.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../component/loading.dart';
import '../component/safe_state.dart';
import 'package:expansion_tile_card/expansion_tile_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../component/numbertextfield.dart';
import '../config.dart';
import '../httpclient.dart';
import 'client_nav.dart';
import 'dart:math' as math;
import '../localization/app_language_controller.dart';

import 'tour_package_reservation_invoice.dart';

class Tourist{
  static Charges ?charges;
}

HttpClient httpClient=new HttpClient();
Globals globals=Globals();
String currentyearmonth="";
String support_mobile="";
bool displayAnalysis=false;
List <Package> ?package;
ReservationStatus ?reservationStatus;
ReservationQuote? reservationQuote;
List<Invoice> invoices=[];


List<GlobalKey<ExpansionTileCardState>> analysisCardKey=[];
String year="";
String month="";
List <double> value=[];
bool busy=false;
bool loaded=false;

PackageReservation ?packageReservation;

class TourPackageReservationStatus extends StatefulWidget  {
  String reservationid;
  String package_name;
  List<String> profile_image;
  TourPackageReservationStatus({required this.reservationid,required this.package_name,required this.profile_image   });
  @override
  MyApp createState() =>  MyApp() ;
}

class MyApp extends State<TourPackageReservationStatus> with TickerProviderStateMixin, SafeStateMixin {

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: Globals.swatchColor,
        systemNavigationBarIconBrightness: Brightness.light, // or Brightness.dark
      ),
    );
    FAB_visibility=true;
    () async { support_mobile=await fetchSettings ("contact_us");}();
    () async {
      fetchReservationDetails().then((value){
        fetchInvoices(widget.reservationid);
      });
    }();

  }

  bool FAB_visibility=true;
  StepProgressController stepProgressController=StepProgressController(totalSteps: 6);
  List<String> nodeicon=["0","0","0","0","0","0" ];

  /// What kind of booking this is, so the checklist can leave out steps it
  /// never goes through.
  String entityType = "";

  /// Whether each of the six steps was asked for, as the server worked it out
  /// from the reservation itself.
  ///
  /// It cannot be read from the percentages: an amenity is saved with the
  /// package-only steps already satisfied so the portal's can-book gate
  /// passes, which reads back as 100% against work nobody did. A step nobody
  /// requested shows a dash rather than a figure - it is not outstanding, and
  /// it was never confirmed.
  List<String> stepApplies = const ["1", "1", "1", "1", "1", "1"];

  bool _stepApplies(int step) =>
      step >= stepApplies.length || stepApplies[step] == "1";

  /// Every step is listed; the ones nobody asked for simply read as a dash.
  List<int> get _visibleSteps => const [0, 1, 2, 3, 4, 5];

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
          statusBarIconBrightness: Brightness.light, // For Android (dark icons)
          statusBarBrightness: Brightness.light, // For iOS (dark icons)
        ),

        elevation: 0,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        //leading:  Image.asset("assets/images/white_kebs_logo.png", height: 20,  ) ,
        title:Row(
          children: [
            Text(appLanguage.tr('reservation_details')),
          ],
        ),
      ),
      bottomNavigationBar: buildClientBottomNavigationBar(
        context: context,
        activeIndex: 1,
      ),
      body: RefreshIndicator(
        onRefresh: ()async{
          fetchReservationDetails().then((value){
            fetchInvoices(widget.reservationid);
          });
        },
        child: Container(
          height: double.infinity,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              image: DecorationImage(
                  image: Image.asset("assets/images/bg.png").image,
                  repeat: ImageRepeat.repeat,
                  fit: BoxFit.none

              )
          ),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardHeader(),
               // ElevatedButton(onPressed: () => _onActionSheetPress(context), child: Text("text")),
                SizedBox(height: 10,),
                _summaryCard(),
                _quoteCard(),
                _sectionCard(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(
                          appLanguage.tr('action_required'),
                          subtitle: appLanguage.tr('complete_pending_steps'),
                        ),
                        const SizedBox(height: 14),
                        if (invoices.where((i) => i.status == "1").isNotEmpty)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => ReservationInvoices(
                                      reservationid: widget.reservationid,
                                      package_name: widget.package_name,
                                      profile_image: widget.profile_image,
                                    ),
                                  ),
                                ).then((value) {
                                  fetchReservationDetails().then((value) {
                                    fetchInvoices(widget.reservationid);
                                  });
                                });
                              },
                              icon: const Icon(Icons.payments_rounded),
                              label: Text(appLanguage.tr('pay_invoice')),
                            ),
                          )
                        else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Text(
                              appLanguage.tr('no_pending_invoice'),
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        if (reservationStatus != null &&
                            reservationStatus!.checklist.manifest != "100") ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: deleteReservation,
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red),
                              label: Text(appLanguage.tr('delete_reservation')),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _sectionCard(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(
                          "Reservation & booking processing status",
                          subtitle:
                              "Track manifest, itinerary, billing, and payment progress",
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: StepProgress(
                            totalSteps: 6,
                            controller: stepProgressController,
                            axis: Axis.vertical,
                            height: 450,
                            padding: const EdgeInsets.all(18),
                            theme: const StepProgressThemeData(
                              nodeLabelStyle: StepLabelStyle(
                                labelAxisAlignment: CrossAxisAlignment.start,
                                defualtColor: Colors.black,
                                maxWidth: 200,
                                titleStyle: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              stepLineSpacing: 24,
                              stepLineStyle: StepLineStyle(
                                borderRadius: Radius.circular(4),
                              ),
                            ),
                            nodeTitles: [
                              for (final step in _visibleSteps)
                                const [
                                  'Manifest confirmation',
                                  'Itinerary confirmation',
                                  'Hotels & Sites bookings',
                                  'Logistics confirmation',
                                  'Billing',
                                  'Payment'
                                ][step],
                            ],
                            nodeSubTitles: [
                              for (final step in _visibleSteps)
                                const [
                                  'Confirmation of tourists and their travel documents',
                                  'Ensuring your travel experience is unmatched',
                                  'Confirmation of Hotels & Sites bookings to ensure your travel is smooth',
                                  'Ensure safe and reliable transportation',
                                  'Consolidation of your expected expenses in Kenya',
                                  'Making your payment to complete the booking'
                                ][step],
                            ],
                            nodeIconBuilder: (index, index1) {
                              final step = _visibleSteps[index];
                              if (!_stepApplies(step)) {
                                return Text("-",
                                    style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade400));
                              }
                              return nodeicon[step] != "100"
                                  ? Text("${nodeicon[step]}%")
                                  : Container(
                                      height: 40,
                                      width: 40,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(20),
                                        color: nodeicon[step] == "100"
                                            ? Colors.green
                                            : nodeicon[step] == "0"
                                                ? Colors.blue
                                                : Colors.grey,
                                      ),
                                      child: const Icon(Icons.check, color: Colors.white),
                                    );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      ),
    );
  }
  Widget DashboardHeader(){
    return Container(
      height: 200,
      decoration: BoxDecoration(
          color: Globals.swatchColor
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
                    child: widget.profile_image.isNotEmpty?Image.network( "${Globals.server}${widget.profile_image[0]}"  ,fit: BoxFit.fitHeight  ): Image.asset("assets/images/wildlife.png",fit: BoxFit.fitHeight,)),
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
                borderRadius: BorderRadius.only(topLeft: Radius.elliptical(40,20),topRight: Radius.elliptical(40,20),),
                  //color:  Color(0xFFE6EAE6),
                  color: Colors.grey.shade300,
                  image: DecorationImage(
                      image: Image.asset("assets/images/bg.png").image,
                      fit: BoxFit.none,
                      repeat: ImageRepeat.repeat

                  ),
                border:  Border (top: BorderSide(width: 5, color: Globals.swatchColor2)  ),

              ),
            ),
          ),
          Positioned(
            top: 80,
            right: 0,
            left: 20,
            child: ClipRRect(
              child:   Image.asset("assets/images/package_reservation.png", ) ,
            ),
          ),
          Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                margin: EdgeInsets.only(left: 20, right: 20),
                  child: Text(AppLanguageController.instance.translateDerivedText(widget.package_name),overflow: TextOverflow.ellipsis,   style: TextStyle(fontWeight: FontWeight.bold, fontSize: 25, color: Globals.swatchColor),))
          )

        ],
      ),
    );
  }

  /// Steps that count towards progress - the ones this booking actually has.
  List<int> get _countedSteps =>
      _visibleSteps.where((step) => _stepApplies(step)).toList();

  int get _stepsDone =>
      _countedSteps.where((step) => nodeicon[step] == "100").length;

  /// What is still owed, if an invoice says so.
  String get _outstanding {
    for (final invoice in invoices) {
      if (invoice.status != "2" && invoice.status != "99") {
        return "${invoice.currency} ${invoice.amount_due}";
      }
    }
    return "";
  }

  /// The booking at a glance: what it is, how far along, and what is owed.
  /// What the trip costs, once the office has approved the reservation: the
  /// tour, the tax on it and the total. Nothing until there is a figure.
  Widget _quoteCard() {
    final quote = reservationQuote;
    if (quote == null) return const SizedBox.shrink();
    final t = AppLanguageController.instance.translateDerivedText;
    Widget line(String label, String amount, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
              Text("${quote.currency} $amount",
                  style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w500)),
            ],
          ),
        );
    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(t('What this trip costs')),
            const SizedBox(height: 8),
            line(t('Tour cost'), quote.subtotal),
            line("${t('Tax')} (${quote.taxRate}%)", quote.tax),
            const Divider(height: 14),
            line(t('Total'), quote.total, bold: true),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() {
    final total = _countedSteps.length;
    final done = _stepsDone;
    final progress = total == 0 ? 0.0 : done / total;
    final owed = _outstanding;

    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Globals.swatchColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.luggage_rounded,
                      size: 20, color: Globals.swatchColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.package_name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "${AppLanguageController.instance.translateDerivedText("Reservation")} #${widget.reservationid}",
                        style: TextStyle(
                            fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Progress over the steps this booking actually has, so an amenity
            // is not marked down for steps it never goes through.
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                    progress >= 1 ? Colors.green.shade600 : Globals.swatchColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  progress >= 1
                      ? Icons.check_circle_rounded
                      : Icons.timelapse_rounded,
                  size: 15,
                  color: progress >= 1
                      ? Colors.green.shade600
                      : Colors.grey.shade600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    progress >= 1
                        ? AppLanguageController.instance
                            .translateDerivedText("All steps confirmed")
                        : "$done ${AppLanguageController.instance.translateDerivedText("of")} $total "
                            "${AppLanguageController.instance.translateDerivedText("steps confirmed")}",
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ),
                if (owed.isNotEmpty)
                  Text(
                    owed,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Globals.swatchColor),
                  ),
              ],
            ),
            if (owed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    AppLanguageController.instance
                        .translateDerivedText("outstanding"),
                    style:
                        TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                  ),
                ),
              ),
          ],
        ),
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

  Widget _detailTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }


  Future<void> fetchReservationDetails() async {
    setState(() {
      Globals.busy= true;
      loaded=false;
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "load_reservation_details",
      "imei":Globals.deviceid,
      "reservationid":widget.reservationid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response = await httpClient.postPage( Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        List<dynamic> e=List.from(http_response["data"]);
        applyState(() {

          reservationStatus=ReservationStatus(
              id: e[0],
              amount_due: e[1],
              checklist:   ReservationCheckList(
                    manifest: e[2][0],
                    itinerary: e[2][1],
                    hotels_sites: e[2][2],
                    logistics: e[2][3],
                    billing:e[2][4],
                    payment: e[2][5],
                )
          );
          nodeicon[0]=e[2][0];
          nodeicon[1]=e[2][1];
          nodeicon[2]=e[2][2];
          nodeicon[3]=e[2][3];
          nodeicon[4]=e[2][4];
          nodeicon[5]=e[2][5];
          reservationQuote = ReservationQuote.fromRow(e.length > 5 ? e[5] : null);
          entityType = e.length > 3 ? "${e[3]}" : "";
          stepApplies = e.length > 4 && e[4] is List
              ? (e[4] as List).map((v) => "$v").toList()
              : const ["1", "1", "1", "1", "1", "1"];
        });

      }else{
        if(mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text(AppLanguageController.instance.translateDerivedText("Error")),
                content: Text("${http_response["statusMessage"]}"),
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
    }

    applyState(() {
      Globals.busy=false;
      loaded=true;
    });
  }
  Future<void> fetchInvoices(reservationid) async {
    setState(() {
      Globals.busy= true;
      loaded=false;
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "load_reservation_invoice",
      "imei":Globals.deviceid,
      "reservationid": reservationid
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response = await httpClient.postPage( Globals.server + "get_tourism.php", param, headers);

    appLog("Response --> $response");
    if(response!="") {
      Map<String, dynamic> http_response = json.decode(response);
      if (http_response["status"] == "Ok") {
        List<dynamic> e=List.from(http_response["data"]);
        applyState(() {
          if(List.from(http_response["data"]).isNotEmpty){
            invoices=List.from(http_response["data"]).map((e){
              return Invoice(
                  id: e[0],
                  reservationid: e[1],
                  invoice_no: e[2],
                  dated: e[3],
                  currency: e[4],
                  amount_due: e[5],
                  status: e[6],
                  tourist: e[7],
                  invoiced_amount: e[8],
                  tax: e[9],
                  amount_paid: e[10],
                  payer_names: e[11],
                  date_paid: e[12],
                  method: e[13]
              );
            }).toList();
          }
        });


      }else{
        if(mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text(AppLanguageController.instance.translateDerivedText("Error")),
                content: Text("${http_response["statusMessage"]}"),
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
    }

    applyState(() {
      Globals.busy=false;
      loaded=true;
    });
  }

  Future<void> deleteReservation() async {
    final appLanguage = AppLanguageController.instance;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(appLanguage.tr('delete_reservation')),
        content: Text(AppLanguageController.instance.translateDerivedText("This reservation will be removed if the manifest is not confirmed.")),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(appLanguage.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLanguageController.instance.translateDerivedText("Delete")),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    final param = "rid=" +
        jsonEncode({
          "HTTP_USER_AGENT": "ANDROID",
          "act": "get_tourism",
          "do": "delete_reservation",
          "imei": Globals.deviceid,
          "reservationid": widget.reservationid,
        });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final response = await httpClient.postPage(
        Globals.server + "get_tourism.php", param, headers);
    if (response == "") {
      return;
    }

    final httpResponse = jsonDecode(response);
    if (httpResponse["status"] == "Ok") {
      if (mounted) {
        goHomePage(context, tabIndex: 0);
      }
    } else if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLanguageController.instance.translateDerivedText("Delete failed")),
          content: Text(httpResponse["statusMessage"]?.toString() ?? "Unable to delete"),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLanguageController.instance.translateDerivedText("Ok")),
            ),
          ],
        ),
      );
    }
  }
}

/// The approved cost of a reservation, as the server sends it: the tour, the tax
/// rate (a percentage) and amount, and the total. Null until it is approved.
class ReservationQuote {
  final String currency;
  final String subtotal;
  final String taxRate;
  final String tax;
  final String total;
  const ReservationQuote({
    required this.currency,
    required this.subtotal,
    required this.taxRate,
    required this.tax,
    required this.total,
  });

  static ReservationQuote? fromRow(Object? row) {
    if (row is! List || row.length < 5) return null;
    return ReservationQuote(
      currency: "${row[0]}",
      subtotal: "${row[1]}",
      taxRate: "${row[2]}",
      tax: "${row[3]}",
      total: "${row[4]}",
    );
  }
}

class ReservationStatus{
  String id;
  String amount_due;
  ReservationCheckList checklist;
  ReservationStatus({required this.id,required this.amount_due, required this.checklist});
}

class ReservationCheckList{
  String manifest;
  String itinerary;
  String hotels_sites;
  String logistics;
  String billing;
  String payment;
  ReservationCheckList({required this.manifest,required this.itinerary,required this.hotels_sites,required this.logistics,required this.billing,required this.payment });
}

class Invoice{
  String id;
  String reservationid;
  String invoice_no;
  String dated;
  String currency;
  String amount_due;
  String status;
  String tourist;
  String invoiced_amount;
  String tax;
  String amount_paid;
  String payer_names;
  String date_paid;
  String method;
  Invoice({required this.id,required this.reservationid,required this.invoice_no,required this.dated,required this.currency,required this.amount_due,required this.status,required this.tourist,required this.invoiced_amount,required this.tax,required this.amount_paid,required this.payer_names,required this.date_paid,required this.method });
}


class Package{
  String id;
  String package;
  String description;
  String days;
  String rating;
  String sites;
  Charges ?charges;
  List<String> images;
  Package({required this.id,required this.package, required this.description, required this.days, required this.rating, required this.images, required this.sites, required this.charges});
}
class ReservationDetails{
  String id;
  String package;
  String description;
  String days;
  String rating;
  String sites;
  Charges ?charges;
  List<String> images;
  List<Destination> destinations;
  List<Season> seasons;
  ReservationDetails({required this.id,required this.package, required this.description, required this.days, required this.rating, required this.images, required this.sites, required this.destinations, required this.charges, required this.seasons});
}
class Destination{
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
  SiteDetails ?site_details;
  Destination({required this.id,required this.packageid,required this.day,required this.day_description,required this.itinerary,required this.trip_type,required this.origin_type,required this.origin,required this.origin_latlng,required this.originid,required this.destination_type,required this.destination,required this.destination_latlng,required this.destinationid,required this.travel_mode,required this.travel_distance,required this.travel_duration,required this.travel_starttime,required this.travel_endtime,required this.destination_starttime,required this.destination_endtime,required this.destination_activities,required this.destination_transport_mode,required this.destination_index,required this.images,required this.site_details});
}
class DestinationActivities{
  String id;
  String name;
  String county;
  String details;
  List<String> images;
  DestinationActivities({required this.id,required this.name,required this.county,required this.details,required this.images,});
}
class SiteDetails {
  String id;
  String name;
  String county;
  String contact;
  String details;
  LatLng ?latlng;
  List<LatLng>? geofence;
  String website;
  String location;
  String site_type;
  SiteDetails({required this.id, required this.name,required this.county,required this.contact,required this.details,required this.latlng,required this.geofence,required this.website,required this.location,required this.site_type});
}

class Charges{
  List<AgeGroup> resident;
  List<AgeGroup> nonresident;
  List<Room> ?room_types;
  List<Room> room_order=[];
  Charges({required this.resident,required this.nonresident});
}
class AgeGroup{
  String agegroup;
  String count="0";
  List<Person>  persons=[];
  List<Cost> costs;
  AgeGroup({required this.agegroup, required this.costs});
}
class Cost{
  String currency;
  String amount;
  Cost({required this.currency, required this.amount});
}

class PackageReservation {
  String packageid;
  String package;
  String residence;
  String start_date;
  String end_date;
  String currency;
  String amount_due;
  List<Person> tourist_manifest;
  List<Room> room_order=[];
  String entity_type;
  String addition_infor;
  PackageReservation({ required this.packageid, required this.package, required this.residence, required this.start_date, required this.end_date,   required this.currency, required this.amount_due,  required this.tourist_manifest, required this.entity_type, required this.addition_infor,required this.room_order });
}

class Person{
  String names;
  String nationality;
  String passport;
  String age;
  String agegroup;
  Person({required this.names, required this.nationality, required this.passport, required this.age, required this.agegroup});
}
class Room{
  String room_type;
  String persons;
  Room({required this.room_type, required this.persons,  });
}
class Season{
  int start;
  int end;
  String date;
  String season;
  Season({required this.season,required this.start,required this.end,required this.date  });
}
class VehicleType{
  String brand;
  List<String> type;
  VehicleType({required this.brand, required this.type});
}
