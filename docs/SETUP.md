# Local setup and commands (Windows + XAMPP)

## Layout
- `lib/`, `android/`, `ios/`, `test/` — Flutter app (`pubspec.yaml`, package `evesamhoney`, app id `ke.co.evesam.honey` — provisional).
- `backend/` — PHP API + web admin (the source of truth; XAMPP serves a copy). `backend/migrations/` SQL, `backend/tests/` test runner.
- `tools/` — local scripts. `docs/` — project map, progress, setup.

## Backend
1. XAMPP: Apache + MariaDB running. Dev DB `evesamhoney`; test DB `evesamhoney_test`.
2. DB credentials: defaults are XAMPP root/blank. Override with `backend/config/config.local.php` (copy `config.example.php`, untracked) or env vars `EHMS_DB_HOST|USER|PASS|NAME`.
3. Deploy to XAMPP (additive, local only): `powershell tools\deploy_local.ps1` -> `C:\xampp\htdocs\evesamhoney`. Web admin: `http://localhost/evesamhoney/login.php`.
4. Create/reset the test DB from migrations: `powershell tools\make_test_db.ps1` (refuses names not ending `_test`).
5. Run tests: `C:\xampp\php\php.exe backend\tests\run.php [filter]` (refuses any non-`_test` database).
6. New schema changes: add `backend/migrations/NNN_name.sql` (idempotent), apply to dev DB by hand, re-run `make_test_db.ps1`.
7. Payment encryption key (only for payment settings pages): env `LAQUETE_PAYMENT_CONFIG_KEY` or untracked `backend/include/payment_config_key.php`.

## Flutter
- Flutter SDK: `D:\flutter_windows_3.32.8-stable\flutter\bin\flutter.bat` (add to PATH or call directly).
- API URL: `lib/config.dart` -> `Globals.useLiveServer=false`; the host defaults to `10.0.2.2` (emulator -> host XAMPP). On a real device run `flutter run --dart-define=EHMS_HOST=<PC LAN IP>` (no code edit). HTTPS required for any non-local host; cleartext is allowed in debug builds only.
- `flutter pub get` · `flutter analyze --no-pub` · `flutter test --no-pub` · `flutter build apk --debug --no-pub`.

## Known baseline state (2026-12-09)
- `flutter analyze`: 0 errors, legacy warnings only. `flutter test`: 2 pass. Debug APK builds. Backend tests: 7 pass.
- App not yet run on an emulator/device. Release signing not configured (release build still uses the debug keystore — do not ship).

## Daily lifecycle scheduler (FR-10)
Run once a day (also safe to run hourly so failed deliveries retry): `C:\xampp\php\php.exe C:\xampp\htdocs\evesamhoney\tools\run_scheduler.php` (Windows Task Scheduler) or `5 6 * * * php /path/to/tools/run_scheduler.php` (cron). Deploy `backend/tools/` with `deploy_local.ps1`. In-app notices are always on; set env `EHMS_NOTIFY_EMAIL=1` to also email through the template mailer. SMS and push stay off until a provider is chosen. Escalation to administrators after 3 days overdue. Admins can also trigger `POST /v1/scheduler/run`.
