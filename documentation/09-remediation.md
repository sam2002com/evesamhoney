# 9. Remediation Plan

Everything currently known to need fixing, with how to fix it. State verified
against production and the working tree on 2026-09-10.

Priority is by consequence if left alone, not by effort.

- **P1 Blocking** - stops release, or is a live exposure
- **P2 Correctness** - wrong or missing behaviour in daily use
- **P3 Resilience** - process and safety gaps that will bite eventually
- **P4 Product** - incomplete features

---

## P1 - Blocking

### 1.1 Release is signed with the debug keystore
**Where** `android/app/build.gradle`, `signingConfig signingConfigs.debug`

**Why it matters** The debug key ships with the Flutter SDK and its password is
public. Anyone can forge an update Android will accept as this app. Google Play
refuses uploads signed this way, so the app cannot be published at all.

**Fix**
1. `keytool -genkey -v -keystore laquete-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias laquete`
2. Put the passwords in `android/key.properties` (git-ignored), not in the gradle file.
3. Add a `signingConfigs.release` block reading that file, and point
   `buildTypes.release` at it.
4. Back the keystore up somewhere it cannot be lost - **if it is lost, no further
   update to this app can ever be published.**

**Owner** You. This is a credential I must not generate on your behalf.

### 1.2 Release build logs full API payloads
**Where** 73 `print()` calls across 15 Dart files

**Why it matters** A shipped handset writes complete booking payloads to logcat.
Any app holding `READ_LOGS`, or anyone with the phone and adb, can read them.

**Fix** Already written and sitting in the working tree: `lib/log.dart` provides
`appLog()` guarded by `kDebugMode`, and all 73 call sites were migrated.
`avoid_print` is now 0. **Needs a build to take effect.**

**Owner** You - build, then confirm logcat is quiet.

### 1.3 APK is 121 MB, 44.6 MB of it unusable
**Where** `android/app/build.gradle`

**Why it matters** 99 MB of the download is native libraries for four ABIs. x86
and x86_64 are emulator-only; no shipping handset uses them.

**Fix** Already written: `ndk { abiFilters "armeabi-v7a", "arm64-v8a" }` in
`defaultConfig`, with debug keeping x86_64 so emulators still work. Expected
result about 31 MB. Alternatively ship an app bundle and let Play split it.

**Owner** You - build and confirm the size.

### 1.4 Two exposed endpoints - already fixed, recorded for completeness
`find_database.php` (disclosed DB user, schema, table names and server paths)
and `deploy_phase1.php` (unauthenticated DDL runner) were moved to
`/root/quarantine_20260906/` and now return 404.

---

## P2 - Correctness and data

### 2.1 No availability or capacity control
**Why it matters** Two trips can be sold the same room, vehicle or guide.
`vehicle.capacity` is stored and never enforced. This is the largest gap between
what the system appears to guarantee and what it actually does.

**Current state** Half-mitigated: assigning a **guide** or a **vehicle** already
committed to an overlapping trip shows a warning. Neither blocks.

**Fix - decide the policy first, it is commercial rather than technical**
- *If availability stays manual:* add an explicit confirmation step,
  "availability verified by ___", so the record shows who checked.
- *If it should be enforced:* add an `availability_block` table keyed by resource
  type, resource id and date range; write a block when a resource is assigned;
  check it before allowing the assignment. Hotel rooms need a capacity per room
  type before this is meaningful.

**Effort** Policy decision, then 2-3 days for the enforced route.

### 2.2 Refunds are a record, not a process
**Why it matters** A cancelled booking that took money leaves no trace of
whether the money came back. The obligation lives in somebody's memory and the
payment provider's dashboard.

**Current state** `booking_refund` exists (migration 017) and
`booking_refund_position()` computes what is outstanding. There is no workflow.

**Fix** Add a refund action on the cancelled-bookings page: amount, date, method,
reference, who authorised. Write to `booking_refund`, notify the client, and show
refunded against outstanding on the booking. Gate authorisation to director.

**Effort** About a day.

### 2.3 Portal pages take request values into SQL unsanitised
**Where** `$id = @$_REQUEST['rid'];` at the top of the booking pages, and
similar elsewhere.

**Why it matters** Behind a staff session, so this is a privilege boundary rather
than a public one - a junior account should not be able to reach data its role
forbids.

**Fix** Apply `string_sanitize()` at each assignment, matching the convention
already used elsewhere in the same files. Audit with
`grep -n '= *@\$_\(REQUEST\|POST\|GET\)\[' settings/*.php` and check each hit for
a SQL path.

