-- 018: actual expenditure against a booking.
--
-- package_reservation_charges already carries the budget: total_amount is what
-- the component was costed at, facilitation_fee the margin, amount_due what the
-- client pays. Nothing recorded what was actually paid out, so a trip's margin
-- could never be checked after the fact.
--
-- chargeid is optional. An expense usually maps to a budgeted line, but real
-- spending includes things nobody budgeted, and those must still be recordable.
CREATE TABLE IF NOT EXISTS `booking_expense` (
  `id`            int(11) NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50)  NOT NULL,
  `chargeid`      varchar(50)  NOT NULL DEFAULT '',
  `category`      varchar(50)  NOT NULL DEFAULT 'other',
  `supplier`      varchar(255) NOT NULL DEFAULT '',
  `description`   varchar(255) NOT NULL DEFAULT '',
  `amount`        decimal(14,2) NOT NULL DEFAULT 0.00,
  `currency`      varchar(20)  NOT NULL DEFAULT 'KES',
  `dated`         date         DEFAULT NULL,
  `payment_ref`   varchar(100) NOT NULL DEFAULT '',
  `recorded_by`   varchar(50)  NOT NULL DEFAULT '',
  `created_at`    timestamp    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_expense_reservation` (`reservationid`),
  KEY `idx_expense_category` (`category`),
  KEY `idx_expense_dated` (`dated`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
