-- 019: the exchange rate a booking's budget is measured at.
--
-- Budget lines are costed in whatever currency the supplier quotes. Reporting
-- them in KES needs a rate, and a rate that moves would make last month's
-- variance change every time somebody opened the report.
--
-- So the rate is snapshotted when the reservation is approved and never
-- recalculated. budget_fx holds JSON:
--   {"rates":{"USD":129.00},"locked_at":"2026-09-09 12:00:00"}
--
-- Appended at the end of both tables: rows here are read positionally by
-- `select *` in several places, so a column inserted mid-table would silently
-- shift every index after it.
ALTER TABLE `package_reservation` ADD COLUMN `budget_fx` TEXT NULL AFTER `deposit_authorised_by`;
ALTER TABLE `package_booking`     ADD COLUMN `budget_fx` TEXT NULL AFTER `deposit_authorised_by`;
