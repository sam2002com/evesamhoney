import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/itinerary_planner.dart';

/// The itinerary the traveller sees before they book.
///
/// These are the brief's own cases: one site is a day, a hotel is a stay, a
/// length somebody chose is never recomputed, and a day that runs long is said
/// out loud rather than quietly trimmed.

PlannedInput site(String name, String type,
        {int day = 1, int? minutes, bool edited = false, int? start}) =>
    PlannedInput(
      kind: 'site',
      entityId: name,
      name: name,
      subType: type,
      day: day,
      durationMinutes: minutes,
      isUserModified: edited,
      startMinutes: start,
    );

PlannedInput hotel(String name, {int day = 1, int nights = 1, int? start}) =>
    PlannedInput(
      kind: 'hotel',
      entityId: name,
      name: name,
      subType: '4 Star',
      day: day,
      days: nights,
      startMinutes: start,
    );

void main() {
  setUp(() => ItineraryPlanner.debugSetRules(null));

  group('one destination', () {
    test('a single site is offered the whole day', () {
      final plan = ItineraryPlanner.plan([site('Nairobi National Park', 'Game park')]);
      final visit = plan.days.single.visits.single;
      expect(visit.startMinutes, 8 * 60);
      expect(visit.endMinutes, 18 * 60);
      expect(visit.durationMinutes, 600);
      expect(visit.isDefaultDuration, isTrue);
      expect(plan.warnings, isEmpty, reason: '18:00 is the recommended end, not past it');
    });

    test('and the traveller can shorten it', () {
      final plan = ItineraryPlanner.plan(
          [site('Nairobi National Park', 'Game park', minutes: 420, edited: true)]);
      final visit = plan.days.single.visits.single;
      expect(visit.durationMinutes, 420);
      expect(ItineraryPlanner.clock(visit.endMinutes), '3:00 PM');
      expect(visit.isUserModified, isTrue);
      expect(visit.isDefaultDuration, isFalse);
    });

    test('or start later and still run their own length', () {
      final plan = ItineraryPlanner.plan([
        site('Nairobi National Park', 'Game park',
            start: 10 * 60, minutes: 480, edited: true)
      ]);
      final visit = plan.days.single.visits.single;
      expect(ItineraryPlanner.clock(visit.startMinutes), '10:00 AM');
      expect(ItineraryPlanner.clock(visit.endMinutes), '6:00 PM');
    });
  });

  group('several destinations', () {
    test('each is sized for what it is, not given ten hours apiece', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum'),
        site('Diani', 'Beach'),
      ]);
      final visits = plan.days.single.visits.toList();
      // The beach would run to 8pm, so it is kept to what is left of the day.
      expect(visits.map((v) => v.durationMinutes), [300, 120, 120]);
      expect(visits.every((v) => v.durationMinutes != 600), isTrue);
    });

    test('the day is kept inside the site day rather than running into the night', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum'),
        site('Diani', 'Beach'),
      ]);
      final last = plan.days.single.visits.last;
      expect(ItineraryPlanner.clock(last.endMinutes), '6:00 PM');
      expect(plan.warnings, isEmpty);
    });

    test('a length somebody chose is never shortened to fit', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Diani', 'Beach', minutes: 480, edited: true),
      ]);
      final last = plan.days.single.visits.last;
      expect(last.durationMinutes, 480);
      expect(plan.warnings, hasLength(1));
    });

    test('a visit with too little day left is not squeezed, and is reported', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum'),
        site('Nairobi Park', 'Game park'),
        site('Diani', 'Beach'),
      ]);
      final last = plan.days.single.visits.last;
      expect(last.durationMinutes, 240);
      expect(last.endMinutes, greaterThan(18 * 60));
      expect(plan.warnings, isNotEmpty);
    });

    test('and they follow one another without overlapping', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum'),
        site('Diani', 'Beach'),
      ]);
      final visits = plan.days.single.visits.toList();
      for (var i = 1; i < visits.length; i++) {
        expect(visits[i].startMinutes, greaterThanOrEqualTo(visits[i - 1].endMinutes));
      }
    });

    test('changing the first moves the rest and leaves their lengths alone', () {
      final before = ItineraryPlanner.plan([
        site('A', 'Museum'),
        site('B', 'Museum'),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      final after = ItineraryPlanner.plan([
        site('A', 'Museum', minutes: 300, edited: true),
        site('B', 'Museum'),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      expect(after[1].startMinutes, greaterThan(before[1].startMinutes));
      expect(after[1].durationMinutes, before[1].durationMinutes);
      expect(after[2].durationMinutes, before[2].durationMinutes);
    });

    test('changing the second leaves the first exactly where it was', () {
      final before = ItineraryPlanner.plan([
        site('A', 'Museum'),
        site('B', 'Museum'),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      final after = ItineraryPlanner.plan([
        site('A', 'Museum'),
        site('B', 'Museum', minutes: 300, edited: true),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      expect(after[0].startMinutes, before[0].startMinutes);
      expect(after[0].endMinutes, before[0].endMinutes);
      expect(after[2].startMinutes, greaterThan(before[2].startMinutes));
    });

    test('removing one pulls the rest forward', () {
      final three = ItineraryPlanner.plan([
        site('A', 'Museum'),
        site('B', 'Museum'),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      final two = ItineraryPlanner.plan([
        site('A', 'Museum'),
        site('C', 'Museum'),
      ]).days.single.visits.toList();

      expect(two[1].startMinutes, lessThan(three[2].startMinutes));
      expect(two[1].durationMinutes, three[2].durationMinutes);
    });

    test('reordering re-times them in the new order', () {
      final plan = ItineraryPlanner.plan([
        site('Diani', 'Beach'),
        site('Karen Museum', 'Museum'),
      ]);
      final visits = plan.days.single.visits.toList();
      expect(visits.first.name, 'Diani');
      expect(visits.first.durationMinutes, 240);
      expect(visits[1].startMinutes, greaterThanOrEqualTo(visits.first.endMinutes));
    });
  });

  group('accommodation', () {
    test('a hotel alone is a stay, not a day out', () {
      final plan = ItineraryPlanner.plan([hotel('Sarova', nights: 2)],
          startDate: DateTime(2026, 10, 1));
      final stay = plan.days.single.stays.single;
      expect(stay.isAccommodation, isTrue);
      expect(stay.durationMinutes, 0, reason: 'it takes no daytime hours');
      expect(plan.days.single.visits, isEmpty, reason: 'no sightseeing was invented');
      expect(ItineraryPlanner.clock(stay.startMinutes), '2:00 PM');
    });

    test('and spans the right nights', () {
      final plan = ItineraryPlanner.plan([hotel('Sarova', nights: 3)],
          startDate: DateTime(2026, 10, 1));
      final stay = plan.days.single.stays.single;
      expect(stay.nights, 3);
      expect(stay.checkIn, DateTime(2026, 10, 1));
      expect(stay.checkOut, DateTime(2026, 10, 4));
    });

    test('a hotel with sites does not eat the daytime', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        hotel('Sarova'),
        site('Diani', 'Beach'),
      ], startDate: DateTime(2026, 10, 1));
      final day = plan.days.single;
      expect(day.visits.length, 2);
      expect(day.visits.first.startMinutes, 8 * 60);
      expect(day.visits.first.durationMinutes, 300);
      expect(day.stays.single.startMinutes,
          greaterThanOrEqualTo(day.visits.last.endMinutes),
          reason: 'you check in after the day, not during it');
    });

    test('a lodge and a resort are accommodation too', () {
      expect(ItineraryPlanner.isAccommodation('lodge'), isTrue);
      expect(ItineraryPlanner.isAccommodation('resort'), isTrue);
      expect(ItineraryPlanner.isAccommodation('site'), isFalse);
      expect(ItineraryPlanner.categoryOf('lodge', 'anything'), 'accommodation');
    });
  });

  group('a day that runs long', () {
    test('is reported rather than trimmed', () {
      final plan = ItineraryPlanner.plan([
        site('A', 'Beach'),
        site('B', 'Beach'),
        site('C', 'Beach'),
      ]);
      final visits = plan.days.single.visits.toList();
      expect(visits.last.endMinutes, greaterThan(18 * 60));
      expect(visits.map((v) => v.durationMinutes), everyElement(240),
          reason: 'nothing was silently compressed');
      expect(plan.warnings, isNotEmpty);
      expect(plan.warnings.last.endsMinutes, visits.last.endMinutes);
    });

    test('and a finish after midnight is not read as the early hours', () {
      final plan = ItineraryPlanner.plan([
        site('A', 'Beach', start: 20 * 60, minutes: 360, edited: true),
      ]);
      final warning = plan.warnings.single;
      expect(warning.pastMidnight, isTrue);
      expect(warning.endsMinutes, 26 * 60);
    });
  });

  group('multiple days', () {
    test('are grouped, in order, with their dates', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park', day: 1),
        site('Diani', 'Beach', day: 2),
        hotel('Sarova', day: 2, nights: 1),
      ], startDate: DateTime(2026, 10, 12));

      expect(plan.days.map((d) => d.day), [1, 2]);
      expect(plan.days.first.date, DateTime(2026, 10, 12));
      expect(plan.days.last.date, DateTime(2026, 10, 13));
      expect(plan.days.last.stays.single.nights, 1);
    });

    test('every day starts its own morning at eight', () {
      final plan = ItineraryPlanner.plan([
        site('A', 'Beach', day: 1),
        site('B', 'Beach', day: 2),
      ]);
      expect(plan.days.every((d) => d.visits.first.startMinutes == 8 * 60), isTrue);
    });
  });

  group('the operator owns the numbers', () {
    test('a saved set replaces the seeded one', () {
      final rules = ItineraryPlanner.parseRules(
          '{"day_start":"09:00","categories":{"beach":90}}');
      ItineraryPlanner.debugSetRules(rules);
      final plan = ItineraryPlanner.plan([
        site('Diani', 'Beach'),
        site('Watamu', 'Beach'),
      ]);
      final visits = plan.days.single.visits.toList();
      expect(visits.first.startMinutes, 9 * 60);
      expect(visits.first.durationMinutes, 90);
    });

    test('and a half-filled set keeps the rest of the defaults', () {
      final rules = ItineraryPlanner.parseRules('{"categories":{"beach":90}}');
      ItineraryPlanner.debugSetRules(rules);
      expect(ItineraryPlanner.rules.dayStart, 8 * 60);
      expect(ItineraryPlanner.rules.categories['game park'], 300);
    });

    test('nonsense is refused rather than half-applied', () {
      expect(ItineraryPlanner.parseRules('not json'), isNull);
      expect(ItineraryPlanner.parseRules('[1,2,3]'), isNull);
      expect(ItineraryPlanner.parseRules(''), isNull);
    });
  });

  group('what the traveller reads', () {
    test('times are spoken, not printed in minutes', () {
      expect(ItineraryPlanner.clock(8 * 60), '8:00 AM');
      expect(ItineraryPlanner.clock(12 * 60), '12:00 PM');
      expect(ItineraryPlanner.clock(13 * 60 + 30), '1:30 PM');
      expect(ItineraryPlanner.clock(0), '12:00 AM');
      expect(ItineraryPlanner.clock(25 * 60), '1:00 AM');
    });

    test('and lengths are spelled out', () {
      expect(ItineraryPlanner.spell(240), '4 hours');
      expect(ItineraryPlanner.spell(60), '1 hour');
      expect(ItineraryPlanner.spell(90), '1 hour 30 minutes');
      expect(ItineraryPlanner.spell(45), '45 minutes');
      expect(ItineraryPlanner.spell(0), '');
    });
  });

  group('the first site of a day starts at eight', () {
    const from = '-1.2833300,36.8166700';
    PlannedInput driven(String name, {String ll = '-1.3733300,36.8583300', int day = 1, int? start}) =>
        PlannedInput(kind: 'site', entityId: name, name: name, subType: 'Game park',
            day: day, travelMode: 'Tour vehicle', latlng: ll, startMinutes: start);

    test('with the drive before it, not after', () {
      final plan = ItineraryPlanner.plan([driven('Nairobi Park')]);
      final day = plan.days.single;
      expect(ItineraryPlanner.clock(day.visits.single.startMinutes), '8:00 AM');
      expect(day.travel.single.endMinutes, day.visits.single.startMinutes);
    });

    test('and a later site follows the one before, drive included', () {
      final plan = ItineraryPlanner.plan([
        driven('Nairobi Park'),
        driven('Karen Museum', ll: '-1.3300000,36.7000000'),
      ]);
      final visits = plan.days.single.visits.toList();
      expect(visits[1].startMinutes, greaterThan(visits[0].endMinutes));
    });

    test('a drive never sets off before five', () {
      final plan = ItineraryPlanner.plan([
        driven('Nairobi Park'),
        driven('Far Park', ll: '-4.3166700,39.5833300', day: 2),
      ]);
      final day = plan.days.last;
      expect(day.travel.single.startMinutes, 5 * 60);
      expect(day.visits.single.startMinutes, day.travel.single.endMinutes);
    });

    test('a time the traveller chose is still theirs', () {
      final plan = ItineraryPlanner.plan([driven('Nairobi Park', start: 10 * 60)]);
      expect(ItineraryPlanner.clock(plan.days.single.visits.single.startMinutes), '10:00 AM');
    });
  });

  group('a stop that follows another', () {
    test('asked for while the one before is still on, it moves to the first free minute', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum', start: 9 * 60),
      ]);
      final visits = plan.days.single.visits.toList();
      expect(visits[1].startMinutes, visits[0].endMinutes + ItineraryPlanner.rules.gap);
      expect(visits[1].askedMinutes, 9 * 60);
    });

    test('and a time that fits is kept, with nothing said about it', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park'),
        site('Karen Museum', 'Museum', start: 15 * 60),
      ]);
      final second = plan.days.single.visits.last;
      expect(ItineraryPlanner.clock(second.startMinutes), '3:00 PM');
      expect(second.askedMinutes, isNull);
    });

    test('so no two stops in a day ever overlap', () {
      final plan = ItineraryPlanner.plan([
        site('Amboseli', 'Game park', start: 8 * 60),
        site('Karen Museum', 'Museum', start: 8 * 60),
        site('Diani', 'Beach', start: 9 * 60),
      ]);
      expect(ItineraryPlanner.scheduleConflicts(plan), isEmpty);
    });
  });
}
