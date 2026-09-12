import 'package:flutter/material.dart';

import '../localization/app_language_controller.dart';

/// What a seat is doing, and the artwork for it.
///
/// The four states come from the icons in assets, which are named for them.
///
/// The server fills them from `vehicle_seat_allocation`: a seat becomes
/// `booked` when the deposit confirms the booking that holds it, and `occupied`
/// once that tour is under way. A seat nobody holds is absent from the map and
/// draws `empty`, which is all the plan on its own could ever say.
///
/// `reserved` has no writer yet - nothing in the office puts a seat aside
/// without a booking behind it - but the icon exists and the path is open.
enum SeatStatus { empty, booked, reserved, occupied }

extension SeatStatusArt on SeatStatus {
  String get asset {
    switch (this) {
      case SeatStatus.empty:
        return "assets/images/seat_empty.png";
      case SeatStatus.booked:
        return "assets/images/seat_booked.png";
      case SeatStatus.reserved:
        return "assets/images/seat_reserved.png";
      case SeatStatus.occupied:
        return "assets/images/seat_occupied.png";
    }
  }

  String get label {
    final t = AppLanguageController.instance;
    switch (this) {
      case SeatStatus.empty:
        return t.tr('seat_available');
      case SeatStatus.booked:
        return t.tr('seat_booked');
      case SeatStatus.reserved:
        return t.tr('seat_reserved');
      case SeatStatus.occupied:
        return t.tr('seat_occupied');
    }
  }

  /// The number sits on the seat back, which is pale on some of these and
  /// saturated on others.
  Color get numberColour =>
      this == SeatStatus.empty ? Colors.black87 : Colors.white;
}

/// The server's words for these states, turned into the enum.
///
/// Anything unrecognised falls back to empty rather than throwing: a state this
/// build has not heard of is better drawn as an available seat than as a crash,
/// and an app in the field outlives the server it was written against.
Map<int, SeatStatus> seatStatusOf(Map<int, String> raw) {
  const names = <String, SeatStatus>{
    'booked': SeatStatus.booked,
    'reserved': SeatStatus.reserved,
    'occupied': SeatStatus.occupied,
    'empty': SeatStatus.empty,
  };
  return raw.map((seat, state) =>
      MapEntry(seat, names[state.toLowerCase().trim()] ?? SeatStatus.empty));
}

/// The seat plan a vehicle carries in `vehicle.seating`, drawn.
///
/// The office writes the plan as a small character grid, one row per line:
///
///     00xx3
///     00x00
///     xxx00
///     00x00
///     00000
///
/// `0` is a passenger seat, `x` is the space between seats - an aisle, a wheel
/// arch, a doorway - and `3` is the driver. Rows are separated by newlines, and
/// the column a character sits in is where that seat is across the vehicle.
///
/// It was stored and never shown, so a traveller booking a twenty-seater had no
/// way to know whether that meant five rows of four or a minibus with a gangway
/// down one side. This turns the string into the picture it already describes.
class VehicleSeatMap extends StatelessWidget {
  /// The raw value from `vehicle.seating`.
  final String plan;

  /// Drawn beneath the plan when given, so the capacity on the vehicle record
  /// can be read against what the plan actually contains.
  final String capacity;

  /// Status by seat number, for callers that know. Seats absent from the map
  /// are drawn empty, which is every seat until something records occupancy.
  final Map<int, SeatStatus> status;

  const VehicleSeatMap({
    Key? key,
    required this.plan,
    this.capacity = "",
    this.status = const {},
  }) : super(key: key);

  /// Whether there is anything worth drawing. Most vehicles have no plan
  /// recorded, and an empty frame is worse than no frame.
  static bool hasPlan(String plan) => _rowsOf(plan).isNotEmpty;

  /// How many passenger seats the plan describes. The driver is not one.
  static int seatCount(String plan) {
    var n = 0;
    for (final row in _rowsOf(plan)) {
      for (final cell in row.split("")) {
        if (_kindOf(cell) == _Cell.seat) n++;
      }
    }
    return n;
  }

