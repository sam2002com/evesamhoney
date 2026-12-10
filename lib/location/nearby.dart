import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../apiaries/apiary_screens.dart';
import '../farms/farm_screens.dart';
import '../hives/hive_screens.dart';

enum SiteKind {
  hive('Hive', Icons.hive, 'hive.read', '/v1/hives'),
  apiary('Apiary', Icons.home_work, 'apiary.read', '/v1/apiaries'),
  farm('Farm', Icons.landscape, 'farm.read', '/v1/farms');

  const SiteKind(this.label, this.icon, this.permission, this.path);
  final String label;
  final IconData icon;
  final String permission;
  final String path;
}

/// A farm, apiary or hive the user may see, with its position when known.
class Site {
  final SiteKind kind;
  final String uuid;
  final String name;
  final String detail;
  final LatLng? point;

  /// The hive has no GPS of its own, so [point] is its apiary's.
  final bool approximate;

  const Site(this.kind, this.uuid, this.name, this.detail, this.point, {this.approximate = false});

  String get title => kind == SiteKind.hive ? 'Hive $name' : name;

  Widget screen() => switch (kind) {
        SiteKind.hive => HiveDetailScreen(uuid: uuid),
        SiteKind.apiary => ApiaryDetailScreen(uuid: uuid),
        SiteKind.farm => FarmDetailScreen(uuid: uuid),
      };

  Map<String, dynamic> toJson() => {
        'k': kind.name, 'u': uuid, 'n': name, 'd': detail,
        'a': point?.latitude, 'o': point?.longitude, 'x': approximate,
      };

  factory Site.fromJson(Map j) => Site(SiteKind.values.byName(j['k']), j['u'], j['n'], j['d'],
      j['a'] == null ? null : LatLng((j['a'] as num).toDouble(), (j['o'] as num).toDouble()),
      approximate: j['x'] == true);
}

LatLng? pointOf(Map row) => row['latitude'] == null || row['longitude'] == null
    ? null
    : LatLng((row['latitude'] as num).toDouble(), (row['longitude'] as num).toDouble());

const _cacheKey = 'ehms_sites';

Future<List<Map>> _all(String path) async {
  final out = <Map>[];
  for (var page = 1; page <= 20; page++) {
    final rows = (await ApiClient.instance.request('GET', path,
        query: {'status': 'active', 'per_page': '100', 'page': '$page'}))['data'] as List;
    out.addAll(rows.cast<Map>());
    if (rows.length < 100) break;
  }
  return out;
}

/// Active sites from the server; the last download is used when it is unreachable.
Future<List<Site>> loadSites() async {
  final session = ApiClient.instance.session;
  final prefs = await SharedPreferences.getInstance();
  final key = '${_cacheKey}_${session?.id}';
  try {
    final apiaryPoints = <String, LatLng?>{};
    final sites = <Site>[];
    // Apiaries before hives: a hive without GPS borrows its apiary's position.
    for (final kind in [SiteKind.farm, SiteKind.apiary, SiteKind.hive]) {
      if (!(session?.can(kind.permission) ?? false)) continue;
      for (final r in await _all(kind.path)) {
        var point = pointOf(r);
        var approximate = false;
        if (kind == SiteKind.apiary) apiaryPoints['${r['uuid']}'] = point;
        if (kind == SiteKind.hive && point == null) {
          point = apiaryPoints['${r['apiary']['uuid']}'];
          approximate = point != null;
        }
        final detail = switch (kind) {
          SiteKind.hive => '${r['apiary']['name']} · ${r['farm']['name']}',
          SiteKind.apiary => '${r['farm']?['name'] ?? ''}',
          SiteKind.farm => '${r['farmer']?['name'] ?? ''}',
        };
        sites.add(Site(kind, '${r['uuid']}', '${kind == SiteKind.hive ? r['number'] : r['name']}', detail, point,
            approximate: approximate));
      }
    }
    await prefs.setString(key, jsonEncode([for (final s in sites) s.toJson()]));
    return sites;
  } on ApiException catch (e) {
    final saved = prefs.getString(key);
    if (e.status != 0 || saved == null) rethrow;
    return [for (final j in jsonDecode(saved) as List) Site.fromJson(j as Map)];
  }
}

Future<void> clearSiteCache() async {
  final prefs = await SharedPreferences.getInstance();
  for (final k in prefs.getKeys().where((k) => k.startsWith(_cacheKey)).toList()) {
    await prefs.remove(k);
  }
}

class LocationUnavailable implements Exception {
  final String message;
  LocationUnavailable(this.message);
  @override
  String toString() => message;
}

/// Replaceable in tests. With [ask] false the user is never prompted.
Future<LatLng> Function({bool ask}) currentLocation = _deviceLocation;

Future<LatLng> _deviceLocation({bool ask = true}) async {
  if (!await Geolocator.isLocationServiceEnabled()) throw LocationUnavailable('Turn on GPS to find nearby sites');
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied && ask) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
    throw LocationUnavailable('Allow location access to find nearby sites');
  }
  try {
    final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 20));
    return LatLng(pos.latitude, pos.longitude);
  } catch (_) {
    throw LocationUnavailable('Could not get a GPS fix');
  }
}

double metres(LatLng a, LatLng b) =>
    Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude);

String distanceLabel(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0)} km';

/// Located sites first by distance from [here]; sites without GPS keep their order at the end.
List<Site> byDistance(Iterable<Site> sites, LatLng? here) {
  final out = sites.toList();
  if (here == null) return out;
  double d(Site s) => s.point == null ? double.infinity : metres(here, s.point!);
  return out..sort((a, b) => d(a).compareTo(d(b)));
}

/// Opens the phone's maps app (or the browser) with a driving route from the current position.
Future<void> openDirections(BuildContext context, LatLng to) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.https('www.google.com', '/maps/dir/',
      {'api': '1', 'destination': '${to.latitude},${to.longitude}', 'travelmode': 'driving'});
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Could not open a maps app')));
}
