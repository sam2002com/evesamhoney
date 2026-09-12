# 4. Staff Portal

PHP, server-rendered, no framework. Entry is `home.php` → `dashboard.php`, which
is both the router (a 96-case `switch` on `act`) and the layout.

## Navigation

URLs are **encrypted query strings** — `encryptGET("act=view-booking-invoice&rid=11")`
produces an opaque `?<hex>=enc`. This is obfuscation, not authorisation: the
permission check is separate.

Sidebar groups, after the 2026-09 restructure:

| Group | Items |
|---|---|
| Dashboard | — |
| Users Management | Users, rights, roles, sections, FAQ |
| App Clients | Customers, Directors |
| Tour package | Packages, Trips |
| Transport | Vehicle brands, vehicles, suspended vehicles |
| **Bookings** | **New Requests · Invoicing · Confirmed · In Progress · Completed · Cancelled · Amendments** |
| **Operations** | Fleet map · Sightings |
| Complaints | 8 states |
| Settings | Charges, hotels, sites, company, contacts |
| Reports | Reservations · Bookings · Payments · **Budget vs Actual** · **Financial Summary** |

The Bookings group is **one item per lifecycle stage, in the order work moves
through it**, each showing a live count. Booking type (package, hotel, site,
vehicle, custom) is a filter *inside* each queue, never a menu item — it is an
attribute of a booking, not a step in handling one.

### How the sidebar stays open

`jquery.dcjqaccordion` reopens whichever group's `<a>` carries `class="active"`.
That class comes from a long `if/else` chain on `act` in `dashboard.php` which
sets a group variable (`$booking`, `$reports`, `$operations`) and an item
variable. The plugin's own `saveState` is **commented out inside the plugin**,
so this chain is the only mechanism.

**Any new menu item must be added to that chain**, or clicking it leaves every
group shut and the sidebar appears to collapse.

## Permissions

`is_allowed($act)`:

- `director` → everything, unconditionally.
- Everyone else → the act must appear as `#act#` inside `$_SESSION["rights"]`.
- Reports are exempt and open to all staff.
- New stages carved out of an existing queue are **aliased** to that queue's
  right (`view-confirmed-bookings` → `view-active-bookings`) so nobody has to be
  re-permissioned.

## File layout

174 `.php` files under `settings/`, against 96 routes. The gap is naming
convention, not dead code — mostly:

| Prefix | Meaning |
|---|---|
| `view_*` | A listing page, usually routed |
| `obj_*` | A detail/confirmation fragment, included by a router page |
| `func_*` | A form fragment |
| *(none)* | A router page that handles POSTs then includes an `obj_` |

**35 files** are neither routed nor an obvious include fragment. Most belong to
the inherited modules (licensing, ledgers, SMS, vehicle billing) rather than to
any LaQuete feature — see `07-completeness.md`.

## The booking confirmation workflow

`booking_reservation_details.php` is the hub. It handles POSTs for each step and
includes the matching `obj_booking_reservation_*_confirm.php`:

| Step | Confirms |
|---|---|
| Manifest | Travellers, and contacts alongside |
| Itinerary | Days, activities, ordering |
| Additional information | Free-text requests |
| Hotels | Rooms, boarding, per-night pricing |
| Sites | Entries and activities |
| Transport | Vehicles per leg |
| Arrival & departure | Transfers |
| Amount payable | The final figure — locks the FX rate |

Each flips a key in `confirmation_status`. The **Submit Reservation** gate
requires every *applicable* key; applicability comes from
`reservation_requested_steps()`, so a trip with no sites is not blocked on the
sites step.

## Known weaknesses

- `dashboard.php` is router, layout, menu and active-state logic in one file.
- Positional `$row[7]` reads throughout; column order is load-bearing.
- Several pages still take `$_REQUEST['rid']` unsanitised into SQL. This is
  behind a staff session, so it is a privilege boundary rather than a public one.
- No CSRF protection on any portal form.
- Page titles and menu labels are maintained separately and have drifted before.
