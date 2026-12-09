/* Phase 7B: processing work orders, genealogy and mass balance (FR-15). Stock effects go through stock_ledger only. */

CREATE TABLE IF NOT EXISTS processing_setting (
  name VARCHAR(40) NOT NULL PRIMARY KEY,
  value DECIMAL(6,2) NOT NULL,
  provisional TINYINT(1) NOT NULL DEFAULT 1,
  reason VARCHAR(255) NULL,
  updated_by INT NULL,
  updated_at DATETIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO processing_setting (name,value,provisional) VALUES ('mass_balance_tolerance_pct', 2.00, 1);

CREATE TABLE IF NOT EXISTS work_order (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  status VARCHAR(12) NOT NULL DEFAULT 'draft',
  family VARCHAR(8) NOT NULL,
  planned_on DATE NOT NULL,
  operator VARCHAR(80) NULL,
  notes VARCHAR(500) NULL,
  input_kg DECIMAL(12,2) NOT NULL DEFAULT 0,
  output_kg DECIMAL(12,2) NULL,
  loss_kg DECIMAL(12,2) NULL,
  yield_pct DECIMAL(6,2) NULL,
  tolerance_pct DECIMAL(6,2) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  started_at DATETIME NULL,
  completed_at DATETIME NULL,
  cancel_reason VARCHAR(255) NULL,
  KEY (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS work_order_input (
  id INT AUTO_INCREMENT PRIMARY KEY,
  work_order_id INT NOT NULL,
  lot_id INT NOT NULL,
  location_id INT NOT NULL,
  qty_kg DECIMAL(12,2) NOT NULL,
  UNIQUE KEY uq_wo_lot (work_order_id, lot_id),
  KEY (lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS work_order_output (
  id INT AUTO_INCREMENT PRIMARY KEY,
  work_order_id INT NOT NULL,
  lot_id INT NOT NULL,
  qty_kg DECIMAL(12,2) NOT NULL,
  KEY (work_order_id),
  KEY (lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS work_order_step (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  work_order_id INT NOT NULL,
  kind VARCHAR(12) NOT NULL,
  performed_on DATE NOT NULL,
  operator VARCHAR(80) NULL,
  notes VARCHAR(500) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (work_order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
