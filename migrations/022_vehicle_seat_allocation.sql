-- 022: which seats a booking holds on a vehicle.
--
-- `vehicle.seating` says what shape a vehicle is. Nothing said who was sitting
-- in it, so the seat plan the app now draws had only one state it could
-- honestly show: available. This is the missing half.
--
-- One row per seat per booking. Seats are held from the moment a booking is
-- confirmed and become occupied when the tour goes active, which is exactly the
-- two events the office already recognises.
--
-- Keyed on the registration rather than vehicle.id because that is what the
-- itinerary stores: transport_details holds mode_identity as a registration,
-- singly or as an array, and every existing query against vehicle assignment
-- matches on it.
--
-- The date window is copied from the booking rather than joined at read time.
-- A booking's row moves from package_reservation to package_booking on first
-- payment, so a join would have to look in two places on every read; and once a
-- seat is held, the window it is held for should not change under it because
-- somebody edited the booking dates.

CREATE TABLE IF NOT EXISTS `vehicle_seat_allocation` (
  `id`            INT(11)     NOT NULL AUTO_INCREMENT,
  `regno`         VARCHAR(20) NOT NULL DEFAULT '',
  `reservationid` VARCHAR(50) NOT NULL DEFAULT '',
  `seat_no`       INT(11)     NOT NULL DEFAULT 0,
  -- 'booked' once the deposit confirms the booking, 'occupied' once the tour
  -- is under way. Nothing else is written here; a released seat is deleted.
  `status`        VARCHAR(20) NOT NULL DEFAULT 'booked',
  `travel_from`   VARCHAR(20) NOT NULL DEFAULT '',
  `travel_to`     VARCHAR(20) NOT NULL DEFAULT '',
  `dated`         VARCHAR(20) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  -- One booking cannot hold the same seat on the same vehicle twice, which is
  -- what makes re-running the allocation safe.
  UNIQUE KEY `uq_seat_per_booking` (`regno`,`reservationid`,`seat_no`),
  -- The two reads: what is taken on this vehicle over a window, and what does
  -- this booking hold.
  KEY `idx_regno_window` (`regno`,`travel_from`,`travel_to`),
  KEY `idx_reservation` (`reservationid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
