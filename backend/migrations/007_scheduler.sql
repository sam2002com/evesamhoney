-- Phase 4B: tasks, notifications, scheduler runs (FR-10). Additive and re-runnable.

-- One row per pending/closed task derived from a hive's projection. Time passing changes the computed status, never the row's lifecycle.
CREATE TABLE IF NOT EXISTS hive_task (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL,
  hive_id INT NOT NULL,
  code VARCHAR(30) NOT NULL,
  anchor_key VARCHAR(80) NOT NULL COMMENT 'identifies the event the due date is anchored on',
  due_on DATE NOT NULL,
  alert_lead_days INT NOT NULL DEFAULT 7,
  status ENUM('open','done','cancelled') NOT NULL DEFAULT 'open',
  closed_on DATE NULL,
  closed_reason VARCHAR(30) NULL,
  created_at DATETIME NOT NULL,
  updated_at DATETIME NOT NULL,
  UNIQUE KEY uq_task_uuid (uuid),
  UNIQUE KEY uq_task_anchor (hive_id, code, anchor_key),
  KEY ix_task_open_due (status, due_on),
  CONSTRAINT fk_task_hive FOREIGN KEY (hive_id) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Notifications with a deduplication key and per-channel delivery status. In-app rows are delivered at creation.
CREATE TABLE IF NOT EXISTS ehms_notification (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  uuid CHAR(36) NOT NULL,
  client_id INT NOT NULL,
  channel VARCHAR(10) NOT NULL,
  kind VARCHAR(20) NOT NULL,
  task_id BIGINT NULL,
  dedupe_key VARCHAR(190) NOT NULL,
  title VARCHAR(200) NOT NULL,
  body VARCHAR(500) NOT NULL,
  status ENUM('pending','retry','sent','failed') NOT NULL DEFAULT 'pending',
  attempts INT NOT NULL DEFAULT 0,
  last_error VARCHAR(255) NULL,
  next_attempt_at DATETIME NULL,
  sent_at DATETIME NULL,
  read_at DATETIME NULL,
  created_at DATETIME NOT NULL,
  UNIQUE KEY uq_notification_uuid (uuid),
  UNIQUE KEY uq_notification_dedupe (dedupe_key),
  KEY ix_notification_client (client_id, channel, read_at),
  KEY ix_notification_retry (status, next_attempt_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS scheduler_run (
  id INT AUTO_INCREMENT PRIMARY KEY,
  run_date DATE NOT NULL COMMENT 'Africa/Nairobi business date',
  started_at DATETIME NOT NULL COMMENT 'UTC',
  finished_at DATETIME NULL,
  status VARCHAR(20) NOT NULL,
  summary LONGTEXT NULL,
  KEY ix_run_date (run_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
