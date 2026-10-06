import 'dart:convert';

import 'package:LaQuete/client/custom_booking_screen.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart';
import 'package:LaQuete/itinerary_planner.dart';
import 'package:LaQuete/localization/app_language_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeClient extends HttpClient {
  int submissions = 0;

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    final payload = jsonDecode(param.substring(4)) as Map<String, dynamic>;
    if (payload['do'] == 'reserve_custom_booking') submissions++;
    if (payload['do'] == 'load_transit_booking_data') {
      return jsonEncode({'status': 'Ok', 'data': {
        'airports': [
          ['1', 'Departure A', '', '', '', '', 'Airport', '', [], []],
          ['2', 'Arrival B', '', '', '', '', 'Airport', '', [], []],
        ],
        'sgr_stations': [],
        'routes': [{'id': '7', 'type': 'Flight', 'originid': '1', 'origin': 'Departure A', 'destinationid': '2', 'destination': 'Arrival B', 'duration_minutes': 65}],
      }});
    }
    if (payload['do'] == 'load_sites') {
      return jsonEncode({'status': 'Ok', 'data': [
        ['site-1', 'Amboseli', '', '', '', '', 'Game park', '', [], []],
        ['site-2', 'Karen Museum', '', '', '', '', 'Museum', '', [], []],
      ]});
    }
    if (payload['do'] == 'load_hotels') {
      return jsonEncode({'status': 'Ok', 'data': [
        ['hotel-1', 'Test Lodge', '', '', '', '', 'Lodge', '', [], ['Breakfast'], ['Double'], ['Half board']],
      ]});
    }
    return jsonEncode({'status': 'Ok', 'data': url.endsWith('get_settings.php') ? '{}' : [], 'branding': []});
  }
}

