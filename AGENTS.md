# LaQuete Safaris project context

## Scope and preservation
- Onboarded 2026-09-12. Read `CLAUDE.md`, `.github/copilot-instructions.md`, and `.github/instructions/*.md` before development. Make focused changes; reuse existing code and preserve business rules.
- The onboarding request authorized understanding/documentation only. Wait for the next user instruction before implementation, refactoring, dependency/configuration changes, or fixes.
- Root Git is an unborn `master`: no commits or tracked files. All existing application work is untracked. `git/.git` is another empty repository. Never reset, clean, discard, or infer that an empty diff means no work exists.
- Another process changed `lib/client/custom_booking_screen.dart` and added `lib/itinerary_planner.dart` and `test/itinerary_planner_test.dart` during onboarding. Re-read relevant files before later edits; these changes are not onboarding edits.
- Never expose credentials, upload local database configuration, run deployment/probe/migration scripts casually, or alter production data. Preserve `.secrets.ini`, signing material, `.bak*`, and `.remote.php` files.

## Codex token and context efficiency — permanent rules

These rules apply to every Codex task in this repository unless the user explicitly overrides them.

### Primary objective
Use the minimum context, tokens, tool calls, file reads, and command output necessary to complete each task correctly. Efficiency must never compromise correctness, security, data integrity, or preservation of existing work.

### Do not rescan the project
- This repository has already been onboarded. Use this `AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md`, `.github/instructions/*.md`, and existing relevant project notes as the starting context.
- Do **not** repeatedly scan the full repository, all Flutter files, all PHP files, all tests, all assets, Git history, or the separately located PHP backend unless the current task genuinely requires it.
- Prefer targeted searches for symbols, classes, methods, routes, endpoints, SQL helpers, widgets, stack traces, error text, or known filenames.
- Re-read files only when they changed, exact verification is required, or the current context is insufficient.

### Progressive context escalation
Use this order and stop as soon as enough evidence exists:
1. Directly relevant file/function/class.
2. Direct callers, dependencies, imports, tests, or API endpoint.
3. Relevant feature/module.
4. Shared/core architecture.
5. Repository-wide analysis only as a last resort.

For Flutter/backend cross-layer work, trace only the relevant chain:
`UI -> service/helper -> API request -> PHP handler -> relevant helper/query/table -> response -> UI`.

### Minimum-change principle
- Make the smallest correct and safe change.
- Do not refactor unrelated code.
- Do not rename/reorganize unrelated files, classes, database fields, routes, or APIs.
- Do not replace the current StatefulWidget/setState architecture with Bloc/Riverpod/Provider or another architecture merely for preference.
- Do not normalize legacy names such as `prefered_vehicle_type` when they are contractual.
- Reuse existing helpers, services, widgets, models, database fields, itinerary logic, and API conventions before creating new ones.
- Do not add dependencies unless the project does not already provide a suitable capability.
- Preserve Claude-created and existing code unless the current requirement provides a functional reason to change it.

### Existing work and Git safety
- Treat all current untracked files as important user work.
- Never run destructive Git commands such as `git reset --hard`, `git clean`, bulk checkout/revert, or discard operations unless explicitly authorized.
- Never infer that an empty diff means no work exists because the root Git repository is unborn and current application files are untracked.
- Re-read files known to be concurrently modified before editing them.

### Efficient debugging
For a bug:
1. Read the exact error/failure.
2. Locate the referenced code path.
3. Inspect the smallest relevant section.
4. Follow only necessary callers/dependencies.
5. Identify the root cause.
6. Apply the smallest correct fix.
7. Run the narrowest relevant verification.
8. Expand investigation only if the problem remains.

Do not perform broad project audits for localized defects.

### Efficient testing
Test from narrow to broad:
1. Targeted unit/widget/test file.
2. Affected module tests.
3. `flutter analyze --no-pub` or PHP lint where appropriate.
4. Full suite/build only when justified.

Use these known safe commands where applicable:
- `flutter analyze --no-pub`
- `flutter test --no-pub`
- `flutter test --no-pub test/itinerary_planner_test.dart`
- `C:/xampp/php/php.exe -l <file>`

Do not repeatedly run expensive full-project tests after every small change.
Run full regression or release builds when explicitly requested, preparing a release, shared/core behavior changed, platform/build configuration changed, or regression risk warrants it.

Never claim a test passed unless it was actually run.

### Command-output discipline
- Keep tool output relevant and compact.
- Filter large logs where practical.
- Inspect the error/warning section needed for the task instead of ingesting whole logs repeatedly.
- Do not repeatedly collect identical analyzer warnings or test output already understood.