**Effort** Half a day.

### 2.4 Guide assignment is not audited
**Why it matters** The most consequential staffing decision in the process leaves
no trail. 80 other portal actions write `proc_log`; this one does not.

**Fix** Add `proc_log("package_booking",$id,"Assigned guide ...","Assignment")` to
both assign-host handlers (`booking_invoice_details.php:126`,
`new_booking_details.php:260`).

**Effort** Minutes.

### 2.5 Money stored as `varchar`
**Why it matters** `SUM()` coerces to float and leaks binary error - a real total
rendered as `3.4799999999999995`. Fixed at the two places it showed; the cause
remains everywhere else.

**Fix** *Tactical:* format every sum with `number_format(...,2)`. *Proper:*
migrate `amount_due`, `amount_paid`, `total_amount`, `facilitation_fee` and
`unit_price` to `DECIMAL(14,2)`. Test on a production copy first - these columns
hold empty strings today, which will not cast cleanly.

**Effort** Tactical minutes; proper a day plus careful testing.

### 2.6 Orphan and dangling rows on production
**Verified today** 55 orphan destination rows, 33 orphan charge rows, 1 dangling
paid invoice (`IN00007`).

**Why it matters** They are unreachable and cannot be re-adopted - both id
sequences have advanced past every orphan. The cost is misleading counts rather
than corruption.

**Fix** Back up, then delete the orphan child rows. **Do not delete the invoice**
- it records that money changed hands. Decide separately whether to write it off
or reattach it.

**Effort** An hour, mostly care.

### 2.7 One account has a blank device id
**Verified today** 1 client, and it is a director.

**Why it matters** This is what made the authentication bypass exploitable. The
guard closed it, but the row remains, so a future regression has something to
match against.

**Fix** Set a non-empty sentinel such as `NO-DEVICE-<id>` on any account that
never links a device, and add `NOT NULL DEFAULT ''` plus an application check.

**Effort** Minutes.

### 2.8 Older bookings have no fixed exchange rate
**Verified today** 1 booking and 1 submitted reservation.

**Why it matters** They convert at today's rate, so their KES figures move. The
report shows them in amber as "not fixed", which is honest but not stable.

**Fix** Either accept it and let it age out, or run `booking_lock_budget_fx()`
over them once. **Your call** - locking backdates a rate nobody approved at.

**Effort** Minutes once decided.

### 2.9 Booking 11's pricing is inconsistent
Invoiced USD 3.48 against charge lines costed at USD 85. Both new reports show a
large variance because of it.

**Fix** Reconcile the booking's charge lines or its invoice before showing either
report to an investor. Data, not code.

---

## P3 - Resilience and process

### 3.1 The schema cannot be rebuilt from the repository
**Verified today** Migrations numbered to 019; only 001, 018 and 019 are
committed.

**Why it matters** A new environment cannot be built from source. Recovery would
mean cloning a production dump.

**Fix** Dump the current production schema, commit it as
`migrations/000_baseline_schema.sql`, and require every future change to land as
a numbered file before it is deployed.

**Effort** An hour.

### 3.2 No integration tests
20 unit and widget tests exist across 4 files. There is no `integration_test/`,
so booking, payment and login have no automated coverage.

**Fix** Add `integration_test/` with three flows: sign in then book a package
through to the invoice; record an expense and check the budget report; submit and
approve an amendment. Run against a seeded local database.

**Effort** 2-3 days.

### 3.3 No backend tests at all
**Fix** The helpers in `admin.func.php` are pure enough to test directly -
`booking_deposit_status`, `booking_budget_actual`, `booking_scope_sql`,
`reservation_requested_steps`, `vehicle_booking_clashes`. A plain PHP script
asserting against a seeded local database would cover the rules that matter
without adding a framework.

**Effort** 1-2 days.

### 3.4 No staging environment
Local is MariaDB, production is MySQL 8 in strict mode. Strict-mode failures
cannot be reproduced locally, and that gap has caused live incidents.

**Fix** The cheapest useful version is a second, schema-identical database on the
production host that deployments can be smoke-tested against first. A full second
web root is better if the host allows it.

**Effort** Half a day.

### 3.5 No scheduled backups
Backups exist only because they were taken deliberately before risky changes.

**Fix** A nightly `mysqldump` to `/root/backups/`, retained 14 days, plus a weekly
copy off the host. Verify a restore once, or it is not a backup.

**Effort** An hour.

