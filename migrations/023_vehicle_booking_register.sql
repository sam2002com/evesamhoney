-- 023: the register of when each vehicle is spoken for.
--
-- Which vehicle a booking uses has only ever been derivable: it lives inside
-- the transport_details JSON on each itinerary leg, so answering "is KCW099E
-- free next Tuesday?" meant reading every leg of every booking and decoding
-- each one in PHP. vehicle_booking_clashes() does exactly that, and it is the
-- reason there has never been a vehicle calendar - the question was too
-- expensive to ask across a whole month.
--
-- This is that answer, written down when the booking is confirmed: one row per
-- vehicle per booking, with the dates it is wanted for. It is a register, not a
-- second source of truth - the itinerary still decides which vehicle is
-- assigned, and the register is rebuilt from it at every stage change.
--
-- Distinct from vehicle_seat_allocation, which is per seat. A vehicle with no
-- seat plan on file holds no seats but is still unavailable, and the calendar
-- has to show that.

CREATE TABLE IF NOT EXISTS `vehicle_booking_register` (
  `id`            INT(11)     NOT NULL AUTO_INCREMENT,
  `regno`         VARCHAR(20) NOT NULL DEFAULT '',
  `reservationid` VARCHAR(50) NOT NULL DEFAULT '',
  -- 'booked' once the deposit confirms it, 'active' while the tour is running.
  -- A released vehicle is deleted, the same as a released seat.
  `status`        VARCHAR(20) NOT NULL DEFAULT 'booked',
  `travel_from`   VARCHAR(20) NOT NULL DEFAULT '',
  `travel_to`     VARCHAR(20) NOT NULL DEFAULT '',
  -- Copied so the calendar can name a booking without joining two tables that
  -- a row migrates between on first payment.
  `package`       VARCHAR(255) NOT NULL DEFAULT '',
  `clientid`      VARCHAR(50) NOT NULL DEFAULT '',
  `travellers`    INT(11)     NOT NULL DEFAULT 0,
  `dated`         VARCHAR(20) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  -- A booking holds a given vehicle once. Re-running the registration updates
  -- rather than duplicating.
  UNIQUE KEY `uq_vehicle_per_booking` (`regno`,`reservationid`),
  -- The calendar reads a window across all vehicles; the availability check
  -- reads a window for one.
  KEY `idx_window` (`travel_from`,`travel_to`),
  KEY `idx_regno_window` (`regno`,`travel_from`,`travel_to`),
  KEY `idx_reservation` (`reservationid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
