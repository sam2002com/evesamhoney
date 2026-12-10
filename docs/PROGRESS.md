# Progress
Resume here: read docs/PROJECT_MAP.md, docs/SETUP.md, then this file.

## Done
- Production deploy (2026-12-10): backend live at https://supersoko.co.ke/evesamhoney/ (nginx snippet `/etc/nginx/snippets/evesamhoney.conf`, DB `evesamhoney` on MySQL 8, daily cron `/etc/cron.d/evesamhoney`; 176 tests pass on MySQL 8 with default lifecycle durations). Fixed farm insert placeholder count; DB session uses lenient sql_mode. App still points at the LAN server (`useLiveServer=false`).
- Phase 6 Reports (FR-21, AC-06): `reports.php`, `report_export.php`, `GET /v1/reports[/{name}]`; 9 reports (farmers ranking, farms, apiaries occupancy, hives register/lifecycle durations/unproductive flag, production by day/month/year/month-of-year/farmer/farm/apiary/type/comb, colonisation/settlement/abandonment, comb retention, overdue tasks, forecast variance) built from one scoped hive dataset; filters, pagination, totals, drill-down targets, documented denominators with N/A on zero; CSV/XLSX/PDF exports contain all filtered rows plus a TOTAL row equal to the JSON totals, formula-injection neutralised, permission `reports.export` and audited. Legacy unscoped `get_honey` report op and Flutter `ReportsScreen` removed. Flutter `lib/reports/report_screens.dart` (catalogue, filters, totals, bar chart, drill-down, export via share sheet; adds `share_plus`). Backend tests 135/135 (7 new); debug APK builds. Not done: finance/commercial/traceability reports (Release 2), background export jobs (exports run synchronously, capped at 20000 hives), load test for NFR-03 and the rest of AC-07 (security, restore, performance, device) not yet run; AC-01..04 release acceptance run still to do on device.
- Phase 5B Flutter offline fieldwork (FR-22): `lib/sync/outbox.dart` (SQLite outbox + assigned-hive cache; submit-now-else-queue so only definitive server answers are shown or confirmed, unreachable server queues as "NOT yet confirmed"; ordered batches of 40 to `/v1/sync/push`; stale "sending" reset on restart; auto-sync on connectivity change; retry/discard only for conflict/failed; photos kept in private app storage until confirmed; everything cleared on logout with a warning when unsynced records exist), `lib/sync/sync_screens.dart` (inspection form with GPS capture or manual reason, harvest form, photos, sync status screen, offline QR action screen), event form now goes through the outbox, hive detail has Inspect/Harvest, home has Sync status tile with waiting count. `flutter analyze` clean on changed folders; debug APK builds. NOT yet run on a device/emulator: the Phase 5 gate stays open until `docs/DEVICE_TEST_PHASE5.md` is executed by someone with a device. Session now carries the user id so the cache and queue are per user.
- Phase 5A Backend fieldwork (FR-06, FR-12, FR-22/23 backend): migration 009 (`inspection`, `harvest`, `stock_movement`, `record_image`, `sync_op`), `fieldwork.php`, `sync.php`, routes `/v1/hives/{uuid}/inspections|harvests`, `/v1/inspections`, `/v1/harvests` (+reverse, images), `/v1/stock/summary`, `/v1/sync/push|bootstrap`. Inspection records fields per FR-06 with GPS (captured fix or manual with reason) and, for active hives, the lifecycle ASSESS event in the same transaction (ready only when producing and strong/good; health is never inferred from elapsed time). Harvest = one transaction: HARVEST event + harvest + batch no `Byyyy-nnnnnn` + raw honey/wax receipts; harvest uuid doubles as event uuid and the ledger has a unique key per (harvest,item,kind), so a retry can never receive stock twice; reversal is an admin-only compensating transaction (void correction + negative movements). Sync push: per-op applied/replayed/conflict/rejected/blocked, dependency ordering, conflicts never overwritten, only definitive outcomes stored. `ehms_lc_correct` split into `_in_tx` variant. Backend tests 128/128 (11 new). Next: 5B Flutter inspection/harvest forms, QR entry, SQLite outbox, sync status screen, device/emulator tests (airplane mode, restart, duplicates, revoked permission, conflicts).
- Phase 4D Flutter lifecycle (FR-07..FR-10): `lib/lifecycle/lifecycle_screens.dart` (hive timeline with state, next task, expected harvest, provisional-rule notice; event form per type with idempotency key and server validation messages; correction dialog (void or new date, reason required, original kept); task list with status filter; notification list with mark-read and open-hive). Hive detail links to the timeline; home tiles Tasks and Notifications are permission-driven. Removed legacy `LifecycleScreen` and the `get_honey` ops lifecycle_list/lifecycle_history/advance/stages/stage_save. `flutter analyze` clean for changed folders. No device/emulator run yet. Not done: offline queueing (Phase 5); legacy web admin pages (`settings/honey_monitor.php`, `honey_lifecycle.php`, `home.php`) still use the old `honey_*` stage functions and need rework in the web-admin phase.
- Phase 4C Forecast (FR-11): migration 008 (`forecast_setting`, `hive_harvest_fact`, `hive_forecast`), `forecast.php`. Refresh runs inside every lifecycle transaction (events and corrections): facts rebuilt from the effective ledger, snapshot taken when a production cycle starts, actuals filled in (partial harvests accumulate, only completed cycles get an actual date). Estimate basis hive history > hive type > all hives > configured fallback; confidence high/medium/low; seasonal factor (0.5-1.5) only with enough month samples. Abandoned, retired and inactive hives excluded; overdue reported separately; coverage and missing-schedule hives reported; everything labelled as an estimate. Endpoints `/v1/forecast/{summary,hives,accuracy,settings}`; settings changes admin-only, need a reason, audited. Placeholder fallback yields (8 kg honey, 1 kg wax) are provisional until the owner approves.
- Phase 4B Scheduler and tasks (FR-10): migration 007 (`hive_task`, `ehms_notification`, `scheduler_run`), `tasks.php` (task reconciliation inside the lifecycle transaction, so deferral/correction/abandon/retire keep tasks in step; routine INSPECTION task from the rule interval; clock-derived status scheduled/upcoming/due/overdue; scoped task list; drill-down dashboard by farmer/farm/apiary/hive/stage/date; recipients = assigned beekeepers and field officers, else administrators; escalation to administrators after 3 days overdue; per-kind deduplication; delivery with 15/30/60/120-minute backoff and 5 attempts; run lock; own-notification API), `tools/run_scheduler.php`, `POST /v1/scheduler/run`. Test clocks `EHMS_TODAY`/`EHMS_NOW`. Backend tests 107/107 (suite takes ~2 min, mostly bcrypt in test logins).
- Phase 4A Lifecycle core (FR-07, FR-08, FR-09): migration 006 (`lifecycle_rule` versioned and append-only, `hive_event` immutable ledger, `hive_lifecycle` projection), pure engine `lifecycle_engine.php` (no DB, no clock; deterministic replay), `lifecycle_rules.php` (precedence hive > type/county/season > global, ambiguity rejected, versions, approval flag), `lifecycle.php` (per-hive row lock, idempotent event uuids, corrections as appended rows with replay validation, explicit RECALCULATE, projection mirror to hive dates/status), v1 endpoints for timeline, events, corrections, recalculation and rules. Hive create now writes INSTALL/ARRIVAL/SETTLED/CHAMBER events; hive dates are ledger-owned (PATCH rejects them). Test clock via `$GLOBALS['EHMS_TODAY']` (tests only). Backend tests 96/96 (15 pure engine tests incl. AC-02/AC-03 dates, 17 service tests).
- Phase 3 slice 4 Hive (FR-05): migration 005 (hive_type, dates, GPS, image, opaque QR token, hive_relocation), `hives.php`, v1 `/hives` CRUD, `/hive-types`, `/hives/by-qr/{token}`, relocate (append-only history, capacity-checked, idempotent), qr-regenerate, capacity and geofence rules, chronology validation; shared image helpers extracted from apiary; Flutter `lib/hives/` (list, detail with QR display + history + relocate, form with GPS, QR scanner). Backend tests 64/64. Phase 3 master-data slices complete. Deferred to Phase 4/5 (need events): colony history/cycles, maintenance, abandonment/reoccupation, dates derived from events. Hive types are a PROVISIONAL list. Hive create still seeds the legacy stage columns until the Phase 4 ledger replaces them.
- Phase 3 slice 3 Apiary (FR-04): migration 004, `geo.php` (polygon parse/validate, self-intersection, point-in-polygon), `apiaries.php`, v1 `/apiaries` CRUD+deactivate, geofence warning (422 outside_geofence) with administrator-only override + reason + audit, server-generated number, capacity, authenticated image upload (re-encoded with GD, stored in `backend/storage/`, served only via API), Flutter list/detail with map, polygon editor and camera upload. Backend tests 55/55. Assumptions: only administrator holds `apiary.override_geofence`; beekeepers are read-only on apiary master data; images go as base64 JSON.
- Phase 3 slice 2 Farm (FR-03): migration 003 (name, status, county/subcounty/ward ids, GPS accuracy), `include/ehms/farms.php`, v1 `/farms` CRUD+deactivate, location cascade endpoints, Kenya-bounds GPS validation, scoped queries (beekeeper only via assigned apiaries), Flutter `lib/farms/` with cascading dropdowns and GPS capture, farmer detail links to farms. Backend tests 48/48. Assumption: `area` column is the acreage (acres); free-text subcounty/ward accepted only where reference rows are missing.
- Phase 3 slice 1 Farmer (FR-02): PATCH/deactivate/reactivate/search on v1, farm_count in detail, Flutter `lib/farmers/farmer_screens.dart` (list+search, detail, form with idempotent create). Tests 41/41; analyze clean on new code. Test runner now loads all files before running.
- Phase 2 (FR-01, FR-23): migration 002 (roles, assignment, tokens, idempotency, audit, UUIDs, locations), `include/ehms/*` policy/auth/router, REST `appi/v1`, `docs/api/openapi.yaml`, seed (`tools/seed_synthetic.php`, `<role>@demo.ehms` / `123456`, local only), location import tool, Flutter `lib/api/api_client.dart` + `lib/auth/login_screen.dart`, permission-driven home, legacy `get_honey.php` now bearer + administrator only. Backend tests 36/36; flutter test 2/2.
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

