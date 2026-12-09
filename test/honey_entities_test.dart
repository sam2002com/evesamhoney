import 'package:evesamhoney/honey/honey_entities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every entity has unique field keys and a title key', () {
    for (final e in honeyEntities) {
      final keys = e.fields.map((f) => f.key).toList();
      expect(keys.toSet().length, keys.length, reason: e.name);
      expect(e.titleKey, isNotEmpty);
    }
  });

  test('select fields name a lookup and gps fields name a longitude key', () {
    for (final e in honeyEntities) {
      for (final f in e.fields) {
        if (f.type == FieldType.select) expect(f.lookup, isNotNull, reason: f.key);
        if (f.type == FieldType.gps) expect(f.key2, isNotNull, reason: f.key);
      }
    }
  });
}
