# 3. The App-Facing API

20 PHP files under `appi/`. One of them, `get_tourism.php`, is **4,011 lines**
and carries 51 of the system's actions — it is the API.

| Endpoint | Lines | Role |
|---|---|---|
| `get_tourism.php` | 4,011 | 51 actions: everything about bookings, amenities, invoices, complaints, trips |
| `mpesa/subscription_stk_push.php` | 276 | Subscription STK push |
| `booking_admin.php` | 251 | Guide/driver booking administration |
| `paypal/subscription_pesapal.php` | 250 | Inherited, PesaPal — **not in use** |
| `mpesa/booking_stk_push.php` | 244 | Booking STK push, conversion, reset |
| `translate/translator.php` | 227 | Voice translation |
| `profile_update.php` | 201 | Names, mobile, email, password, currency |
| `profile_login.php` | 126 | Login |
| `otp.php` | 119 | OTP issue and verify |
| `paypal/callback_paypal.php` | 117 | PayPal settlement |
| `profile_setup.php` | 114 | Registration |
| 9 others | ≤90 | Photos, documents, version, settings, device check |

## Request and response shape

Every call is a **POST** with one form field, `rid`, holding a JSON body:

```
rid={"HTTP_USER_AGENT":"ANDROID","act":"get_tourism",
     "imei":"<device id>","do":"<action>", ...}
```

Responses are JSON:

```json
{"res":"get_tourism","status":"Ok|Error","statusCode":"1|101|401",
 "data":[...],"statusMessage":"..."}
```

`data` is usually a **positional array**, read by index in Dart. New fields are
appended, never inserted — the app reads `res[17]`, not `res["mpesa_kes"]`.
This is fragile by design and the reason several past defects were index shifts.

## Authentication

**The device id is the credential.** `client.deviceid = $imei` resolves the
caller; role and data scope follow from that row. There is no token, no
password, no expiry on the app API.

Guards now in place at the entry of `get_tourism.php`,
`get_my_profile_details.php` and `profile_update.php`:

- `json_decode` result must be an **array** — a scalar body was a fatal
  `TypeError` in PHP 8 that `@` cannot suppress.
- The device id must be **non-empty** — `deviceid=''` matched any account whose
  device was never set, which on production was a **director**.

`profile_setup.php` and `otp.php` deliberately have no such guard: registration
and recovery legitimately run before a device is linked.

## Authorisation

Role comes from `client.client_type`, and scoping from `booking_scope_sql()`:

| Role | Sees |
|---|---|
| `tourist` / `client` | own bookings only (`clientid`) |
| `host` / `driver` / `guide` | bookings assigned to them (`hostid`) |
| `director` / `staff` | everything |
| unrecognised device | **nothing** — returns `AND 1=0`, fails closed |

Id-addressed reads must go through that helper or
`booking_invoice_for_client()`. Fetching by a request-supplied id alone was an
IDOR and is now closed on `load_reservation_details` and `get_invoice`.

## The 51 actions

Grouped by what they serve. All on `get_tourism.php`.

**Browse** — `load_package`, `load_package_details`, `load_hotels`, `load_sites`,
`load_vehicles`, `load_amenity_charges`, `load_faq`, `load_package_reviews`,
`load_favourites`, `toggle_favourite`

**Book** — `reserve_package`, `reserve_amenity`, `reserve_custom_booking`,
`load_previous_travellers`, `delete_reservation`

**Track** — `load_my_bookings`, `load_reservation`, `load_reservation_details`,
`get_booking_details`, `get_itinerary_progress`, `update_itinerary_progress`,
`load_booking_action_requests`, `submit_booking_action_request`

**Money** — `load_all_invoices`, `get_invoice`, `load_reservation_invoice`,
`load_invoice_payments`, `create_paypal_order`, `get_receipt_url`

**On trip** — `load_trip_talk`, `send_trip_talk`, `trip_talk_status`,
`report_position`, `get_walkie_config`, `load_sightings`, `announce_sighting`,
`delete_sighting`

**Support** — `submit_complaint`, `load_my_complaints`, `load_complaint_thread`,
`post_complaint_message`, `rate_complaint`, `load_complaint_categories`

**Documents & misc** — `load_traveller_documents`, `remove_traveller_document`,
`upload_air_ticket`, `save_booking_review`, `load_booking_review`,
`save_next_of_kin`, `load_notifications`, `mark_notification_read`

### Coverage

Measured by scanning every `'do':` in `lib/`:

- **50 of 51** actions are called by the app.
- **`upload_air_ticket`** is the exception — tickets are uploaded from the
  portal, not the app. Not dead, but not app-facing.

## Robustness, as measured

All 51 actions called with a valid device and **no other parameters**:
**0 PHP errors, 51/51 valid JSON.** The API degrades to empty results rather
than failing. Malformed bodies — scalar, numeric, array, truncated JSON, a
200 KB payload — all return clean JSON errors.

## Known weaknesses

- **No versioning.** A changed response shape breaks every installed app at once.
- **Positional responses.** Index discipline is enforced only by comment.
- **One 4,000-line file** holds 51 actions with no internal module boundaries.
- **No rate limiting** anywhere, including OTP and login.
- **`paypal/subscription_pesapal.php`** is inherited and unused; PesaPal is not
  a live integration.
