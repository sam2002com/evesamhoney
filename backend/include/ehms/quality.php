<?php
/* Phase 7A: quality control and quarantine (FR-14). Pass/fail is computed on the server from the configured limits, never taken from the client.
   Only an approved (passing) sample can release a lot; a failing sample puts a released lot back on hold. */

function ehms_quality_limits()
{
	$o = array();
	foreach (hq("select name,value,provisional,reason,updated_at from quality_limit order by name") as $r) { $o[$r['name']] = array('value' => (float)$r['value'], 'provisional' => (bool)$r['provisional'], 'reason' => $r['reason'], 'updated_at' => $r['updated_at']); }
	return $o;
}

function ehms_quality_limits_update($actor, $in, $ip)
{
	$cur = ehms_quality_limits();
	$vals = isset($in['limits']) && is_array($in['limits']) ? $in['limits'] : array();
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	$err = array();
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters), for example the standard it was approved against.'; }
	if (!$vals) { $err['limits'] = 'Send the limits to confirm or change.'; }
	foreach ($vals as $k => $v) {
		if (!isset($cur[$k])) { $err[$k] = 'Unknown limit.'; continue; }
		if (!is_numeric($v) || $v <= 0 || $v > 100) { $err[$k] = 'Must be a percentage above 0 and at most 100.'; }
	}
	ehms_fw_err($err);
	foreach ($vals as $k => $v) { hq("update quality_limit set value=?, provisional=0, reason=?, updated_by=?, updated_at=? where name=?", array(round((float)$v, 2), $reason, (int)$actor['id'], ehms_utc_now(), $k)); }
	ehms_audit($actor, 'quality.limits', 'quality', null, array('limits' => $vals, 'reason' => $reason), $ip);
	return ehms_quality_limits();
}

function ehms_quality_sample_view($r)
{
	return array('uuid' => $r['uuid'], 'sample_no' => $r['sample_no'], 'tested_on' => $r['tested_on'], 'method' => $r['method'], 'moisture_pct' => $r['moisture_pct'] === null ? null : (float)$r['moisture_pct'],
		'limit_moisture_pct' => (float)$r['limit_moisture_pct'], 'sensory' => $r['sensory'], 'contamination' => $r['contamination'], 'result' => $r['result'], 'notes' => $r['notes'], 'created_at' => $r['created_at']);
}

function ehms_quality_samples($lotUuid)
{
	$lot = ehms_lot_get($lotUuid);
	return array_map('ehms_quality_sample_view', hq("select * from quality_sample where lot_id=? order by id", array((int)$lot['id'])));
}

function ehms_quality_sample_create($actor, $lotUuid, $in, $ip)
{
	$lot = ehms_lot_get($lotUuid);
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['tested_on']) && $in['tested_on'] !== '' ? $in['tested_on'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['tested_on'] = 'Enter a valid date that is not in the future.'; }
	$method = ehms_fw_text($in, 'method', 80, $err, true);
	$moist = null;
	if (isset($in['moisture_pct']) && $in['moisture_pct'] !== '') {
		if (!is_numeric($in['moisture_pct']) || $in['moisture_pct'] < 0 || $in['moisture_pct'] > 100) { $err['moisture_pct'] = 'Moisture must be between 0 and 100.'; } else { $moist = round((float)$in['moisture_pct'], 2); }
	}
	$sensory = ehms_fw_text($in, 'sensory', 255, $err); $contam = ehms_fw_text($in, 'contamination', 255, $err); $notes = ehms_fw_text($in, 'notes', 500, $err);
	$detected = !empty($in['contamination_detected']);
	if ($detected && $contam === null) { $err['contamination'] = 'Describe the contamination found.'; }
	ehms_fw_err($err);
	$limit = (float)hone("select value v from quality_limit where name='moisture_max_pct'")['v'];
	$isHoney = in_array($lot['item'], array('raw_honey', 'bulk_honey', 'finished'), true);
	if ($detected || ($moist !== null && $moist > $limit)) { $result = 'fail'; }
	elseif ($isHoney && $moist === null) { $result = 'pending'; }
	else { $result = 'pass'; }
	$hash = ehms_fw_hash('qs', array($lot['uuid'], $on, $method, $moist, $sensory, $contam, $detected, $notes));
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select * from quality_sample where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash || (int)$dup['lot_id'] !== (int)$lot['id']) { throw new ApiError(409, 'uuid_conflict', 'A sample with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_quality_sample_view($dup), true);
		}
		hone("select id from stock_lot where id=? for update", array((int)$lot['id']));
		if (in_array($lot['status'], array('closed', 'recalled'), true)) { throw new ApiError(422, 'lot_not_testable', 'A ' . $lot['status'] . ' lot cannot be tested.'); }
		$r = hq("insert into quality_sample (uuid,sample_no,lot_id,tested_on,method,moisture_pct,sensory,contamination,limit_moisture_pct,result,officer_id,notes,request_hash,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, 'TMP' . substr($uuid, 0, 12), (int)$lot['id'], $on, $method, $moist, $sensory, $contam, $limit, $result, (int)$actor['id'], $notes, $hash, ehms_utc_now()));
		$id = (int)$r[1];
		hq("update quality_sample set sample_no=? where id=?", array(sprintf('QS%s-%06d', gmdate('Y'), $id), $id));
		if ($result === 'fail' && $lot['status'] === 'released') { ehms_lot_set_status_in_tx($actor, (int)$lot['id'], 'quarantine', 'auto_hold', 'A failing sample was recorded after release', $id); }
		ehms_audit($actor, 'quality.sample', 'lot', $lot['uuid'], array('sample' => $uuid, 'result' => $result), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_quality_sample_view(hone("select * from quality_sample where id=?", array($id))), false);
}

function ehms_quality_reason($in, $min = 5)
{
	$r = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($r) < $min || mb_strlen($r) > 255) { ehms_fw_err(array('reason' => "Give a reason ($min-255 characters).")); }
	return $r;
}

