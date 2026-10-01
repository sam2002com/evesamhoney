import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LaQuete/guide/guide_itinerary_screen.dart' as guide;
import 'package:LaQuete/guide/guide_trip_state.dart';
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:LaQuete/models/booking_models.dart';

BookingItineraryItem _leg(String id, String status) => BookingItineraryItem(
      id: id,
      day: '1',
      dayDescription: '',
      destinationType: 'Site',
      destination: 'Stop $id',
      activities: '',
      travelStartTime: '',
      travelEndTime: '',
      destinationStartTime: '',
      destinationEndTime: '',
      destinationIndex: 1,
      progressStatus: status,
    );

PendingProgress _pending(String dest, String status, {String notes = '', DateTime? at}) =>
    PendingProgress.now(destinationId: dest, destinationIndex: 1, status: status, notes: notes, at: at);

void main() {
  group('queueWith', () {
    test('keeps updates in the order they were made', () {
      final q = queueWith(queueWith([], _pending('1', 'in_progress')), _pending('1', 'done'));
      expect(q.map((e) => e.status), ['in_progress', 'done']);
    });

    test('the same thing twice keeps the first time and refreshes the note', () {
      final first = _pending('1', 'in_progress', at: DateTime(2026, 9, 20, 9, 0));
      final again = _pending('1', 'in_progress', notes: 'gate open', at: DateTime(2026, 9, 20, 9, 5));
      final q = queueWith([first], again);
      expect(q, hasLength(1));
      expect(q.single.occurredAt, DateTime(2026, 9, 20, 9, 0));
      expect(q.single.notes, 'gate open');
    });

    test('an empty note does not wipe the one already kept', () {
      final first = _pending('1', 'done', notes: 'all well');
      final q = queueWith([first], _pending('1', 'done'));
      expect(q.single.notes, 'all well');
    });

    test('different legs are kept apart', () {
      final q = queueWith(queueWith([], _pending('1', 'done')), _pending('2', 'done'));
      expect(q, hasLength(2));
    });
  });

  group('withPendingProgress', () {
    test('shows a leg marked with no signal as marked, stamped when it was done', () {
      final at = DateTime(2026, 9, 20, 14, 5, 9);
      final out = withPendingProgress([_leg('1', 'pending'), _leg('2', 'pending')], [_pending('2', 'in_progress', at: at)]);
      expect(out[0].progressStatus, 'pending');
      expect(out[1].progressStatus, 'in_progress');
      expect(out[1].startedAt, '2026-09-20 14:05:09');
    });

    test('a start and a finish waiting together end as done', () {
      final out = withPendingProgress([_leg('1', 'pending')], [
        _pending('1', 'in_progress', at: DateTime(2026, 9, 20, 9)),
        _pending('1', 'done', notes: 'fine', at: DateTime(2026, 9, 20, 11)),
      ]);
      expect(out.single.progressStatus, 'done');
      expect(out.single.startedAt, '2026-09-20 09:00:00');
      expect(out.single.completedAt, '2026-09-20 11:00:00');
      expect(out.single.notes, 'fine');
    });

    test('never lowers a leg the server already has as done', () {
      final out = withPendingProgress([_leg('1', 'done')], [_pending('1', 'in_progress')]);
      expect(out.single.progressStatus, 'done');
    });

    test('leaves everything else about the leg alone', () {
      final before = _leg('1', 'pending');
      final after = withPendingProgress([before], [_pending('1', 'done')]).single;
      expect(after.destination, before.destination);
      expect(after.id, before.id);
    });

    test('with nothing waiting it is the same list', () {
      final items = [_leg('1', 'pending')];
      expect(identical(withPendingProgress(items, []), items), isTrue);
    });
  });

  group('PendingProgress', () {
    test('survives being written down and read back', () {
      final e = _pending('7', 'done', notes: 'ok', at: DateTime(2026, 9, 20, 10, 30));
      final back = PendingProgress.fromJson(jsonDecode(jsonEncode(e.toJson())));
      expect(back!.destinationId, '7');
      expect(back.status, 'done');
      expect(back.notes, 'ok');
      expect(back.occurredAt, DateTime(2026, 9, 20, 10, 30));
    });

    test('a damaged or unknown entry is dropped, not a crash', () {
      expect(PendingProgress.fromJson('nonsense'), isNull);
      expect(PendingProgress.fromJson({'status': 'exploded', 'occurredAt': '2026-09-20T10:00:00', 'destinationId': '1'}), isNull);
      expect(PendingProgress.fromJson({'status': 'done', 'occurredAt': 'never', 'destinationId': '1'}), isNull);
      expect(PendingProgress.fromJson({'status': 'done', 'occurredAt': '2026-09-20T10:00:00'}), isNull);
    });

    test('the screen stamp reads as a plain date and time', () {
      expect(progressStamp(DateTime(2026, 1, 2, 3, 4, 5)), '2026-01-02 03:04:05');
    });

    test('what goes to the server is seconds since 1970', () {
      expect(progressEpoch(DateTime.utc(2026, 1, 2, 3, 4, 5)), 1767323045);
    });
  });

  group('GuideProgressQueue', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('keeps what is added, per booking, and forgets what is sent', () async {
      final a = _pending('1', 'in_progress');
      final b = _pending('1', 'done');
      await GuideProgressQueue.add('10', a);
      await GuideProgressQueue.add('10', b);
      await GuideProgressQueue.add('11', _pending('9', 'done'));
      expect((await GuideProgressQueue.load('10')).map((e) => e.status), ['in_progress', 'done']);
      expect(await GuideProgressQueue.load('11'), hasLength(1));

      await GuideProgressQueue.remove('10', a.id);
      expect((await GuideProgressQueue.load('10')).single.status, 'done');
      await GuideProgressQueue.remove('10', b.id);
      expect(await GuideProgressQueue.load('10'), isEmpty);
    });

    test('a damaged store reads as empty', () async {
      SharedPreferences.setMockInitialValues({'guide_progress_queue_v1_10': '{not json'});
      expect(await GuideProgressQueue.load('10'), isEmpty);
    });
  });

  testWidgets('an update made with no signal is kept, shown, and sent when signal returns', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final fake = _GuideFake();
    guide.httpClient = fake;

    await tester.pumpWidget(MaterialApp(home: guide.GuideItineraryScreen(bookingId: '1')));
    await tester.pumpAndSettle();

    // Offline: the guide starts the leg.
    fake.online = false;
    await tester.tap(find.text('Start').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved on this phone'), findsOneWidget);
    expect(find.textContaining('1 update waiting to send'), findsOneWidget);
    expect(fake.updates, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('guide_progress_queue_v1_1')!) as List, hasLength(1));

    // Signal returns: Retry sends it, once, with the time it was done.
    fake.online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(fake.updates, hasLength(1));
    expect(fake.updates.single['status'], 'in_progress');
    expect(fake.updates.single['destination_id'], '101');
    expect(fake.updates.single['occurred_at'], isA<int>());
    expect((fake.updates.single['occurred_at'] as int) > 1700000000, isTrue);
    expect(prefs.getString('guide_progress_queue_v1_1'), isNull);
    expect(find.textContaining('update waiting'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}

class _GuideFake extends app_http.HttpClient {
  bool online = true;
  String serverStatus = 'pending';
  final List<Map<String, dynamic>> updates = [];

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    final payload = jsonDecode(param.substring(4)) as Map<String, dynamic>;
    if (!online) {
      return '{"res":"network","status":"Network Error","statusCode":"0","statusMessage":"Connection error","data":""}';
    }
    if (payload['do'] == 'update_itinerary_progress') {
      updates.add(payload);
      serverStatus = '${payload['status']}';
      return jsonEncode({'status': 'Ok', 'data': '', 'statusMessage': 'Progress updated successfully'});
    }
    if (payload['do'] == 'get_booking_details') {
      return jsonEncode({
        'status': 'Ok',
        'data': [
          '1', '10', 'Serengeti Safari', '2026-08-01', '2026-08-05', '2', 1, [],
          [
            ['101', '1', 'Arrival', 'park', 'Nairobi National Park', '[]', '08:00', '09:00', '09:30', '12:30', '1', serverStatus, '', '', '', '', '', '', '', '', ''],
          ],
          [],
          '1000',
        ],
      });
    }
    return jsonEncode({'status': 'Ok', 'data': []});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async =>
      jsonEncode({'status': 'Ok', 'data': []});
}