### Communication discipline
- Do not repeat the user's full request back unless clarification is necessary.
- Do not narrate every minor action or command.
- Use short plans for simple tasks; use a longer plan only when complexity requires it.
- Ask questions only when missing information materially affects correctness.
- At completion, normally report only:
  - files changed,
  - concise description of the change,
  - verification actually run and result,
  - unresolved issue/limitation if any.

### Documentation discipline
Do not automatically create architecture reports, changelogs, QA reports, README edits, new instruction files, or broad documentation unless explicitly requested or required by established project procedure.

### Stop rule
When the requested requirement is implemented, relevant verification passes, and no known related regression remains: **STOP**.
Do not continue with opportunistic cleanup, unrelated refactoring, or extra feature work.

### Correctness override
"Minimum necessary context" does not mean "minimum possible context."
If additional inspection is genuinely needed for correctness, security, authorization, database integrity, booking/payment behavior, production safety, or device-specific integration, inspect it. Never save tokens by guessing.

## Purpose and actual layout
- Kenya safari travel platform: travellers browse packages/hotels/sites/vehicles, submit package/amenity/custom reservations, receive staff quotations/invoices, pay, follow trips, and use support and language tools. Guides/drivers operate assigned trips; staff/directors manage bookings, fleet, finances and support.
- Flutter root is this directory; code is in `lib/`, not the `bin/` mentioned in one instruction. No local `backend/` directory.
- Full PHP backend is separately located at `C:/xampp/htdocs/laquete_tours` (read during onboarding, not modified; no Git repository found there). This root's `appi/`, `settings/`, `appi_*.php`, and `*.remote.php` are partial copies/patches, not a complete backend checkout. Verify the authoritative target before changes or deployment.
- Backend: `home.php` -> `dashboard.php` -> `settings/*.php`; encrypted `act` query strings and PHP includes. `include/admin.func.php` holds shared database/business helpers; `include/dbinfo.inc.php` holds host-specific connection configuration. `tourist/` is a separate traveller website; `commandcenter/` and map/fleet pages support operations.
- `documentation/01-09*.md`, `docs/production_checklist.md`, `qa/*.md`, and `legacy_batch3_plan.md` preserve prior work. Many counts/status claims are stale or contradictory; current source takes precedence. Deployment claims are historical, not proof of current production state.

## Flutter architecture and conventions
- Android-first Flutter (`name: LaQuete`, version `1.0.0+5`). Mostly large StatefulWidget screens, `setState`, module globals, and static `Globals` in `lib/config.dart`; no Bloc/Riverpod/Provider architecture.
- Exceptions: `AppLanguageController` and translator controller use `ChangeNotifier`; walkie state uses `ValueNotifier`. Translator has explicit dependency interfaces, services, models, and a history repository. Do not impose that layering on the rest of the app.
- `lib/main.dart`: startup/device/settings/language/session resolution and role routing. `lib/login.dart`, `sign_up.dart`: account flows. Navigation uses `Navigator`/`MaterialPageRoute`, plus `client/client_nav.dart`; no central declarative router. Payment return uses `app_links` and `myapp://payment-success`.
- `lib/client/`: customer home, booking forms/details/invoices, amenities, profile, documents, complaints, favourites, FAQ, notifications, operations surface. `lib/driver/` is the shared driver/host/guide landing/account area; `lib/guide/guide_itinerary_screen.dart` handles assigned itinerary progress.
- `lib/models/booking_models.dart`: typed adapters around legacy positional API arrays and shared status labels/colors. `lib/age_groups.dart`: operator-configured inclusive age bands; do not invent different pricing age bands.
- `lib/component/`: shared backgrounds, headers, loading, seat maps, active-trip sheets, responsive helpers and `SafeStateMixin`. `assets/images/` and `assets/branding/` are bundled; preserve tuned artwork. Naming mixes Dart conventions with legacy snake_case and misspellings such as `prefered_vehicle_type`; preserve contracts.
- `lib/features/`: translator, PA translator/audio routing/hardware PTT, WebRTC walkie, trip talk, sightings/maps, tracking. Android Kotlin `MainActivity.kt` and `TrackingService.kt` implement native channels. Tracking is intended for active trips; hardware/background behavior needs device verification.
- `lib/localization/`: seven languages (en/sw/de/zh/fr/ar/es), key and derived-text dictionaries, dynamic network translation cache. `lib/weather.dart`: Open-Meteo weather with a 20-minute in-memory cache for the hero artwork.

