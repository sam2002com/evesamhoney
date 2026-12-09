import 'dart:convert';

import '../api/api_client.dart';
import '../config.dart';
import '../httpclient.dart';

class HoneyApiException implements Exception {
  final String message;
  HoneyApiException(this.message);
  @override
  String toString() => message;
}

/// One call to appi/get_honey.php. Returns the "data" part of an Ok response.
Future<dynamic> honeyCall(String op, [Map<String, dynamic>? params]) async {
  final body = {
    "HTTP_USER_AGENT": "ANDROID",
    "act": "get_honey",
    "do": op,
    ...?params,
  };
  final response = await HttpClient().postPage(
    "${Globals.server}get_honey.php",
    "rid=${Uri.encodeQueryComponent(jsonEncode(body))}",
    {
      "Content-Type": "application/x-www-form-urlencoded",
      "Authorization": "Bearer ${await ApiClient.instance.token() ?? ''}",
    },
  );
  if (response.isEmpty) {
    throw HoneyApiException("No response from the server");
  }
  final decoded = jsonDecode(response);
  if (decoded is! Map || decoded["status"] != "Ok") {
    throw HoneyApiException(
        (decoded is Map ? decoded["statusMessage"] : null)?.toString() ??
            "Request failed");
  }
  return decoded["data"];
}
