-- Evesam Honey core schema. Safe to re-run.

CREATE TABLE IF NOT EXISTS farmer (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  email VARCHAR(150) NULL,
  mobile VARCHAR(30) NOT NULL,
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY (mobile)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS farm (
  id INT AUTO_INCREMENT PRIMARY KEY,
  farmerid INT NOT NULL,
  county VARCHAR(100) NOT NULL,
  subcounty VARCHAR(100) NULL,
  ward VARCHAR(100) NULL,
  area DECIMAL(10,2) NULL COMMENT 'acres',
  gps_lat DECIMAL(10,7) NULL,
  gps_lng DECIMAL(10,7) NULL,
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY (farmerid),
  CONSTRAINT fk_farm_farmer FOREIGN KEY (farmerid) REFERENCES farmer(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS apiary (
  id INT AUTO_INCREMENT PRIMARY KEY,
  farmid INT NOT NULL,
  name VARCHAR(150) NOT NULL,
  no VARCHAR(50) NOT NULL,
  gps_lat DECIMAL(10,7) NULL,
  gps_lng DECIMAL(10,7) NULL,
  geofence_m INT NULL COMMENT 'geofence radius in metres around the GPS point',
  image VARCHAR(255) NULL,
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY (farmid),
  CONSTRAINT fk_apiary_farm FOREIGN KEY (farmid) REFERENCES farm(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS lifecycle_stage (
  stage_no TINYINT PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  description VARCHAR(255) NULL,
  duration_days INT NOT NULL COMMENT 'days until the next step is due',
  duration_days_alt INT NULL COMMENT 'stage 7 only: used when the comb was NOT left intact'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO lifecycle_stage (stage_no,name,description,duration_days,duration_days_alt) VALUES
 (1,'Hive set (no honey chamber)','New hive set out without a honey chamber',14,NULL),
 (2,'Bees first come in','Bees have started entering the hive',14,NULL),
 (3,'Bees settle','Colony has settled; wait before adding the honey chamber',30,NULL),
 (4,'Queen excluder and honey chamber installed','Install queen excluder and honey chamber after the settling period',7,NULL),
 (5,'Producing honeycomb and honey','Bees build comb and fill it with honey',90,NULL),
 (6,'Harvest','Honey, or honey and comb, harvested',7,NULL),
 (7,'Re-production','Comb intact: bees produce honey; comb not intact: bees produce honeycomb and honey',60,90);

CREATE TABLE IF NOT EXISTS beehive (
  id INT AUTO_INCREMENT PRIMARY KEY,
  apiaryid INT NOT NULL,
  no VARCHAR(50) NOT NULL,
  date_installed DATE NOT NULL,
  date_bees_settled DATE NULL,
  stage_no TINYINT NOT NULL DEFAULT 1,
  stage_started DATE NOT NULL,
  stage_due DATE NULL,
  comb_intact TINYINT NULL COMMENT 'from the last harvest',
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_hive (apiaryid,no),
  KEY (stage_due),
  CONSTRAINT fk_hive_apiary FOREIGN KEY (apiaryid) REFERENCES apiary(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS beehive_stage_log (
  id INT AUTO_INCREMENT PRIMARY KEY,
  beehiveid INT NOT NULL,
  stage_no TINYINT NOT NULL,
  started DATE NOT NULL,
  ended DATE NULL,
  KEY (beehiveid),
  CONSTRAINT fk_log_hive FOREIGN KEY (beehiveid) REFERENCES beehive(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS honey_harvest (
  id INT AUTO_INCREMENT PRIMARY KEY,
  beehiveid INT NOT NULL,
  harvestdate DATE NOT NULL,
  honey_kg DECIMAL(10,2) NOT NULL DEFAULT 0,
  wax_kg DECIMAL(10,2) NOT NULL DEFAULT 0,
  comb_intact TINYINT NOT NULL DEFAULT 1,
  created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY (beehiveid),
  KEY (harvestdate),
  CONSTRAINT fk_harvest_hive FOREIGN KEY (beehiveid) REFERENCES beehive(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
