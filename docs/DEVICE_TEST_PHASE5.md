# Phase 5 device/emulator test script (offline sync, AC-04)

Not yet executed. The Phase 5 gate in BUILD_INSTRUCTIONS.md requires these on a real device or emulator. Record the result next to each line.
Setup: backend running on the dev DB, a field officer or beekeeper with an assigned apiary and a hive that is `producing`; build with `flutter run`.

1. Online: Sync status > Download my hives (count matches assigned hives only).
2. Airplane mode: scan a hive QR (opens the offline action screen from the cache). Record an inspection with a photo and a manual location + reason. Expect "saved on this device, NOT yet confirmed"; Sync status lists it as waiting.
3. Force-stop and restart the app: the queued inspection and photo are still listed.
4. Turn the network back on: it syncs without tapping; list empties; the web/API shows exactly one inspection, one lifecycle assessment and one photo.
5. Duplicate retry: queue a harvest offline, sync with the server response blocked or the app killed mid-sync (airplane mode on right after tapping Sync). Sync again. Expect exactly one harvest, one batch and one stock receipt (`GET /v1/stock/summary`).
6. Conflict: queue a harvest offline on hive A; meanwhile record a completed harvest or an abandonment for A online (another user or the web). Sync: the offline record shows Conflict with the server's message, nothing is overwritten; Retry/Discard work.
7. Revoked permission: queue a record offline, then remove the role's permission or deactivate the user; sync shows rejected/403 and does not lose or silently drop the record until Discard.
8. Out of scope: remove the assignment for the hive while offline; the queued record is rejected (404-style) not applied.
9. Logout with pending records: the dialog warns that they will be deleted; after logout the cache and queued photos are gone; log in as another user and confirm they see none of the first user's cache.
10. Denied location permission: the form falls back to manual entry with a reason.
