<?php
/* Settings the app is allowed to read.

   This endpoint used to do two things it should never have done. It let anyone
   who could reach the URL *write* any settings row - no session, no device
   check, nothing - and both the key and the value went into the SQL unquoted,
   so a single apostrophe was an injection. Nothing called that write path:
   `saveSettings()` in the app was never wired to anything, and compared the
   reply against "ok" while this file echoed "Ok", so it could not have worked
   even if something had called it. It is gone rather than guarded.

   The read is now limited to the keys the app actually asks for. The rest of
   the table is the operator's commercial business - the markups on hotels,
   flights, transport and site entry - and was readable by anybody who guessed
   a key name. Add to READABLE when the app needs something new. */

include("../include/dbinfo.inc.php");
include("../include/admin.func.php");

$rid = @$_REQUEST['rid'];
$act = "get_settings";

/* Public on purpose: the app reads these before anyone has signed in - the
   support number on the home screen, the age bands a booking form needs. None
   of them is private, and that is the test for belonging on this list. */
$READABLE = array(
    "contact_us",
    "age_grouping",
    "age_group_bands",
    "itinerary_durations",
    "local_airports",
    "airlines",
);

if (empty($rid)) {
    echo "";
    exit;
}

$authdata = json_decode($rid, TRUE);
if (!is_array($authdata)) {
    echo "";
    exit;
}

$settings = trim((string)@$authdata['settings']);

if (!in_array($settings, $READABLE, true)) {
    /* Silence rather than an error: a refusal that explains itself is a map of
       what else is in the table. */
    echo "";
    exit;
}

$key = string_sanitize($settings);
echo (string)fetchValue_query("SELECT value FROM `settings` where settings='$key'", 0);
