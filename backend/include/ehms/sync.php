<?php
/* Phase 5: offline outbox ingestion (FR-22, AC-04). Every operation is validated by the same services as the online API; nothing is overwritten.
   Outcomes: applied | replayed | conflict (valid request, incompatible server history) | rejected (invalid, forbidden or out of scope) | blocked (dependency not yet applied). */

const EHMS_SYNC_MAX_OPS = 100;
const EHMS_SYNC_CONFLICT_CODES = array('invalid_transition', 'invalid_chronology', 'maturity_not_confirmed', 'apiary_full', 'correction_invalid', 'uuid_conflict', 'already_reversed', 'colony_condition_not_acceptable', 'maturity_not_verified');

function ehms_sync_apply($actor, $type, $d, $ip)
{
	$hive = isset($d['hive_uuid']) ? (string)$d['hive_uuid'] : '';
	switch ($type) {
		case 'event':
			ehms_require($actor, 'lifecycle', 'record', $ip);
			if (isset($d['type']) && $d['type'] === 'RECALCULATE') { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('type' => 'Not available offline.')); }
			list($row, $rep) = ehms_lc_record($actor, $hive, $d, $ip);
			return array($rep, array('event_uuid' => $row['uuid']));
		case 'inspection':
			ehms_require($actor, 'inspection', 'create', $ip);
			list($v, $rep) = ehms_inspection_create($actor, $hive, $d, $ip);
			return array($rep, array('inspection_uuid' => $v['uuid']));
		case 'harvest':
			ehms_require($actor, 'harvest', 'create', $ip);
			list($v, $rep) = ehms_harvest_create($actor, $hive, $d, $ip);
			return array($rep, array('harvest_uuid' => $v['uuid'], 'batch_no' => $v['batch_no']));
		case 'inspection_image': case 'harvest_image':
			$kind = $type === 'inspection_image' ? 'inspection' : 'harvest';
			ehms_require($actor, $kind, 'create', $ip);
			list($v, $rep) = ehms_record_image_add($actor, $kind, isset($d['owner_uuid']) ? (string)$d['owner_uuid'] : '', $d, $ip);
			return array($rep, array('image_uuid' => $v['uuid']));
	}
	throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('type' => 'Unknown operation type.'));
}

