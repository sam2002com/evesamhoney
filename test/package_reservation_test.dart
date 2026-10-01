import 'package:flutter_test/flutter_test.dart';
import 'package:LaQuete/client/tour_package_reservation.dart';

Person _p(String name) => Person(names: name, nationality: 'Kenya', passport: name, age: '30', agegroup: 'adult');

void main() {
  group('the season of a date', () {
    final windows = [
      Season(season: 'High', start: 20260701, end: 20260831, date: ''),
      Season(season: 'High', start: 20261215, end: 20270105, date: ''),
      Season(season: 'Mid', start: 20260101, end: 20260630, date: ''),
    ];

    test('is found in any window of that name, not only the first', () {
      expect(seasonOn(windows, DateTime(2026, 12, 25)).season, 'High');
      expect(seasonOn(windows, DateTime(2026, 7, 10)).season, 'High');
      expect(seasonOn(windows, DateTime(2026, 3, 1)).season, 'Mid');
    });

    test('is never missing: a date no window covers gets an unnamed season with the date', () {
      final s = seasonOn(windows, DateTime(2026, 10, 5));
      expect(s.season, '');
      expect(s.date, '2026-10-05');
    });

    test('a package with no seasons at all still gives a date', () {
      expect(seasonOn(const [], DateTime(2026, 9, 21)).date, '2026-09-21');
    });
  });

  group('rooms for a party', () {
    List<String> names(List<List<Person>> rooms) => rooms.map((r) => r.map((p) => p.names).join('+')).toList();

    test('an adult goes with a child, the rest of the adults in pairs', () {
      final rooms = pairUpForRooms([_p('A1'), _p('A2'), _p('A3')], [_p('C1')]);
      expect(names(rooms), ['A1+C1', 'A2+A3']);
    });

    test('an odd adult has a single room', () {
      expect(names(pairUpForRooms([_p('A1'), _p('A2'), _p('A3')], [])), ['A1+A2', 'A3']);
    });

    test('nobody is left out and nobody is in two rooms', () {
      final adults = [for (var i = 1; i <= 5; i++) _p('A$i')];
      final kids = [for (var i = 1; i <= 3; i++) _p('C$i')];
      final rooms = pairUpForRooms(adults, kids);
      final everyone = rooms.expand((r) => r).map((p) => p.names).toList()..sort();
      expect(everyone, [...adults, ...kids].map((p) => p.names).toList()..sort());
      expect(rooms.every((r) => r.length <= 2), isTrue);
    });

    test('an empty party makes no rooms and the inputs are not changed', () {
      final a = [_p('A1')];
      pairUpForRooms(a, []);
      expect(a.length, 1);
      expect(pairUpForRooms([], []), isEmpty);
    });
  });
}
