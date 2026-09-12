-- 020: money columns become DECIMAL(14,2).
--
-- Every amount in this system was stored as VARCHAR. SUM() therefore coerced to
-- float and leaked binary error straight to the screen - a real invoice total
-- rendered as 3.4799999999999995 rather than 3.48. That was patched at the two
-- places it showed, but the cause sat under every other sum in the codebase.
--
-- Two things make this safe to do in place:
--
--   MODIFY keeps the column where it is. Rows here are read positionally
--   ($row[7]), so a column that moved would silently shift every index after
--   it. MODIFY changes the type and nothing else.
--
--   The data was surveyed first: across all twelve columns there were zero
--   non-numeric values and exactly two blanks. Those two are normalised to 0
--   below, because an empty string cannot become a number and MySQL 8 in strict
--   mode is right to refuse it.
--
-- PHP reads these as strings either way, so nothing in the application has to
-- change: "3.48" and 3.48 both interpolate and compare the same. What changes is
-- that the database now does the arithmetic in decimal.

-- ---- normalise the blanks first -------------------------------------------
UPDATE `package_reservation_charges` SET `unit_price` = '0'
 WHERE `unit_price` IS NULL OR TRIM(`unit_price`) = '';

UPDATE `package_reservation` SET `amount_due` = '0'
 WHERE `amount_due` IS NULL OR TRIM(`amount_due`) = '';

-- ---- then change the types -------------------------------------------------
ALTER TABLE `package_reservation_charges`
  MODIFY `unit_price`       DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `total_amount`     DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `facilitation_fee` DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `amount_due`       DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `amount_paid`      DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `balance`          DECIMAL(14,2) NOT NULL DEFAULT 0.00;

ALTER TABLE `package_booking_invoice`
  MODIFY `amount_due`      DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `amount_paid`     DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `invoiced_amount` DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  MODIFY `tax_amount`      DECIMAL(14,2) NOT NULL DEFAULT 0.00;

ALTER TABLE `package_reservation`
  MODIFY `amount_due` DECIMAL(14,2) NOT NULL DEFAULT 0.00;

ALTER TABLE `package_booking`
  MODIFY `amount_due` DECIMAL(14,2) NOT NULL DEFAULT 0.00;
