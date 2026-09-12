# 1. Architecture

## Three deployables, one database

```
  Flutter app  ──HTTPS──►  appi/*.php  ──┐
  (traveller,              (app API)     │
   guide, driver)                        ├──►  MySQL 8
                                         │     laquete_tours
  Staff browser ──────►  portal PHP  ────┘
                         (home.php → dashboard.php → settings/*)
```

There is no service layer between them. Both the API and the portal talk to
MySQL directly through the same shared include, `include/admin.func.php`, which
is the closest thing the system has to a domain layer.

## Hosts

| | Production | Local development |
|---|---|---|
| Host | `supersoko.co.ke` | XAMPP on Windows |
| Web root | `/var/www/html/laquete_tours` | `C:\xampp\htdocs\laquete_tours` |
| Database | **MySQL 8**, strict mode | **MariaDB**, non-strict |
| App target | `https://supersoko.co.ke/laquete_tours/appi/` | `Globals.useLiveServer=false` switches to LAN IP |

The database engines differ, and that matters: strict-mode errors — a missing
column default, an out-of-range value — **cannot be reproduced locally**. Two
production incidents in this system's history came from exactly that gap.

## The shared include

`include/admin.func.php` (~2,600 lines) is loaded by every portal request and
every API endpoint. It holds the data-access primitives and, increasingly, the
business rules:

| Primitive | Purpose |
|---|---|
| `fetchValue_query($sql,$field)` | one value |
| `fetchValue_array($sql)` | rows as positional arrays |
| `string_sanitize($v)` | the escaping convention |
| `encryptGET()` / `decryptGET()` | portal URLs are encrypted query strings |
| `proc_log($table,$id,$msg,$type)` | audit trail |
| `exchange_rate($from,$to)` | FX from the `settings` table |

Rows come back **positionally**, read as `$row[7]`. Adding a column mid-table
silently shifts every index after it, so schema changes append.

## Where state lives

| State | Where | Notes |
|---|---|---|
| Portal session | PHP session | 130-minute idle timeout, `tour_logged` flag |
| Portal permissions | `$_SESSION["rights"]` as a `#act#` string | directors bypass all checks |
| App identity | `client.deviceid` | **the device id is the credential** — no token |
| App local data | sqflite + SharedPreferences | offline home screen, pending M-Pesa confirmations |
| Booking state | `package_reservation` → `package_booking` | the row **moves** on first payment |

## Two architectural facts that shape everything

**The booking row moves tables.** A reservation lives in `package_reservation`
until its first payment, then is copied to `package_booking` and deleted from
the first. Its id is preserved. Any query touching bookings must consider both
tables, and `booking_transfer_columns()` names all 31 columns explicitly so the
move survives schema drift.

**The device id is the whole authentication model.** Every API action resolves a
client by `client.deviceid` and scopes its data from there. There is no token,
no session, no password on the app API. This was found to be exploitable via a
blank device id and is now guarded, but the model itself is unchanged.

## Not documented here because it does not exist

- No API versioning. Breaking a response shape breaks every installed app.
- No caching layer, queue, or background job runner. `expire_stale_reservations()`
  exists but nothing calls it on a schedule.
- No staging environment. Local and production are the only two.
- No automated deployment. Files are uploaded by script, with a tar rollback.
