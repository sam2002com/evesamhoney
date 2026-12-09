-- Phase 2 foundation: roles, ownership, tokens, UUIDs, idempotency, audit, location reference data (FR-01, FR-23, NFR-01/02).
-- Idempotent where MariaDB allows (IF NOT EXISTS). Never drops data.

ALTER TABLE client ADD COLUMN IF NOT EXISTS ehms_role VARCHAR(30) NULL COMMENT 'administrator|management|field_officer|beekeeper|farmer|quality_officer|production_officer|storekeeper|sales_officer|accountant|customer';
ALTER TABLE client ADD COLUMN IF NOT EXISTS farmer_id INT NULL COMMENT 'for ehms_role=farmer: the farmer record this account may see';
UPDATE client SET ehms_role='administrator' WHERE client_type='director' AND ehms_role IS NULL;

-- Which farmers / apiaries a field officer or beekeeper is responsible for.
CREATE TABLE IF NOT EXISTS assignment (
  id INT AUTO_INCREMENT PRIMARY KEY,
  client_id INT NOT NULL,
  entity_type ENUM('farmer','apiary') NOT NULL,
  entity_id INT NOT NULL,
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_assignment (client_id, entity_type, entity_id),
  KEY (entity_type, entity_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Opaque bearer tokens; only the SHA-256 of the token is stored.
CREATE TABLE IF NOT EXISTS api_token (
  id INT AUTO_INCREMENT PRIMARY KEY,
  client_id INT NOT NULL,
  token_hash CHAR(64) NOT NULL,
  device_label VARCHAR(100) NULL,
  created_at DATETIME NOT NULL,           -- UTC
  expires_at DATETIME NOT NULL,           -- UTC
  revoked_at DATETIME NULL,
  last_used_at DATETIME NULL,
  UNIQUE KEY uq_token (token_hash),
  KEY (client_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Replay protection: same (client, key) + same request returns the stored response; different request -> 409.
CREATE TABLE IF NOT EXISTS api_idempotency (
  id INT AUTO_INCREMENT PRIMARY KEY,
  client_id INT NOT NULL,
  idem_key VARCHAR(80) NOT NULL,
  request_hash CHAR(64) NOT NULL,
  status_code SMALLINT NOT NULL,
  response_body MEDIUMTEXT NOT NULL,
  created_at DATETIME NOT NULL,           -- UTC
  UNIQUE KEY uq_idem (client_id, idem_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Append-only audit trail. Application code only ever INSERTs.
CREATE TABLE IF NOT EXISTS audit_log (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  occurred_at DATETIME NOT NULL,          -- UTC
  actor_client_id INT NULL,
  actor_role VARCHAR(30) NULL,
  action VARCHAR(60) NOT NULL,            -- e.g. farmer.create, auth.login, auth.denied
  entity_type VARCHAR(40) NULL,
  entity_uuid CHAR(36) NULL,
  detail TEXT NULL,                       -- JSON
  ip VARCHAR(45) NULL,
  KEY (entity_type, entity_uuid),
  KEY (actor_client_id),
  KEY (action)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Client-generated UUIDs (idempotent creates, offline sync). Existing rows are backfilled.
ALTER TABLE farmer ADD COLUMN IF NOT EXISTS uuid CHAR(36) NULL;
ALTER TABLE farm ADD COLUMN IF NOT EXISTS uuid CHAR(36) NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS uuid CHAR(36) NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS uuid CHAR(36) NULL;
ALTER TABLE honey_harvest ADD COLUMN IF NOT EXISTS uuid CHAR(36) NULL;
UPDATE farmer SET uuid=UUID() WHERE uuid IS NULL;
UPDATE farm SET uuid=UUID() WHERE uuid IS NULL;
UPDATE apiary SET uuid=UUID() WHERE uuid IS NULL;
UPDATE beehive SET uuid=UUID() WHERE uuid IS NULL;
UPDATE honey_harvest SET uuid=UUID() WHERE uuid IS NULL;
ALTER TABLE farmer MODIFY uuid CHAR(36) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_farmer_uuid (uuid);
ALTER TABLE farm MODIFY uuid CHAR(36) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_farm_uuid (uuid);
ALTER TABLE apiary MODIFY uuid CHAR(36) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_apiary_uuid (uuid);
ALTER TABLE beehive MODIFY uuid CHAR(36) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_beehive_uuid (uuid);
ALTER TABLE honey_harvest MODIFY uuid CHAR(36) NOT NULL, ADD UNIQUE KEY IF NOT EXISTS uq_harvest_uuid (uuid);

-- FR-02: farmer number, registration date and status (soft deactivation; history preserved).
ALTER TABLE farmer ADD COLUMN IF NOT EXISTS farmer_no VARCHAR(20) NULL;
ALTER TABLE farmer ADD COLUMN IF NOT EXISTS status ENUM('active','inactive') NOT NULL DEFAULT 'active';
ALTER TABLE farmer ADD COLUMN IF NOT EXISTS registered_on DATE NULL;
UPDATE farmer SET farmer_no=CONCAT('F', LPAD(id,6,'0')) WHERE farmer_no IS NULL;
UPDATE farmer SET registered_on=DATE(created) WHERE registered_on IS NULL;
ALTER TABLE farmer ADD UNIQUE KEY IF NOT EXISTS uq_farmer_no (farmer_no);

-- Location reference data (FR-03). Counties seeded; subcounties and wards are loaded from official data
-- with tools/import_locations.php (owner to supply the source file).
CREATE TABLE IF NOT EXISTS loc_county (
  id INT PRIMARY KEY,                     -- official county code 1..47
  name VARCHAR(60) NOT NULL,
  UNIQUE KEY uq_county_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS loc_subcounty (
  id INT AUTO_INCREMENT PRIMARY KEY,
  county_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  UNIQUE KEY uq_subcounty (county_id, name),
  CONSTRAINT fk_subcounty_county FOREIGN KEY (county_id) REFERENCES loc_county(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS loc_ward (
  id INT AUTO_INCREMENT PRIMARY KEY,
  subcounty_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  UNIQUE KEY uq_ward (subcounty_id, name),
  CONSTRAINT fk_ward_subcounty FOREIGN KEY (subcounty_id) REFERENCES loc_subcounty(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO loc_county (id,name) VALUES
 (1,'Mombasa'),(2,'Kwale'),(3,'Kilifi'),(4,'Tana River'),(5,'Lamu'),(6,'Taita-Taveta'),(7,'Garissa'),(8,'Wajir'),
 (9,'Mandera'),(10,'Marsabit'),(11,'Isiolo'),(12,'Meru'),(13,'Tharaka-Nithi'),(14,'Embu'),(15,'Kitui'),(16,'Machakos'),
 (17,'Makueni'),(18,'Nyandarua'),(19,'Nyeri'),(20,'Kirinyaga'),(21,'Murang''a'),(22,'Kiambu'),(23,'Turkana'),
 (24,'West Pokot'),(25,'Samburu'),(26,'Trans Nzoia'),(27,'Uasin Gishu'),(28,'Elgeyo-Marakwet'),(29,'Nandi'),
 (30,'Baringo'),(31,'Laikipia'),(32,'Nakuru'),(33,'Narok'),(34,'Kajiado'),(35,'Kericho'),(36,'Bomet'),(37,'Kakamega'),
 (38,'Vihiga'),(39,'Bungoma'),(40,'Busia'),(41,'Siaya'),(42,'Kisumu'),(43,'Homa Bay'),(44,'Migori'),(45,'Kisii'),
 (46,'Nyamira'),(47,'Nairobi');
