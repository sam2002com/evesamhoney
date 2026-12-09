<?php
/* Idempotent writes. Same (client, Idempotency-Key) + same request => stored response replayed, nothing re-executed.
   Same key + different request => 409. Only 2xx results are stored, so a corrected retry of a failed request works. */
function ehms_canonical($v)
{
	if (is_array($v)) {
		$isList = array_keys($v) === range(0, count($v) - 1);
		if (!$isList) { ksort($v); }
		return array_map('ehms_canonical', $v);
	}
	return $v;
}

function ehms_request_hash($method, $path, $body)
{
	return hash('sha256', strtoupper($method) . '|' . $path . '|' . json_encode(ehms_canonical($body)));
}

/* $fn() returns [status, body]. Returns [status, body, replayed]. */
function ehms_idempotent($actor, $key, $method, $path, $body, $fn)
{
	if ($key === '' || strlen($key) > 80 || !preg_match('/^[A-Za-z0-9._:-]+$/', $key)) {
		throw new ApiError(400, 'idempotency_key_required', 'Send an Idempotency-Key header (letters, digits, - _ . :, up to 80 chars).');
	}
	$hash = ehms_request_hash($method, $path, $body);
	$prior = hone("select request_hash,status_code,response_body from api_idempotency where client_id=? and idem_key=?", array((int)$actor['id'], $key));
	if ($prior) {
		if ($prior['request_hash'] !== $hash) { throw new ApiError(409, 'idempotency_conflict', 'This Idempotency-Key was already used for a different request.'); }
		return array((int)$prior['status_code'], json_decode($prior['response_body'], true), true);
	}
	list($status, $resp) = $fn();
	if ($status >= 200 && $status < 300) {
		try {
			hq("insert into api_idempotency (client_id,idem_key,request_hash,status_code,response_body,created_at) values (?,?,?,?,?,?)",
				array((int)$actor['id'], $key, $hash, $status, json_encode($resp), ehms_utc_now()));
		} catch (mysqli_sql_exception $e) { /* concurrent identical request stored first; its response is equivalent */ }
	}
	return array($status, $resp, false);
}
