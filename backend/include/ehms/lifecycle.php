<?php
/* Lifecycle service (FR-08, FR-09): append-only event ledger, corrections, projection, per-hive concurrency control.
   The pure engine (lifecycle_engine.php) decides transitions; this file persists and authorises. */

function ehms_lc_decode($row)
{
	$row['payload'] = $row['payload'] === null || $row['payload'] === '' ? array() : json_decode($row['payload'], true);
	return $row;
}

function ehms_lc_rows($hiveId)
{
	return array_map('ehms_lc_decode', hq("select * from hive_event where hive_id=? order by id", array((int)$hiveId)));
}

/* Latest correction wins per original; a void correction removes the event from the effective history (the rows stay). */
function ehms_lc_effective($rows)
{
	$corr = array();
	foreach ($rows as $r) { if ($r['type'] === 'CORRECTION') { $corr[(int)$r['corrects_event_id']] = $r; } }
	$eff = array();
	foreach ($rows as $r) {
		if ($r['type'] === 'CORRECTION') { continue; }
		$e = array('uuid' => $r['uuid'], 'type' => $r['type'], 'occurred_on' => $r['occurred_on'], 'payload' => $r['payload'], 'rule_id' => $r['rule_id'] === null ? null : (int)$r['rule_id'], '_id' => (int)$r['id']);
		if (isset($corr[(int)$r['id']])) {
			$c = $corr[(int)$r['id']]['payload'];
			if (!empty($c['void'])) { continue; }
			$e['occurred_on'] = $corr[(int)$r['id']]['occurred_on'];
			if (isset($c['data']) && is_array($c['data'])) { $e['payload'] = $c['data']; }
		}
		$eff[] = $e;
	}
	usort($eff, function ($a, $b) { return $a['occurred_on'] === $b['occurred_on'] ? $a['_id'] <=> $b['_id'] : strcmp($a['occurred_on'], $b['occurred_on']); });
	return $eff;
}

function ehms_lc_rule_rows() { $m = ehms_rules_map(); return $m; }

function ehms_lc_projection_view($p, $rules, $today)
{
	$rule = $p['rule_id'] !== null && isset($rules[$p['rule_id']]) ? $rules[$p['rule_id']] : null;
	$task = $p['next_task'];
	if ($task) { $task['status'] = ehms_lc_task_status($task, $rule, $today); }
	return array('state' => $p['state'], 'colony_cycle_no' => $p['colony_cycle_no'], 'production_cycle_no' => $p['production_cycle_no'],
		'maturity_confirmed' => $p['maturity_confirmed'], 'dates' => $p['dates'], 'next_task' => $task, 'forecast_active' => $p['forecast_active'],
		'expected_harvest_on' => ehms_lc_expected_harvest($p, $rules), 'milestones' => ehms_lc_milestones($p, $rules),
		'harvest_count' => $p['harvest_count'], 'inspection_count' => $p['inspection_count'], 'last_inspection_on' => $p['last_inspection_on'],
		'rule' => $rule ? array('id' => (int)$rule['id'], 'scope' => $rule['scope'], 'version' => (int)$rule['version'], 'provisional' => (bool)$rule['provisional']) : null);
}

/* Persist the projection and mirror the hive columns that are derived from events (dates, abandoned/retired status). */
function ehms_lc_save_projection($hiveId, $p, $rules)
{
	$exp = ehms_lc_expected_harvest($p, $rules);
	$t = $p['next_task'];
	hq("insert into hive_lifecycle (hive_id,state,colony_cycle_no,production_cycle_no,rule_id,maturity_confirmed,next_task_code,next_due_on,expected_harvest_on,forecast_active,last_event_uuid,projection,updated_at)
		values (?,?,?,?,?,?,?,?,?,?,?,?,?)
		on duplicate key update state=values(state),colony_cycle_no=values(colony_cycle_no),production_cycle_no=values(production_cycle_no),rule_id=values(rule_id),
		maturity_confirmed=values(maturity_confirmed),next_task_code=values(next_task_code),next_due_on=values(next_due_on),expected_harvest_on=values(expected_harvest_on),
		forecast_active=values(forecast_active),last_event_uuid=values(last_event_uuid),projection=values(projection),updated_at=values(updated_at)",
		array((int)$hiveId, $p['state'], $p['colony_cycle_no'], $p['production_cycle_no'], $p['rule_id'], $p['maturity_confirmed'] ? 1 : 0, $t ? $t['code'] : null, $t ? $t['due_on'] : null,
			$exp, $p['forecast_active'] ? 1 : 0, $p['last_event_uuid'], json_encode($p), ehms_utc_now()));
	ehms_task_reconcile($hiveId, $p, $rules);
	ehms_forecast_refresh($hiveId, $p, $rules);
	$d = $p['dates'];
	$cur = hone("select status,date_installed from beehive where id=?", array((int)$hiveId));
	$status = $p['state'] === 'abandoned' ? 'abandoned' : ($p['state'] === 'retired' ? 'retired' : ($cur['status'] === 'inactive' ? 'inactive' : 'active'));
	hq("update beehive set date_installed=?, first_arrival_on=?, date_bees_settled=?, queen_excluder_on=?, honey_chamber_on=?, status=? where id=?",
		array($d['installed_on'] !== null ? $d['installed_on'] : $cur['date_installed'], $d['first_arrival_on'], $d['settled_on'], $d['queen_excluder_on'], $d['honey_chamber_on'], $status, (int)$hiveId));
}

