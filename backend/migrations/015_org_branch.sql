-- Managing branch and "added by" for field records. Additive and safe to re-run (MariaDB).
ALTER TABLE farmer ADD COLUMN IF NOT EXISTS branch_id INT NULL, ADD COLUMN IF NOT EXISTS created_by INT NULL;
ALTER TABLE farmer ADD INDEX IF NOT EXISTS ix_farmer_branch (branch_id);
ALTER TABLE farm ADD COLUMN IF NOT EXISTS created_by INT NULL;
ALTER TABLE apiary ADD COLUMN IF NOT EXISTS created_by INT NULL;
ALTER TABLE beehive ADD COLUMN IF NOT EXISTS created_by INT NULL;

-- With a single branch there is only one possible owner.
UPDATE farmer SET branch_id=(SELECT MIN(id) FROM branch) WHERE branch_id IS NULL AND (SELECT COUNT(*) FROM branch)=1;
