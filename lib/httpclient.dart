import 'dart:async';
import 'log.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'config.dart';
Globals globals=new Globals();

class HttpClient {
  /// How long any single request may take before it is abandoned.
  ///
  /// There was no timeout at all, so a request to an unreachable host - the
  /// wrong LAN, wifi dropping mid-request, the server down - hung until the
  /// operating system gave up, which on Android can be minutes. Every screen
  /// that waits on a fetch appeared to load forever. On failure the same
  /// "Connection error" envelope the catch already returned is used, so every
  /// existing caller handles it exactly as before.
  static const Duration requestTimeout = Duration(seconds: 20);

  Future<String> postPage(String url, String param, Map<String, String> headers) async {
      http.Response response;
      try {
        response = await http.post(Uri.parse(url),
            headers: headers,
            body: param).timeout(requestTimeout);
        if (response.statusCode == 200) {
          //print ("-----> Cookie ${response.headers['set-cookie']}");
          return response.body;
        } else {
          appLog(response.body);
          return '{"res":"network","status":"System Error","statusCode":"0","statusMessage":"Connection error","data":""}';
        }
      } on TimeoutException {
        appLog("Request timed out after ${requestTimeout.inSeconds}s: $url");
        return '{"res":"network","status":"Network Error","statusCode":"0","statusMessage":"Connection error","data":""}';
      } catch (e ) {
        appLog(e.toString());
        return '{"res":"network","status":"Network Error","statusCode":"0","statusMessage":"Connection error","data":""}';
      }

  }

  Future<String> getPage(String url, Map<String, String> headers) async {

      http.Response response;
      try {
        // Same reasoning as postPage: without this an unreachable host hangs
        // the caller indefinitely.
        response = await http.get(Uri.parse(url),
            headers: headers).timeout(requestTimeout);
        if (response.statusCode == 200) {
          appLog(response.body);
          return response.body;
        } else {
          appLog(response.body);
          return '{"res":"network","status":"System Error","statusCode":"0","statusMessage":"Connection error","data":""}';
        }
      } catch (e) {
        //print("||--> $e");
        return '{"res":"network","status":"Network Error","statusCode":"0","statusMessage":"Connection error","data":""}';
      }
  }

  fileUpload(String url, String complaintid, String ticket_number, File file) async {
    //print("==> File upload ");
    var request = http.MultipartRequest("POST", Uri.parse(url));
    request.fields["imei"] = Globals.deviceid;
    request.fields["complaintid"] = complaintid;
    request.fields["ticket_number"] = ticket_number;
    request.fields["act"] = "upload_photo";
    var pic = await http.MultipartFile.fromPath("product_photo", file.path);
    request.files.add(pic);
    var response = await request.send();
    var responseData = await response.stream.toBytes();
    var responseString = String.fromCharCodes(responseData);
    //print(responseString);
  }

  Future <String> profilePhotoUpload(String url, File file, String clientid) async {
    //print("==> File upload ");
    var request = http.MultipartRequest("POST", Uri.parse(url));
    request.fields["imei"] = Globals.deviceid;
    request.fields["act"] = "upload_photo";
    request.fields["clientid"] = clientid;
    var pic = await http.MultipartFile.fromPath("profile_photo", file.path);
    request.files.add(pic);
    var response = await request.send();
    var responseData = await response.stream.toBytes();
    var responseString = String.fromCharCodes(responseData);
    appLog(responseString);
    Map<String, dynamic> http_response = json.decode(responseString);
    if (http_response["status"] == "Ok") {
      if (http_response["statusCode"] == "1") {
        //names,email,mobile,idnumber,'v'
        return http_response["data"];
      }else{
        return "";
      }
    }else{
      return "";
    }
  }

