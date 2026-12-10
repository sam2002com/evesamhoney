import 'dart:convert';

import 'package:evesamhoney/api/api_client.dart';
import 'package:evesamhoney/harvests/harvest_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('lists harvests from /v1/harvests and lets an administrator reverse one', (t) async {
    FlutterSecureStorage.setMockInitialValues({'ehms_token': 't'});
    ApiClient.instance.session = Session(1, 'A', 'administrator', {'harvest.read', 'harvest.reverse'});
    var status = 'posted';
    Map harvest() => {
          'uuid': 'u1', 'batch_no': 'B2026-000001', 'honey_net_kg': 7.5, 'harvested_on': '2026-12-10',
          'hive': {'number': 'H1'}, 'status': status, 'cycle_completed': true,
        };
    final calls = <String>[];
    ApiClient.instance.useHttpClient(MockClient((r) async {
      calls.add('${r.method} ${r.url.path.split('index.php').last}');
      if (r.method == 'POST') {
        expect(jsonDecode(r.body)['reason'], 'Wrong hive');
        expect(r.headers['Idempotency-Key'], isNotEmpty);
        status = 'reversed';
      }
      final one = r.url.path.contains('/u1');
      return http.Response(jsonEncode(one ? {'data': harvest()} : {'data': [harvest()], 'meta': {'total': 1}}), 200);
    }));

    await t.pumpWidget(const MaterialApp(home: HarvestListScreen()));
    await t.pumpAndSettle();
    expect(find.textContaining('B2026-000001'), findsOneWidget);

    await t.tap(find.textContaining('B2026-000001'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Reverse harvest'), 200);
    await t.ensureVisible(find.text('Reverse harvest'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reverse harvest'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Wrong hive');
    await t.tap(find.text('Reverse'));
    await t.pumpAndSettle();

    expect(find.text('Reverse harvest'), findsNothing);
    expect(calls, containsAllInOrder(['GET /v1/harvests', 'GET /v1/harvests/u1', 'POST /v1/harvests/u1/reverse']));
  });
}
