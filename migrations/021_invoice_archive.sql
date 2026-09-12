-- 021: invoices can be archived.
--
-- The portal had no invoice list of its own. Invoices were only ever reached
-- through the reservation they belonged to, so there was no way to answer
-- "what is waiting to be verified?" or "what did we cancel?" without opening
-- bookings one at a time.
--
-- The new Invoices menu is a list per status. Old invoices would silt those
-- queues up, so an invoice can be archived: hidden from the four working
-- queues and kept, whole, in a fifth. Nothing is deleted - booking_invoice_delete()
-- already exists for the case where a row should genuinely go, and it refuses
-- once money has touched the invoice.
--
-- The three columns are APPENDED. Rows of this table are read positionally
-- ($row[7] is amount_due), so a column inserted mid-table would silently shift
-- every index after it across the app, the API and the receipts.

ALTER TABLE `package_booking_invoice`
  ADD COLUMN `archived`    VARCHAR(2)   NOT NULL DEFAULT '0',
  ADD COLUMN `archived_at` VARCHAR(20)  NOT NULL DEFAULT '',
  ADD COLUMN `archived_by` VARCHAR(50)  NOT NULL DEFAULT '';

-- The queues filter on archived and then on status; every list also orders by
-- id desc, which the primary key already serves.
ALTER TABLE `package_booking_invoice`
  ADD INDEX `idx_archived_status` (`archived`,`status`);
