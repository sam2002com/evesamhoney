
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
import '../localization/app_language_controller.dart';
import 'dart:math' as math;

import '../payments/payment_paypal.dart';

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
List<Invoice> invoices=[];


List<GlobalKey<ExpansionTileCardState>> analysisCardKey=[];
String year="";
String month="";
List <double> value=[];
bool busy=false;
bool loaded=false;

PackageReservation ?packageReservation;

class ReservationInvoices extends StatefulWidget  {
  String reservationid;
  String package_name;
  List<String> profile_image;
  ReservationInvoices({required this.reservationid,required this.package_name,required this.profile_image   });
  @override
  MyApp createState() =>  MyApp() ;
}

class MyApp extends State<ReservationInvoices> with TickerProviderStateMixin, SafeStateMixin {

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
                Container(
                    margin: EdgeInsets.only(left: 20, right: 20, bottom: 10),
                    child: Text(appLanguage.tr('invoices_title'))
                ),
                Container(
                  margin: EdgeInsets.only(left: 20, right: 20),
                  child: Column(

                      children:[Container(child: SizedBox( height: 10,),)]..addAll(invoices! .map((e) => Container(
                        margin: EdgeInsets.all(5),
                        child: SizedBox(
                          height: 80,
                          child: Card(
                            elevation: 5,
                            child: ClipRRect(
                              borderRadius: const BorderRadius.all(Radius.circular(12)),
                              child: Container(
                                padding: EdgeInsets.all(1),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                ),
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                                  child: Stack(
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,

                                        children: [
                                          Container(
                                            height: 80,
                                            width: 100,
                                            child: ClipRRect(
                                              child: FittedBox(
                                                fit: BoxFit.cover,
                                                child: widget.profile_image.length>0?   Image.network( "${Globals.server}${widget.profile_image[0]}"  ,    ):Image.asset("assets/images/pending_doc_due.png",  ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 10,),
                                          Expanded(
                                            child: Container(
                                              margin: EdgeInsets.all(5),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Text("${e.invoice_no}", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, overflow: TextOverflow.ellipsis ),),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                Text("${AppLanguageController.instance.translateDerivedText('invoice date')}: ", style: TextStyle(  fontSize: 12 )),
                                                                Text("${e.dated}", style: TextStyle(  fontSize: 12, fontWeight: FontWeight.bold )),

                                                              ],
                                                            ),
                                                            Row(
                                                              children: [
                                                                Text("${AppLanguageController.instance.translateDerivedText('amount')}(${e.currency}): ", style: TextStyle(  fontSize: 12 )),
                                                                Text("${e.amount_due}", style: TextStyle(  fontSize: 12, fontWeight: FontWeight.bold )),

                                                              ],
                                                            ),

                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),

                                                ],
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 10,),
                                          Icon(Icons.forward),
                                        ],
                                      ),
                                      Positioned.fill(child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          splashColor: Globals.swatchColor.withOpacity(0.4),
                                          onTap: (){

                                             Navigator.of(context).push(MaterialPageRoute( builder: (context) => PaypalPayment(invoice_id: e.id, package_name: widget.package_name, ),)).then((value){
                                              if(value==true){
                                                Navigator.of(context).pop(true);
                                              }else{
                                                fetchInvoices(widget.reservationid);
                                              }
                                            });
                                          },
                                        ),
                                      ))
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )).toList())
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
        });

      }else{
        if(mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text("Error"),
                content: Text("${http_response["statusMessage"]}"),
                actions: <Widget>[
                  ElevatedButton(child: const Text('Ok'),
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
                title: const Text("Error"),
                content: Text("${http_response["statusMessage"]}"),
                actions: <Widget>[
                  ElevatedButton(child: const Text('Ok'),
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





