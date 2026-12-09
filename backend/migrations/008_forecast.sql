-- Phase 4C: harvest forecast (FR-11). Additive and re-runnable.

-- Configurable forecast inputs. Seeded values are PLACEHOLDER planning assumptions (provisional=1) until an administrator confirms them.
CREATE TABLE IF NOT EXISTS forecast_setting (
  name VARCHAR(40) PRIMARY KEY,
  value DECIMAL(10,2) NOT NULL,
  provisional TINYINT NOT NULL DEFAULT 1,
  reason VARCHAR(255) NULL,
  updated_by INT NULL,
  updated_at DATETIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO forecast_setting (name,value,provisional,reason) VALUES
 ('fallback_honey_kg', 8.00, 1, 'Placeholder fallback honey yield per cycle for hives without history'),
 ('fallback_wax_kg', 1.00, 1, 'Placeholder fallback wax yield per cycle for hives without history'),
 ('min_samples_hive', 2, 1, 'Completed cycles needed before a hive is forecast from its own history'),
 ('min_samples_group', 3, 1, 'Completed cycles needed before a hive type or all hives are used as the basis'),
 ('seasonal_adjust', 1, 1, 'Apply a month factor when enough history exists (1 = on, 0 = off)');

-- Harvest facts rebuilt from the EFFECTIVE ledger (corrections applied) whenever a hive's ledger changes.
CREATE TABLE IF NOT EXISTS hive_harvest_fact (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  hive_id INT NOT NULL,
  event_uuid CHAR(36) NOT NULL,
  colony_cycle_no INT NOT NULL,
  production_cycle_no INT NOT NULL,
  occurred_on DATE NOT NULL,
  honey_kg DECIMAL(10,2) NOT NULL,
  wax_kg DECIMAL(10,2) NOT NULL,
  cycle_completed TINYINT NOT NULL,
  hive_type_id INT NULL,
  county_id INT NULL,
  UNIQUE KEY uq_fact_event (event_uuid),
  KEY ix_fact_hive_cycle (hive_id, colony_cycle_no, production_cycle_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- The forecast AS MADE when a production cycle started, kept so actual harvests can be compared with it later.
CREATE TABLE IF NOT EXISTS hive_forecast (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  hive_id INT NOT NULL,
  colony_cycle_no INT NOT NULL,
  production_cycle_no INT NOT NULL,
  made_on DATE NOT NULL,
  expected_on DATE NOT NULL,
  est_honey_kg DECIMAL(10,2) NOT NULL,
  est_wax_kg DECIMAL(10,2) NOT NULL,
  basis VARCHAR(20) NOT NULL,
  n_samples INT NOT NULL,
  seasonal_factor DECIMAL(6,3) NULL,
  actual_on DATE NULL,
  actual_honey_kg DECIMAL(10,2) NULL,
  actual_wax_kg DECIMAL(10,2) NULL,
  UNIQUE KEY uq_forecast_cycle (hive_id, colony_cycle_no, production_cycle_no),
  KEY ix_forecast_actual (actual_on)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
