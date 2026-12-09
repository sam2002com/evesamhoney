# Progress
Resume here: read docs/PROJECT_MAP.md, docs/SETUP.md, then this file.

## Done
- Phase 4C Forecast (FR-11): migration 008 (`forecast_setting`, `hive_harvest_fact`, `hive_forecast`), `forecast.php`. Refresh runs inside every lifecycle transaction (events and corrections): facts rebuilt from the effective ledger, snapshot taken when a production cycle starts, actuals filled in (partial harvests accumulate, only completed cycles get an actual date). Estimate basis hive history > hive type > all hives > configured fallback; confidence high/medium/low; seasonal factor (0.5-1.5) only with enough month samples. Abandoned, retired and inactive hives excluded; overdue reported separately; coverage and missing-schedule hives reported; everything labelled as an estimate. Endpoints `/v1/forecast/{summary,hives,accuracy,settings}`; settings changes admin-only, need a reason, audited. Placeholder fallback yields (8 kg honey, 1 kg wax) are provisional until the owner approves.
- Phase 4B Scheduler and tasks (FR-10): migration 007 (`hive_task`, `ehms_notification`, `scheduler_run`), `tasks.php` (task reconciliation inside the lifecycle transaction, so deferral/correction/abandon/retire keep tasks in step; routine INSPECTION task from the rule interval; clock-derived status scheduled/upcoming/due/overdue; scoped task list; drill-down dashboard by farmer/farm/apiary/hive/stage/date; recipients = assigned beekeepers and field officers, else administrators; escalation to administrators after 3 days overdue; per-kind deduplication; delivery with 15/30/60/120-minute backoff and 5 attempts; run lock; own-notification API), `tools/run_scheduler.php`, `POST /v1/scheduler/run`. Test clocks `EHMS_TODAY`/`EHMS_NOW`. Backend tests 107/107 (suite takes ~2 min, mostly bcrypt in test logins).
- Phase 4A Lifecycle core (FR-07, FR-08, FR-09): migration 006 (`lifecycle_rule` versioned and append-only, `hive_event` immutable ledger, `hive_lifecycle` projection), pure engine `lifecycle_engine.php` (no DB, no clock; deterministic replay), `lifecycle_rules.php` (precedence hive > type/county/season > global, ambiguity rejected, versions, approval flag), `lifecycle.php` (per-hive row lock, idempotent event uuids, corrections as appended rows with replay validation, explicit RECALCULATE, projection mirror to hive dates/status), v1 endpoints for timeline, events, corrections, recalculation and rules. Hive create now writes INSTALL/ARRIVAL/SETTLED/CHAMBER events; hive dates are ledger-owned (PATCH rejects them). Test clock via `$GLOBALS['EHMS_TODAY']` (tests only). Backend tests 96/96 (15 pure engine tests incl. AC-02/AC-03 dates, 17 service tests).
- Phase 3 slice 4 Hive (FR-05): migration 005 (hive_type, dates, GPS, image, opaque QR token, hive_relocation), `hives.php`, v1 `/hives` CRUD, `/hive-types`, `/hives/by-qr/{token}`, relocate (append-only history, capacity-checked, idempotent), qr-regenerate, capacity and geofence rules, chronology validation; shared image helpers extracted from apiary; Flutter `lib/hives/` (list, detail with QR display + history + relocate, form with GPS, QR scanner). Backend tests 64/64. Phase 3 master-data slices complete. Deferred to Phase 4/5 (need events): colony history/cycles, maintenance, abandonment/reoccupation, dates derived from events. Hive types are a PROVISIONAL list. Hive create still seeds the legacy stage columns until the Phase 4 ledger replaces them.
- Phase 3 slice 3 Apiary (FR-04): migration 004, `geo.php` (polygon parse/validate, self-intersection, point-in-polygon), `apiaries.php`, v1 `/apiaries` CRUD+deactivate, geofence warning (422 outside_geofence) with administrator-only override + reason + audit, server-generated number, capacity, authenticated image upload (re-encoded with GD, stored in `backend/storage/`, served only via API), Flutter list/detail with map, polygon editor and camera upload. Backend tests 55/55. Assumptions: only administrator holds `apiary.override_geofence`; beekeepers are read-only on apiary master data; images go as base64 JSON.
- Phase 3 slice 2 Farm (FR-03): migration 003 (name, status, county/subcounty/ward ids, GPS accuracy), `include/ehms/farms.php`, v1 `/farms` CRUD+deactivate, location cascade endpoints, Kenya-bounds GPS validation, scoped queries (beekeeper only via assigned apiaries), Flutter `lib/farms/` with cascading dropdowns and GPS capture, farmer detail links to farms. Backend tests 48/48. Assumption: `area` column is the acreage (acres); free-text subcounty/ward accepted only where reference rows are missing.
- Phase 3 slice 1 Farmer (FR-02): PATCH/deactivate/reactivate/search on v1, farm_count in detail, Flutter `lib/farmers/farmer_screens.dart` (list+search, detail, form with idempotent create). Tests 41/41; analyze clean on new code. Test runner now loads all files before running.
- Phase 2 (FR-01, FR-23): migration 002 (roles, assignment, tokens, idempotency, audit, UUIDs, locations), `include/ehms/*` policy/auth/router, REST `appi/v1`, `docs/api/openapi.yaml`, seed (`tools/seed_synthetic.php`, `<role>@demo.ehms` / `Demo#12345`), location import tool, Flutter `lib/api/api_client.dart` + `lib/auth/login_screen.dart`, permission-driven home, legacy `get_honey.php` now bearer + administrator only. Backend tests 36/36; flutter test 2/2.
- **Prototype (pre-SRS)**: farmer/farm/apiary/beehive/harvest CRUD, 7-stage lifecycle monitor, reports in the app (`lib/honey/`) and web admin (`backend/settings/honey_*.php`), shared core `backend/include/honey.php`, API `backend/appi/get_honey.php`. Tourism code stripped from app, backend and DB. Superseded in part by the SRS (see PROJECT_MAP section 4).
- **Phase 0 (discovery)**: SRS.md, BUILD_INSTRUCTIONS.md, merged CLAUDE.md; PROJECT_MAP.md. 2026-12-09.
- **Phase 1 (bootstrap)**: 2026-12-09.
  - Backend copied into `backend/` (secrets, media, legacy paypal config excluded). Env-aware `include/dbinfo.inc.php`, `config/config.example.php`.
  - Migrations: `000_baseline_schema.sql` (core template tables), `001_honey_prototype.sql`. Test DB `evesamhoney_test` via `tools/make_test_db.ps1`; local deploy via `tools/deploy_local.ps1`.
  - In-repo test runner `backend/tests/run.php` (refuses non-`_test` DBs) + 7 baseline tests; Flutter test (2).
  - App id `ke.co.evesam.honey` (provisional), label "Evesam Honey". Android tracking service, walkie/PTT code, audio/Bluetooth/background-location permissions and the payment deep link removed. 14 unused tourism plugins removed. Cleartext HTTP only in debug builds. App now defaults to the local API (`10.0.2.2`), not the old live server.
  - Tourism leftovers removed from the repo root (old docs, deploy scripts, duplicate settings/appi/migrations, .github instructions); `.claude/` untracked.
  - Found and fixed: PowerShell 5.1 `-Encoding utf8` had added BOMs to edited PHP/Gradle/XML files (breaks headers and Gradle); all stripped, 0 remaining.

