-- Phase 3 slice 3: apiary (FR-04). Additive and re-runnable. The legacy geofence_m radius column is left unused.
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS status ENUM('active','inactive') NOT NULL DEFAULT 'active';
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS polygon LONGTEXT NULL COMMENT 'JSON array of {latitude,longitude}, open ring';
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS capacity INT NULL COMMENT 'maximum number of hives';
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS established_on DATE NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS gps_accuracy_m DECIMAL(8,2) NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS geofence_override_reason VARCHAR(255) NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS image_mime VARCHAR(30) NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS image_bytes INT NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS image_sha256 CHAR(64) NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS image_uploaded_at DATETIME NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS image_uploaded_by INT NULL;
ALTER TABLE apiary ADD UNIQUE KEY IF NOT EXISTS uq_apiary_no (no);
ALTER TABLE apiary ADD KEY IF NOT EXISTS ix_apiary_status (status);
