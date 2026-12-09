-- Phase 7A: general stock lots and immutable ledger (FR-17), suppliers and procurement (FR-13), quality (FR-14), payables.
-- Replaces stock_movement (Phase 5, harvest-only) as the stock truth; stock_movement is kept as history and no longer written. Additive and re-runnable.

CREATE TABLE IF NOT EXISTS stock_location (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(80) NOT NULL,
  kind VARCHAR(12) NOT NULL DEFAULT 'store',
  active TINYINT NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO stock_location (code,name,kind) VALUES ('FIELD','Field receipts (raw harvest)','field'),('MAIN','Main store','store'),('QUAR','Quarantine area','quarantine'),('PROD','Production floor','production');

/* A lot is one received or produced quantity of one item. Its quantity is NEVER stored: it is the sum of its ledger rows. */
CREATE TABLE IF NOT EXISTS stock_lot (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  lot_no VARCHAR(24) NOT NULL UNIQUE,
  batch_no VARCHAR(40) NULL,
  item VARCHAR(16) NOT NULL,
  source_type VARCHAR(12) NOT NULL,
  source_uuid CHAR(36) NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'quarantine',
  expiry_on DATE NULL,
  created_at DATETIME NOT NULL,
  KEY (item, status),
  KEY (source_type, source_uuid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS stock_ledger (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  lot_id INT NOT NULL,
  location_id INT NOT NULL,
  item VARCHAR(16) NOT NULL,
  kind VARCHAR(12) NOT NULL,
  qty_kg DECIMAL(12,2) NOT NULL,
  ref_type VARCHAR(16) NOT NULL,
  ref_uuid CHAR(36) NOT NULL,
  reason VARCHAR(255) NULL,
  actor_client_id INT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_ledger_ref (lot_id, kind, ref_type, ref_uuid, location_id),
  KEY (item),
  CONSTRAINT fk_ledger_lot FOREIGN KEY (lot_id) REFERENCES stock_lot(id),
  CONSTRAINT fk_ledger_loc FOREIGN KEY (location_id) REFERENCES stock_location(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* Backfill Phase 5 harvest receipts once: one lot per harvest and item (status quarantine until quality releases it). */
INSERT INTO stock_lot (uuid,lot_no,batch_no,item,source_type,source_uuid,status,created_at)
  SELECT UUID(), CONCAT('TMP', UUID()), m.batch_no, m.item, 'harvest', x.uuid, IF(x.status='reversed','closed','quarantine'), MIN(m.created_at)
  FROM stock_movement m JOIN harvest x ON x.id=m.harvest_id
  WHERE NOT EXISTS (SELECT 1 FROM stock_lot l WHERE l.source_type='harvest' AND l.source_uuid=x.uuid AND l.item=m.item)
  GROUP BY x.uuid, m.item, m.batch_no, x.status;
UPDATE stock_lot SET lot_no=CONCAT('L',YEAR(created_at),'-',LPAD(id,6,'0')) WHERE lot_no LIKE 'TMP%';
INSERT INTO stock_ledger (uuid,lot_id,location_id,item,kind,qty_kg,ref_type,ref_uuid,actor_client_id,created_at)
  SELECT UUID(), l.id, (SELECT id FROM stock_location WHERE code='FIELD'), m.item, m.kind, m.qty_kg, 'harvest', x.uuid, m.actor_client_id, m.created_at
  FROM stock_movement m JOIN harvest x ON x.id=m.harvest_id JOIN stock_lot l ON l.source_type='harvest' AND l.source_uuid=x.uuid AND l.item=m.item
  WHERE NOT EXISTS (SELECT 1 FROM stock_ledger g WHERE g.lot_id=l.id AND g.kind=m.kind AND g.ref_type='harvest' AND g.ref_uuid=x.uuid);

/* Quality (FR-14). Limits are PLACEHOLDERS until approved against the applicable standard. */
CREATE TABLE IF NOT EXISTS quality_limit (
  name VARCHAR(40) PRIMARY KEY,
  value DECIMAL(10,2) NOT NULL,
  provisional TINYINT NOT NULL DEFAULT 1,
  reason VARCHAR(255) NULL,
  updated_by INT NULL,
  updated_at DATETIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO quality_limit (name,value,provisional,reason) VALUES ('moisture_max_pct',20.00,1,'Placeholder; must be approved against the applicable standard before deployment');

CREATE TABLE IF NOT EXISTS quality_sample (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  sample_no VARCHAR(24) NOT NULL UNIQUE,
  lot_id INT NOT NULL,
  tested_on DATE NOT NULL,
  method VARCHAR(80) NOT NULL,
  moisture_pct DECIMAL(5,2) NULL,
  sensory VARCHAR(255) NULL,
  contamination VARCHAR(255) NULL,
  limit_moisture_pct DECIMAL(5,2) NOT NULL,
  result VARCHAR(8) NOT NULL,
  officer_id INT NOT NULL,
  notes VARCHAR(500) NULL,
  request_hash CHAR(64) NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (lot_id),
  CONSTRAINT fk_qs_lot FOREIGN KEY (lot_id) REFERENCES stock_lot(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* Append-only record of what happened to a lot's status. */
CREATE TABLE IF NOT EXISTS lot_decision (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  lot_id INT NOT NULL,
  action VARCHAR(16) NOT NULL,
  from_status VARCHAR(12) NOT NULL,
  to_status VARCHAR(12) NOT NULL,
  sample_id INT NULL,
  reason VARCHAR(255) NULL,
  actor_client_id INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (lot_id),
  CONSTRAINT fk_ld_lot FOREIGN KEY (lot_id) REFERENCES stock_lot(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* Procurement (FR-13). */
CREATE TABLE IF NOT EXISTS supplier (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  name VARCHAR(120) NOT NULL,
  kind VARCHAR(12) NOT NULL DEFAULT 'farmer',
  farmer_id INT NULL,
  phone VARCHAR(20) NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL,
  KEY (farmer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS procurement_delivery (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(16) NULL UNIQUE,
  supplier_id INT NOT NULL,
  lot_id INT NOT NULL,
  delivery_date DATE NOT NULL,
  item VARCHAR(16) NOT NULL,
  gross_kg DECIMAL(12,2) NULL,
  net_kg DECIMAL(12,2) NOT NULL,
  unit_price DECIMAL(12,2) NOT NULL,
  amount DECIMAL(14,2) NOT NULL,
  source_batch VARCHAR(40) NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'received',
  decided_at DATETIME NULL,
  decided_by INT NULL,
  notes VARCHAR(500) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (supplier_id),
  CONSTRAINT fk_pd_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(id),
  CONSTRAINT fk_pd_lot FOREIGN KEY (lot_id) REFERENCES stock_lot(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* One payable per accepted delivery; payments are recorded, never transferred automatically. */
CREATE TABLE IF NOT EXISTS payable (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  supplier_id INT NOT NULL,
  delivery_id INT NOT NULL UNIQUE,
  amount DECIMAL(14,2) NOT NULL,
  status VARCHAR(8) NOT NULL DEFAULT 'open',
  created_at DATETIME NOT NULL,
  KEY (supplier_id),
  CONSTRAINT fk_pay_delivery FOREIGN KEY (delivery_id) REFERENCES procurement_delivery(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS payable_payment (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  payable_id INT NOT NULL,
  amount DECIMAL(14,2) NOT NULL,
  method VARCHAR(20) NOT NULL,
  reference VARCHAR(60) NOT NULL,
  paid_on DATE NOT NULL,
  actor_client_id INT NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_pay_ref (payable_id, reference),
  CONSTRAINT fk_pp_payable FOREIGN KEY (payable_id) REFERENCES payable(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
