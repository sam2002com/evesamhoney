import 'package:flutter/material.dart';

import '../config.dart';
import 'traveller_manifest.dart';

/// The rooms of a hotel stay, the same in the custom booking and the hotel
/// amenity booking: each room has its own type and board, and the travellers
/// staying in it are ticked from the booking's traveller list, the way the
/// package reservation places people in rooms.

/// One room asked for at a hotel.
class HotelRoom {
  String type;
  String boarding;

  /// Who stays in it. The travellers themselves, not copies, so a traveller
  /// edited or removed elsewhere is edited or removed here too.
  final List<ManifestPersonDraft> guests;

  HotelRoom({this.type = "", this.boarding = "", List<ManifestPersonDraft>? guests})
      : guests = guests ?? <ManifestPersonDraft>[];

  HotelRoom copy() => HotelRoom(type: type, boarding: boarding, guests: List.of(guests));

  /// A new room like this one, with nobody in it yet.
  HotelRoom copyEmpty() => HotelRoom(type: type, boarding: boarding);

  bool get isEmpty => type.isEmpty && boarding.isEmpty;

  Map<String, dynamic> toRequest() => {
        "room_type": type,
        "boarding_type": boarding,
        "persons": manifestPayload(guests),
      };
  Map<String, String> toDraft() => {"type": type, "boarding": boarding};

  /// Rooms as an earlier draft saved them: a list of rooms, or the one room
  /// and board of a draft written before a hotel could have several. Who was in
  /// them is not saved - the travellers are not either.
  static List<HotelRoom> fromDraft(Map row) {
    final saved = row['rooms'];
    if (saved is List) {
      return [
        for (final r in saved)
          if (r is Map) HotelRoom(type: '${r['type'] ?? ''}', boarding: '${r['boarding'] ?? ''}'),
      ].where((r) => !r.isEmpty).toList();
    }
    final one = HotelRoom(type: '${row['room'] ?? ''}', boarding: '${row['board'] ?? ''}');
    return one.isEmpty ? <HotelRoom>[] : [one];
  }

  static bool sameRooms(List<HotelRoom> a, List<HotelRoom> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].type != b[i].type || a[i].boarding != b[i].boarding) return false;
      if (a[i].guests.length != b[i].guests.length) return false;
      for (var g = 0; g < a[i].guests.length; g++) {
        if (!identical(a[i].guests[g], b[i].guests[g])) return false;
      }
    }
    return true;
  }
}

/// A traveller as a list shows them: their name, or their place in the list
/// while it is still blank.
String travellerLabel(ManifestPersonDraft person, int index) {
  final name = person.names.text.trim();
  return name.isEmpty ? 'Traveller ${index + 1}' : name;
}

/// The travellers not yet in any room, given each room's guests.
List<ManifestPersonDraft> unplacedGuests(
        List<List<ManifestPersonDraft>> roomGuests, List<ManifestPersonDraft> everyone) =>
    everyone.where((p) => !roomGuests.any((guests) => guests.contains(p))).toList();

/// Whether everybody has a room. With one room they are all in it without being
/// ticked; with several, each traveller has to be ticked into one.
bool everyoneHasARoom(List<List<ManifestPersonDraft>> roomGuests, List<ManifestPersonDraft> everyone) =>
    roomGuests.length <= 1 || unplacedGuests(roomGuests, everyone).isEmpty;

/// Rooms as the server is sent them. A single room nobody was ticked into holds
/// everybody, which is what it always meant.
List<Map<String, dynamic>> roomsRequest(List<HotelRoom> rooms, List<ManifestPersonDraft> everyone) {
  final named = rooms.where((r) => !r.isEmpty).toList();
  if (named.length == 1 && named.first.guests.isEmpty) {
    return [
      {...named.first.toRequest(), "persons": manifestPayload(everyone)},
    ];
  }
  return named.map((r) => r.toRequest()).toList();
}

/// A traveller taken off the booking is taken out of every room they were in.
void forgetGuest(Iterable<List<ManifestPersonDraft>> roomGuests, ManifestPersonDraft person) {
  for (final guests in roomGuests) {
    guests.remove(person);
  }
}

/// "2 guests" for a room, as a small badge - amber when a room that needs
/// people has none.
Widget roomGuestBadge(int count, {bool warn = false, required String Function(String) t}) {
  final color = warn && count == 0 ? const Color(0xFFB26A00) : Globals.swatchColor;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '$count ${t(count == 1 ? 'guest' : 'guests')}',
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
    ),
  );
}

/// Who stays in one room, ticked from the travellers. Somebody already in
/// another room is shown greyed with where they are, so nobody is in two.
Widget roomGuestChecklist({
  required List<ManifestPersonDraft> everyone,
  required List<List<ManifestPersonDraft>> roomGuests,
  required int index,
  required void Function(VoidCallback) setInner,
  required String Function(String) t,
}) {
  final mine = roomGuests[index];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < everyone.length; i++)
        Builder(builder: (_) {
          final person = everyone[i];
          final elsewhere = roomGuests.indexWhere((g) => g.contains(person));
          final taken = elsewhere >= 0 && elsewhere != index;
          final age = person.age.text.trim();
          return CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: mine.contains(person),
            onChanged: taken
                ? null
                : (on) => setInner(() {
                      if (on == true) {
                        if (!mine.contains(person)) mine.add(person);
                      } else {
                        mine.remove(person);
                      }
                    }),
            title: Text(travellerLabel(person, i), style: const TextStyle(fontSize: 14)),
            subtitle: Text(
              taken
                  ? '${t('In room')} ${elsewhere + 1}'
                  : [person.ageGroup, if (age.isNotEmpty) age].join(' · '),
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
          );
        }),
    ],
  );
}
