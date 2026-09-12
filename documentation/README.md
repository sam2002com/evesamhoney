# LaQuete Safaris — System Documentation

Written 2026-09-10 against the live system, not from memory: every count in
these documents came from querying production or scanning the source at the
time of writing. Where a figure was measured, the measurement is shown.

The purpose is **completeness analysis** — seeing what exists, what is partial,
and what was never built. Documents that only describe the happy path are no
use for that, so each one ends with what is missing.

| Document | Covers |
|---|---|
| [01-architecture.md](01-architecture.md) | The three deployables, how they talk, where state lives |
| [02-data-model.md](02-data-model.md) | 88 tables, which are live, which are inherited |
| [03-api.md](03-api.md) | The app-facing API: 20 endpoints, 51 actions, auth model |
| [04-portal.md](04-portal.md) | Staff portal: menu, routes, 174 page files |
| [05-mobile-app.md](05-mobile-app.md) | Flutter app: surfaces, screens, platform features |
| [06-business-processes.md](06-business-processes.md) | Booking lifecycle, payments, expenses, reporting |
| [07-completeness.md](07-completeness.md) | **What is done, partial, or absent** |
| [08-operations.md](08-operations.md) | Deployment, migrations, environments, rollback |
| [09-remediation.md](09-remediation.md) | **Everything that needs fixing, and how** |

## The system in one paragraph

LaQuete Safaris sells safari tours in Kenya. A traveller books through a Flutter
app; staff confirm, price and invoice the booking through a PHP portal; the
traveller pays by PayPal or M-Pesa; the trip is then run and tracked, with a
guide and driver using their own surfaces of the same app. One MySQL database
sits behind all of it.

## Reading these documents

Counts are as at 2026-09-10. Two of them matter more than the rest:

- **88 tables, 67 with rows** — but a large share are inherited from the system
  this was built on and belong to no LaQuete feature. `02-data-model.md`
  separates them.
- **174 portal page files against 96 routes** — most of the difference is
  include fragments, but not all. `04-portal.md` is honest about which.