  Future <String> siteUploadProfileImage(String url, File file, BuildContext context) async {
    //print("==> File upload ");
    globals.showProgressDialogue(context, true);
    var request = http.MultipartRequest("POST", Uri.parse(url));
    request.fields["imei"] = Globals.deviceid;
    request.fields["clientid"] = Globals.id;
    var pic = await http.MultipartFile.fromPath("profile_photo", file.path);
    request.files.add(pic);
    var response = await request.send();
    var responseData = await response.stream.toBytes();
    var responseString = String.fromCharCodes(responseData);
    appLog(responseString);
    Map<String, dynamic> http_response = json.decode(responseString);
    globals.showProgressDialogue(context, false);
    if (http_response["status"] == "Ok") {
      if (http_response["statusCode"] == "1") {
        return http_response["data"];
      }else{
        return "";
      }
    }else{
      return "";
    }
  }



  /// A traveller's own identity document going up as multipart.
  ///
  /// Not through postPage like every other traveller call: that endpoint takes
  /// one urlencoded JSON field, and a 5MB scan base64'd into a request body
  /// would not survive a hotel wifi. Returns the server's message on failure
  /// so the screen can say what was actually wrong, and "" only when the
  /// response itself made no sense.
  /// A photograph attached to a wildlife sighting.
  ///
  /// Multipart for the same reason as the traveller documents: a photo encoded
  /// into a JSON body does not survive a connection in a park. Returns the
  /// server's message on failure so the caller can decide whether it matters -
  /// for a sighting it does not, the announcement is already out.
  Future<String> sightingPhotoUpload(
      String url, File file, String sightingId) async {
    try {
      var request = http.MultipartRequest("POST", Uri.parse(url));
      request.fields["imei"] = Globals.deviceid;
      request.fields["act"] = "upload_sighting_photo";
      request.fields["sightingid"] = sightingId;
      request.files.add(await http.MultipartFile.fromPath("photo", file.path));

      var response = await request.send().timeout(const Duration(minutes: 2));
      var body = utf8.decode(await response.stream.toBytes(), allowMalformed: true);
      Map<String, dynamic> decoded = json.decode(body);
      if (decoded["status"] == "Ok" && decoded["statusCode"] == "1") return "";
      return "${decoded["statusMessage"] ?? ""}";
    } catch (_) {
      return "Could not upload that photo.";
    }
  }

  Future<String> travellerDocumentUpload(
      String url,
      File file,
      String docType,
      String docNumber,
      String issuingCountry,
      String expiresOn) async {
    try {
      var request = http.MultipartRequest("POST", Uri.parse(url));
      request.fields["imei"] = Globals.deviceid;
      request.fields["act"] = "upload_document";
      request.fields["doc_type"] = docType;
      request.fields["doc_number"] = docNumber;
      request.fields["issuing_country"] = issuingCountry;
      request.fields["expires_on"] = expiresOn;
      request.files
          .add(await http.MultipartFile.fromPath("doc_file", file.path));

      var response = await request.send().timeout(const Duration(minutes: 2));
      var responseString =
          utf8.decode(await response.stream.toBytes(), allowMalformed: true);
      Map<String, dynamic> decoded = json.decode(responseString);
      if (decoded["status"] == "Ok" && decoded["statusCode"] == "1") return "";
      return "${decoded["statusMessage"] ?? ""}";
    } catch (_) {
      return "Could not upload that. Please try again.";
    }
  }

  Future <String> clientDocumentUpload(String url, File file, String clientid,String qualification_type,String details) async {
    //print("==> File upload ");
    var request = http.MultipartRequest("POST", Uri.parse(url));
    request.fields["imei"] = Globals.deviceid;
    request.fields["act"] = "upload_photo";
    request.fields["clientid"] = clientid;
    request.fields["details"] = details;
    request.fields["qualification_type"] = qualification_type;
    var pic = await http.MultipartFile.fromPath("attachment_photo", file.path);
    request.files.add(pic);
    var response = await request.send();
    var responseData = await response.stream.toBytes();
    var responseString = String.fromCharCodes(responseData);
    appLog(responseString);
    Map<String, dynamic> http_response = json.decode(responseString);
    if (http_response["status"] == "Ok") {
      if (http_response["statusCode"] == "1") {
        //names,email,mobile,idnumber,'v'
        return http_response["data"];
      }else{
        return "";
      }
    }else{
      return "";
    }
  }



}