function ehms_lc_event_hash($hiveId, $type, $on, $payload)
{
	return hash('sha256', json_encode(ehms_canonical(array('h' => (int)$hiveId, 't' => $type, 'd' => $on, 'p' => $payload))));
}

/* Core append. MUST run inside the caller's transaction (hive creation reuses it). $system skips role checks.
   Returns array(row, replayed). A repeated event uuid with the same content returns the prior result; different content is 409. */
function ehms_lc_append_in_tx($actor, $hiveId, $in, $ip, $system = false)
{
	$hive = hone("select id,uuid,apiaryid,status from beehive where id=? for update", array((int)$hiveId));     // per-hive concurrency control
	$type = isset($in['type']) ? $in['type'] : '';
	if (!in_array($type, array_merge(EHMS_LC_USER_EVENTS, array('RECALCULATE')), true)) { ehms_lc_fail('validation_failed', 'Unknown event type.', 'type'); }
	$today = ehms_today_nairobi();
	$on = isset($in['occurred_on']) && $in['occurred_on'] !== '' ? $in['occurred_on'] : $today;
	if (!ehms_lc_valid_date($on)) { ehms_lc_fail('validation_failed', 'Enter a valid date (YYYY-MM-DD).', 'occurred_on'); }
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower($in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { ehms_lc_fail('validation_failed', 'Must be a valid UUID.', 'uuid'); }
	$payload = ehms_lc_validate_payload($type, isset($in['payload']) ? $in['payload'] : array(), $on, $today);
	$hash = ehms_lc_event_hash($hive['id'], $type, $on, $payload);

	$dup = hone("select * from hive_event where uuid=?", array($uuid));
	if ($dup) {
		if ((int)$dup['hive_id'] === (int)$hive['id'] && $dup['request_hash'] === $hash) { return array(ehms_lc_decode($dup), true); }
		throw new ApiError(409, 'uuid_conflict', 'An event with this UUID already exists with different content.');
	}
	if (!$system) {
		if ($type === 'RECALCULATE' && !ehms_can_role($actor['role'], 'lifecycle', 'recalculate')) { throw new ApiError(403, 'forbidden', 'You are not allowed to recalculate a lifecycle.'); }
		if ($type === 'HARVEST' && !empty($payload['maturity_exception_reason']) && !ehms_can_role($actor['role'], 'lifecycle', 'maturity_exception')) {
			throw new ApiError(403, 'forbidden', 'You are not allowed to authorise a maturity exception.');
		}
	}
	$reason = null;
	if ($type === 'RECALCULATE') {
		$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
		if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { ehms_lc_fail('validation_failed', 'Give a reason (5-255 characters).', 'reason'); }
	}

	$rules = ehms_lc_rule_rows();
	$rows = ehms_lc_rows($hive['id']);
	$p = ehms_lc_replay(ehms_lc_effective($rows), $rules, $today);

	$pin = null;
	$completes = $type === 'HARVEST' && (!isset($payload['cycle_completed']) || $payload['cycle_completed']);
	if (in_array($type, array('INSTALL', 'REOCCUPY', 'CHAMBER_INSTALLED', 'RECALCULATE'), true) || $completes) {
		$rule = ehms_rule_resolve(ehms_hive_rule_context($hive['id']), $type === 'RECALCULATE' ? $today : $on);
		$pin = (int)$rule['id']; $rules[$pin] = $rule;
	}
	if ($type === 'REOCCUPY') {
		$ap = hone("select id,capacity from apiary where id=?", array((int)$hive['apiaryid']));
		if (!ehms_apiary_has_room($ap['id'], $ap['capacity'], $hive['id'])) { throw new ApiError(422, 'apiary_full', 'The apiary has reached its capacity.'); }
	}
	list($p2, $info) = ehms_lc_apply($p, array('uuid' => $uuid, 'type' => $type, 'occurred_on' => $on, 'payload' => $payload, 'rule_id' => $pin), $rules, $today);
	$evidence = isset($in['evidence_note']) ? mb_substr(trim((string)$in['evidence_note']), 0, 255) : null;
	$cyc = $type === 'HARVEST' ? $p : $p2;
	$r = hq("insert into hive_event (uuid,hive_id,colony_cycle_no,production_cycle_no,type,occurred_on,projected_on,recorded_at,actor_client_id,payload,reason,evidence_note,rule_id,request_hash)
		values (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
		array($uuid, (int)$hive['id'], $cyc['colony_cycle_no'], $cyc['production_cycle_no'], $type, $on, $info['projected_on'], ehms_utc_now(), $actor ? (int)$actor['id'] : null,
			json_encode($payload), $reason, $evidence === '' ? null : $evidence, $pin, $hash));
	ehms_lc_save_projection($hive['id'], $p2, $rules);
	ehms_audit($actor, 'lifecycle.event', 'hive', $hive['uuid'], array('event' => $uuid, 'type' => $type, 'occurred_on' => $on), $ip);
	return array(ehms_lc_decode(hone("select * from hive_event where id=?", array((int)$r[1]))), false);
}

/* Public wrapper: authorises through the hive scope and runs in its own transaction. */
function ehms_lc_record($actor, $hiveUuid, $in, $ip)
{
	$hive = ehms_hive_get($actor, $hiveUuid);
	$db = honey_db();
	$db->begin_transaction();
	try {
		list($row, $replayed) = ehms_lc_append_in_tx($actor, $hive['id'], $in, $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array($row, $replayed);
}

/* Corrections append a CORRECTION row; the original stays. The corrected history is replayed first and must stay valid. */
function ehms_lc_correct($actor, $hiveUuid, $eventUuid, $in, $ip)
{
	$hive = ehms_hive_get($actor, $hiveUuid);
	$db = honey_db();
	$db->begin_transaction();
	try { $res = ehms_lc_correct_in_tx($actor, $hive, $eventUuid, $in, $ip); $db->commit(); }
	catch (Throwable $e) { $db->rollback(); throw $e; }
	return $res;
}

/* Runs inside the caller's transaction (harvest reversal reuses it). */
function ehms_lc_correct_in_tx($actor, $hive, $eventUuid, $in, $ip)
{
	{
		hone("select id from beehive where id=? for update", array((int)$hive['id']));
		$rows = ehms_lc_rows($hive['id']);
		$orig = null;
		foreach ($rows as $r) { if ($r['uuid'] === strtolower((string)$eventUuid) && $r['type'] !== 'CORRECTION') { $orig = $r; } }
		if (!$orig) { throw new ApiError(404, 'not_found', 'Event not found.'); }
		$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
		if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { ehms_lc_fail('validation_failed', 'Give a reason for the correction (5-255 characters).', 'reason'); }
		$today = ehms_today_nairobi();
		$void = !empty($in['void']);
		$on = isset($in['occurred_on']) && $in['occurred_on'] !== '' ? $in['occurred_on'] : $orig['occurred_on'];
		if (!ehms_lc_valid_date($on)) { ehms_lc_fail('validation_failed', 'Enter a valid date (YYYY-MM-DD).', 'occurred_on'); }
		$data = null;
		if (!$void && isset($in['payload'])) { $data = ehms_lc_validate_payload($orig['type'], $in['payload'], $on, $today); }
		$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower($in['uuid']) : ehms_new_uuid();
		if (!ehms_is_uuid($uuid)) { ehms_lc_fail('validation_failed', 'Must be a valid UUID.', 'uuid'); }
		$cpayload = array('void' => $void, 'data' => $data);
		$hash = ehms_lc_event_hash($hive['id'], 'CORRECTION', $on, array('t' => $orig['uuid'], 'c' => $cpayload, 'r' => $reason));
		$dup = hone("select * from hive_event where uuid=?", array($uuid));
		if ($dup) {
			if ((int)$dup['hive_id'] === (int)$hive['id'] && $dup['request_hash'] === $hash) { return array(ehms_lc_decode($dup), true); }
			throw new ApiError(409, 'uuid_conflict', 'An event with this UUID already exists with different content.');
		}
		if ($data !== null && $orig['type'] === 'HARVEST' && !empty($data['maturity_exception_reason']) && !ehms_can_role($actor['role'], 'lifecycle', 'maturity_exception')) {
			throw new ApiError(403, 'forbidden', 'You are not allowed to authorise a maturity exception.');
		}
		$sim = $rows;
		$sim[] = array('id' => PHP_INT_MAX, 'uuid' => $uuid, 'type' => 'CORRECTION', 'occurred_on' => $on, 'payload' => $cpayload, 'corrects_event_id' => $orig['id'], 'rule_id' => null);
		$rules = ehms_lc_rule_rows();
		try { $p = ehms_lc_replay(ehms_lc_effective($sim), $rules, $today); }
		catch (ApiError $e) { throw new ApiError(422, 'correction_invalid', 'This correction would make the hive history inconsistent: ' . $e->getMessage(), $e->details); }
		$r = hq("insert into hive_event (uuid,hive_id,colony_cycle_no,production_cycle_no,type,occurred_on,recorded_at,actor_client_id,payload,reason,corrects_event_id,request_hash)
			values (?,?,?,?,'CORRECTION',?,?,?,?,?,?,?)",
			array($uuid, (int)$hive['id'], $p['colony_cycle_no'], $p['production_cycle_no'], $on, ehms_utc_now(), (int)$actor['id'], json_encode($cpayload), $reason, (int)$orig['id'], $hash));
		ehms_lc_save_projection($hive['id'], $p, $rules);
		ehms_audit($actor, 'lifecycle.correct', 'hive', $hive['uuid'], array('event' => $orig['uuid'], 'correction' => $uuid, 'void' => $void, 'reason' => $reason), $ip);
	}
	return array(ehms_lc_decode(hone("select * from hive_event where id=?", array((int)$r[1]))), false);
}

function ehms_lc_event_view($r, $corrByTarget)
{
	$v = array('uuid' => $r['uuid'], 'type' => $r['type'], 'occurred_on' => $r['occurred_on'], 'projected_on' => $r['projected_on'], 'recorded_at' => $r['recorded_at'],
		'actor_id' => $r['actor_client_id'] === null ? null : (int)$r['actor_client_id'], 'payload' => $r['payload'], 'reason' => $r['reason'], 'evidence_note' => $r['evidence_note'],
		'colony_cycle_no' => (int)$r['colony_cycle_no'], 'production_cycle_no' => (int)$r['production_cycle_no']);
	if ($r['type'] === 'CORRECTION') { $v['corrects'] = $corrByTarget[(int)$r['corrects_event_id']]; }
	return $v;
}

function ehms_lc_timeline($actor, $hiveUuid)
{
	$hive = ehms_hive_get($actor, $hiveUuid);
	$rows = ehms_lc_rows($hive['id']);
	$today = ehms_today_nairobi();
	$rules = ehms_lc_rule_rows();
	$p = ehms_lc_replay(ehms_lc_effective($rows), $rules, $today);
	$uuidById = array(); $latest = array();
	foreach ($rows as $r) { $uuidById[(int)$r['id']] = $r['uuid']; if ($r['type'] === 'CORRECTION') { $latest[(int)$r['corrects_event_id']] = $r; } }
	$events = array();
	foreach ($rows as $r) {
		$v = ehms_lc_event_view($r, $uuidById);
		if ($r['type'] !== 'CORRECTION' && isset($latest[(int)$r['id']])) {
			$c = $latest[(int)$r['id']];
			$v['superseded_by'] = $c['uuid']; $v['voided'] = !empty($c['payload']['void']);
			$v['effective_occurred_on'] = $c['occurred_on'];
		}
		$events[] = $v;
	}
	return array('hive' => array('uuid' => $hive['uuid'], 'number' => $hive['no']), 'projection' => ehms_lc_projection_view($p, $rules, $today), 'events' => $events);
}
