import 'package:LaQuete/age_groups.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app's half of "an age decides the group".
///
/// It deliberately mirrors age_group_for() on the server, including the rule
/// that somebody older than every band belongs to the oldest one. If the two
/// ever disagree, a traveller is priced one way in the app and another in the
/// office - which is the whole problem this replaced.
void main() {
  group('before the operator bands are loaded', () {
    test('nothing is claimed', () {
      // No bands means no guessing: inventing them here is how the app and the
      // rate card start disagreeing.
      expect(AgeGroups.isLoaded, isFalse);
      expect(AgeGroups.forAge("11"), "");
    });
  });

  group('once loaded', () {
    setUp(() {
      AgeGroups.debugSetBands([
        {"name": "Infant", "from": 0, "to": 2},
        {"name": "Child", "from": 3, "to": 11},
        {"name": "Teen", "from": 12, "to": 17},
        {"name": "Adult", "from": 18, "to": 120},
      ]);
    });

    test('each band claims its own ages', () {
      expect(AgeGroups.forAge("0"), "Infant");
      expect(AgeGroups.forAge("2"), "Infant");
      expect(AgeGroups.forAge("3"), "Child");
      expect(AgeGroups.forAge("11"), "Child");
      expect(AgeGroups.forAge("12"), "Teen");
      expect(AgeGroups.forAge("17"), "Teen");
      expect(AgeGroups.forAge("18"), "Adult");
    });

    test('both ends of a band are included', () {
      expect(AgeGroups.forAge("3"), "Child");
      expect(AgeGroups.forAge("11"), "Child");
    });

    test('older than every band is the oldest band, not nothing', () {
      // A ninety-year-old is not ungrouped because somebody wrote 120 as the
      // top of the adult range.
      expect(AgeGroups.forAge("130"), "Adult");
    });

    test('an age nobody has given has no group', () {
      // A manifest is often filled in before passports are to hand.
      expect(AgeGroups.forAge(""), "");
      expect(AgeGroups.forAge(null), "");
      expect(AgeGroups.forAge("   "), "");
    });

    test('and nor does nonsense', () {
      expect(AgeGroups.forAge("eleven"), "");
      expect(AgeGroups.forAge("-4"), "");
      expect(AgeGroups.forAge("4.5"), "");
    });

    test('the names come back in the order the operator listed them', () {
      expect(AgeGroups.names, ["Infant", "Child", "Teen", "Adult"]);
    });

    test('bands with no range yet are ignored, not guessed at', () {
      AgeGroups.debugSetBands([
        {"name": "Adult", "from": 18, "to": 120},
        {"name": "Unset", "from": -1, "to": -1},
      ]);
      expect(AgeGroups.forAge("40"), "Adult");
      expect(AgeGroups.forAge("5"), "");
    });
  });
}
