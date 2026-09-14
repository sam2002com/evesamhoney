import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LaQuete/client/notifications_screen.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;

/// Notifications belong to the device.
///
/// They used to be fetched on every visit and shown only if the server
/// answered, so a traveller with no signal was told the server could not be
/// reached where their messages should have been. And there was no way to get
/// rid of one. This covers both: what is held locally, and what happens when
/// the traveller clears something.

class _Api extends app_http.HttpClient {
  List<List<String>> rows;
  bool offline;
  int calls = 0;

  _Api(this.rows, {this.offline = false});

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    calls += 1;
    if (offline) return '';
    final unread = rows.where((r) => r[6].trim().isEmpty).length;
    return jsonEncode({'status': 'Ok', 'unread': unread, 'data': rows});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async => '';
}

/// 0 id, 1 type, 2 title, 3 body, 4 reservationid, 5 invoiceid, 6 read_at,
/// 7 created_at
List<String> row(String id, {String read = '', String created = '2026-09-01'}) =>
    [id, 'booking', 'Title $id', 'Body $id', '', '', read, created];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    config.Globals.deviceid = 'TEST-DEVICE';
    NotificationCentre.instance.unread.value = 0;
  });

  group('the device keeps them', () {
    test('a sync writes them down', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2', read: 'read')]);
      final items = await NotificationCentre.instance.sync();
      expect(items.length, 2);
      expect(await NotificationStore.read(), hasLength(2));
    });

    test('and they are there without asking the server again', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();

      final offline = _Api([], offline: true);
      config.Globals.httpClientOverride = offline;
      final cached = await NotificationCentre.instance.cached();
      expect(cached.length, 2);
      expect(offline.calls, 0, reason: 'cached() must not touch the network');
    });

    test('an unreachable server leaves what was already there', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();

      config.Globals.httpClientOverride = _Api([], offline: true);
      final items = await NotificationCentre.instance.sync();
      expect(items.length, 2, reason: 'no signal is not the same as no messages');
    });

    test('the badge counts what is on the device', () async {
      config.Globals.httpClientOverride =
          _Api([row('1'), row('2', read: 'read'), row('3')]);
      await NotificationCentre.instance.sync();
      expect(NotificationCentre.instance.unread.value, 2);
    });

    test('older ones the server no longer sends are kept', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();

      // The server only returns the most recent few.
      config.Globals.httpClientOverride = _Api([row('3')]);
      final items = await NotificationCentre.instance.sync();
      expect(items.map((e) => e.id).toSet(), {'1', '2', '3'});
    });

    test('and the server wins on read state', () async {
      config.Globals.httpClientOverride = _Api([row('1')]);
      await NotificationCentre.instance.sync();
      expect(NotificationCentre.instance.unread.value, 1);

      config.Globals.httpClientOverride = _Api([row('1', read: 'read')]);
      await NotificationCentre.instance.sync();
      expect(NotificationCentre.instance.unread.value, 0);
    });
  });

  group('clearing', () {
    test('removes one', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();

      final left = await NotificationCentre.instance.clearItems(id: '1');
      expect(left.map((e) => e.id), ['2']);
      expect(await NotificationStore.read(), hasLength(1));
    });

    test('and it does not come back on the next sync', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();
      await NotificationCentre.instance.clearItems(id: '1');

      // The server still has it.
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      final items = await NotificationCentre.instance.sync();
      expect(items.map((e) => e.id), ['2'],
          reason: 'what the traveller cleared stays cleared');
    });

    test('clearing all empties the list and the badge', () async {
      config.Globals.httpClientOverride =
          _Api([row('1'), row('2'), row('3', read: 'read')]);
      await NotificationCentre.instance.sync();

      final left = await NotificationCentre.instance.clearItems();
      expect(left, isEmpty);
      expect(NotificationCentre.instance.unread.value, 0);
      expect(await NotificationStore.read(), isEmpty);
    });

    test('and none of them return', () async {
      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      await NotificationCentre.instance.sync();
      await NotificationCentre.instance.clearItems();

      config.Globals.httpClientOverride = _Api([row('1'), row('2')]);
      expect(await NotificationCentre.instance.sync(), isEmpty);
    });

    test('a new one still arrives after a clear all', () async {
      config.Globals.httpClientOverride = _Api([row('1')]);
      await NotificationCentre.instance.sync();
      await NotificationCentre.instance.clearItems();

      config.Globals.httpClientOverride = _Api([row('1'), row('9')]);
      final items = await NotificationCentre.instance.sync();
      expect(items.map((e) => e.id), ['9'],
          reason: 'clearing must not deafen the traveller to everything after');
    });

    test('clearing what is not there changes nothing', () async {
      config.Globals.httpClientOverride = _Api([row('1')]);
      await NotificationCentre.instance.sync();
      final left = await NotificationCentre.instance.clearItems(id: 'no-such');
      expect(left.map((e) => e.id), ['1']);
    });
  });

  group('storage that cannot be read', () {
    test('is treated as empty rather than crashing', () async {
      SharedPreferences.setMockInitialValues({'notifications_items': 'not json'});
      expect(await NotificationStore.read(), isEmpty);
    });

    test('and a sync rebuilds it', () async {
      SharedPreferences.setMockInitialValues({'notifications_items': '{"nope":1}'});
      config.Globals.httpClientOverride = _Api([row('1')]);
      final items = await NotificationCentre.instance.sync();
      expect(items, hasLength(1));
    });
  });
}
