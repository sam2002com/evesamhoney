<?php
/* Error contract: every failure is {"error":{"code","message","details"?}} with a meaningful HTTP status
   (400 bad request, 401 unauthenticated, 403 forbidden, 404 not found, 405, 409 conflict, 422 validation, 429 throttled). */
class ApiError extends Exception
{
	public $status; public $codeName; public $details;
	public function __construct($status, $codeName, $message, $details = null)
	{
		parent::__construct($message);
		$this->status = $status; $this->codeName = $codeName; $this->details = $details;
	}
}

function ehms_per_page($v) { $n = (int)$v; if ($n < 1) { $n = 25; } return min($n, 100); }
function ehms_page($v) { $n = (int)$v; return $n < 1 ? 1 : $n; }

/* $GLOBALS['EHMS_NOW'] is a test-only clock override (UTC 'Y-m-d H:i:s'); production code never sets it. */
function ehms_utc_now() { return !empty($GLOBALS['EHMS_NOW']) ? $GLOBALS['EHMS_NOW'] : gmdate('Y-m-d H:i:s'); }
/* $GLOBALS['EHMS_TODAY'] is a test-only clock override; production code never sets it. */
function ehms_today_nairobi()
{
	if (!empty($GLOBALS['EHMS_TODAY'])) { return $GLOBALS['EHMS_TODAY']; }
	$d = new DateTime('now', new DateTimeZone('Africa/Nairobi'));
	return $d->format('Y-m-d');
}

function ehms_is_uuid($s) { return is_string($s) && preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i', $s) === 1; }
function ehms_new_uuid() { return honey_uuid(); }
