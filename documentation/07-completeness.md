# 7. Completeness Analysis

The point of this document. Each area is rated by what it can actually do, not
by whether code exists for it.

**Complete** — works end to end, verified.
**Partial** — usable, with a named gap.
**Absent** — not built, or built and never wired up.

---

## Booking and operations

| Area | State | Detail |
|---|---|---|
| Package booking | **Complete** | App → confirm → invoice → pay → run |
| Amenity booking (hotel/site/vehicle) | **Complete** | Rooms, boarding, visitors, transfers |
| Custom booking | **Complete** | Day arrangement, destinations, merge/split |
| Confirmation workflow (8 steps) | **Complete** | Applicability honoured throughout |
| Invoicing | **Complete** | All five booking types |
| Deposit rule (50% + director override) | **Complete** | Enforced on all three payment routes |
| Cancellation | **Partial** | Records state; refund is a record, not a process |
| Amendments | **Complete** | Cancel / reschedule / change, approved by staff |
| **Availability & capacity** | **Absent** | By policy. Soft overlap warnings only |
| Guide assignment | **Partial** | Works, warns on overlap; **no audit log entry** |
| Vehicle assignment | **Partial** | Warns on overlap; lives in per-leg JSON, no assignment record |
| Completed-trip closeout | **Partial** | Queue exists; no closeout checklist |

## Money

| Area | State | Detail |
|---|---|---|
| PayPal | **Complete** | Unique invoice id, settlement matching, replay-safe |
| M-Pesa | **Complete** | STK push, KES conversion, restart recovery, failure reset |
| Manual payment | **Complete** | |
| Payment idempotency | **Complete** | All three routes safe to retry |
| Invoice deletion guard | **Complete** | Refuses anything with money against it |
| Budget capture | **Complete** | Was always in charge lines |
| Actual expenditure | **Complete** | `booking_expense`, categorised |
| FX fixed at approval | **Complete** | New approvals lock; **older bookings still unfixed** |
| Budget vs Actual report | **Complete** | |
| Investor Financial Summary | **Partial** | Tour trading only — no overheads, no tax. Stated on the page |
| **Refunds** | **Partial** | `booking_refund` table exists; no workflow, no reconciliation |
| **Full P&L** | **Absent** | No overheads, payroll, or expense categories outside bookings |

## App surfaces

| Area | State | Detail |
|---|---|---|
| Traveller | **Complete** | 18 screens, 25k lines |
| Guide | **Partial** | **One screen** — itinerary progress only |
| Driver | **Partial** | Two screens |
| Voice translation | **Complete** | |
| Trip talk | **Complete** | |
| Sightings | **Complete** | |
| Position reporting | **Partial** | Works foregrounded; **unverified with app closed** |
| Walkie-talkie | **Partial** | UI and signalling present; **media path unverified** |
| Offline behaviour | **Partial** | Home renders offline; no queued writes, no sync |
| Localisation (7 languages) | **Complete** | All 124 keys resolve |

## Platform and release

| Area | State | Detail |
|---|---|---|
| Android build | **Complete** | Release builds succeed |
| **Release signing** | **Absent** | Signed with the **debug keystore**. Play will reject it |
| APK size | **Partial** | 121 MB; ABI filter written, unbuilt (→ ~31 MB) |
| Release logging hygiene | **Partial** | Fix written (`appLog`), unbuilt — release currently logs API payloads |
| iOS | **Absent** | Directory exists; never configured or built |
| Notifications | **Partial** | In-app only. `POST_NOTIFICATIONS` declared; no push service |

## Security

| Area | State | Detail |
|---|---|---|
| Device authentication | **Partial** | Works, but the device id is the entire credential — no token, no expiry |
| Empty-credential guard | **Complete** | Closed on the three endpoints that resolve a client |
| Role scoping | **Complete** | Fails closed for unknown devices |
| IDOR on bookings/invoices | **Complete** | Closed |
| SQL injection (API) | **Complete** | Audited and sanitised |
| SQL injection (portal) | **Partial** | Some pages still take `$_REQUEST['rid']` unsanitised — staff-only |
| **CSRF** | **Absent** | No protection on any portal form |
| **Rate limiting** | **Absent** | Including OTP and login |
| **Transport of credentials** | **Partial** | Device id travels in a plain JSON body over HTTPS |

## Data quality

| Area | State | Detail |
|---|---|---|
| Deletion cascade | **Complete** | |
| Inherited schema | **Partial** | 8 unreferenced tables quarantined as `zz_legacy_*`; **12 are still read by live code** and remain |
| Orphan rows | **Partial** | 55 destination + 33 charge rows; unreachable, not cleaned |
| Dangling paid invoice | **Partial** | `IN00007` — displays gracefully; record still there |
| Blank-deviceid account | **Partial** | One director row; the guard closed the exploit, the row remains |
| Money stored as `varchar` | **Partial** | Works; every sum must format to 2dp |
| Reservation expiry | **Absent** | `expire_stale_reservations()` exists; nothing calls it |

## Testing and tooling

| Area | State | Detail |
|---|---|---|
| Unit / widget tests | **Partial** | 20 tests, all passing — but only 4 files |
| **Integration tests** | **Absent** | No `integration_test/`. Booking, payment and login uncovered |
| Static analysis | **Complete** | 0 errors |
| **Backend tests** | **Absent** | No PHP test suite of any kind |
| **CI** | **Absent** | No pipeline; every deploy is manual |
| **Migration history** | **Partial** | Numbered to 019; only 001, 018, 019 committed. The schema cannot be rebuilt from the repo |
| **Staging environment** | **Absent** | Local (MariaDB) and production (MySQL 8) only |

---

## The gaps that matter most

Ordered by consequence, not effort.

1. **Release signing.** The app cannot be published. Everything else about the
   mobile product is blocked behind this, and only the owner can fix it.
2. **No availability control.** Two trips can be sold the same vehicle, guide or
   room. Currently mitigated by the office and two soft warnings. This is the
   largest gap between what the system appears to guarantee and what it does.
3. **No staging and no backend tests.** Every PHP change is proven by reading,
   local probes, and production verification after the fact. That has worked, but
   it depends on discipline rather than on the process.
4. **Guide and driver surfaces are thin.** One and two screens respectively,
   against 18 for the traveller. Whether that is a gap depends on the intended
   product; it is a fact worth deciding about.
5. **Silence during confirmation.** The traveller hears nothing between booking
   and invoice.
6. **Inherited schema.** 20 tables and 35 portal files serve the predecessor
   system. They are not harmful, but they make the system look larger and more
   complete than it is.

7. **The schema is not reproducible.** Migrations run to 019, but only three of
   the scripts are in the repository. A new environment cannot be built from
   source — it would have to be cloned from a production dump.

## What is genuinely solid

Not everything unfinished is weak. These are done well and should not be
disturbed casually:

- **Payment settlement** — three routes, all idempotent, all replay-safe.
- **The reservation-to-booking move** — 31 columns named explicitly to survive
  schema drift.
- **Role scoping** — defaults to nothing rather than everything.
- **The FX lock** — a reported figure stays reported.
- **Invoice deletion guard** — refuses to erase evidence that money changed hands.
