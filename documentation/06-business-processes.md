# 6. Business Processes

## The booking lifecycle

```
 traveller books (app)        package_reservation, status=0
        │
        ▼
 staff confirm 8 steps        confirmation_status keys → "1"
        │
        ▼
 Submit Reservation           status=1  ·  FX rate fixed here
        │
        ▼
 invoice raised & approved    package_booking_invoice
        │
        ▼
 traveller pays               PayPal · M-Pesa · recorded manually
        │
        ▼
 ≥50% deposit reached         status=2, booking_status=confirmed
 (or director authorises)     row MOVES to package_booking
        │
        ▼
 trip runs                    booking_status active → completed
```

Cancellation can interrupt at any point: `status=98`, `booking_status=cancelled`,
via an Amendment request the traveller raises and staff action.

### Four booking types, one pipeline

`package` (a tour), `hotel`, `site`, `vehicle` (standalone amenities), and
`custom` (a traveller-built itinerary). All five share
`package_reservation`, told apart by `entity_type`, and all pass through the
same stages. Amenity reservations are written with the package-only
confirmation keys pre-set so the submission gate can pass.

### The submission gate

Every **applicable** confirmation key must read `"1"`. Applicability comes from
`reservation_requested_steps()` — a trip with no site has nothing to confirm on
the sites step and is not blocked by it. Before that was applied consistently,
a hotel-only package could never be submitted at all.

## Deposit rule

A booking is confirmed when payment reaches **50%** of the amount due
(`booking_deposit_threshold()`). Below that:

- The **Book reservation** button stays hidden.
- A **director** — and only a director — may authorise it anyway. The
  authorisation is recorded in `deposit_authorised_by` and shown on the page.

All three payment routes (PayPal, M-Pesa, manual) go through
`confirm_booking_first_payment()`, so the rule cannot be bypassed by choosing a
different payment method.

## Payments

| Route | Mechanism |
|---|---|
| PayPal | Order created server-side with a unique `invoice_id`; settled on callback |
| M-Pesa | STK push in KES, converted from the invoice currency at the rate on file |
| Manual | Staff record a payment against the invoice |

**Idempotency is handled properly** and is worth not disturbing: M-Pesa settles
with `where id=… and status<>'2'`, PayPal detects a replayed return URL, and
`move_reservation_to_booking()` returns early if already promoted. All three are
safe to retry.

M-Pesa collects only in KES, so a foreign-currency invoice is converted by
`mpesa_kes_amount()` — the single place that figure is computed, so the
traveller is never quoted one number and prompted for another. If no rate
exists, M-Pesa is withheld rather than charging an unjustifiable amount.

## Budget, expenditure and margin

The **budget was always in the data** and nothing read it as one:
`package_reservation_charges.total_amount` is the supplier cost of each
component.

**Actual expenditure** is recorded in `booking_expense` against a paid booking,
categorised as accommodation, park & site fees, transport, guide & crew, or
other. Categories align with charge-line `entity_type`, with `vehicle` folded
into `transport`, so budget and actual meet in the same bucket.

### The exchange rate is fixed at approval

`budget_fx` stores the rates as JSON when the reservation is approved:
`{"rates":{"USD":129.00},"locked_at":"…"}`. It is never recalculated.

**Both budget and spend convert at that same locked rate.** Converting spend at
today's rate instead would fold currency movement into the variance, and an
officer reading "we overspent" could not tell whether anyone overspent or the
shilling simply moved. Held constant, the variance means one thing.

A currency with no rate on file is reported as excluded rather than dropped —
a KES total quietly missing money would be worse than one that admits the gap.

## Reporting

| Report | Audience | Basis |
|---|---|---|
| Reservations / Bookings / Payments | Operations | Inherited listings |
| **Budget vs Actual** | Operations | Per booking, KES at the locked rate, variance and margin % |
| **Financial Summary** | Investors | Revenue invoiced / collected / outstanding, cost budgeted / actual, gross margin |

The Financial Summary counts trips by **travel date**, so a trip's revenue and
its costs fall in the same period. It states plainly that it is trading
performance on tours only — no salaries, premises, marketing or tax — because a
"margin" that quietly excludes overheads would mislead the people it is for.

## Roles

| Role | `client_type` | Uses |
|---|---|---|
| Traveller | `tourist` | App — books, pays, tracks, complains |
| Tour guide | `host` | App — itinerary progress, trip talk |
| Driver | `driver` | App — position, walkie-talkie |
| Staff | `staff` | Portal, by rights string |
| Director | `director` | Portal, unrestricted; authorises deposits |

The portal calls the guide role "Tour guide" throughout, but the stored value is
still `host` and every `hostid` column keeps that name.

## Availability — deliberately outside the system

**Nothing checks availability, capacity or double-booking.** `vehicle.capacity`
is stored and never enforced. The API's own comments describe availability as
something "the office settles" — a manual step by policy.

Two soft warnings exist as a compromise: assigning a **guide** or a **vehicle**
already committed to an overlapping trip shows a notice. Neither blocks, which
keeps the decision with the office.

## Notifications

16 notification sites, all on money and milestones: invoice ready, payment
received, booking confirmed, trip started, itinerary changed, cancelled, review
requested, guide assigned.

**None fire during the confirmation phase.** A traveller books, then hears
nothing until an invoice appears — however long the office takes over eight
steps. That is the window in which a traveller is most likely to doubt the
booking landed.
