import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'config.dart';

/// Which age group a traveller's age puts them in.
///
/// The group names have always come from the operator's settings and are what
/// every rate card is priced against. What was missing was the ages: the app
/// offered Adult / Child / Infant as a dropdown, so the same eleven-year-old
/// could be entered as a child on one booking and an adult on the next, and the
/// price followed the typing rather than the child.
///
/// The bands are the operator's, fetched from the same settings the portal
/// writes, so the app and the office cannot disagree about who is a child.
class AgeGroups {
  AgeGroups._();

  /// name, from, to - both ends included.
  static List<_Band> _bands = const <_Band>[];
  static bool _loaded = false;

  /// Whether the operator's bands have been fetched. Until they have, an age
  /// yields no group rather than a guessed one: inventing bands here is how the
  /// app and the rate card start disagreeing.
  static bool get isLoaded => _loaded && _bands.isNotEmpty;

  /// The group names, in the order the operator listed them.
  static List<String> get names =>
      _bands.map((b) => b.name).toList(growable: false);

  /// Fetch the bands. Safe to call more than once; a failure leaves whatever
  /// was already loaded rather than emptying it, because a dropped connection
  /// should not silently change how people are priced.
  static Future<void> load() async {
    try {
      final raw = await fetchSettings("age_group_bands");
      final parsed = _parse(raw);
      if (parsed.isNotEmpty) {
        _bands = parsed;
        _loaded = true;
      }
    } catch (_) {
      // Left as it was. The caller decides what to do with isLoaded.
    }
  }

  /// Bands set directly, for a test. Nothing in the app calls this: the real
  /// path is load(), which fetches the operator's own.
  @visibleForTesting
  static void debugSetBands(List<Map<String, Object?>> bands) {
    _bands = _parse(jsonEncode(bands));
    _loaded = _bands.isNotEmpty;
  }

  static List<_Band> _parse(String raw) {
    if (raw.trim().isEmpty) return const <_Band>[];
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <_Band>[];
    }
    if (decoded is! List) return const <_Band>[];

    final out = <_Band>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      final name = (entry["name"] ?? "").toString().trim();
      if (name.isEmpty) continue;
      final from = int.tryParse((entry["from"] ?? "").toString()) ?? -1;
      final to = int.tryParse((entry["to"] ?? "").toString()) ?? -1;
      out.add(_Band(name, from, to));
    }
    out.sort((a, b) {
      if (a.from < 0 && b.from < 0) return 0;
      if (a.from < 0) return 1;
      if (b.from < 0) return -1;
      return a.from.compareTo(b.from);
    });
    return out;
  }

  /// The group for an age, or "" when the age is not a number or no band
  /// covers it.
  ///
  /// Mirrors age_group_for() on the server deliberately - including the rule
  /// that somebody older than every band belongs to the oldest one, so a
  /// ninety-year-old is not left ungrouped because the adult band stops at 120.
  static String forAge(Object? age) {
    final text = (age ?? "").toString().trim();
    if (text.isEmpty || !RegExp(r'^\d{1,3}$').hasMatch(text)) return "";
    final years = int.parse(text);

    var oldest = "";
    var highest = -1;
    for (final b in _bands) {
      if (b.from < 0 || b.to < 0) continue;
      if (years >= b.from && years <= b.to) return b.name;
      if (b.to > highest) {
        highest = b.to;
        oldest = b.name;
      }
    }
    return (highest >= 0 && years > highest) ? oldest : "";
  }
}

class _Band {
  final String name;
  final int from;
  final int to;
  const _Band(this.name, this.from, this.to);
}
