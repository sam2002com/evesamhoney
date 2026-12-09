# Progress
Resume here: read docs/PROJECT_MAP.md, then this file.

## Done
- **Prototype (pre-SRS)** — farmer/farm/apiary/beehive/harvest CRUD, 7-stage lifecycle monitor, reports in app (`lib/honey/`) and web admin (`settings/honey_*.php`), shared core `include/honey.php`, API `appi/get_honey.php`. Tourism code stripped from app, backend and DB. Tested via CLI against API and admin pages; app not yet run on a device. (Superseded in part by SRS; see PROJECT_MAP section 4.)
- **Phase 0 (discovery)** — SRS.md, BUILD_INSTRUCTIONS.md, merged CLAUDE.md added; PROJECT_MAP.md written. 2026-12-09.

## Decisions / assumptions (reversible)
- FR-03 "ward" adopted for the duplicated subcounty field (matches SRS).
- Geofence currently a radius in metres; SRS requires polygon (Phase 3).
- Backups of pre-strip state: `C:\Users\Admin\evesamhoney_backup\` (db .sql, php zip, flutter zip).

## Tests
- None automated yet. `flutter analyze`: 0 errors (legacy warnings). Manual CLI checks only; not accepted as phase evidence.

## Next task
Owner approval of PROJECT_MAP section 6 (6 questions). Then Phase 1: bootstrap (test DB, test runner, branding, env examples, baseline run).

## Requirement IDs touched so far
FR-02..05 (basic), FR-08/12 (prototype only, to be reworked), FR-21 (basic).
