# Production readiness checklist

Four surfaces: **CA** client app · **CP** client portal (web) · **BE** backend portal · **GA** tour guide app.
`✅ done · ◐ partial · ⬜ missing · ⏸ deferred · –  not applicable`

Updated 2026-12-05. Retry exists in the app (PayPal "Try again", M-Pesa reset). Partial payment works for PayPal/card; M-Pesa always settles the full amount due.

## Feature coverage

| Feature | CA | CP | BE | GA |
|---|---|---|---|---|
| Cancel booking | ✅ | ✅ | ✅ | – |
| Reschedule / request changes | ✅ | ✅ | ✅ | – |
| Payment history | ✅ | ✅ | ✅ | – |
| Receipts (downloadable) | ✅ | ✅ | ✅ | – |
| Retry payment | ✅ | ⬜ | – | – |
| Partial payment | ◐ | ⬜ | ✅ | – |
| Pay from surface | ✅ | ⬜ | – | – |
| Notifications | ✅ | ✅ | ✅ | ⬜ |
| Invoice reminders | ⏸ | ⏸ | ⏸ | – |
| Promo alerts | ⏸ | ⏸ | ⏸ | – |
| Change password | ✅ | ✅ | ✅ | ✅ |
| ID documents | ✅ | ✅ | ✅ | ✅ view |
| Emergency contact | ✅ | ✅ | ✅ | ✅ view |
| In-app chat | ✅ | ✅ | ✅ | ◐ |
| Call support | ✅ | ⬜ | – | – |
| FAQ | ✅ | ✅ | ✅ editor | ✅ |
| Ticket tracking | ✅ | ✅ | ✅ | – |
| Itinerary timeline | ✅ | ✅ | ✅ | ✅ |
| Maps | ✅ | ⬜ | ✅ | ⬜ |
| Live status | ✅ | ⬜ | ✅ | ✅ |
| Documents (tickets / vouchers) | ◐ | ⬜ | ✅ | ✅ |
| Favourites | ✅ | ✅ | – | – |
| Search / filter | ✅ | ◐ | ✅ | – |
| Reviews | ✅ | ◐ | ✅ | – |

### Deployed

**2026-08-27 — production is in full parity with local** (1128 files each).
Migrations 002–015 all applied; only 006 and 007 had been run before, so 005,
008, 009, 010, 011, 012, 013, 014 and 015 went out in this pass. Until then the
favourites, FAQ, language and documents code was live against tables that did
not exist, so those features were returning 500s rather than merely missing.
The 37 legacy production/stock files were archived and removed from the server.

One file stays different from local by design:
`include/dbinfo.inc.php` (different credentials) must never be uploaded. `test.php` was deleted from production on 2026-12-05 (a scratch
translator probe) after a backup.

### Fixed along the way

- **Production runs MySQL 8, local runs MariaDB.** MySQL rejects
  `SELECT DISTINCT ... ORDER BY <column not in the select list>`; MariaDB
  accepts it, so 15 such queries across the reservation pages only ever failed
  in production — one of them as a fatal on Reservation Details. All rewritten
  as `GROUP BY <selected columns> ORDER BY MIN/MAX(<ordering column>)`, output
  compared row for row against the old form on every reservation. Any new query
  of that shape needs checking against MySQL, not against the local database.
- The itinerary day lists ordered by `destination_index`, which restarts at 1
  on each day, so reservation 10 listed its hotels as day 2, day 1, day 3. Now
  ordered by `day+0` (numeric, so day 10 follows day 9).
- The departure-date lookup asked for `origin='Arrival'` — a copy-paste, so it
  repeated the arrival date — and its fallback ordered by `destination_index`,
  which never found the last leg. Now `MAX(dated)`, with the arrival taking
  `MIN(dated)`.

- **`settings/func_obj_client_tourist_details.php` did not exist.** The staff
  tourist details page had always included it, so clicking a traveller in View
  Tourists rendered a heading and nothing else, and reset-password, disconnect,
  disable and the agency toggle had no button to reach them. Written to match
  the other client detail pages, and it is where a traveller's ID documents and
  emergency contact now show.
- Its booking table read `package_booking` positionally at [3]/[4] — residence
  and currency, not the dates — and called a booking "Paid" whenever
  `amount_due` was above zero, which is the bill rather than what was received.
  Now named columns, with paid/part paid/unpaid taken from the invoices.

## Work order

1. ~~**Tour guide app**~~ — ✅ complete (manifest, traveller contact, documents, notifications, account/password, language)
2. ~~**Client portal actions**~~ — ✅ cancel, reschedule and change requests, with staff replies shown back
3. ~~**Favourites and FAQ**~~ — ✅ complete across app, portal and staff editor
4. **Receipts** ✅ printable from app, portal and staff
5. ~~**ID documents + emergency contact**~~ — ✅ app upload (camera/gallery),
   web upload (PDF or image), staff view on the tourist page, guide sees the
   numbers and the contact on the manifest. Needs migration 015.
