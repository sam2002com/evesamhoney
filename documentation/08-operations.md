# 8. Operations

## Environments

| | Production | Local |
|---|---|---|
| Host | `supersoko.co.ke` (SSH as root) | XAMPP, Windows |
| Web root | `/var/www/html/laquete_tours` | `C:\xampp\htdocs\laquete_tours` |
| Database | MySQL 8, **strict mode**, user `phpuser` | MariaDB, non-strict, user `root` |
| App points at | `https://supersoko.co.ke/laquete_tours/appi/` | LAN IP when `useLiveServer=false` |

There is **no staging**. The two environments also differ in database engine,
so a strict-mode failure — missing default, out-of-range value, truncation —
**cannot be reproduced locally**. Schema-touching changes carry that risk and
are verified against production after deployment.

## Deployment

`_remote_upload.py` takes a file listing paths relative to the web root:

1. tars the current remote copies to `/root/laquete_pre_upload_<timestamp>.tar.gz`
2. uploads over SFTP
3. runs `php -l` on every uploaded PHP file

It **refuses to upload `include/dbinfo.inc.php`** — production and local hold
different credentials, and overwriting it would take the site down.

The working practice around it:

- diff every file against production first, and read the removed lines
- deploy
- verify the deployed md5 matches local
- render the affected pages against **real production data** and check for
  fatals, warnings and notices

## Migrations

`migrations/*.sql`, applied by hand. Numbered to **019** as at 2026-09-10 —
but only **three `.sql` files exist in the repository** (001, 018, 019). The
migrations between them were applied directly to production and their scripts
were never committed, so the schema cannot be rebuilt from this repository. See
`07-completeness.md`.

Two rules the schema depends on:

- **Append columns, never insert.** Rows are read positionally (`$row[7]`), so a
  column added mid-table silently shifts every index after it.
- **Add to `booking_transfer_columns()`.** A column present on both booking
  tables but missing from that list is lost when the row moves on first payment.

Recent migrations:

| # | Adds |
|---|---|
| 016 | `deposit_authorised_by` on both booking tables |
| 017 | `booking_refund` |
| 018 | `booking_expense` |
| 019 | `budget_fx` on both booking tables |

Migration order matters: code reading a new column must not be deployed before
the column exists. An unknown column is a **fatal** in PHP 8, not an empty
result — it would take down the payment path.

## Rollback

Every deployment leaves a tar of the previous remote files. Restore with:

```
cd /var/www/html/laquete_tours && tar xzf /root/laquete_pre_upload_<ts>.tar.gz
```

Data backups are taken before migrations, into `/root/premigration_<date>/`.
There is **no scheduled backup** — backups exist because they were taken
deliberately before a risky change.

## Quarantine

`/root/quarantine_20260906/` holds two files removed from the web root:

- `find_database.php` — an unauthenticated debug script that disclosed the DB
  user, database name, table names and server paths
- `deploy_phase1.php` — an unauthenticated migration runner that executed DDL
  for anyone who requested the URL

Both now return 404. They were moved rather than deleted, so they can be
recovered if something unexpectedly depended on them.

## Verifying against production safely

The pattern used throughout: write a short PHP probe to `/root/`, run it with
the CLI, delete it. It renders real pages with `display_errors` on and reports
fatals, warnings and notices.

Two traps learned the hard way:

- **Include a page once per process.** Portal pages declare functions at top
  level; including several in one process throws `Cannot redeclare`. That is a
  harness artefact, not a defect — the portal includes each page once per request.
- **Never call write actions against production.** Read actions only. Where a
  write genuinely had to be proven, it was done locally and the production check
  was limited to reading the result.

## Known operational risks

| Risk | State |
|---|---|
| No staging | Accepted; mitigated by production verification after deploy |
| No CI, no automated deploy | Accepted; every step is manual and scripted |
| No scheduled DB backup | **Open** — backups are ad hoc |
| No monitoring or alerting | **Open** — failures surface when someone notices |
| No log rotation policy for `proc_log` | **Open** — 406 rows today, unbounded |
| Root SSH with a password | **Open** — no key-based auth |
| Credentials in deployment scripts | **Open** — `_remote_upload.py` holds the SSH password in source |
