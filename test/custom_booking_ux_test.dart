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
    expect(saved['stops'].single, stop);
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