6. **Web parity** — live status, maps, documents, leaving a review, filters

### Deferred by decision
- **Invoice reminders and promo alerts** — need working email. Parked until the
  mail path is implemented, rather than shipped as something that silently
  sends nothing.
- **Web payment** — parked until real merchant credentials exist.

## Blockers that are not code

These stop a production release regardless of features.

- [x] ~~Migrations 010–013 unrun in production~~ — verified applied 2026-12-05 (all migrations 001–028 present).
- [ ] **M-Pesa credentials belong to another merchant** (`business_code 534560`, `till 538092`). No real payment can be taken until replaced.
- [ ] **PayPal capture never exercised against sandbox.**
- [ ] **Email delivery unverified** — `SMTP=localhost:25`, no MTA confirmed. Affects notifications, receipts, reminders, password reset.
- [ ] **Translations are machine-written**, not reviewed by a native speaker. Swahili and Chinese especially.
- [x] ~~Nothing deployed~~ — production is the working baseline as of 2026-12-05.

## Security

- [x] **Account takeover in `appi/profile_update.php` — fixed.**
      `update_password` matched `deviceid='$imei' OR email='$idnumber'` with no
      check of the existing password, so any registered user could set any
      other account's password by naming their email, and the OR rewrote the
      caller's row at the same time. Now device-scoped, current password
      required, 6-character minimum. **Live on supersoko.co.ke until deployed.**
- [ ] Audit the other `profile_update.php` actions — `update_names`,
      `update_mobile`, `update_email` are device-scoped and look sound, but the
      file deserves a full read given what the password path contained.

## Passwords changed during testing

- id 51 Samuel Muturi (tourist) -> `newpass99`
- id 77 samuel muturi (driver) -> `2FERKY74`

## Fixed since this list was written

- Guide app rendered every traveller as the literal word "Tourist" — it read
  `tourist['name']` while the manifest writes `names`. Now shows name,
  nationality, age group, age and passport.
- `get_booking_details` did not return the lead traveller's phone at all, so a
  guide had no way to reach the person they were collecting. Added at `res[14]`.
- Guides were scoped correctly by `load_notifications` but nothing ever
  addressed one, so the list was permanently empty. `notify_guide_assigned()`
  now fires when staff put a guide on a trip, once per booking.

## Notes on phase 2

- `package_booking_action_request.reviewed_at` is a **NOT NULL varchar**, not a
  nullable datetime. Writing `NULL` there fails the insert outright; an unread
  request carries an empty string.
- The web writes to that table directly rather than calling
  `submit_booking_action_request`, because the page has already proven
  ownership with its own query. One open request per trip at a time, so staff
  never see two versions of the same ask.

## Notes on phase 3

- Migration **014** adds `client_favourite` and `faq`, seeded with 6 traveller
  and 2 guide entries. Applied locally, **not in production**.
- FAQ answers live in the table, not in a build, so staff can keep them current
  and the app, website and guides read the same wording. `audience` keeps
  guide-only notes away from travellers.
- Two translation keys collided: `Saved`/`saved` normalise to the same key and
  PHP kept the last, and Swahili `Help` and `Support` were both *Msaada*, so
  two nav items read identically. Both fixed; a duplicate-key sweep across all
  six languages now comes back clean.

## Notes on phase 4

- Receipts are a **printable HTML page**, not a server-built PDF. The browser's
  own Print produces a real saved file on Android, iOS and desktop, so no PDF
  library was added to either the app or the portal, and all three surfaces
  print the identical document.
- The app has no browser session, so it asks `get_receipt_url` for a
  **short-lived signed link** (HMAC over invoice + client + expiry, 60 min) and
  opens it in the device browser. Staff use the same mechanism from the invoice
  list. Verified: wrong invoice, wrong client, tampered signature and expired
  token are all refused.
- The secret is derived from the install path, since `dbinfo.inc.php` keeps its
  credentials as locals rather than constants. A codebase copied to another
  host cannot mint links this one accepts.

## Known data issues

- [ ] `package_booking.contact` / `.email` are **swapped on rows 9, 10, 11**
      (address in `contact`, number in `email`); correct on 15. Current writers
      pair them correctly, so these are legacy rows. The API now picks the
      email-shaped value rather than trusting the column.

- [ ] 12 `package_reservation_destination` rows have `origin_type='Arrival'` but `trip_type='Package'` (fixed in code; existing rows not backfilled).
- [ ] Reservations 9, 10, 30 have leg dates a day later than the new rule produces (fixed in code; not backfilled).
- [ ] `charges_settings` holds no `vehicle hire` rates, so vehicle booking cannot quote.
- [ ] Hotel *Utalii* (id 85) has no published room rates.
