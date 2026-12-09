/* Phase 7C: SKUs, packaging runs, finished stock and QR serials (FR-16). Packaging and finished lots are counted in units ("pack"). */

ALTER TABLE stock_lot ADD COLUMN IF NOT EXISTS unit VARCHAR(8) NOT NULL DEFAULT 'kg';

CREATE TABLE IF NOT EXISTS sku (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  code VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(120) NOT NULL,
  pack_size_g INT NOT NULL,
  label_text VARCHAR(255) NULL,
  shelf_life_days INT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS packaging_run (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  sku_id INT NOT NULL,
  bulk_lot_id INT NOT NULL,
  bulk_location_id INT NOT NULL,
  bulk_kg DECIMAL(12,2) NOT NULL,
  material_lot_id INT NOT NULL,
  material_units INT NOT NULL,
  packs INT NOT NULL,
  waste_kg DECIMAL(12,2) NOT NULL DEFAULT 0,
  difference_kg DECIMAL(12,2) NOT NULL DEFAULT 0,
  finished_lot_id INT NOT NULL,
  packed_on DATE NOT NULL,
  expiry_on DATE NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (bulk_lot_id), KEY (finished_lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS pack_serial (
  id INT AUTO_INCREMENT PRIMARY KEY,
  run_id INT NOT NULL,
  finished_lot_id INT NOT NULL,
  serial VARCHAR(30) NOT NULL UNIQUE,
  qr_token CHAR(24) NOT NULL UNIQUE,
  scans INT NOT NULL DEFAULT 0,
  first_scan_at DATETIME NULL,
  last_scan_at DATETIME NULL,
  flagged TINYINT(1) NOT NULL DEFAULT 0,
  KEY (run_id), KEY (finished_lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
