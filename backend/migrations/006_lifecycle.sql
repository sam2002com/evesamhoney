-- Phase 4A: lifecycle engine (FR-07..FR-09). Additive and re-runnable. Replaces the prototype lifecycle_stage logic for v1.

-- Versioned rules. Rows are never updated or deleted; a change is a new version of the same key.
CREATE TABLE IF NOT EXISTS lifecycle_rule (
  id INT AUTO_INCREMENT PRIMARY KEY,
  scope ENUM('global','match','hive') NOT NULL,
  hive_type_id INT NULL,
  county_id INT NULL,
  season_from TINYINT NULL COMMENT 'month 1-12',
  season_to TINYINT NULL COMMENT 'month 1-12, may wrap the year end',
  hive_id INT NULL,
  version INT NOT NULL,
  effective_from DATE NOT NULL,
  d_arrival_assessment INT NOT NULL,
  d_arrival_to_settlement INT NOT NULL,
  d_settlement_to_chamber INT NOT NULL,
  d_first_harvest INT NOT NULL,
  d_comb_intact INT NOT NULL,
  d_comb_partial INT NOT NULL,
  d_comb_removed INT NOT NULL,
  d_inspection INT NOT NULL,
  d_alert_lead INT NOT NULL,
  reason VARCHAR(255) NOT NULL,
  author_client_id INT NULL,
  created_at DATETIME NOT NULL,
  provisional TINYINT NOT NULL DEFAULT 0 COMMENT '1 = seeded planning default awaiting owner approval',
  approved_by INT NULL,
  approved_at DATETIME NULL,
  KEY ix_rule_scope (scope, effective_from),
  KEY ix_rule_hive (hive_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- SRS planning defaults. NOT biological guarantees; the owner must approve them before production use.
INSERT INTO lifecycle_rule (scope,version,effective_from,d_arrival_assessment,d_arrival_to_settlement,d_settlement_to_chamber,d_first_harvest,
  d_comb_intact,d_comb_partial,d_comb_removed,d_inspection,d_alert_lead,reason,created_at,provisional)
SELECT 'global',1,'2000-01-01',30,14,30,90,60,75,90,14,7,'SRS proposed defaults (planning assumptions, owner approval pending)',UTC_TIMESTAMP(),1
WHERE NOT EXISTS (SELECT 1 FROM lifecycle_rule WHERE scope='global');

-- Immutable event ledger. Corrections are new rows (type CORRECTION) pointing at the original; nothing is updated or deleted.
CREATE TABLE IF NOT EXISTS hive_event (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL,
  hive_id INT NOT NULL,
  colony_cycle_no INT NOT NULL,
  production_cycle_no INT NOT NULL,
  type VARCHAR(30) NOT NULL,
  occurred_on DATE NOT NULL COMMENT 'actual business date (Africa/Nairobi)',
  projected_on DATE NULL COMMENT 'date the fulfilled task was projected for when this was recorded',
  recorded_at DATETIME NOT NULL COMMENT 'UTC',
  actor_client_id INT NULL,
  payload LONGTEXT NULL,
  reason VARCHAR(255) NULL,
  evidence_note VARCHAR(255) NULL,
  rule_id INT NULL COMMENT 'rule pinned when this event starts a cycle or recalculates',
  corrects_event_id BIGINT NULL,
  request_hash CHAR(64) NOT NULL,
  UNIQUE KEY uq_hive_event_uuid (uuid),
  KEY ix_hive_event_hive (hive_id, occurred_on, id),
  KEY ix_hive_event_corrects (corrects_event_id),
  CONSTRAINT fk_hive_event_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Current projection per hive, rebuilt by replaying the ledger. Indexed columns feed the scheduler and forecasts.
CREATE TABLE IF NOT EXISTS hive_lifecycle (
  hive_id INT PRIMARY KEY,
  state VARCHAR(30) NOT NULL,
  colony_cycle_no INT NOT NULL,
  production_cycle_no INT NOT NULL,
  rule_id INT NULL,
  maturity_confirmed TINYINT NOT NULL DEFAULT 0,
  next_task_code VARCHAR(30) NULL,
  next_due_on DATE NULL,
  expected_harvest_on DATE NULL,
  forecast_active TINYINT NOT NULL DEFAULT 0,
  last_event_uuid CHAR(36) NULL,
  projection LONGTEXT NOT NULL,
  updated_at DATETIME NOT NULL,
  KEY ix_lifecycle_due (next_due_on),
  KEY ix_lifecycle_state (state),
  CONSTRAINT fk_lifecycle_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