function ehms_sync_push($actor, $body, $ip)
{
	$ops = is_array($body) && isset($body['ops']) && is_array($body['ops']) ? array_values($body['ops']) : null;
	if ($ops === null || !$ops) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('ops' => 'Send a non-empty list of operations.')); }
	if (count($ops) > EHMS_SYNC_MAX_OPS) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('ops' => 'At most ' . EHMS_SYNC_MAX_OPS . ' operations per request.')); }
	$cid = (int)$actor['id'];
	$results = array();
	foreach ($ops as $op) {
		$opUuid = is_array($op) && isset($op['op_uuid']) ? strtolower((string)$op['op_uuid']) : '';
		$type = is_array($op) && isset($op['type']) ? (string)$op['type'] : '';
		$data = is_array($op) && isset($op['data']) && is_array($op['data']) ? $op['data'] : null;
		if (!ehms_is_uuid($opUuid) || $data === null) { $results[] = array('op_uuid' => $opUuid, 'status' => 'rejected', 'code' => 'validation_failed', 'message' => 'Each operation needs op_uuid, type and data.'); continue; }
		$hash = ehms_fw_hash('sync:' . $type, array($data, isset($op['depends_on']) ? $op['depends_on'] : null));
		$prior = hone("select request_hash,status,response from sync_op where client_id=? and op_uuid=?", array($cid, $opUuid));
		if ($prior) {
			if ($prior['request_hash'] !== $hash) { $results[] = array('op_uuid' => $opUuid, 'status' => 'conflict', 'code' => 'uuid_conflict', 'message' => 'This operation id was already used with different content.'); continue; }
			$r = json_decode($prior['response'], true); $r['op_uuid'] = $opUuid; $r['status'] = $prior['status'] === 'applied' ? 'replayed' : $prior['status']; $results[] = $r; continue;
		}
		$dep = isset($op['depends_on']) && $op['depends_on'] !== '' ? strtolower((string)$op['depends_on']) : null;
		if ($dep !== null) {
			$d = hone("select status from sync_op where client_id=? and op_uuid=?", array($cid, $dep));
			if (!$d) { $results[] = array('op_uuid' => $opUuid, 'status' => 'blocked', 'code' => 'dependency_pending', 'message' => 'Waiting for the operation it depends on.'); continue; }
			if (!in_array($d['status'], array('applied', 'replayed'), true)) {
				$res = array('status' => 'rejected', 'code' => 'dependency_failed', 'message' => 'The operation it depends on did not succeed.');
				hq("insert into sync_op (client_id,op_uuid,op_type,request_hash,status,http_status,response,created_at) values (?,?,?,?,?,?,?,?)", array($cid, $opUuid, $type, $hash, 'rejected', 409, json_encode($res), ehms_utc_now()));
				$results[] = array_merge(array('op_uuid' => $opUuid), $res); continue;
			}
		}
		try {
			list($rep, $out) = ehms_sync_apply($actor, $type, $data, $ip);
			$res = array('status' => $rep ? 'replayed' : 'applied', 'data' => $out);
			hq("insert into sync_op (client_id,op_uuid,op_type,request_hash,status,http_status,response,created_at) values (?,?,?,?,?,?,?,?)", array($cid, $opUuid, $type, $hash, 'applied', 201, json_encode($res), ehms_utc_now()));
		} catch (ApiError $e) {
			$st = $e->status === 409 || in_array($e->codeName, EHMS_SYNC_CONFLICT_CODES, true) ? 'conflict' : 'rejected';
			$res = array('status' => $st, 'code' => $e->codeName, 'message' => $e->getMessage(), 'details' => $e->details, 'http_status' => $e->status);
			hq("insert into sync_op (client_id,op_uuid,op_type,request_hash,status,http_status,response,created_at) values (?,?,?,?,?,?,?,?)", array($cid, $opUuid, $type, $hash, $st, $e->status, json_encode($res), ehms_utc_now()));
		} catch (Throwable $e) {
			$res = array('status' => 'error', 'code' => 'server_error', 'message' => 'Temporary server error; retry with the same operation id.');   // not stored: safe to retry
		}
		$results[] = array_merge(array('op_uuid' => $opUuid), $res);
	}
	return array('results' => $results, 'server_time' => ehms_utc_now());
}

/* Assigned data only, for the offline cache. Paginated; the caller pages until meta.total is reached. */
function ehms_sync_bootstrap($actor, $page, $perPage)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$from = " from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id where h.status in ('active','abandoned') $scope";
	$total = (int)hone("select count(*) c" . $from, $p)['c'];
	$rows = hq("select h.uuid,h.no,h.status,h.qr_token,a.uuid apiary_uuid,a.name apiary_name,fm.uuid farm_uuid,fm.name farm_name,f.uuid farmer_uuid,f.name farmer_name,
		l.state,l.next_task_code,l.next_due_on,l.expected_harvest_on,l.maturity_confirmed" . $from . " order by h.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	$hives = array_map(function ($r) {
		return array('uuid' => $r['uuid'], 'number' => $r['no'], 'status' => $r['status'], 'qr' => 'evesam:hive:' . $r['qr_token'], 'apiary' => array('uuid' => $r['apiary_uuid'], 'name' => $r['apiary_name']),
			'farm' => array('uuid' => $r['farm_uuid'], 'name' => $r['farm_name']), 'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name']),
			'state' => $r['state'], 'next_task' => $r['next_task_code'], 'next_due_on' => $r['next_due_on'], 'expected_harvest_on' => $r['expected_harvest_on'], 'maturity_confirmed' => (bool)$r['maturity_confirmed']);
	}, $rows);
	return array($hives, array('page' => $page, 'per_page' => $perPage, 'total' => $total, 'server_time' => ehms_utc_now()));
}