/* Release needs the latest sample to be a pass. */
function ehms_quality_release($actor, $lotUuid, $in, $ip)
{
	$lot = ehms_lot_get($lotUuid);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select id,status from stock_lot where id=? for update", array((int)$lot['id']));
		if ($cur['status'] !== 'quarantine') { throw new ApiError(422, 'invalid_lot_status', 'Only a quarantined lot can be released (this lot is ' . $cur['status'] . ').'); }
		$s = hone("select id,result from quality_sample where lot_id=? order by id desc limit 1", array((int)$lot['id']));
		if (!$s || $s['result'] !== 'pass') { throw new ApiError(422, 'no_passing_sample', 'Release needs a passing quality sample as the latest result.'); }
		ehms_lot_set_status_in_tx($actor, (int)$lot['id'], 'released', 'release', isset($in['reason']) ? mb_substr((string)$in['reason'], 0, 255) : null, (int)$s['id']);
		ehms_audit($actor, 'quality.release', 'lot', $lot['uuid'], array('sample' => $s['id']), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_lot_view(ehms_lot_get($lot['uuid']));
}

function ehms_quality_reject($actor, $lotUuid, $in, $ip)
{
	$lot = ehms_lot_get($lotUuid);
	$reason = ehms_quality_reason($in);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select id,status from stock_lot where id=? for update", array((int)$lot['id']));
		if (!in_array($cur['status'], array('quarantine', 'released'), true)) { throw new ApiError(422, 'invalid_lot_status', 'This lot is ' . $cur['status'] . ' and cannot be rejected.'); }
		ehms_lot_set_status_in_tx($actor, (int)$lot['id'], 'rejected', 'reject', $reason, null);
		ehms_audit($actor, 'quality.reject', 'lot', $lot['uuid'], array('reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_lot_view(ehms_lot_get($lot['uuid']));
}

/* Disposal or return of a rejected lot: takes the quantity out of the ledger; the lot closes when nothing is left. */
function ehms_quality_dispose($actor, $lotUuid, $in, $ip)
{
	$lot = ehms_lot_get($lotUuid);
	$reason = ehms_quality_reason($in);
	$action = isset($in['action']) ? $in['action'] : '';
	if (!in_array($action, array('dispose', 'return_to_supplier'), true)) { ehms_fw_err(array('action' => 'Use dispose or return_to_supplier.')); }
	$qty = ehms_lc_decimal(isset($in['qty_kg']) ? $in['qty_kg'] : null);
	if ($qty === null || $qty <= 0) { ehms_fw_err(array('qty_kg' => 'Quantity must be a positive number.')); }
	$loc = ehms_stock_loc(isset($in['location']) ? (string)$in['location'] : '');
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { ehms_fw_err(array('uuid' => 'Must be a valid UUID.')); }
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select id,status from stock_lot where id=? for update", array((int)$lot['id']));
		if (!in_array($cur['status'], array('rejected', 'recalled'), true)) { throw new ApiError(422, 'invalid_lot_status', 'Only a rejected or recalled lot can be disposed of or returned.'); }
		ehms_stock_post_in_tx($actor, (int)$lot['id'], $loc, $action === 'dispose' ? 'disposal' : 'return', -$qty, 'disposition', $uuid, $reason);
		if (ehms_stock_balance($lot['id']) <= 0.004) { ehms_lot_set_status_in_tx($actor, (int)$lot['id'], 'closed', $action, $reason, null); }
		ehms_audit($actor, 'quality.' . $action, 'lot', $lot['uuid'], array('qty_kg' => $qty, 'reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_lot_view(ehms_lot_get($lot['uuid']));
}