  /// Rows, cleaned up.
  ///
  /// The column stores CRLF, so `\r` has to go or it becomes a phantom cell at
  /// the end of every row. Blank lines are dropped rather than drawn as an
  /// empty band, and a plan with no seats or driver in it at all is treated as
  /// no plan - that is what a stray space in the field looks like.
  static List<String> _rowsOf(String plan) {
    final rows = plan
        .replaceAll("\r\n", "\n")
        .replaceAll("\r", "\n")
        .split("\n")
        .map((r) => r.trimRight())
        .where((r) => r.trim().isNotEmpty)
        .toList();
    final meaningful = rows.any((r) => r
        .split("")
        .any((c) => _kindOf(c) == _Cell.seat || _kindOf(c) == _Cell.driver));
    return meaningful ? rows : <String>[];
  }

  /// Anything that is not a seat or the driver is space. Being permissive here
  /// is deliberate: a plan typed with a space or a dash instead of an `x` still
  /// draws correctly rather than turning into a wall of unknown symbols.
  static _Cell _kindOf(String c) {
    switch (c) {
      case "0":
        return _Cell.seat;
      case "3":
        return _Cell.driver;
      default:
        return _Cell.space;
    }
  }

  Widget _seat(double size, int number, SeatStatus state) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(state.asset, width: size, height: size, fit: BoxFit.contain),
          // On the seat back rather than dead centre - the lower third of the
          // artwork is the seat base, where a number reads as a label on the
          // floor rather than on the seat.
          Padding(
            padding: EdgeInsets.only(bottom: size * 0.16),
            child: Text(
              "$number",
              style: TextStyle(
                fontSize: size * 0.34,
                fontWeight: FontWeight.w700,
                color: state.numberColour,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The driver is not one of the four statuses - it is not a seat anyone can
  /// be sold - so it is drawn differently on purpose rather than borrowing one
  /// of their colours and muddling the key.
  Widget _driver(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.airline_seat_recline_normal,
        size: size * 0.62,
        color: Colors.white,
      ),
    );
  }

  Widget _space(double size) => SizedBox(width: size, height: size);

  Widget _key(Widget swatch, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    final rows = _rowsOf(plan);
    if (rows.isEmpty) return const SizedBox.shrink();

    final columns = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    final seats = seatCount(plan);
    final hasDriver = rows.any((r) => r.contains("3"));

    return LayoutBuilder(
      builder: (context, constraints) {
        // The plan is as wide as its widest row. Cells shrink to fit rather
        // than scrolling sideways, because a seat plan you have to pan across
        // is no easier to read than the string was. Floored so a very wide
        // plan stays legible, and capped so a two-column one does not become
        // comically large.
        const gap = 6.0;
        const framePadding = 14.0;
        final available =
            constraints.maxWidth - (framePadding * 2) - (gap * (columns - 1));
        var size = available / columns;
        if (size > 44) size = 44;
        if (size < 18) size = 18;

        var seatNumber = 0;
        // Only the states actually on screen get a key. A legend listing four
        // colours when every seat is the same one invents distinctions the
        // data cannot make.
        final shown = <SeatStatus>{};

        final grid = <Widget>[];
        for (final row in rows) {
          final cells = <Widget>[];
          for (var i = 0; i < columns; i++) {
            // Rows are allowed to be short; the missing tail is space, not an
            // error.
            final c = i < row.length ? row[i] : " ";
            switch (_kindOf(c)) {
              case _Cell.seat:
                seatNumber++;
                final state = status[seatNumber] ?? SeatStatus.empty;
                shown.add(state);
                cells.add(_seat(size, seatNumber, state));
                break;
              case _Cell.driver:
                cells.add(_driver(size));
                break;
              case _Cell.space:
                cells.add(_space(size));
                break;
            }
            if (i < columns - 1) cells.add(const SizedBox(width: gap));
          }
          grid.add(Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: cells),
          ));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The vehicle body. The heavier top edge is the front, which is
            // what makes the driver's position read as the front rather than
            // as a seat that happens to be dark.
            Container(
              padding: const EdgeInsets.all(framePadding),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                  bottom: Radius.circular(14),
                ),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_upward_rounded,
                          size: 13, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        appLanguage.tr('front_of_vehicle'),
                        style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.5,
                            color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...grid,
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final state in SeatStatus.values)
                  if (shown.contains(state))
                    _key(
                      Image.asset(state.asset, width: 18, height: 18),
                      state.label,
                    ),
                if (hasDriver) _key(_driver(18), appLanguage.tr('driver_seat')),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              capacity.trim().isEmpty
                  ? "$seats ${appLanguage.tr('seats')}"
                  : "$seats ${appLanguage.tr('seats')} · "
                      "${appLanguage.tr('capacity')} $capacity",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
        );
      },
    );
  }
}

enum _Cell { seat, driver, space }