## API, authentication, storage and errors
- `Globals.useLiveServer=true` selects `https://supersoko.co.ke/laquete_tours/appi/`; local alternative is a LAN HTTP host. Translation has independent `--dart-define` URL/timeout settings in `features/translator/services/translator_config.dart`.
- Most API calls: POST form field `rid` containing JSON with `HTTP_USER_AGENT`, `act`, `imei`, and action `do`; main dispatcher is backend `appi/get_tourism.php`. Responses use `res/status/statusCode/data/statusMessage`; data is often positional. Append fields instead of shifting indices. `api_version` currently defaults to 1; do not assume a complete versioned API.
- Exceptions: translation uses raw JSON `{text,source,target}` -> `{success,translatedText}`; documents/profile/sightings use multipart; payment endpoints have their own actions.
- `lib/httpclient.dart` wraps HTTP, uses a 20-second default request timeout, and synthesizes error JSON. Screens handle errors inconsistently with messages/empty data/catches. Translator has typed errors. `lib/log.dart` provides debug-only `appLog`; PHP uses `proc_log` and many suppressed warnings.
- App identity is a generated UUID in SharedPreferences, sent as `imei`, matched to `client.deviceid`. Login checks email/password and rebinds the device, displacing other accounts with a NODEV sentinel. Backend supports salted password hashes with legacy SHA-256 upgrade and login/OTP rate limits. Subsequent API requests use device identity, not expiring access/refresh tokens.
- `booking_scope_sql`: unknown client denied; tourist scoped to `clientid`; host/guide/driver scoped to `hostid`; remaining identified roles can fall through to broader access. Instructions require tenant isolation, but a uniformly enforced tenant-id boundary was not established by inspection; do not assume one exists.
- Portal uses sessions, `#act#` rights and director bypass. Traveller web uses separate `traveller_logged`/`traveller_id` from staff `tour_logged`. CSRF helpers exist, but enforcement depends on `CSRF_ENFORCE`; absent/false is audit-only.
- `lib/db_helper.dart`: sqflite settings/complaint/chat tables and cached home data. SharedPreferences holds device/options, translation history, audio settings and pending M-Pesa recovery (48-hour limit). Offline reading is partial; no general offline booking queue/sync or offline map downloads established.

## Database and business invariants
- Custom PHP with raw mysqli helpers and escaping, not Laravel/ORM. Helpers open connections per call; do not assume a sequence of helper calls shares a transaction. Backend timezone is Africa/Nairobi.
- Production is documented as MySQL 8 strict; local is documented as MariaDB. Check compatibility, defaults and column order. Positional SELECT * consumers make mid-table column insertion unsafe.
- All five entities (`package`, `hotel`, `site`, `vehicle`, `custom`) share `package_reservation` and `package_booking`. After the deposit gate passes, promotion copies explicit `booking_transfer_columns()` then removes the reservation while preserving its id. Child destinations/charges/invoices retain that id; reads often need both parent tables.
- Keep numeric status, `booking_status`, confirmation checklist and invoice/payment status distinct. Common stages: 0 pending staff, 1 submitted/invoicing, 2 confirmed, 3 active, 97 expired, 98 cancelled, 99 completed. Applicable confirmation steps are determined by `reservation_requested_steps()`.
- Deposit confirmation requires 50% or director authorization. PayPal/M-Pesa/manual settlement share `confirm_booking_first_payment()`; preserve replay/idempotency checks. M-Pesa amount conversion is centralized; Flutter payment callbacks alone are not settlement authority.
- Charges: `total_amount` is supplier budget; `facilitation_fee` is margin; `amount_due` is customer charge. Staff price/confirm the request. `budget_fx` locks rates at approval for budget/actual reporting. `booking_expense` records spend; refund ledger records external refunds, not automatic gateway payouts.
- Vehicle seat allocation/register, date availability filters and soft assignment clash checks now exist. Do not repeat older documentation's claim that no availability code exists; also do not assume universal hotel/site capacity or transaction-safe inventory locking.
- Root `migrations/000_baseline_schema.sql` is a historical structure dump; 020 converts selected money columns to DECIMAL, 021 archives invoices, 022/023 add seat/allocation registers. Backend migrations include 002-019 feature scripts and 024 itinerary durations. Numbering differs between roots; do not blindly run both sequences. Applied database state was not queried. Root runner is an old hardcoded 001 runner, not a complete migration framework.