void main() {
  late _FakeClient client;
  late HttpClient previousConfigClient;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    client = _FakeClient();
    previousConfigClient = config.configHttpClient;
    config.configHttpClient = client;
    config.Globals.httpClientOverride = client;
    config.Globals.server = 'http://fake.local/';
    config.Globals.id = 'ux-test';
    config.Globals.names = 'Private Traveller';
    config.Globals.mobile = 'PRIVATE-PHONE';
    config.Globals.email = 'private@example.com';
  });
  tearDown(() {
    config.configHttpClient = previousConfigClient;
    config.Globals.httpClientOverride = null;
  });

  testWidgets('route editor reveals custom terminals only for Custom route', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [{'kind': 'airport', 'entity': '2', 'day': 1, 'days': 1, 'route': '7', 'route_origin': '1', 'travel': 'Tour vehicle'}],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final journey = find.textContaining('Air transport: Departure A');
    await tester.ensureVisible(journey.first);
    await tester.tap(journey.first);
    await tester.pumpAndSettle();
    expect(find.text('Source terminal'), findsNothing);
    final route = find.ancestor(of: find.text('Route'), matching: find.byType(DropdownButtonFormField<String>));
    await tester.ensureVisible(route);
    await tester.tap(route);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom route').last);
    await tester.pumpAndSettle();
    expect(find.text('Source terminal'), findsOneWidget);
    expect(find.text('Destination terminal'), findsOneWidget);
    await tester.ensureVisible(route);
    await tester.tap(route);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Departure A → Arrival B · 65 min').last);
    await tester.pumpAndSettle();
    expect(find.text('Source terminal'), findsNothing);
    expect(find.text('Destination terminal'), findsNothing);
    await tester.tap(find.text('Done').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final draft = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    expect(draft['stops'][0]['route'], '7');
    expect(draft['stops'][0]['route_origin'], '1');
    expect(draft['stops'][0]['kind'], 'airport');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('incomplete request stays editable and saves no personal fields', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Review request'), findsOneWidget);
    expect(find.text('Add your first destination'), findsOneWidget);
    await tester.tap(find.text('Review request'));
    await tester.pumpAndSettle();
    expect(client.submissions, 0);
    expect(find.byType(CustomBookingScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('custom_booking_plan_v1_ux-test');
    expect(saved, isNotNull);
    expect(saved, isNot(contains('Private Traveller')));
    expect(saved, isNot(contains('PRIVATE-PHONE')));
    expect(saved, isNot(contains('private@example.com')));
    expect(jsonDecode(saved!)['stops'], isA<List>());
  });

  testWidgets('planning form supports a narrow screen with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
      child: child!), home: const CustomBookingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Review request'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  test('requested transfers are estimated separately from visit duration', () {
    ItineraryPlanner.debugSetRules(null);
    const stop = PlannedInput(kind: 'site', entityId: 'museum', name: 'Museum',
      durationMinutes: 120, isUserModified: true, travelMode: 'Personal means');
    final plan = ItineraryPlanner.plan([stop], pickupRequired: true, dropoffRequired: true);
    expect(plan.days.single.travel.length, 2);
    expect(plan.days.single.travel.every((row) => row.isEstimate), isTrue);
    expect(plan.days.single.visits.single.durationMinutes, 120);
    expect(plan.days.single.visits.single.startMinutes, 8 * 60 + 45 + 30);
    expect(ItineraryPlanner.plan([stop]).days.single.travel, isEmpty);
  });

  testWidgets('resuming a plan preserves accommodation and transport choices', (tester) async {
    final stop = {'kind': 'hotel', 'entity': 'hotel-1', 'day': 1, 'days': 3,
      'activities': ['Breakfast'], 'room': 'Double', 'board': 'Half board',
      'time': '15:30', 'minutes': 180, 'edited': true,
      'travel': 'Tour van', 'transport': 'Boat'};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self', 'stops': [stop],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Resume your plan?'), findsOneWidget);
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    // A draft saved before a hotel could have several rooms resumes as one room,
    // and is saved back in the newer shape with the old fields kept.
    expect(saved['stops'].single, {
      ...stop,
      'rooms': [{'type': 'Double', 'boarding': 'Half board'}],
    });
    expect(client.submissions, 0);
  });

  testWidgets('three nights show the last planned day and the following checkout', (tester) async {
    final start = DateTime(DateTime.now().year + 1, 9, 12);
    await tester.pumpWidget(MaterialApp(home: CustomBookingScreen(
      seedKind: 'hotel', seedEntityId: 'hotel-1', seedDays: 3, seedStart: start)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Last planned day: ${start.year}-09-14'), findsOneWidget);
    expect(find.textContaining('Final checkout: ${start.year}-09-15'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  Future<void> _resumeTwoSitesOnDayOne(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': []},
        {'kind': 'site', 'entity': 'site-2', 'day': 1, 'days': 1, 'activities': []},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
  }

  testWidgets('the day is a dropdown of the days so far and one more, never a gap', (tester) async {
    await _resumeTwoSitesOnDayOne(tester);
    final museum = find.text('Karen Museum').first;
    await tester.ensureVisible(museum);
    await tester.tap(museum);
    await tester.pumpAndSettle();
    final dayField = find.byType(DropdownButtonFormField<int>);
    expect(dayField, findsOneWidget);
    await tester.tap(dayField);
    await tester.pumpAndSettle();
    expect(find.textContaining('(next day)'), findsOneWidget);
    expect(find.textContaining('Day 2'), findsWidgets);
    expect(find.textContaining('Day 3'), findsNothing);
    await tester.tap(find.textContaining('(next day)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    expect((saved['stops'] as List).map((e) => e['day']).toList(), [1, 2]);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('moving the only stop off a day closes the gap it leaves', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': []},
        {'kind': 'site', 'entity': 'site-2', 'day': 2, 'days': 1, 'activities': []},
        {'kind': 'hotel', 'entity': 'hotel-1', 'day': 3, 'days': 1, 'activities': []},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final museum = find.text('Karen Museum').first;
    await tester.ensureVisible(museum);
    await tester.tap(museum);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Day 1 ·').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    expect((saved['stops'] as List).map((e) => e['day']).toList(), [1, 1, 2]);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('removing a stop moves the later stops with a fixed time up by what it took', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': []},
        {'kind': 'site', 'entity': 'site-2', 'day': 1, 'days': 1, 'activities': [], 'time': '15:00'},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final remove = find.byIcon(Icons.delete_outline).first;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    final left = saved['stops'] as List;
    expect(left, hasLength(1));
    expect(left.single['entity'], 'site-2');
    // Amboseli took 8:00-13:00 and the half hour after it: 5h30 given back.
    expect(left.single['time'], '09:30');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('adjusting how long a stop takes moves the later fixed times with it', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': [], 'minutes': 120, 'edited': true},
        {'kind': 'site', 'entity': 'site-2', 'day': 1, 'days': 1, 'activities': [], 'time': '11:00'},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final change = find.text('change').first;
    await tester.ensureVisible(change);
    await tester.tap(change);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use suggested'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    // Amboseli went from 2 hours (ends 10:00) to 5 hours (ends 13:00).
    expect((saved['stops'] as List).last['time'], '14:00');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('the plus on a day opens the editor with that day chosen', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': []},
        {'kind': 'site', 'entity': 'site-2', 'day': 2, 'days': 1, 'activities': []},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final plusOne = find.byKey(const ValueKey('add-to-day-1'));
    await tester.ensureVisible(plusOne);
    await tester.tap(plusOne);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButtonFormField<int>>(find.byType(DropdownButtonFormField<int>)).initialValue, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    // The empty day at the end is the extra one, and its plus picks it.
    final plusNew = find.byKey(const ValueKey('add-to-day-3'));
    await tester.ensureVisible(plusNew);
    await tester.tap(plusNew);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButtonFormField<int>>(find.byType(DropdownButtonFormField<int>)).initialValue, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a new stop joins the day the trip has reached instead of counting up', (tester) async {
    await _resumeTwoSitesOnDayOne(tester);
    final add = find.text('Add destination').first;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    final dayField = find.byType(DropdownButtonFormField<int>);
    expect(tester.widget<DropdownButtonFormField<int>>(dayField).initialValue, 1);
    await tester.tap(dayField);
    await tester.pumpAndSettle();
    expect(find.textContaining('Day 3'), findsNothing);
    expect(find.textContaining('(next day)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a stop is placed after the one it follows, and that order is kept', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_booking_plan_v1_ux-test', jsonEncode({
      'saved_at': DateTime.now().toIso8601String(),
      'start_date': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
      'planning_mode': 'self',
      'stops': [
        {'kind': 'site', 'entity': 'site-1', 'day': 1, 'days': 1, 'activities': []},
        {'kind': 'site', 'entity': 'site-2', 'day': 1, 'days': 1, 'activities': []},
      ],
    }));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume plan'));
    await tester.pumpAndSettle();
    final museum = find.text('Karen Museum').first;
    await tester.ensureVisible(museum);
    await tester.tap(museum);
    await tester.pumpAndSettle();
    expect(find.text('After Amboseli'), findsOneWidget);
    await tester.tap(find.text('After Amboseli'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First stop of the day').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final saved = jsonDecode(prefs.getString('custom_booking_plan_v1_ux-test')!);
    expect((saved['stops'] as List).map((e) => e['entity']).toList(), ['site-2', 'site-1']);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('missing destination is preserved until an explicit searched replacement', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen(
      seedKind: 'hotel', seedEntityId: 'removed-hotel')));
    await tester.pumpAndSettle();
    final missing = find.text('Destination unavailable');
    expect(missing, findsOneWidget);
    await tester.ensureVisible(missing);
    await tester.tap(missing);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Destination unavailable').last);
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, 'Search by name or location');
    await tester.enterText(search, 'not-a-match');
    await tester.pumpAndSettle();
    expect(find.text('No destinations found'), findsOneWidget);
    await tester.enterText(search, 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Destination unavailable'), findsNothing);
    expect(find.text('Test Lodge'), findsOneWidget);
    expect(client.submissions, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('choosing hotel pops up the room requirements once', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CustomBookingScreen(seedTravellers: [
      {'names': 'Ann', 'nationality': 'Kenya', 'passport': '1', 'age': '30', 'agegroup': 'Adult'},
      {'names': 'Ben', 'nationality': 'Kenya', 'passport': '2', 'age': '31', 'agegroup': 'Adult'},
      {'names': 'Cy', 'nationality': 'Kenya', 'passport': '3', 'age': '9', 'agegroup': 'Child'},
    ])));
    await tester.pumpAndSettle();
    final addFirst = find.text('Add your first destination');
    await tester.ensureVisible(addFirst);
    await tester.pumpAndSettle();
    await tester.tap(addFirst);
    await tester.pumpAndSettle();
    final t = AppLanguageController.instance.tr;
    final dt = AppLanguageController.instance.translateDerivedText;
    expect(find.text(dt('Rooms for this hotel')), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    expect(find.text(dt('Rooms for this hotel')), findsOneWidget);
    // it starts at the one room already there, and can be pushed up
    final notice = find.byType(AlertDialog).last;
    final plusStepper = find.descendant(of: notice, matching: find.byIcon(Icons.add_circle_outline));
    await tester.tap(plusStepper);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog).last, matching: find.byIcon(Icons.add_circle_outline)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '${dt("Add")} 3 ${dt("rooms")}'));
    await tester.pumpAndSettle();
    expect(find.text(dt('Rooms for this hotel')), findsNothing);
    // the count chosen a moment ago carries into the hotel-picking popup
    await tester.tap(find.text(t('select_location')).last);
    await tester.pumpAndSettle();
    expect(find.text('3 ${dt("rooms")}'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Search by name or location'), 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    expect(find.text('${dt("Room")} 1'), findsOneWidget);
    expect(find.text('${dt("Room")} 2'), findsOneWidget);
    expect(find.text('${dt("Room")} 3'), findsOneWidget);
    // switching away and back does not repeat the notice
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('site')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    expect(find.text(dt('Rooms for this hotel')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('room count cannot exceed the travellers on the booking', (tester) async {
    // The screen starts with a single default traveller (the booker), so a
    // fresh hotel stop is capped at one room until more travellers are added.
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen()));
    await tester.pumpAndSettle();
    final addFirst = find.text('Add your first destination');
    await tester.ensureVisible(addFirst);
    await tester.pumpAndSettle();
    await tester.tap(addFirst);
    await tester.pumpAndSettle();
    final t = AppLanguageController.instance.tr;
    final dt = AppLanguageController.instance.translateDerivedText;
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    final notice = find.byType(AlertDialog).last;
    final plusStepper = find.descendant(
        of: notice, matching: find.widgetWithIcon(IconButton, Icons.add_circle_outline));
    expect(tester.widget<IconButton>(plusStepper).onPressed, isNull);
    expect(find.text(dt('One room per traveller at most.')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '${dt("Add")} 1 ${dt("room")}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('select_location')).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search by name or location'), 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    final addRoom = find.ancestor(
        of: find.descendant(of: find.byType(AlertDialog), matching: find.byIcon(Icons.add)),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton));
    expect(tester.widget<OutlinedButton>(addRoom).onPressed, isNull);
    expect(find.text(dt('One room per traveller at most.')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a room stops being offered once every traveller has one', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CustomBookingScreen(seedTravellers: [
      {'names': 'Ann', 'nationality': 'Kenya', 'passport': '1', 'age': '30', 'agegroup': 'Adult'},
      {'names': 'Ben', 'nationality': 'Kenya', 'passport': '2', 'age': '31', 'agegroup': 'Adult'},
      {'names': 'Cy', 'nationality': 'Kenya', 'passport': '3', 'age': '9', 'agegroup': 'Child'},
    ])));
    await tester.pumpAndSettle();
    final addFirst = find.text('Add your first destination');
    await tester.ensureVisible(addFirst);
    await tester.pumpAndSettle();
    await tester.tap(addFirst);
    await tester.pumpAndSettle();
    final t = AppLanguageController.instance.tr;
    final dt = AppLanguageController.instance.translateDerivedText;
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    // two rooms for three travellers - below the cap of three
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog).last, matching: find.byIcon(Icons.add_circle_outline)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '${dt("Add")} 2 ${dt("rooms")}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('select_location')).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search by name or location'), 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    final addRoom = find.ancestor(
        of: find.descendant(of: find.byType(AlertDialog), matching: find.byIcon(Icons.add)),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton));
    expect(tester.widget<OutlinedButton>(addRoom).onPressed, isNotNull);
    // tick everyone into the two rooms that exist
    Future<void> tick(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }
    await tick(find.widgetWithText(CheckboxListTile, 'Ann').first);
    await tick(find.widgetWithText(CheckboxListTile, 'Ben').first);
    await tick(find.widgetWithText(CheckboxListTile, 'Cy').last);
    expect(tester.widget<OutlinedButton>(addRoom).onPressed, isNull);
    expect(find.text(dt('Every traveller already has a room.')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a second hotel starts from the rooming set at the first', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CustomBookingScreen(seedTravellers: [
      {'names': 'Ann', 'nationality': 'Kenya', 'passport': '1', 'age': '30', 'agegroup': 'Adult'},
      {'names': 'Ben', 'nationality': 'Kenya', 'passport': '2', 'age': '31', 'agegroup': 'Adult'},
      {'names': 'Cy', 'nationality': 'Kenya', 'passport': '3', 'age': '9', 'agegroup': 'Child'},
    ])));
    await tester.pumpAndSettle();
    final t = AppLanguageController.instance.tr;
    final dt = AppLanguageController.instance.translateDerivedText;
    Future<void> tick(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // First hotel: two rooms, Ann+Ben together, Cy on her own.
    final addFirst = find.text('Add your first destination');
    await tester.ensureVisible(addFirst);
    await tester.pumpAndSettle();
    await tester.tap(addFirst);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog).last, matching: find.byIcon(Icons.add_circle_outline)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '${dt("Add")} 2 ${dt("rooms")}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('select_location')).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search by name or location'), 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    await tick(find.widgetWithText(CheckboxListTile, 'Ann').first);
    await tick(find.widgetWithText(CheckboxListTile, 'Ben').first);
    await tick(find.widgetWithText(CheckboxListTile, 'Cy').last);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // A second hotel offers the same grouping straight away.
    final addAnother = find.text(dt('Add destination'));
    await tester.ensureVisible(addAnother);
    await tester.pumpAndSettle();
    await tester.tap(addAnother);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('hotel')).last);
    await tester.pumpAndSettle();
    expect(find.text(dt("Starting from who shared a room at your other hotel - "
        "change the count or who is in each room below if this "
        "one should be different.")), findsOneWidget);
    // the stepper already reads 2, matching the first hotel, with no pushing needed
    await tester.tap(find.widgetWithText(FilledButton, '${dt("Add")} 2 ${dt("rooms")}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('select_location')).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search by name or location'), 'Test Lodge');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test Lodge'));
    await tester.pumpAndSettle();
    bool checked(String name, {required bool first}) {
      final finder = find.widgetWithText(CheckboxListTile, name);
      final tile = tester.widget<CheckboxListTile>(first ? finder.first : finder.last);
      return tile.value ?? false;
    }
    expect(checked('Ann', first: true), isTrue);
    expect(checked('Ben', first: true), isTrue);
    expect(checked('Cy', first: false), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a flight defaults the Kenyan airports to JKIA', (tester) async {
    const location = MethodChannel('flutter.baseflow.com/geolocator');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(location, (_) async => 1);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(location, null));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen(
      seedKind: 'hotel', seedEntityId: 'hotel-1', seedDays: 3)));
    await tester.pumpAndSettle();
    final logistics = find.textContaining('In:');
    await tester.ensureVisible(logistics);
    await tester.pumpAndSettle();
    await tester.tap(logistics);
    await tester.pumpAndSettle();
    final t = AppLanguageController.instance.translateDerivedText;
    String textOf(String label) =>
        tester.widget<TextField>(find.widgetWithText(TextField, t(label))).controller!.text;
    expect(textOf('Kenyan arrival airport'), 'JKIA');
    expect(textOf('Kenyan airport'), 'JKIA');
    await tester.enterText(find.widgetWithText(TextField, t('Kenyan arrival airport')), 'Wilson');
    await tester.pumpAndSettle();
    expect(textOf('Kenyan arrival airport'), 'Wilson');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('review exposes traveller and schedule details without submitting', (tester) async {
    const location = MethodChannel('flutter.baseflow.com/geolocator');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(location, (_) async => 1);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(location, null));
    await tester.pumpWidget(const MaterialApp(home: CustomBookingScreen(
      seedKind: 'hotel', seedEntityId: 'hotel-1', seedDays: 3,
      seedTravellers: [{'names': 'Jane Tourist', 'nationality': 'Kenya',
        'passport': 'SECRET1234', 'age': '35', 'agegroup': 'Adult'}])));
    await tester.pumpAndSettle();
    expect(find.textContaining('SECRET1234'), findsNothing);
    final logistics = find.textContaining('In:');
    await tester.ensureVisible(logistics);
    await tester.pumpAndSettle();
    await tester.tap(logistics);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField,
      AppLanguageController.instance.translateDerivedText('Home airport')), 'NBO');
    await tester.enterText(find.widgetWithText(TextField,
      AppLanguageController.instance.translateDerivedText('Kenyan arrival airport')), 'NBO');
    final departure = find.widgetWithText(TextField,
      AppLanguageController.instance.translateDerivedText('Kenyan airport'));
    await tester.ensureVisible(departure);
    await tester.enterText(departure, 'NBO');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review request'));
    await tester.pumpAndSettle();
    expect(find.text('Request a quote'), findsOneWidget);
    await tester.tap(find.text('Travellers: 1'));
    await tester.pumpAndSettle();
    expect(find.text('Jane Tourist'), findsWidgets);
    expect(find.textContaining('SECRET1234'), findsNothing);
    expect(find.textContaining('Passport: ****1234'), findsOneWidget);
    final stop = find.text('Day 1 - Test Lodge');
    await tester.ensureVisible(stop);
    await tester.tap(stop);
    await tester.pumpAndSettle();
    expect(find.textContaining('Start time:'), findsOneWidget);
    expect(client.submissions, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
