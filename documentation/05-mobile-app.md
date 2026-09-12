# 5. Mobile App

Flutter, Android-first. **75 Dart files, 42,539 lines.** One app serves three
audiences; `main.dart` routes to a surface after the splash, based on the signed-in
client's type.

## Surfaces

| Surface | Files | Lines | For |
|---|---|---|---|
| `client/` | 18 | 25,294 | The traveller — 60% of the codebase |
| `features/translator/` | 20 | 1,685 | Voice translation |
| `features/pa_translator/` | 4 | 1,136 | Public-address translation |
| `payments/` | 2 | 2,043 | PayPal and M-Pesa |
| `features/sightings/` | 2 | 1,001 | Wildlife sightings |
| `features/trip_talk/` | 2 | 801 | In-trip messaging |
| `driver/` | 2 | 921 | Driver |
| `guide/` | 1 | 677 | Guide |
| `features/walkie/` | 2 | 619 | Push-to-talk |
| `features/tracking/` | 1 | 100 | Position reporting |

The imbalance is the clearest completeness signal in the app: the traveller
surface is mature, the **guide surface is a single screen**, and the driver
surface is two.

## Traveller screens

`homepage_client.dart` · `tour_package.dart` · `tour_package_reservation.dart` ·
`tour_package_reservation_invoice.dart` · `tour_package_reservation_status.dart` ·
`amenity_list_screen.dart` · `amenity_booking_screen.dart` ·
`custom_booking_screen.dart` · `my_bookings_screen.dart` ·
`booking_detail_screen.dart` · `documents_screen.dart` · `notifications_screen.dart` ·
`complaints_screen.dart` · `favourites_screen.dart` · `faq_screen.dart` ·
`my_profile.dart` · `operations_home_screen.dart` · `client_nav.dart`

Three booking routes exist — **package**, **amenity** (hotel / site / vehicle),
and **custom** — and they share conventions rather than code: a travellers card
backed by a manifest, red/green completeness marking on mandatory sections,
locked residence and currency from the profile, and arrival/departure logistics
with the tour-vehicle option gated on a Kenya geofence.

## State and storage

There is **no state-management package**. State is:

- `Globals` — a static class in `config.dart` holding the session: device id,
  client id, name, currency, residence, server URL. Process-global, not reactive.
- `setState` per screen.
- `sqflite` for the offline home screen; `SharedPreferences` for the pending
  M-Pesa confirmation, which survives an app restart mid-payment.

Practical consequence: a change to `Globals` does not rebuild anything, so
screens re-read it on navigation. This works because navigation is the refresh
mechanism.

## Localisation

Two dictionaries in `app_language_controller.dart`, for 7 languages
(en, sw, fr, ar, es, de, zh):

| Dictionary | Keyed by | Size (en) |
|---|---|---|
| `_strings` | snake_case identifier | 128 |
| `_derivedStrings` | space-separated English phrase | 191 |

`tr()` reads the first and now falls back to the second. Before that fallback,
**22 labels rendered as raw keys** (`mark_as_complete`, `cancellation`) in every
language including English. All 124 `tr()` keys now resolve in all 7 languages.

## Platform features

14 Android permissions: fine/coarse/background location, camera, microphone,
Bluetooth connect, notifications, foreground service (+ location), audio
settings, network state, vibrate, wake lock.

| Feature | Package | State |
|---|---|---|
| Location & geofence | `geolocator` | Working; gates the tour-vehicle option |
| Background tracking | foreground service | Present; **unverified with the app closed** |
| Walkie-talkie | `flutter_webrtc`, `web_socket_channel` | Media path **unverified** |
| Voice translation | `speech_to_text`, `flutter_tts` | Present |
| Maps | `flutter_map` | Working |
| Camera | `image_picker` | Present |
| Motion splash | `sensors_plus`, accelerometer | Working |
| PayPal | `flutter_paypal_payment` + deep links | Working |
| M-Pesa | STK push via the API | Working, with restart recovery |

## Build and release

| | |
|---|---|
| Package | `com.laquetesafaris.safarisapp` |
| min / target SDK | 30 / 35 |
| Release APK | **121 MB** — 99 MB of it native libraries across four ABIs |
| Signing | **the debug keystore** |

Two release blockers, both outstanding:

- **44.6 MB of the download is x86/x86_64**, which no shipping handset uses.
  An ABI filter reducing this to ~31 MB is written but unbuilt.
- **The release is signed with the Flutter SDK's debug key**, whose password is
  public. Play will reject it, and anyone can forge an update. Fixing this needs
  a keystore the owner generates and holds — losing it means never being able to
  update the app again.

## Testing

4 test files, **20 tests, all passing**. There is no `integration_test/`
directory, so the critical journeys — booking, payment, login — have no
automated coverage. `flutter analyze`: **0 errors, 119 warnings, 1,786 infos**.