### 3.6 No monitoring
Failures surface when somebody notices.

**Fix** At minimum a cron that curls a known API action and alerts on anything
other than `Ok`, plus PHP error logging to a file that is actually read.

**Effort** Half a day.

### 3.7 Credentials in source, and root SSH by password
`_remote_upload.py` contains the SSH password, and the server accepts root
password login.

**Fix** Move the credential to an environment variable or an SSH key, disable
`PermitRootLogin` by password, and deploy as a user with write access to the web
root only.

**Effort** An hour, and it removes a standing risk.

### 3.8 `proc_log` grows unbounded
406 rows today, and nothing prunes it.

**Fix** Archive rows older than 12 months into `proc_log_archive` on a schedule.

**Effort** An hour.

### 3.9 No CSRF protection on portal forms
**Fix** A per-session token emitted in every form and checked on POST. Best done
once in a shared helper rather than form by form.

**Effort** About a day across the portal.

### 3.10 No rate limiting
Including OTP issue and login.

**Fix** Count attempts per device and per mobile number in a small table, and
refuse beyond a threshold within a window.

**Effort** Half a day.

---

## P4 - Product completeness

### 4.1 The traveller hears nothing during confirmation
Eight staff confirmation steps produce **zero** notifications. A traveller books,
then hears nothing at all until an invoice appears.

**Fix** One `notify_client()` on submission - "we have your request, we are
confirming availability" - and one when the last confirmation completes.

**Effort** An hour. The highest ratio of value to effort on this list.

### 4.2 Guide and driver surfaces are thin
One screen and two, against 18 for the traveller.

**Fix** Decide the intended scope first. Candidates: the guide sees the manifest,
today's legs, traveller contacts and documents; the driver sees the route, the
vehicle's assignments and the day's schedule.

**Effort** Entirely dependent on that decision.

### 4.3 No completed-trip closeout
A Completed queue now exists, but nothing structures closing a trip.

**Fix** A checklist on the completed booking: all expenses in, balance settled,
refunds resolved, review requested. Block nothing; surface what is outstanding.

**Effort** About a day.

### 4.4 No unpaid-reservation expiry
`expire_stale_reservations()` exists and **nothing calls it**.

**Fix** Call it from a daily cron. Age unpaid reservations into an expired state
rather than deleting them.

**Effort** Minutes, once a cron exists.

### 4.5 Financial Summary excludes overheads
It reports tour trading only - no salaries, premises, marketing or tax. That is
stated plainly on the page, but it is not a profit and loss account.

**Fix** For a real P&L, add an overheads ledger with periods and categories and
subtract it. Meaningful work, and worth confirming investors need it first.

### 4.6 Inherited schema and files
20 tables and 35 portal files serve the predecessor system.

**Fix** Confirm nothing references them, then move them out - the same quarantine
pattern used for the two exposed endpoints, rather than deleting.

**Effort** About a day, mostly verification.

### 4.7 iOS never configured
The directory exists; it has never been set up or built.

**Fix** Only worth doing if iOS is actually a target. Signing, capabilities and
the permission strings would all need doing from scratch.

### 4.8 Push notifications
`POST_NOTIFICATIONS` is declared, but notifications are in-app only.

**Fix** Firebase Cloud Messaging, a device-token table, and a send path from
`notify_client()`.

**Effort** About 2 days.

### 4.9 No API versioning
A changed response shape breaks every installed app at once. Responses are
positional arrays, so this is a live hazard every time a field is added.

**Fix** Accept a version in the request body and branch response building where
shapes differ. Cheapest to do now, while there is one client.

---

## Suggested order

1. **1.1-1.3** - get a publishable app. Nothing else about the mobile product
   matters until it can ship.
2. **4.1** - one hour, and it removes the most common support question a booking
   business gets.
3. **2.4, 2.7, 4.4** - minutes each.
4. **3.1, 3.5, 3.7** - make the system recoverable and stop leaking a credential.
5. **2.1** - the availability decision. Everything operational hangs off it.
6. **2.2, 2.3, 2.6** - refunds, sanitising, orphan cleanup.
7. **3.2-3.4** - tests and staging, so the next change is safer than this one.

## Already fixed this cycle

Recorded so nobody re-opens them: the authentication bypass via a blank device
id, SQL injection in `get_invoice`, IDOR on reservations and invoices, the two
exposed endpoints, the confirmation gate that blocked hotel-only packages, 22
untranslated UI labels, the amenity invoicing dead end, the sidebar collapse, and
float error in the invoice totals.