## Phase 7A (stock core, procurement, quality) - 2026-12-09
FR-13, FR-14, FR-17. Migration 010: stock_location/stock_lot/stock_ledger (immutable, signed, unique per lot/kind/ref/location), supplier, procurement_delivery, payable(+payment), quality_limit/sample, lot_decision. Phase 5 stock_movement rows backfilled as lots/ledger; table kept as history only. Files: stock.php, quality.php, procurement.php, router.php (ehms_route_commercial), policy.php (resources stock/quality/supplier/procurement/payable), fieldwork.php (harvest posts to ledger), tests/commercial_stock_test.php.
Assumptions: moisture limit 20% provisional until owner confirms with reason; payment is recorded only (no M-Pesa integration); amounts KES 2dp; own harvest batches cannot be bought.
Next: 7B processing/genealogy (FR-15), 7C packaging/QR (FR-16), 7D sales+finance (FR-18/19), 7E traceability/recall (FR-20).

## Phase 7B (processing, genealogy, mass balance) - 2026-12-09
FR-15. Migration 011: work_order, work_order_input/output/step, processing_setting. processing.php; routes /v1/processing/*; resource 'processing' (production_officer manages and completes; admin configures). Inputs must be released lots, one family (honey or wax); stock issued at start (ledger 'issue'), outputs are quarantined bulk lots at PROD (ledger 'production'); cancel restores via 'issue_undo'. Mass balance: |input - output - loss| <= tolerance.
Assumption (reversible): tolerance 2% provisional until owner confirms with reason. Tests: tests/commercial_processing_test.php.

## Phase 7C (packaging, finished stock, QR verification) - 2026-12-09
FR-16. Migration 012: stock_lot.unit, sku, packaging_run, pack_serial. packaging.php; routes /v1/skus, /v1/packaging/*, public GET /v1/public/verify/{token}. A run consumes one released bulk-honey lot and packaging material (units), reconciles bulk = packed + waste within the processing tolerance, creates released finished stock (unit 'pack') with a serial and random 24-hex QR token per pack. Public lookup returns counties only (no farmer/GPS), counts scans, flags at 5 scans, rate limited 60/15min per IP.
Assumptions (reversible): finished lots start released because the bulk lot was already released; max 5000 packs per run; scan flag threshold 5; best-before = packing date + SKU shelf life unless given. Tests: tests/commercial_packaging_test.php.

## Phase 7D (sales and finance) - 2026-12-10
FR-18, FR-19. Migration 013: sku.list_price, sales_setting, customer, sales_order(+line, reservation), invoice, invoice_payment (payments and refunds), sales_return(+line), expense. sales.php, finance.php; routes /v1/customers, /v1/sales/*, /v1/finance/*. Confirm reserves FEFO from released unexpired finished lots at MAIN (net of other reservations) and issues the invoice; dispatch issues stock once and snapshots cost per pack; returns give credit notes and optional restock to QUAR; refunds need the refund permission (administrator, accountant).
Costing rule (PROVISIONAL, owner to approve): purchased honey at agreed price, own harvest at zero, processing spreads input cost over output kg, packs carry bulk cost per kg, packaging material and expenses not capitalised. Revenue is net of tax at dispatch less credit notes.
Assumptions (reversible): VAT default 0% and max discount 10% both provisional (confirm tax status of honey with the accountant); payments are recorded, not collected (no payment integration); optional public shop not built (needs owner approval); farmer payables are the Phase 7A supplier payables linked to farmers.
Tests: tests/commercial_sales_test.php. Next: 7E traceability/recall (FR-20), commercial reports, role screens, AC-05.

## Phase 7E (traceability, recall, commercial reports, AC-05) - 2026-12-10
FR-20. Migration 014: recall, recall_lot, recall_action. trace.php, commercial_reports.php; routes /v1/trace/*, /v1/recalls*, /v1/commercial-reports/{name}. Recall marks the root lot and all descendants recalled (blocks reserve/dispatch/process/package; public verify shows recalled); closing needs a retrieval or disposal action for every lot still holding stock. Disposal of recalled lots reuses the quality dispose endpoint. AC-05 end-to-end automated test (receive, approve, blend two lots, package, sell, trace both sources, reject quarantined/insufficient stock, ledger and payable balances) in tests/commercial_trace_test.php.
NOT DONE in Phase 7: Flutter screens for commercial roles (stock, quality, processing, packaging, sales, recall) and real-device verification; owner decisions on provisional settings (moisture limit, tolerance, VAT, max discount, costing rule); optional public shop; payment integration.

## Phase 7F-1 (Flutter: storekeeper and quality officer) - 2026-12-10
lib/commercial/commercial_screens.dart, cards added in lib/honey/honey_home.dart (Quality queue, Deliveries, Stock; shown by existing permissions). Screens: stock lot list (status/item filters, packaging receipt), lot detail (ledger, samples, decisions; record sample, release, reject, dispose/return, move stock, count correction), sample form, delivery list/receive form (with new supplier)/detail (accept, reject). Online only by decision: the server owns stock integrity, so these are not queued in the outbox and server rejections are shown as messages. Client UUID per form plus Idempotency-Key, so a retry cannot double-post.
Not yet: processing, packaging/SKU, sales/invoice/payment, finance, recall and trace screens (7F-2 onward); no widget tests; not run on a device. flutter analyze clean on the new code; flutter test 2 pass.

## Phase 7F-2 (Flutter: production officer) - 2026-12-10
lib/commercial/production_screens.dart; shared helpers moved to lib/commercial/commercial_common.dart (public cApi, cCan, cToast, cKg, cChip, cAskReason, CPager) and used by both files. Cards: Processing, Packaging (SKUs reachable from the Packaging app bar). Screens: work order list/create (pick released lots, location, quantity)/detail (start, record step, complete with several output lots and loss, cancel; mass-balance refusal explained), SKU list/edit, packaging run list/create (live weight check hint, server reconciles)/detail (reconciliation, finished lot, serials with copyable QR tokens). Online only, one client UUID per form. Not yet: sales/invoice/payment screens, finance, recall and trace screens (7F-3 onward); not run on a device.

## Phase 7F-3 (Flutter: sales, invoices, payables, finance) - 2026-12-10
lib/commercial/sales_screens.dart. Cards: Sales (orders; Customers and Invoices from its app bar), Supplier payables, Finance, Expenses, each shown by existing permissions. Screens: customer list/new; order list (status filter)/create (SKU lines, price prefilled from list price, discount, estimate only)/detail (confirm, dispatch, cancel, customer return with restock option, invoice link); invoice list/detail (record payment, refund when refund due); supplier payables list with totals and pay; expense list with total and add (optional batch allocation); finance summary (this month / all time, margins by batch, costing rule shown). Online only; payment and refund dialogs create a client UUID per attempt and the server's unique reference rule blocks a double entry if a reply was lost. Server refusals (insufficient stock, discount needs approval, exceeds balance) are shown in a dialog.
Not yet: recall and trace screens, commercial report viewer/export screens; not run on a device; no widget tests.

## Phase 7F-4 (Flutter: trace and recall) - 2026-12-10
lib/commercial/trace_screens.dart; Trace and Recall buttons on the lot screen; cards Trace a pack and Recalls (by permission). Screens: trace by pack serial (genealogy tree and customers), lot trace both directions, recall list/detail (affected lots, blocked orders, customers, record action, close). Recalls are started from a lot with a reason.
Not yet: commercial report viewer/export screens; not run on a device; no widget tests.

## Phase 7F-5 (Flutter: commercial reports) - 2026-12-10
lib/commercial/commercial_report_screens.dart; card 'Stock & sales reports' (creports.read). Five reports with table, totals, basis note, paging, month filter for yield and sales, CSV/Excel/PDF share for roles with creports.export. This completes the planned Phase 7 screens.
Remaining: real-device pass (with Phase 5 device test), widget tests, owner decisions on provisional settings.

## Web dashboard (FR-21) - 2026-12-10
Rebuilt settings/home.php; role-based cards in include/ehms/dashboard_cards.php (stock, quality, sales, receivables, payables) using the app permission matrix. Assumptions: web director without an app role gets the management view; invoices have no due date, so age counts from issue date. Test: tests/dashboard_cards_test.php. Sidebar highlight fixed in dashboard.php.

## Web admin UI and rights clean-up - 2026-12-10
- One honey theme and page design for all web admin menus (`css/staff_theme.css`, `css/user_mgmt.css`, `js/user_mgmt.js`, presentation only, applied via `#main-content.um`); rights metadata in `dashboard.php` rewritten for the Evesam menu; phantom rights flagged in `settings/view_rights.php`; FAQ add/edit on its own screen.
- Tests: page screenshots on local XAMPP and syntax checks. No forms submitted; complaint detail pages not viewed (no local complaints).
- Open: phantom rights `view-settings`, `view-disabled-client`, `view-client-staff-details`; `honey-reports` right saved twice locally; old phone image on the complaint list filter; legacy "Select a branch" header menu; old company name in database company data.

## Web details pages (Honey menu) - 2026-12-10
- `settings/honey_profile.php`: one details page for farmer, farm, apiary, beehive and harvest (`?act=view-*&do=view&id=`): edit, add child record, activate/deactivate (audited), delete when nothing is linked, next hive stage, linked records. List rows and lifecycle monitor hive names open it. FR-02..05.
- Tests: add farm/apiary/hive/harvest, stage moves, edit and status actions on temporary local records (removed after). Not tested: tab/form clicks in a browser, photo upload, monitor link.
- Open: web "Move to next stage" uses `honey_advance` (no lifecycle events, unlike the app); deleting a harvest does not move the hive back.

## Web details pages (App Users menu) - 2026-12-10
- `settings/client_pages.php`: shared list and details page for Field officers, Directors and Staff: edit, enable/disable, disconnect device, delete unused account; password reset and farmer/apiary assignment for directors; recent audit activity. Field officers now filters `ehms_role='field_officer'` (was legacy `tourist`). FR-01.
- Tests: edit, assign/remove, device, disable, delete and refusals on a temporary local account (removed). Not tested: password reset (sends SMS/email), app sign-in while disabled.
- Open: app role is shown but not editable on the web; Add staff form is the legacy one.

## Web complaint ticket pages - 2026-12-10
- Presentation only (`js/user_mgmt.js`, `css/user_mgmt.css`): the stage details and action forms use the card layout; a click on a complaint list row opens the ticket. Workflow PHP unchanged.
- Tests: screenshots of the new list, a new ticket, its forward form and a closed ticket on a temporary local ticket (removed). Not viewed: in progress, resolved, disregarded, pending, chat. No forms submitted.
- Open (before production): legacy complaint workflow builds SQL from request input and has no CSRF protection.

## Web details pages (Settings menu) - 2026-12-10
- `settings/setting_pages.php`: details pages for company (branches, contacts), contact and lifecycle stage (hives at the stage), with shared lists for company and contacts; payment method details gained a summary card. Fixed the Add Contacts function list and redirect.
- Tests: contact edit/delete and refusals on a temporary local contact; company, stage and payment pages viewed with temporary records (removed). Not submitted: company, stage, payment and add-contact forms.

## Users Management details pages (web admin)

- `settings/access_pages.php`: details pages for users, rights, roles, sections and FAQ, opened from the list rows (`do=view`). Editing stays on the existing screens.
- `settings/right_phantom.php`: phantom-right check shared with the rights list.
- Sections: delete-by-link removed (now a token-checked POST, blocked while in use); staff count reads `client`.
- Tested locally: lists and details render without PHP errors; user suspend, FAQ hide/delete, bad token, section delete. Not tested: Edit/Rights links, activate/deactivate, role/right delete, tabs.
- Open: legacy Users Management edit screens build SQL from input (fix before production).

## Reports menu (web admin, FR-21)

- `settings/report_pages.php` replaces `honey_reports.php`: Overview plus Farmer, Farm, Apiary, Hive, Production, Colonisation, Comb retention, Overdue tasks, Forecast and Stock/sales pages, built on the `include/ehms` report library. Rows open details pages; CSV/XLSX/PDF export (audited) and print.
- Report pages use right `honey-reports`; stock/sales uses the new `commercial-reports` (seeded locally, no role has it yet).
- Tested: backend suite 174 passed; list pages, exports and most details pages locally. Not tested: overdue/forecast/commercial details, print, non-director sign-in.
- Open: web Harvests screen and home dashboard use legacy `honey_harvest`; app and reports use `harvest`. Move the web onto `harvest`.

## Web Harvests moved to the app's harvest table (FR-12)

- `settings/harvest_pages.php`: list, record, details and reversal through the same service as the app (lifecycle, batch, stock). No edit/delete; role comes from `client.ehms_role`.
- Dashboard totals (`honey_report`) and profile harvest tabs read `harvest`.
- Rights screen: `commercial-reports` no longer marked phantom; `report-*` pages no longer listed as unset.
- Tested: backend suite 174 passed; record and reverse on a throwaway copy of the dev DB. Not tested: recording as field officer.
- Open: dashboard stages/overdue and Lifecycle monitor still use legacy `beehive.stage_no`; the app's old `honey_harvest` screen still writes the old table.

## App: harvests on /v1, new icon, home redesign

- `lib/harvests/harvest_screens.dart`: list, details, reverse; recording stays on the hive. Legacy CRUD harvest entity removed; `get_honey.php` refuses `honey_harvest` and the permission is gone from the matrix.
- Launcher icons regenerated from `assets/images/icon.png` (the square logo).
- `lib/honey/honey_home.dart`: header, task summary (`/v1/dashboard/lifecycle`), sync bar, grouped tiles.
- Tested: Flutter tests (3) and backend suite (174) passed; home checked in a test render. Not tested: on a device or against the local server.
- Open: `lib/honey/crud_screen.dart` is no longer reached from the home screen.

## App restyled to the web admin palette

- `lib/theme/app_theme.dart` and `Globals` colours follow the backend (brown/honey/off-white); splash, launch and icon backgrounds too.
- `lib/component/app_tile.dart`: card row used on all list and detail screens; new login and account layouts.
- Tested: Flutter tests (3); login, farmer list and harvest detail checked in test renders. Not tested: other screens visually, or on a device.

## App splash screen redesigned

- `lib/component/splash_view.dart`: gradient, honeycomb, logo, name, tagline and loading bar; start-up logic in `main.dart` unchanged.
- `motion_logo.dart`: the reveal no longer leaves the bottom of the logo faded.
- Tested: Flutter tests (3); checked in a test render, not on a device.

## App quick actions, nearby map and photos (2026-12-10)
- Splash and home use the wide logo (splash_screen.png).
- Home: quick actions (inspect, harvest, hive event, photo hive/apiary, scan, map, tasks) and "Nearest to you" by GPS (FR-03/04/05/22).
- New lib/location/: site cache for offline lookup, OpenStreetMap map, driving directions via Google Maps.
- Apiary/hive photos: camera on details and forms; web admin shows them on list and details pages (honey_photo_uri).
- Tests: flutter test, backend run.php; test/nearby_test.dart added. Not tried on a phone.
- Splash footer uses assets/images/powered_by.png; unreferenced logo_bevel.png and samware_powered.png removed.
- Open: web admin photo upload for apiaries saves outside app storage, so the app does not show it.
- Home and login show the logo without a white background; login drops the duplicate title (2026-12-10). Checked in a test render only.
- Smaller logo on login, splash and home; login shares the splash honeycomb background (2026-12-10). Checked in test renders only.
- Honeycomb on the home header and every app bar (lib/component/honeycomb.dart, 2026-12-10). Flutter tests (4); checked in test renders only.
- Shared loading/empty/error views (page_states.dart); grouped details with status badge for farmer, farm, apiary, hive (detail.dart); web favicon updated (2026-12-10). Checked in test renders only. Next: forms and commercial detail pages.
- Launcher icons regenerated; 219 unused backend images removed; hives report list shortened; web honeycomb (css/honeycomb.css) and sign-in restyle; county flags from media/county (not in git: copy to servers) on farm and apiary pages (2026-12-10).
- App: shimmering honeycomb on the home header and bottom bars (#075C05, system_bar.dart); farm, apiary and hive lists show a map with overdue/abandoned sites in red (location/list_map.dart, FR-03/04/05/11) (2026-12-10). Checked in test renders only.

- Bottom navigation and system bar keep the honeycomb without shimmer (home header still shimmers); 4 app tests pass.

- Bottom bar honeycomb made tiny and faint; 4 app tests pass.

- UI polish: light logo on dark screens, honeycomb clipped, splash and login run full to the bottom, four tiles sit 2x2; 4 app tests pass.

- Bottom bars use a darker green (#043D03); 4 app tests pass.

- Bottom bars are plain dark green (no honeycomb) and the unselected Account tab is brighter; 4 app tests pass.

- Complaint and user screens hardened (SQL escaping, record ids, upload types, chat sign-in, complaint CSRF); branch add/edit/delete on the company page (not yet tried in a browser). 174 backend tests pass.

- Release builds sign with `apk signing key/evesam_release.jks` via android/key.properties (both outside git: back them up); release APK not yet built.

- Company/branch access (migration 015, include/ehms/org.php): user assignment, farmer transfer, added-by, branch filters on reports, dashboard summary, ward capture removed; web and app updated (FR-01/02/21). Run migration 015 on each server. Existing farmers need a branch assigned. Stock/sales records are not branch-scoped.

## Next task
Run docs/DEVICE_TEST_PHASE5.md on a device (Phase 5 gate), run Release 1 acceptance AC-01..04,06,07 with evidence, obtain approval before commercial release; then Phase 7.
Assumptions to confirm: supervisors = administrator accounts; escalation after 3 days overdue; SMS/push providers undecided (email is opt-in via EHMS_NOTIFY_EMAIL=1); the template sendSMS has legacy hard-coded credentials and is deliberately NOT used.
Open: logo, keystore, repo privacy, official subcounty/ward data, hive types confirmation, production map tiles, seeded lifecycle durations awaiting owner approval, iOS mic/speech keys.

## Requirement IDs touched so far
FR-02..05 (basic), FR-08/12 (prototype only, to be reworked), FR-21 (basic).
