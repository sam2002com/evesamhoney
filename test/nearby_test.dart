import 'dart:convert';

import 'package:evesamhoney/api/api_client.dart';
import 'package:evesamhoney/location/nearby.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sorts by distance, borrows the apiary position and works from the cache offline', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'ehms_token': 't'});
    ApiClient.instance.session = Session(1, 'A', 'administrator', {'hive.read', 'apiary.read'});
    var offline = false;
    ApiClient.instance.useHttpClient(MockClient((r) async {
      if (offline) throw http.ClientException('offline');
      final hive = r.url.path.endsWith('/v1/hives');
      final apiary = {'uuid': 'a1', 'name': 'River', 'latitude': -1.0, 'longitude': 37.0};
      final rows = hive
          ? [
              {'uuid': 'far', 'number': 'H2', 'latitude': -1.5, 'longitude': 37.0, 'apiary': apiary, 'farm': {'name': 'F'}},
              {'uuid': 'nogps', 'number': 'H1', 'latitude': null, 'longitude': null, 'apiary': apiary, 'farm': {'name': 'F'}},
            ]
          : [apiary];
      return http.Response(jsonEncode({'data': rows}), 200);
    }));

    const here = LatLng(-1.0, 37.001);
    final hives = byDistance((await loadSites()).where((s) => s.kind == SiteKind.hive), here);
    expect([for (final s in hives) s.uuid], ['nogps', 'far']);
    expect(hives.first.approximate, isTrue);
    expect(distanceLabel(metres(here, hives.first.point!)), '111 m');

    offline = true;
    expect((await loadSites()).length, 3);
    await clearSiteCache();
    await expectLater(loadSites(), throwsA(isA<ApiException>()));
  });
}
