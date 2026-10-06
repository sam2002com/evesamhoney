import 'package:flutter_test/flutter_test.dart';
import 'package:LaQuete/itinerary_planner.dart';

void main() {
  for (final kind in ['airport', 'sgr_station']) {
    test('$kind separates ground transfer, journey and onward pickup', () {
      final plan = ItineraryPlanner.plan([
        PlannedInput(kind: kind, entityId: '2', name: 'Arrival terminal',
            latlng: '-4,39.6', journeyOrigin: 'Departure terminal',
            journeyOriginLatlng: '-1.3,36.9', journeyMinutes: 65,
            travelMode: 'Tour vehicle', startMinutes: 600),
        const PlannedInput(kind: 'site', entityId: '3', name: 'Next visit',
            latlng: '-4.1,39.7', durationMinutes: 60, isUserModified: true,
            travelMode: 'Tour vehicle'),
      ], startDate: DateTime(2026, 11, 1));
      final rows = plan.days.expand((d) => d.rows).toList();
      final journey = rows.firstWhere((r) => r.shape == StopShape.visit);
      final transfers = rows.where((r) => r.shape == StopShape.travel).toList();
      expect(journey.durationMinutes, 65);
      expect(journey.name, contains('Departure terminal'));
      expect(transfers.first.name, 'Drop-off at Departure terminal');
      expect(transfers.last.name, contains('Pick-up from Arrival terminal'));
      expect(transfers.first.endMinutes, lessThanOrEqualTo(journey.startMinutes));
      expect(transfers.last.startMinutes, greaterThanOrEqualTo(journey.endMinutes));
    });
  }
}
