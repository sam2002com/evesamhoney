import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/age_groups.dart';
import 'package:LaQuete/client/traveller_manifest.dart';

String _same(String text) => text;

ManifestPersonDraft _person({String names = '', String nationality = '', String passport = '', String age = ''}) {
  final p = ManifestPersonDraft();
  p.names.text = names;
  p.nationality.text = nationality;
  p.passport.text = passport;
  p.age.text = age;
  return p;
}

void main() {
  tearDown(() => AgeGroups.debugSetBands(const []));

  group('a traveller', () {
    test('is complete only with name, nationality, document number and age', () {
      expect(manifestPersonComplete(_person()), isFalse);
      expect(manifestPersonComplete(_person(names: 'A', nationality: 'Kenya', passport: '123')), isFalse);
      expect(manifestPersonComplete(_person(names: 'A', nationality: 'Kenya', passport: '123', age: '30')), isTrue);
      expect(manifestPersonComplete(_person(names: '  ', nationality: 'Kenya', passport: '123', age: '30')), isFalse);
    });

    test('a cancelled edit puts every field back', () {
      final p = _person(names: 'Amina', nationality: 'Kenya', passport: 'A1', age: '30')..ageGroup = 'Adult';
      final before = p.snapshot();
      p.names.text = 'Someone else';
      p.documentType = 'ID';
      p.ageGroup = 'Child';
      p.restore(before);
      expect(p.names.text, 'Amina');
      expect(p.documentType, 'Passport');
      expect(p.ageGroup, 'Adult');
    });

    test('a saved traveller comes back as a draft, with a sensible default document', () {
      final d = manifestDraftFrom({'names': 'Amina', 'agegroup': 'child', 'age': '9'}, 'ID');
      expect(d.names.text, 'Amina');
      expect(d.ageGroup, 'Child');
      expect(d.documentType, 'ID');
      expect(manifestDraftFrom({'document_type': 'Passport'}, 'ID').documentType, 'Passport');
      expect(manifestDraftFrom({'agegroup': 'nonsense'}, 'ID').ageGroup, 'Adult');
    });
  });

  group('the list sent to the server', () {
    test('holds anybody who has started to be filled in, tidied', () {
      final payload = manifestPayload([
        _person(names: ' Amina ', nationality: 'Kenya', passport: ' A1 ', age: '30'),
        _person(),
        _person(names: 'Half'),
      ]);
      expect(payload, hasLength(2));
      expect(payload.first['names'], 'Amina');
      expect(payload.first['passport'], 'A1');
      expect(payload.first['document_type'], 'Passport');
    });
  });

  group('showing a document number', () {
    test('only the last four are shown', () {
      expect(maskedTravellerDocument('A12345678'), '****5678');
      expect(maskedTravellerDocument('123'), '****');
      expect(maskedTravellerDocument('  '), '****');
    });

    testWidgets('a traveller row never prints the whole number', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: manifestRowCard(
            index: 0,
            person: _person(names: 'Amina', nationality: 'Kenya', passport: 'A12345678', age: '30'),
            t: _same,
            onEdit: () {},
          ),
        ),
      ));
      expect(find.textContaining('A12345678'), findsNothing);
      expect(find.textContaining('****5678'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });

    testWidgets('a traveller short of details says so', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: manifestRowCard(index: 1, person: _person(names: 'Amina'), t: _same, onEdit: () {}, onRemove: () {}),
        ),
      ));
      expect(find.text('Details missing - tap to complete'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    });
  });

  group('the age group', () {
    test('is offered as a choice only until the operator bands are loaded', () {
      expect(ageGroupChoices('Adult'), ['Adult', 'Child', 'Infant']);
      AgeGroups.debugSetBands([
        {'name': 'Child', 'from': 0, 'to': 11},
        {'name': 'Adult', 'from': 12, 'to': 120},
      ]);
      expect(ageGroupChoices('Adult'), ['Adult']);
    });

    testWidgets('follows the age typed, and cannot be set against it', (tester) async {
      AgeGroups.debugSetBands([
        {'name': 'Infant', 'from': 0, 'to': 2},
        {'name': 'Child', 'from': 3, 'to': 11},
        {'name': 'Adult', 'from': 12, 'to': 120},
      ]);
      final p = _person(names: 'Amina', nationality: 'Kenya', passport: 'A1')..ageGroup = 'Adult';
      bool? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await showTravellerDialog(
                context: context, person: p, index: 0, defaultDocumentType: 'Passport', t: _same),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final dropdown = tester.widget<DropdownButtonFormField<String>>(find.byType(DropdownButtonFormField<String>).first);
      expect(dropdown.onChanged, isNull);
      // The age sits above the group it decides.
      expect(
        tester.getTopLeft(find.widgetWithText(TextField, 'Age *')).dy,
        lessThan(tester.getTopLeft(find.byType(DropdownButtonFormField<String>).first).dy),
      );

      await tester.enterText(find.widgetWithText(TextField, 'Age *'), '7');
      await tester.pumpAndSettle();
      expect(p.ageGroup, 'Child');
      expect(find.text('Child'), findsWidgets);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });
}
