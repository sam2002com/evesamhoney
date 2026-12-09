# Evesam Honey (EHMS) — project map
Phase 0 discovery, 2026-12-09. Scope baseline: SRS.md. Gates: BUILD_INSTRUCTIONS.md. Status: **awaiting owner approval** (see section 6).

## 1. What exists
| Part | Path | Stack | Git |
|---|---|---|---|
| Flutter app | `c:\Users\Admin\StudioProjects\evesamhoney` (`lib/`) | Flutter 3.32, sqflite (`Globals.dbcon`), http, flutter_map, geolocator, image_picker, uuid | yes, `origin` = github.com/sam2002com/evesamhoney, commit da735d0 |
| Backend + web admin | `C:\xampp\htdocs\evesamhoney` | procedural PHP 8.2, MariaDB 10.4, no framework | **no** (backup zip only: `C:\Users\Admin\evesamhoney_backup\`) |
| Database | MariaDB `evesamhoney` (test DB `evesamhoney_test` does not exist yet) | plain SQL migrations in `migrations/` (no runner) | n/a |

Both are a copy of the tourism system "LaQuete Safaris" (template), stripped of tourism features. A Release-1 *prototype* of honey features was built on top (farmer, farm, apiary, hive, harvest, 7-stage lifecycle, reports); it predates this SRS.

## 2. Template conventions (to follow)
- **API**: `appi/*.php`, POST `rid=<json>` with `act`, `do`, `imei`; response `{res,status,statusCode,data,statusMessage}`. Identity = device id looked up in `client.deviceid`. Responses are positional in old code; honey code returns named fields.
- **Web admin**: `home.php` -> `dashboard.php` (sidebar + `switch($_GET['act'])` routing to `settings/*.php`), `encryptGET()` links, `is_allowed(act)` rights from `users_rights`/`users_roles`, director bypasses. CSRF token injected by JS (enforcement off).
- **DB access**: legacy `fetchValue_query` (string SQL, weak); new code uses prepared statements via `include/honey.php` (`hq`, `hone`).
- **Flutter**: `Globals` config, `HttpClient.postPage`, screens in `lib/<area>/`, `AppLanguageController`, `theme/app_theme.dart`.
- **Tests**: none (tourism tests removed; old PHP runner `tests/run_tests.php` only in backup). `flutter analyze` clean (0 errors).

## 3. Template reuse matrix
| Feature | Source (reuse) | Destination | Adaptation |
|---|---|---|---|
| Login, session, OTP, profile (FR-01, 22) | `login.php`, `appi/profile_*.php`, `otp.php`, Flutter `login.dart`, `sign_up.dart`, `my_profile.dart` | same | add scoped tokens + role claims (NFR-01) |
| Users, roles, rights, sections | `settings/view_user|roles|rights|section`, `users_*` tables | same | add EHMS roles (7 in FR-01) and record-ownership scoping |
| Admin shell/menu/dashboard | `dashboard.php`, `settings/home.php` | same | menu already honey-based |
| Generic CRUD list/form | `settings/honey_entity.php`, `include/honey.php`, Flutter `lib/honey/crud_screen.dart` | same | add detail view, scoping, UUIDs, deactivate instead of delete |
| Notifications (FR-10) | `client_notification`, `notifications_screen.dart`, bell in `dashboard.php` | same | feed from scheduler tasks |
| SMS/email (FR-10) | `include/single_smssend.php`, `bulk_smssend.php`, `sms_send` | same | delivery status + retry |
| Scheduler (FR-10) | `cron/daily_maintenance.php` | same | tasks/overdue job, dedupe |
| Complaints/support, FAQ, company, branch, payment-method settings | `settings/*complaints*`, `view_faq`, `view_company`, `view_payment_methods` | same | keep as-is |
| PDF export (FR-21) | `htmltopdf/` (TCPDF), `doc_template/` | same | report templates |
| QR codes (FR-05, 16) | `applink/phpqrcode` | same | opaque hive id QR |
| Maps (FR-03/04) | `ol/` (OpenLayers), Flutter `flutter_map` | same | polygon draw/validate |
| Payments (Release 2) | `appi/mpesa/mpesa_helpers.php`, `subscription_stk_push.php`, `paypal_config.php` | same | rewire to sales/payables |
| Localization, theme, components | `lib/localization`, `lib/theme`, `lib/component` | same | branding: dark green / dark cyan / gold |

## 4. Gap analysis: prototype vs SRS
| SRS | Prototype state | Gap |
|---|---|---|
| FR-01 roles/ownership | director vs other; no scoping | 7 roles, server-side ownership on every read/export; farmers see own only |
| FR-02..05 master data | basic fields, auto-int ids | unique farmer no., status/deactivate, farm name/acreage, polygon geofence (now radius), capacity, hive type/dates/QR/relocation history; client UUIDs |
| FR-06 inspection | missing | whole module |
| FR-07 versioned rules | single `lifecycle_stage` table (7 fixed stages) | versioned rules with precedence, SRS default durations |
| FR-08/09 event ledger, colony/production cycles, corrections | stage columns on `beehive` + `beehive_stage_log` | **replace** with immutable event ledger + projections (different model) |
| FR-10/11 scheduler, tasks, forecast | overdue flag only | tasks, notifications, escalation, forecast |
| FR-12 harvest | harvest moves hive to stage 7 | batch + stock receipt, maturity confirmation, idempotency, reversals, partial harvest |
| FR-21 reports | 4 summary tables | filters, drill-down, exports, N/A rules |
| FR-22/23 offline, API | online only; device-id credential | SQLite outbox, UUID idempotency, OpenAPI, 401/403/404/409/422 |
| FR-13..20, NFR | none | Release 2 |
| Tests / CI | none | test runner + test DB required before any phase gate |

Dependency gaps: Flutter QR scanner (e.g. `mobile_scanner`), polygon drawing, offline outbox layer; PHP test runner (PHPUnit or CLI runner), OpenAPI file.

## 5. Proposed layout (no moves made yet)
- Move backend into the repo as `backend/` (preserves template layout inside) so one repo holds app + API + migrations + tests + docs. Secrets (`include/dbinfo.inc.php` creds, paypal config) via ignored local config.
- `backend/migrations/NNN_*.sql` + a small CLI migrate script; `backend/tests/`; `docs/api/openapi.yaml`.
- New domain code in `backend/include/ehms/` (services) so controllers stay thin; Flutter feature folders under `lib/honey/` (already) with `sync/` for the outbox.

## 6. Decisions needed from owner (blocking)
1. **Backend into git**: OK to copy `C:\xampp\htdocs\evesamhoney` to `backend/` in this repo (excluding media, vendor libs, secrets)?
2. **Replace prototype lifecycle** with the SRS event-ledger model (Phase 4). Prototype tables `beehive.stage_*`, `beehive_stage_log`, `lifecycle_stage` would be superseded by migration (data is test-only). Approve?
3. **API auth**: add per-user scoped tokens (issued at login, device id kept as binding) instead of device-id-as-credential. Approve?
4. **Tests**: add PHPUnit via Composer (needs network/Composer) or a minimal in-repo CLI runner? Also create DB `evesamhoney_test`.
5. **App identifier / branding**: currently `com.laquetesafaris.safarisapp`; confirm new id and supply logo assets.
6. Confirm hive types, SRS default durations (30/14/30/90/60/75/90/14/7), and notification providers (SMS gateway exists; email/push TBD).

## 7. Phase plan (gate = tests pass + PROGRESS.md updated)
0 Discovery (this doc) -> 1 Bootstrap (branding, env examples, test DB, baseline tests) -> 2 Foundation (UUID/idempotency, roles/ownership, audit, location reference data, token auth, API contract) -> 3 Master data slices farmer>farm>apiary>hive (FR-02..05) -> 4 Lifecycle engine (FR-07..11) -> 5 Inspection, harvest, offline sync (FR-06, 12, 22) -> 6 Monitoring and reports, Release-1 acceptance AC-01..04, 06, 07 -> 7 Release 2 commercial -> 8 Verification and handover.
