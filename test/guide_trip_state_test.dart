import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LaQuete/guide/guide_trip_state.dart';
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

void main() {
  group('currentLeg', () {
    test('the leg in progress is NOW', () {
      final leg = currentLeg([_leg('1', 'done'), _leg('2', 'in_progress'), _leg('3', 'pending')]);
      expect(leg!.index, 1);
      expect(leg.isNow, true);
    });

    test('with nothing in progress, the first unfinished leg is NEXT', () {
      final leg = currentLeg([_leg('1', 'done'), _leg('2', 'pending'), _leg('3', 'pending')]);
      expect(leg!.index, 1);
      expect(leg.isNow, false);
    });

    test('a leg in progress wins over an earlier unfinished one', () {
      final leg = currentLeg([_leg('1', 'pending'), _leg('2', 'in_progress')]);
      expect(leg!.index, 1);
      expect(leg.isNow, true);
    });

    test('a finished trip and an empty one have no current leg', () {
      expect(currentLeg([_leg('1', 'done'), _leg('2', 'done')]), isNull);
      expect(currentLeg([]), isNull);
    });

    test('status text is read forgivingly', () {
      expect(currentLeg([_leg('1', ' IN_PROGRESS ')])!.isNow, true);
      expect(currentLeg([_leg('1', ' Done ')]), isNull);
    });
  });

  group('syncFreshness', () {
    final now = DateTime(2026, 9, 20, 12, 0, 0);

    test('a recent good load is live', () {
      expect(syncFreshness(now.subtract(const Duration(seconds: 20)), failing: false, now: now),
          SyncFreshness.live);
    });

    test('data older than the poll can explain is stale', () {
      expect(syncFreshness(now.subtract(const Duration(minutes: 5)), failing: false, now: now),
          SyncFreshness.stale);
    });

    test('a failing refresh is offline however recent the last good one was', () {
      expect(syncFreshness(now.subtract(const Duration(seconds: 5)), failing: true, now: now),
          SyncFreshness.offline);
    });

    test('never having loaded is offline', () {
      expect(syncFreshness(null, failing: false, now: now), SyncFreshness.offline);
    });
  });

  group('syncAgeText', () {
    final now = DateTime(2026, 9, 20, 12, 0, 0);

    test('reads in the units a person would use', () {
      expect(syncAgeText(now.subtract(const Duration(seconds: 30)), now: now), 'just now');
      expect(syncAgeText(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
      expect(syncAgeText(now.subtract(const Duration(hours: 3)), now: now), '3 h ago');
      expect(syncAgeText(now.subtract(const Duration(days: 2)), now: now), '2 d ago');
      expect(syncAgeText(null, now: now), 'never');
    });
  });

  group('GuideTripCache', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('nothing saved is nothing loaded', () async {
      expect(await GuideTripCache.load('11'), isNull);
    });

    test('a saved booking comes back as it went in, with its time', () async {
      final data = <dynamic>['11', 'Safari', ['a', 'b']];
      await GuideTripCache.save('11', data);
      final loaded = await GuideTripCache.load('11');
      expect(loaded!.data, data);
      expect(DateTime.now().difference(loaded.savedAt).inSeconds < 5, true);
    });

    test('bookings are kept apart', () async {
      await GuideTripCache.save('11', <dynamic>['eleven']);
      await GuideTripCache.save('12', <dynamic>['twelve']);
      expect((await GuideTripCache.load('11'))!.data, <dynamic>['eleven']);
      expect((await GuideTripCache.load('12'))!.data, <dynamic>['twelve']);
    });

    test('a newer save replaces the older one', () async {
      await GuideTripCache.save('11', <dynamic>['old']);
      await GuideTripCache.save('11', <dynamic>['new']);
      expect((await GuideTripCache.load('11'))!.data, <dynamic>['new']);
    });

    test('a damaged entry is treated as nothing, not a crash', () async {
      SharedPreferences.setMockInitialValues({'guide_booking_v1_11': '{not json'});
      expect(await GuideTripCache.load('11'), isNull);
      SharedPreferences.setMockInitialValues({'guide_booking_v1_11': '{"savedAt":"x","data":1}'});
      expect(await GuideTripCache.load('11'), isNull);
    });
  });
}
