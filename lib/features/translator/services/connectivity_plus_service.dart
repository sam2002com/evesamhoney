import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import 'connectivity_service.dart';

class ConnectivityPlusService implements ConnectivityService {
  final http.Client _client;

  ConnectivityPlusService({http.Client? client}) : _client = client ?? http.Client();

  @override
  Future<bool> hasInternetConnection() async {
    final connectivity = await Connectivity().checkConnectivity();
    final online = connectivity.any((result) => result != ConnectivityResult.none);
    if (!online) {
      return false;
    }

    try {
      final response = await _client
          .head(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode >= 200 && response.statusCode < 400;
    } catch (_) {
      return false;
    }
  }
}
