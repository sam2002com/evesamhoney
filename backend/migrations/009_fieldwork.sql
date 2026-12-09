-- Phase 5A: inspections (FR-06), harvest with batch and stock receipt (FR-12), record images, sync outcomes (FR-22). Additive and re-runnable.
CREATE TABLE IF NOT EXISTS inspection (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  hive_id INT NOT NULL,
  inspector_id INT NULL,
  inspected_on DATE NOT NULL,
  kind VARCHAR(12) NOT NULL DEFAULT 'scheduled',
  colony_condition VARCHAR(20) NOT NULL,
  queen_observation VARCHAR(24) NULL,
  comb_condition VARCHAR(12) NULL,
  honey_maturity VARCHAR(12) NULL,
  pests_disease VARCHAR(255) NULL,
  water_forage VARCHAR(255) NULL,
  hive_condition VARCHAR(255) NULL,
  action_taken VARCHAR(255) NULL,
  next_inspection_on DATE NULL,
  notes VARCHAR(500) NULL,
  gps_lat DECIMAL(9,6) NULL,
  gps_lng DECIMAL(9,6) NULL,
  gps_accuracy_m DECIMAL(8,2) NULL,
  gps_captured_at DATETIME NULL,
  gps_manual_reason VARCHAR(255) NULL,
  event_uuid CHAR(36) NULL,
  request_hash CHAR(64) NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (hive_id, inspected_on),
  CONSTRAINT fk_insp_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS harvest (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  hive_id INT NOT NULL,
  colony_cycle_no INT NOT NULL,
  production_cycle_no INT NOT NULL,
  harvested_on DATE NOT NULL,
  honey_net_kg DECIMAL(10,2) NOT NULL,
  wax_kg DECIMAL(10,2) NOT NULL,
  gross_comb_kg DECIMAL(10,2) NULL,
  method VARCHAR(60) NOT NULL,
  comb_condition VARCHAR(12) NULL,
  cycle_completed TINYINT NOT NULL,
  moisture_pct DECIMAL(5,2) NULL,
  notes VARCHAR(500) NULL,
  batch_no VARCHAR(20) NULL UNIQUE,
  officer_id INT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'posted',
  reversed_at DATETIME NULL,
  reversed_by INT NULL,
  reversal_reason VARCHAR(255) NULL,
  request_hash CHAR(64) NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (hive_id, harvested_on),
  CONSTRAINT fk_harvest2_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* Immutable stock ledger. The unique key makes a second receipt (or second reversal) for the same harvest impossible. */
CREATE TABLE IF NOT EXISTS stock_movement (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  harvest_id INT NOT NULL,
  item VARCHAR(12) NOT NULL,
  kind VARCHAR(10) NOT NULL,
  batch_no VARCHAR(20) NOT NULL,
  qty_kg DECIMAL(10,2) NOT NULL,
  actor_client_id INT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_move (harvest_id, item, kind),
  KEY (batch_no),
  CONSTRAINT fk_move_harvest FOREIGN KEY (harvest_id) REFERENCES harvest(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS record_image (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  owner_type VARCHAR(12) NOT NULL,
  owner_id INT NOT NULL,
  image VARCHAR(120) NOT NULL,
  mime VARCHAR(20) NOT NULL,
  bytes INT NOT NULL,
  sha256 CHAR(64) NOT NULL,
  uploaded_by INT NULL,
  created_at DATETIME NOT NULL,
  KEY (owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sync_op (
  id INT AUTO_INCREMENT PRIMARY KEY,
  client_id INT NOT NULL,
  op_uuid CHAR(36) NOT NULL,
  op_type VARCHAR(24) NOT NULL,
  request_hash CHAR(64) NOT NULL,
  status VARCHAR(10) NOT NULL,
  http_status SMALLINT NOT NULL,
  response MEDIUMTEXT NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_op (client_id, op_uuid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
