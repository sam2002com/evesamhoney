import 'package:flutter_test/flutter_test.dart';
import 'package:LaQuete/client/hotel_rooms.dart';
import 'package:LaQuete/client/traveller_manifest.dart';

ManifestPersonDraft _person(String name, {String age = '30', String group = 'Adult'}) => ManifestPersonDraft()
  ..names.text = name
  ..nationality.text = 'Kenya'
  ..passport.text = 'P-$name'
  ..age.text = age
  ..ageGroup = group;

void main() {
  group('the rooms of a hotel stop', () {
    test('each room keeps its own type and boarding type in the request', () {
      final rooms = [
        HotelRoom(type: 'double', boarding: 'Full board'),
        HotelRoom(type: 'single', boarding: 'Bed and breakfast'),
      ];
      expect(rooms.map((r) => [r.toRequest()['room_type'], r.toRequest()['boarding_type']]).toList(), [
        ['double', 'Full board'],
        ['single', 'Bed and breakfast'],
      ]);
    });

    test('a saved draft with several rooms comes back with several rooms', () {
      final back = HotelRoom.fromDraft({
        'rooms': [
          {'type': 'double', 'boarding': 'Full board'},
          {'type': 'twin', 'boarding': 'Half board'},
        ],
      });
      expect(back.length, 2);
      expect(back[1].type, 'twin');
      expect(back[1].boarding, 'Half board');
    });

    test('a draft written before hotels had several rooms comes back as one room', () {
      final back = HotelRoom.fromDraft({'room': 'double', 'board': 'Full board'});
      expect(back.length, 1);
      expect(back.first.type, 'double');
      expect(HotelRoom.fromDraft({'room': '', 'board': ''}), isEmpty);
      expect(HotelRoom.fromDraft({'rooms': [{'type': '', 'boarding': ''}]}), isEmpty);
    });

    test('a copy keeps the guests, a new room like it has nobody in it', () {
      final ann = _person('Ann');
      final room = HotelRoom(type: 'double', boarding: 'Full board', guests: [ann]);
      expect(room.copy().guests, [ann]);
      expect(room.copyEmpty().guests, isEmpty);
      expect(room.copyEmpty().type, 'double');
      room.copy().guests.clear();
      expect(room.guests.length, 1);
    });

    test('two stays match only when every room and every guest matches', () {
      final ann = _person('Ann'), ben = _person('Ben');
      final a = [HotelRoom(type: 'double', boarding: 'Full board', guests: [ann]), HotelRoom(type: 'single', boarding: 'Bed only', guests: [ben])];
      expect(HotelRoom.sameRooms(a, a.map((r) => r.copy()).toList()), isTrue);
      expect(HotelRoom.sameRooms(a, a.reversed.toList()), isFalse);
      final swapped = [HotelRoom(type: 'double', boarding: 'Full board', guests: [ben]), HotelRoom(type: 'single', boarding: 'Bed only', guests: [ann])];
      expect(HotelRoom.sameRooms(a, swapped), isFalse);
    });
  });

  group('who stays in which room', () {
    late ManifestPersonDraft ann, ben, cara;
    setUp(() {
      ann = _person('Ann');
      ben = _person('Ben');
      cara = _person('Cara', age: '6', group: 'Child');
    });

    test('with one room, nobody has to be ticked - everyone is in it', () {
      final rooms = [HotelRoom(type: 'double', boarding: 'Full board')];
      expect(everyoneHasARoom(rooms.map((r) => r.guests).toList(), [ann, ben, cara]), isTrue);
      final req = roomsRequest(rooms, [ann, ben, cara]);
      expect((req.single['persons'] as List).length, 3);
    });

    test('with several rooms, everyone has to be ticked into one', () {
      final rooms = [
        HotelRoom(type: 'double', boarding: 'Full board', guests: [ann, cara]),
        HotelRoom(type: 'single', boarding: 'Full board'),
      ];
      final lists = rooms.map((r) => r.guests).toList();
      expect(unplacedGuests(lists, [ann, ben, cara]), [ben]);
      expect(everyoneHasARoom(lists, [ann, ben, cara]), isFalse);
      rooms[1].guests.add(ben);
      expect(everyoneHasARoom(lists, [ann, ben, cara]), isTrue);
    });

    test('the request names each room\'s guests', () {
      final rooms = [
        HotelRoom(type: 'double', boarding: 'Full board', guests: [ann, cara]),
        HotelRoom(type: 'single', boarding: 'Bed only', guests: [ben]),
      ];
      final req = roomsRequest(rooms, [ann, ben, cara]);
      expect(req.map((r) => (r['persons'] as List).map((p) => p['names']).toList()).toList(), [
        ['Ann', 'Cara'],
        ['Ben'],
      ]);
      expect((req[0]['persons'] as List).first['agegroup'], 'Adult');
    });

    test('a room that names neither type nor board is left out', () {
      final req = roomsRequest([HotelRoom(guests: [ann]), HotelRoom(type: 'single', boarding: 'Bed only', guests: [ben])], [ann, ben]);
      expect(req.length, 1);
    });

    test('a traveller taken off the booking leaves every room', () {
      final rooms = [HotelRoom(guests: [ann, ben]), HotelRoom(guests: [cara])];
      forgetGuest(rooms.map((r) => r.guests), ann);
      expect(rooms.map((r) => r.guests.length).toList(), [1, 1]);
      expect(rooms[0].guests, [ben]);
    });

    test('a blank traveller is labelled by their place in the list', () {
      expect(travellerLabel(ManifestPersonDraft(), 1), 'Traveller 2');
      expect(travellerLabel(ann, 0), 'Ann');
    });
  });
}
