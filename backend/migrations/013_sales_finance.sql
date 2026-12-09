/* Phase 7D: customers, sales orders, invoices, payments, returns (FR-18); expenses and margins (FR-19). KES, two decimals. */

ALTER TABLE sku ADD COLUMN IF NOT EXISTS list_price DECIMAL(12,2) NULL;

CREATE TABLE IF NOT EXISTS sales_setting (
  name VARCHAR(40) NOT NULL PRIMARY KEY,
  value DECIMAL(6,2) NOT NULL,
  provisional TINYINT(1) NOT NULL DEFAULT 1,
  reason VARCHAR(255) NULL,
  updated_by INT NULL,
  updated_at DATETIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO sales_setting (name,value,provisional) VALUES ('vat_rate_pct', 0.00, 1), ('max_discount_pct', 10.00, 1);

CREATE TABLE IF NOT EXISTS customer (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  name VARCHAR(120) NOT NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'retail',
  phone VARCHAR(20) NULL,
  email VARCHAR(120) NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sales_order (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  customer_id INT NOT NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'draft',
  order_date DATE NOT NULL,
  tax_rate_pct DECIMAL(6,2) NOT NULL,
  subtotal DECIMAL(12,2) NOT NULL,
  discount_total DECIMAL(12,2) NOT NULL,
  tax_total DECIMAL(12,2) NOT NULL,
  total DECIMAL(12,2) NOT NULL,
  notes VARCHAR(500) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  confirmed_at DATETIME NULL,
  dispatched_at DATETIME NULL,
  cancel_reason VARCHAR(255) NULL,
  KEY (status), KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sales_order_line (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL,
  sku_id INT NOT NULL,
  qty INT NOT NULL,
  unit_price DECIMAL(12,2) NOT NULL,
  discount_pct DECIMAL(5,2) NOT NULL DEFAULT 0,
  net_amount DECIMAL(12,2) NOT NULL,
  cogs_unit DECIMAL(12,4) NULL,
  returned_qty INT NOT NULL DEFAULT 0,
  restocked_qty INT NOT NULL DEFAULT 0,
  KEY (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sales_reservation (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL,
  line_id INT NOT NULL,
  lot_id INT NOT NULL,
  qty INT NOT NULL,
  returned_qty INT NOT NULL DEFAULT 0,
  state VARCHAR(10) NOT NULL DEFAULT 'reserved',
  KEY (lot_id, state), KEY (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS invoice (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  order_id INT NOT NULL UNIQUE,
  customer_id INT NOT NULL,
  total DECIMAL(12,2) NOT NULL,
  credited DECIMAL(12,2) NOT NULL DEFAULT 0,
  void TINYINT(1) NOT NULL DEFAULT 0,
  issued_on DATE NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS invoice_payment (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  invoice_id INT NOT NULL,
  kind VARCHAR(8) NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  method VARCHAR(8) NOT NULL,
  reference VARCHAR(60) NOT NULL,
  paid_on DATE NOT NULL,
  actor_client_id INT NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_inv_ref (invoice_id, kind, reference)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sales_return (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  order_id INT NOT NULL,
  invoice_id INT NOT NULL,
  reason VARCHAR(255) NOT NULL,
  restock TINYINT(1) NOT NULL DEFAULT 0,
  credit_net DECIMAL(12,2) NOT NULL,
  credit_total DECIMAL(12,2) NOT NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sales_return_line (
  id INT AUTO_INCREMENT PRIMARY KEY,
  return_id INT NOT NULL,
  line_id INT NOT NULL,
  qty INT NOT NULL,
  KEY (return_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS expense (
  id INT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL UNIQUE,
  no VARCHAR(12) NULL UNIQUE,
  category VARCHAR(12) NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  expense_on DATE NOT NULL,
  payee VARCHAR(120) NULL,
  reference VARCHAR(60) NULL,
  description VARCHAR(255) NULL,
  farm_id INT NULL,
  apiary_id INT NULL,
  batch_no VARCHAR(30) NULL,
  request_hash CHAR(64) NOT NULL,
  created_by INT NOT NULL,
  created_at DATETIME NOT NULL,
  KEY (expense_on), KEY (category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