## Owner decisions (2026-12-09, "yes to all")
Backend into repo as `backend/`; replace prototype lifecycle with SRS event ledger (Phase 4); add scoped-token API auth (Phase 2). Assumptions made for unspecified answers (reversible): minimal in-repo PHP test runner (not PHPUnit); provisional app id `ke.co.evesam.honey`; SRS default durations and hive types treated as confirmed for now.

## Decisions / assumptions (reversible)
- FR-03 "ward" adopted for the duplicated subcounty field (matches SRS).
- Geofence is currently a radius in metres; SRS requires a polygon (Phase 3).
- Brand colours: existing dark green `0xFF062C05` and gold `0xFFD09E5F` already match the SRS; dark cyan accent to be added with Phase 3 UI. Logo and branding assets not yet supplied; tourism imagery still in `assets/images/`.
- Backups of the pre-strip state: `C:\Users\Admin\evesamhoney_backup\` (db .sql, php zip, flutter zip).

## Tests (Phase 1 baseline, run 2026-12-09)
- `php backend/tests/run.php`: 7 pass (test DB). `flutter test`: 2 pass. `flutter analyze`: 0 errors (legacy warnings). `flutter build apk --debug`: OK.
- Not yet done: run on emulator/device; web admin viewed in a browser (pages render via CLI harness only).

## Blockers / risks
- Old tourism server hostname and username are in git history (deploy scripts, now deleted from the tree). Confirm the GitHub repo is private; no passwords were in git.
- Release build still signs with the debug keystore. Do not ship until a release keystore is supplied.
- `backend/include/admin.func.php` still holds about 200 lines of unused tourism functions; `backend/dashboard.php` an old menu-highlight block. Remove when touched.

## Next task
Phase 4D Flutter (event forms, timeline, tasks, notifications) and removal of the legacy get_honey lifecycle ops and LifecycleScreen.
Assumptions to confirm: supervisors = administrator accounts; escalation after 3 days overdue; SMS/push providers undecided (email is opt-in via EHMS_NOTIFY_EMAIL=1); the template sendSMS has legacy hard-coded credentials and is deliberately NOT used.
Open: logo, keystore, repo privacy, official subcounty/ward data, hive types confirmation, production map tiles, seeded lifecycle durations awaiting owner approval, iOS mic/speech keys.

## Requirement IDs touched so far
FR-02..05 (basic), FR-08/12 (prototype only, to be reworked), FR-21 (basic).