## Customer custom booking: read before changing
- Main UI: `lib/client/custom_booking_screen.dart`; preview arithmetic: `lib/itinerary_planner.dart`; persistence: backend `appi/get_tourism.php` action `reserve_custom_booking`; scheduling: `include/admin.func.php::itinerary_schedule()`; staff editor: `settings/obj_booking_reservation_itinerary_confirm.php`; pricing: `obj_booking_reservation_payment_confirm.php`.
- Self mode selects sites/hotels, activities, day order, room/board, optional start time and transport; assisted mode submits a >=20-character brief and requested days without selected stops. Amenity flow can seed dates/destination/travellers into the custom form. Manifest/contact and arrival/departure validation are implemented. Tour-vehicle choice is gated by the app's Kenya location check.
- Flat draggable day headings/stop rows allow moving between days. Empty days renumber; duplicate destination/day prompts merge; multi-day entries split for dragging and consecutive same-place days collapse into one stay in the submitted items. These semantics must not be casually replaced.
- Trip days currently derive from max(day + days - 1); end date is start + days - 1. Hotels in the new planner mean nights, with separate check-in/out, not daytime visit duration. Reconcile these differing meanings before future changes.
- Operator `settings.itinerary_durations` feeds both planners: defaults 08:00 start, 18:00 recommended visit end, full-day 600 minutes, park 300, beach 240, walk/history/museum/attraction 120, restaurant 90, tour/other 180, gap 30, estimated travel 120, transfers 45, check-in 14:00/check-out 10:00. One non-accommodation stop across the input uses full-day duration. User duration overrides and overflow warnings are new work.
- PHP adds requested travel/pickup/dropoff rows, uses per-day ordering, and places accommodation after daytime visits. Travel duration is a configured estimate, not routed distance/traffic. Frontend preview currently differs (no equivalent travel/transfer scheduling; its caller omits optional start time). Do not claim preview/backend parity.
- Submission creates a zero-priced pending custom parent; raw selected stops are in `room_order`, manifest is JSON, planning mode/brief are in `additional_info`, and scheduled rows go into `package_reservation_destination`. Hotel `booking_details` must remain a list of room rows; site details use a map. Staff confirmation/quotation precedes invoices/payment.
- Retrieval uses shared booking/detail APIs; staff edit persisted itinerary and customers submit amendment requests. No existing-booking id/load/save workflow was found in the custom creation screen.
- Inspection risks (not fixed): split drafts omit room/board/time/transport/duration metadata; consecutive merge matches place/kind rather than all settings; API scheduler call omits `start_date` needed for check-in/out dates; parent id lookup uses latest matching row and child inserts are not an atomic transaction. Recheck all against current concurrent work before acting.

## Checks and release
- Onboarding tools: Flutter 3.32.8 / Dart 3.8.1; PHP CLI `C:/xampp/php/php.exe` 8.2.0. Cached dependencies exist. No pub get/install, build, device install, deployment or database execution was performed.
- Safe commands: `flutter analyze --no-pub`; `flutter test --no-pub`; targeted `flutter test --no-pub test/itinerary_planner_test.dart`; `C:/xampp/php/php.exe -l <file>`. Latest onboarding analyzer: 0 errors, 122 warnings, 1831 infos (exit 1); suite 138 passed, separately new planner 22 passed. Moving files mean these are run-specific snapshots.
- Tests cover booking UI/invoices/reviews/amendments, translator, localisation/login layout, age groups, weather/hero, amenities, seat maps/date filters, and itinerary calculations. `integration_test/booking_journey_test.dart` uses a fake API; `hero_perf_test.dart` needs device/profile execution. Neither proves real payment settlement.
- Backend `tests/run_tests.php` writes/deletes fixed-id fixtures and has a weak hostname guard; not run during onboarding. Use only an explicitly verified disposable/local database. PHP lint: 649 files checked, 5 failures: four old `extras/datagrid715` dependencies and root `appi/get_tourism_new_endpoints.php` (an intentional insertion fragment beginning `else if`). No checked application endpoint syntax failures.
- Build commands for later authorized work: `flutter build apk --release --no-pub`, `flutter build appbundle --release --no-pub`; device integration tests require a suitable device. Android compile/min/target 36/30/35, Gradle 8.6, AGP 8.4.0, Kotlin 2.2.20; release ABI filters ARM32/ARM64. Release still selects debug signing. iOS/desktop/web scaffolds exist but do not establish feature readiness; iOS lacks the complete camera/location configuration seen on Android.
- No CI workflow found. Notifications are in-app plus backend email attempts; no mobile push service found. Voice/media/background GPS need real hardware checks. Preserve existing code; onboarding findings are not authorization to fix anything.
