-- Phase 3 slice 4: hive (FR-05). Additive and re-runnable. Lifecycle columns (stage_*) stay until the Phase 4 event ledger replaces them.
CREATE TABLE IF NOT EXISTS hive_type (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(30) NOT NULL,
  name VARCHAR(80) NOT NULL,
  active TINYINT NOT NULL DEFAULT 1,
  UNIQUE KEY uq_hive_type_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- PROVISIONAL list: actual Evesam hive types are still to be confirmed by the owner.
INSERT IGNORE INTO hive_type (code,name) VALUES ('langstroth','Langstroth'),('kenya_top_bar','Kenya Top Bar'),('log','Log hive'),('other','Other');

ALTER TABLE beehive ADD COLUMN IF NOT EXISTS status ENUM('active','inactive','abandoned','retired') NOT NULL DEFAULT 'active';
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS type_id INT NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS first_arrival_on DATE NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS queen_excluder_on DATE NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS honey_chamber_on DATE NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS gps_lat DECIMAL(10,7) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS gps_lng DECIMAL(10,7) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS gps_accuracy_m DECIMAL(8,2) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS geofence_override_reason VARCHAR(255) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS qr_token CHAR(24) NULL;
UPDATE beehive SET qr_token=SUBSTRING(MD5(CONCAT(UUID(),RAND())),1,24) WHERE qr_token IS NULL;
ALTER TABLE beehive MODIFY qr_token CHAR(24) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_beehive_qr (qr_token);
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image VARCHAR(255) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image_mime VARCHAR(30) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image_bytes INT NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image_sha256 CHAR(64) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image_uploaded_at DATETIME NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS image_uploaded_by INT NULL;
ALTER TABLE beehive ADD UNIQUE KEY IF NOT EXISTS uq_beehive_no (no);
ALTER TABLE beehive ADD KEY IF NOT EXISTS ix_beehive_status (status);

-- Append-only movement history; the hive keeps its number and uuid when it moves.
CREATE TABLE IF NOT EXISTS hive_relocation (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL,
  hive_id INT NOT NULL,
  from_apiary_id INT NOT NULL,
  to_apiary_id INT NOT NULL,
  moved_on DATE NOT NULL,
  reason VARCHAR(255) NOT NULL,
  actor_client_id INT NULL,
  recorded_at DATETIME NOT NULL,
  UNIQUE KEY uq_relocation_uuid (uuid),
  KEY ix_relocation_hive (hive_id),
  CONSTRAINT fk_relocation_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
