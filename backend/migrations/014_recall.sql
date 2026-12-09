/* Phase 7E: recalls (FR-20). A recall quarantines the root lot and every lot made from it; actions are recorded and append-only. */

CREATE TABLE IF NOT EXISTS recall (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  root_lot_id INT NOT NULL,
  reason VARCHAR(255) NOT NULL,
  status VARCHAR(8) NOT NULL DEFAULT 'open',
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  closed_by INT NULL,
  closed_at DATETIME NULL,
  close_note VARCHAR(255) NULL,
  KEY (status), KEY (root_lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recall_lot (
  id INT AUTO_INCREMENT PRIMARY KEY,
  recall_id INT NOT NULL,
  lot_id INT NOT NULL,
  previous_status VARCHAR(12) NOT NULL,
  qty_on_hand DECIMAL(12,2) NOT NULL,
  UNIQUE KEY uq_recall_lot (recall_id, lot_id),
  KEY (lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recall_action (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  recall_id INT NOT NULL,
  lot_id INT NULL,
  action VARCHAR(20) NOT NULL,
  note VARCHAR(500) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (recall_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
