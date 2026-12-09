-- Phase 3 slice 2: farm (FR-03). Additive and re-runnable; legacy text columns county/subcounty/ward are kept and filled from reference data.
ALTER TABLE farm ADD COLUMN IF NOT EXISTS name VARCHAR(150) NULL;
ALTER TABLE farm ADD COLUMN IF NOT EXISTS status ENUM('active','inactive') NOT NULL DEFAULT 'active';
ALTER TABLE farm ADD COLUMN IF NOT EXISTS county_id INT NULL;
ALTER TABLE farm ADD COLUMN IF NOT EXISTS subcounty_id INT NULL;
ALTER TABLE farm ADD COLUMN IF NOT EXISTS ward_id INT NULL;
ALTER TABLE farm ADD COLUMN IF NOT EXISTS gps_accuracy_m DECIMAL(8,2) NULL;
UPDATE farm SET name=CONCAT('Farm ', id) WHERE name IS NULL;
UPDATE farm f JOIN loc_county c ON c.name=f.county SET f.county_id=c.id WHERE f.county_id IS NULL;
ALTER TABLE farm ADD KEY IF NOT EXISTS ix_farm_status (status);
ALTER TABLE farm ADD KEY IF NOT EXISTS ix_farm_county (county_id);
