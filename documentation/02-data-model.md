# 2. Data Model

88 tables in `laquete_tours`, 67 carrying rows. That headline overstates the
system: a fifth of the schema is inherited from the codebase LaQuete was built
on and belongs to no LaQuete feature.

| Group | Tables | With rows | What it is |
|---|---|---|---|
| **Core** | 62 | 49 | Bookings, clients, amenities, payments, complaints, fleet |
| **Inherited** | 20 | 17 | Ledgers, licensing, SMS and vehicle billing from the predecessor system |
| **Unused shells** | 6 | 1 | Created but never adopted |

## The booking spine

Five tables carry the entire booking business.

| Table | Rows (prod) | Role |
|---|---|---|
| `package_reservation` | 10 | A booking **before** first payment. 31 columns |
| `package_booking` | 1 | The same row **after** first payment. Identical 31 columns |
| `package_reservation_destination` | 78 | Itinerary legs: day, place, transport, per-leg JSON |
| `package_reservation_charges` | 58 | Priced lines — the **budget** |
| `package_booking_invoice` | 4 | What the client was billed and paid |

### The row that moves

A reservation is copied into `package_booking` and deleted from
`package_reservation` on first payment, keeping its id. Child tables keep
pointing at that id and are never rewritten. Consequences worth knowing:

- Any query about "a booking" must look in **both** tables.
- `booking_transfer_columns()` names all 31 columns; a column added to one table
  and not the other, or not added to that list, is silently lost on the move.
- Ids are **not** unique across the two tables' sequences —
  `package_reservation` is at 44, `package_booking` at 9004.

### What the money columns mean

On `package_reservation_charges`, per line:

| Column | Meaning |
|---|---|
| `total_amount` | supplier cost — **this is the budget** |
| `facilitation_fee` | the margin added on top |
| `amount_due` | `total_amount + facilitation_fee` — what the client pays |

Amounts are stored as **`varchar`**, not decimal. `SUM()` therefore coerces to
float and leaks binary error — a real total rendered as `3.4799999999999995`
until it was formatted. Any new sum over these columns must format to 2dp.

## Tables added for LaQuete features

| Table | Migration | Purpose |
|---|---|---|
| `package_booking_tickets` | 001 | Air tickets against a booking |
| `package_booking_itinerary_progress` | 001 | Day-by-day progress from the guide app |
| `package_booking_action_request` | — | Cancel / reschedule / change requests |
| `booking_refund` | 017 | Refund records against cancellations |
| `booking_expense` | 018 | **Actual expenditure** against a booking |
| `trip_talk` | — | In-trip messaging |
| `client_notification` | — | In-app notices |

Columns added to the booking tables by later migrations, all **appended** to
respect positional reads:

| Column | Migration | Purpose |
|---|---|---|
| `booking_status`, `payment_deposit_confirmed`, `travel_date_actual` | 001 | Lifecycle state |
| `arrival_mode`, `departure_mode` + details | — | Transfers |
| `deposit_authorised_by` | 016 | Director override below the deposit threshold |
| `budget_fx` | 019 | Exchange rates **fixed at approval** |

## State machines

`package_reservation.status` / `package_booking.status`:

| Value | Meaning |
|---|---|
| `0` | Awaiting staff confirmation |
| `1` | Submitted — in the invoicing queue |
| `2` | Paid, promoted to `package_booking` |
| `3` | Trip under way |
| `98` | Cancelled |

`booking_status` runs alongside: `pending` → `confirmed` → `active` → `completed`,
or `cancelled`.

`confirmation_status` is a **JSON blob** of seven keys, each `"0"` or `"1"`:
`travel_dates`, `additional_info`, `contacts`, `manifest`, `itinerary`, `hotels`,
`sites`, `transport`, `arrival_and_departure`, `amount_payable`. Amenity
bookings are written with the package-only keys pre-set to `"1"` so the
submission gate can pass.

## Inherited tables

These hold data from the predecessor system. An earlier draft of this document
claimed they "serve no LaQuete feature". That was **wrong**, and a scan of all
607 PHP files settled it: **12 of the 20 are still referenced by live code**,
including `client_position`, which `appi/get_tourism.php` itself reads.

Only **8** were genuinely unreferenced. Those are now renamed to `zz_legacy_*`
- reversible with a rename back, and dumped to
`/root/backups/legacy_tables_20260910.sql` first:

| Quarantined as `zz_legacy_*` | Rows |
|---|---|
| `vehicle_charges_invoice` | 190 |
| `vehicle_charge` | 167 |
| `vehicle_expenses` | 61 |
| `client_director_license` | 43 |
| `client_stakeholder` | 6 |
| `myacc_credit_invoice_history` | 5 |
| `myacc_debit_invoice_history` | 0 |
| `acc_move_fund_to_utility` | 0 |

The remaining 12 stay exactly where they are, because code reads them:

`myacc_credit_invoice` (178), `vehicle_charges_invoice` (190), `sms_send` (166),
`vehicle_charge` (167), `myacc_credit` (155), `myacc_debit` (102),
`myacc_debit_invoice` (96), `vehicle_expenses` (61),
`client_director_license` (43), plus 8 smaller.

They are **not** dead weight to be dropped casually — some are referenced by the
35 unrouted portal files. But nothing in the booking, payment or reporting flow
touches them.

## Unused shells

`attachment`, `bookings`, `park_sighting`, `park_sighting_photo`,
`vehicle_archive` — created, zero rows, no code path that fills them.
`bookings` is particularly confusing next to `package_booking`.

## Integrity issues found and left alone

Measured on production:

- **55 orphan destination rows** and **33 orphan charge rows** referencing
  reservation ids in neither booking table.
- **1 paid invoice** (`IN00007`, KES 1.16) whose reservation exists in neither.
- Both are historic residue: `delete_reservation` cascades correctly now. Neither
  can be re-adopted, because both id sequences have advanced past every orphan.
- **1 client row with a blank `deviceid`** — a director. This was what made the
  authentication bypass exploitable.
