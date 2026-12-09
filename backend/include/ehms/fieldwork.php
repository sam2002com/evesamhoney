<?php
/* Phase 5: inspections (FR-06), harvest with batch and stock receipt (FR-12) and record images. */

const EHMS_INSPECTION_KINDS = array('scheduled', 'ad_hoc', 'maintenance');
const EHMS_QUEEN_OBS = array('seen', 'eggs_seen', 'not_seen', 'queenless_suspected');
const EHMS_MATURITY = array('not_ready', 'approaching', 'ready');

function ehms_fw_hash($t, $data) { return hash('sha256', json_encode(ehms_canonical(array('t' => $t, 'd' => $data)))); }

function ehms_fw_err($err) { if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); } }

function ehms_fw_text($in, $k, $max, &$err, $required = false)
{
	$v = isset($in[$k]) ? trim((string)$in[$k]) : '';
	if ($required && $v === '') { $err[$k] = 'Required.'; return null; }
	if (mb_strlen($v) > $max) { $err[$k] = "At most $max characters."; return null; }
	return $v === '' ? null : $v;
}

/* GPS: either a captured fix (accuracy given) or a manual entry with a reason. Kenya bounds only. */
function ehms_fw_gps($in, &$err)
{
	$lat = isset($in['latitude']) && $in['latitude'] !== '' ? $in['latitude'] : null;
	$lng = isset($in['longitude']) && $in['longitude'] !== '' ? $in['longitude'] : null;
	if ($lat === null && $lng === null) { return array(null, null, null, null, null); }
	if (!is_numeric($lat) || !is_numeric($lng) || $lat < -5.0 || $lat > 5.5 || $lng < 33.5 || $lng > 42.0) { $err['latitude'] = 'Location must be a point inside Kenya.'; return array(null, null, null, null, null); }
	$acc = isset($in['gps_accuracy_m']) && $in['gps_accuracy_m'] !== '' ? $in['gps_accuracy_m'] : null;
	if ($acc !== null) {
		if (!is_numeric($acc) || $acc < 0 || $acc > 100000) { $err['gps_accuracy_m'] = 'Accuracy must be a non-negative number of metres.'; return array(null, null, null, null, null); }
		$at = isset($in['gps_captured_at']) ? $in['gps_captured_at'] : null;
		$ts = $at ? strtotime($at) : false;
		if ($ts === false) { $err['gps_captured_at'] = 'A captured location needs the capture time.'; return array(null, null, null, null, null); }
		return array(round((float)$lat, 6), round((float)$lng, 6), round((float)$acc, 2), gmdate('Y-m-d H:i:s', $ts), null);
	}
	$reason = ehms_fw_text($in, 'gps_manual_reason', 255, $err);
	if ($reason === null || mb_strlen($reason) < 3) { $err['gps_manual_reason'] = 'A manually entered location needs a reason.'; return array(null, null, null, null, null); }
	return array(round((float)$lat, 6), round((float)$lng, 6), null, null, $reason);
}

/* ---- inspections ---- */

const EHMS_INSPECTION_FROM = " from inspection i join beehive h on h.id=i.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid";

function ehms_inspection_view($r)
{
	return array('uuid' => $r['uuid'], 'hive' => array('uuid' => $r['hive_uuid'], 'number' => $r['hive_no']), 'inspected_on' => $r['inspected_on'], 'kind' => $r['kind'],
		'colony_condition' => $r['colony_condition'], 'queen_observation' => $r['queen_observation'], 'comb_condition' => $r['comb_condition'], 'honey_maturity' => $r['honey_maturity'],
		'pests_disease' => $r['pests_disease'], 'water_forage' => $r['water_forage'], 'hive_condition' => $r['hive_condition'], 'action_taken' => $r['action_taken'],
		'next_inspection_on' => $r['next_inspection_on'], 'notes' => $r['notes'],
		'gps' => $r['gps_lat'] === null ? null : array('latitude' => (float)$r['gps_lat'], 'longitude' => (float)$r['gps_lng'], 'accuracy_m' => $r['gps_accuracy_m'] === null ? null : (float)$r['gps_accuracy_m'],
			'captured_at' => $r['gps_captured_at'], 'manual_reason' => $r['gps_manual_reason']),
		'lifecycle_event_uuid' => $r['event_uuid'], 'recorded_at' => $r['created_at'],
		'image_count' => (int)hone("select count(*) c from record_image where owner_type='inspection' and owner_id=?", array((int)$r['id']))['c']);
}

function ehms_inspection_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Inspection not found.'); }
	list($scope, $p) = ehms_hive_scope($actor);
	$row = hone("select i.*,h.uuid hive_uuid,h.no hive_no" . EHMS_INSPECTION_FROM . " where i.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Inspection not found.'); }
	return $row;
}

function ehms_inspection_list($actor, $q, $page, $perPage)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1 $scope";
	foreach (array('hive_uuid' => 'h.uuid', 'apiary_uuid' => 'a.uuid', 'farm_uuid' => 'fm.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
	if (!empty($q['from']) && ehms_lc_valid_date($q['from'])) { $w .= " and i.inspected_on>=?"; $p[] = $q['from']; }
	if (!empty($q['to']) && ehms_lc_valid_date($q['to'])) { $w .= " and i.inspected_on<=?"; $p[] = $q['to']; }
	$total = (int)hone("select count(*) c" . EHMS_INSPECTION_FROM . $w, $p)['c'];
	$rows = hq("select i.*,h.uuid hive_uuid,h.no hive_no" . EHMS_INSPECTION_FROM . $w . " order by i.inspected_on desc, i.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_inspection_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* Creates an inspection (and the linked lifecycle assessment while the hive is active) in one transaction. Returns array(view, replayed). */
function ehms_inspection_create($actor, $hiveUuid, $in, $ip)
{
	$hive = ehms_hive_get($actor, $hiveUuid);
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['inspected_on']) && $in['inspected_on'] !== '' ? $in['inspected_on'] : $today;
	if (!ehms_lc_valid_date($on)) { $err['inspected_on'] = 'Enter a valid date (YYYY-MM-DD).'; }
	elseif ($on > $today) { $err['inspected_on'] = 'The inspection date cannot be in the future.'; }
	$kind = isset($in['kind']) ? $in['kind'] : 'scheduled';
	if (!in_array($kind, EHMS_INSPECTION_KINDS, true)) { $err['kind'] = 'Use scheduled, ad_hoc or maintenance.'; }
	$cond = isset($in['colony_condition']) ? $in['colony_condition'] : '';
	if (!in_array($cond, EHMS_LC_CONDITIONS, true)) { $err['colony_condition'] = 'Choose the observed colony condition.'; }
	$queen = isset($in['queen_observation']) && $in['queen_observation'] !== '' ? $in['queen_observation'] : null;
	if ($queen !== null && !in_array($queen, EHMS_QUEEN_OBS, true)) { $err['queen_observation'] = 'Unknown queen observation.'; }
	$comb = isset($in['comb_condition']) && $in['comb_condition'] !== '' ? $in['comb_condition'] : null;
	if ($comb !== null && !isset(EHMS_LC_COMB[$comb])) { $err['comb_condition'] = 'Comb condition must be intact, partial or removed.'; }
	$mat = isset($in['honey_maturity']) && $in['honey_maturity'] !== '' ? $in['honey_maturity'] : null;
	if ($mat !== null && !in_array($mat, EHMS_MATURITY, true)) { $err['honey_maturity'] = 'Use not_ready, approaching or ready.'; }
	$pests = ehms_fw_text($in, 'pests_disease', 255, $err); $water = ehms_fw_text($in, 'water_forage', 255, $err);
	$hc = ehms_fw_text($in, 'hive_condition', 255, $err); $action = ehms_fw_text($in, 'action_taken', 255, $err); $notes = ehms_fw_text($in, 'notes', 500, $err);
	$next = isset($in['next_inspection_on']) && $in['next_inspection_on'] !== '' ? $in['next_inspection_on'] : null;
	if ($next !== null && (!ehms_lc_valid_date($next) || (isset($on) && $next <= $on))) { $err['next_inspection_on'] = 'Must be a valid date after the inspection.'; }
	list($lat, $lng, $acc, $capAt, $manual) = ehms_fw_gps($in, $err);
	ehms_fw_err($err);
	$data = array('hive' => $hive['uuid'], 'on' => $on, 'kind' => $kind, 'cond' => $cond, 'queen' => $queen, 'comb' => $comb, 'mat' => $mat, 'pests' => $pests, 'water' => $water, 'hc' => $hc,
		'action' => $action, 'next' => $next, 'notes' => $notes, 'gps' => array($lat, $lng, $acc, $capAt, $manual));
	$hash = ehms_fw_hash('inspection', $data);
	$db = honey_db();
	$db->begin_transaction();
	try {
		hone("select id from beehive where id=? for update", array((int)$hive['id']));
		$dup = hone("select * from inspection where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash || (int)$dup['hive_id'] !== (int)$hive['id']) { throw new ApiError(409, 'uuid_conflict', 'An inspection with this UUID already exists with different content.'); }
			$db->commit();
			return array(ehms_inspection_view(hone("select i.*,h.uuid hive_uuid,h.no hive_no" . EHMS_INSPECTION_FROM . " where i.id=?", array((int)$dup['id']))), true);
		}
		$eventUuid = null;
		$state = hone("select state from hive_lifecycle where hive_id=?", array((int)$hive['id']));
		if ($state && in_array($state['state'], EHMS_LC_ACTIVE_STATES, true) && $kind !== 'maintenance') {
			$ev = array('uuid' => $uuid, 'type' => 'ASSESS', 'occurred_on' => $on, 'evidence_note' => 'inspection',
				'payload' => $mat === 'ready' ? array('outcome' => 'ready', 'colony_condition' => $cond, 'maturity_verified' => true) : array('outcome' => 'observed', 'colony_condition' => $cond));
			ehms_lc_append_in_tx($actor, $hive['id'], $ev, $ip);
			$eventUuid = $uuid;
		}
		$r = hq("insert into inspection (uuid,hive_id,inspector_id,inspected_on,kind,colony_condition,queen_observation,comb_condition,honey_maturity,pests_disease,water_forage,hive_condition,action_taken,
			next_inspection_on,notes,gps_lat,gps_lng,gps_accuracy_m,gps_captured_at,gps_manual_reason,event_uuid,request_hash,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$hive['id'], (int)$actor['id'], $on, $kind, $cond, $queen, $comb, $mat, $pests, $water, $hc, $action, $next, $notes, $lat, $lng, $acc, $capAt, $manual, $eventUuid, $hash, ehms_utc_now()));
		ehms_audit($actor, 'inspection.create', 'inspection', $uuid, array('hive' => $hive['uuid'], 'kind' => $kind, 'on' => $on), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_inspection_view(hone("select i.*,h.uuid hive_uuid,h.no hive_no" . EHMS_INSPECTION_FROM . " where i.id=?", array((int)$r[1]))), false);
}

/* ---- images for inspections and harvests ---- */

function ehms_record_owner($actor, $type, $uuid)
{
	return $type === 'inspection' ? ehms_inspection_get($actor, $uuid) : ehms_harvest_get($actor, $uuid);
}

function ehms_record_image_add($actor, $type, $ownerUuid, $in, $ip)
{
	$owner = ehms_record_owner($actor, $type, $ownerUuid);
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { ehms_fw_err(array('uuid' => 'Must be a valid UUID.')); }
	$dup = hone("select * from record_image where uuid=?", array($uuid));
	if ($dup) {
		if ($dup['owner_type'] !== $type || (int)$dup['owner_id'] !== (int)$owner['id']) { throw new ApiError(409, 'uuid_conflict', 'An image with this UUID already exists.'); }
		return array(array('uuid' => $uuid, 'bytes' => (int)$dup['bytes']), true);
	}
	if ((int)hone("select count(*) c from record_image where owner_type=? and owner_id=?", array($type, (int)$owner['id']))['c'] >= 10) { throw new ApiError(422, 'too_many_images', 'At most 10 photos per record.'); }
	list($clean, $mime, $ext) = ehms_image_prepare($in);
	$ref = ehms_image_write($type, $uuid, $clean, $ext, null);
	hq("insert into record_image (uuid,owner_type,owner_id,image,mime,bytes,sha256,uploaded_by,created_at) values (?,?,?,?,?,?,?,?,?)",
		array($uuid, $type, (int)$owner['id'], $ref, $mime, strlen($clean), hash('sha256', $clean), (int)$actor['id'], ehms_utc_now()));
	ehms_audit($actor, $type . '.image', $type, $owner['uuid'], array('image' => $uuid, 'bytes' => strlen($clean)), $ip);
	return array(array('uuid' => $uuid, 'bytes' => strlen($clean)), false);
}

function ehms_record_image_list($actor, $type, $ownerUuid)
{
	$o = ehms_record_owner($actor, $type, $ownerUuid);
	return hq("select uuid,mime,bytes,created_at from record_image where owner_type=? and owner_id=? order by id", array($type, (int)$o['id']));
}

function ehms_record_image_read($actor, $type, $ownerUuid, $imageUuid)
{
	$o = ehms_record_owner($actor, $type, $ownerUuid);
	$img = ehms_is_uuid($imageUuid) ? hone("select * from record_image where uuid=? and owner_type=? and owner_id=?", array(strtolower($imageUuid), $type, (int)$o['id'])) : null;
	if (!$img) { throw new ApiError(404, 'not_found', 'No image.'); }
	return ehms_image_read($type, $img['image'], $img['mime']);
}

/* ---- harvest, batch and stock receipt ---- */

const EHMS_HARVEST_FROM = " from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid";

function ehms_harvest_view($r)
{
	$moves = hq("select item,kind,qty_kg,created_at from stock_movement where harvest_id=? order by id", array((int)$r['id']));
	return array('uuid' => $r['uuid'], 'hive' => array('uuid' => $r['hive_uuid'], 'number' => $r['hive_no']), 'harvested_on' => $r['harvested_on'],
		'colony_cycle_no' => (int)$r['colony_cycle_no'], 'production_cycle_no' => (int)$r['production_cycle_no'],
		'honey_net_kg' => (float)$r['honey_net_kg'], 'wax_kg' => (float)$r['wax_kg'], 'gross_comb_kg' => $r['gross_comb_kg'] === null ? null : (float)$r['gross_comb_kg'],
		'method' => $r['method'], 'comb_condition' => $r['comb_condition'], 'cycle_completed' => (bool)$r['cycle_completed'],
		'moisture_pct' => $r['moisture_pct'] === null ? null : (float)$r['moisture_pct'], 'notes' => $r['notes'], 'batch_no' => $r['batch_no'], 'status' => $r['status'],
		'reversal_reason' => $r['reversal_reason'], 'reversed_at' => $r['reversed_at'], 'stock_movements' => array_map(function ($m) { $m['qty_kg'] = (float)$m['qty_kg']; return $m; }, $moves),
		'recorded_at' => $r['created_at'], 'image_count' => (int)hone("select count(*) c from record_image where owner_type='harvest' and owner_id=?", array((int)$r['id']))['c']);
}

function ehms_harvest_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Harvest not found.'); }
	list($scope, $p) = ehms_hive_scope($actor);
	$row = hone("select x.*,h.uuid hive_uuid,h.no hive_no" . EHMS_HARVEST_FROM . " where x.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Harvest not found.'); }
	return $row;
}

function ehms_harvest_list($actor, $q, $page, $perPage)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1 $scope";
	foreach (array('hive_uuid' => 'h.uuid', 'apiary_uuid' => 'a.uuid', 'farm_uuid' => 'fm.uuid', 'status' => 'x.status', 'batch_no' => 'x.batch_no') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = in_array($k, array('status', 'batch_no'), true) ? (string)$q[$k] : strtolower((string)$q[$k]); } }
	if (!empty($q['from']) && ehms_lc_valid_date($q['from'])) { $w .= " and x.harvested_on>=?"; $p[] = $q['from']; }
	if (!empty($q['to']) && ehms_lc_valid_date($q['to'])) { $w .= " and x.harvested_on<=?"; $p[] = $q['to']; }
	$total = (int)hone("select count(*) c" . EHMS_HARVEST_FROM . $w, $p)['c'];
	$rows = hq("select x.*,h.uuid hive_uuid,h.no hive_no" . EHMS_HARVEST_FROM . $w . " order by x.harvested_on desc, x.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_harvest_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* One transaction: lifecycle HARVEST event, harvest record, batch number and inventory receipt. The harvest uuid is also the event uuid,
   so a retry returns the first result and can never receive stock twice. Returns array(view, replayed). */
function ehms_harvest_create($actor, $hiveUuid, $in, $ip)
{
	$hive = ehms_hive_get($actor, $hiveUuid);
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['harvested_on']) && $in['harvested_on'] !== '' ? $in['harvested_on'] : $today;
	if (!ehms_lc_valid_date($on)) { $err['harvested_on'] = 'Enter a valid date (YYYY-MM-DD).'; }
	$honey = ehms_lc_decimal(isset($in['honey_kg']) ? $in['honey_kg'] : 0); $wax = ehms_lc_decimal(isset($in['wax_kg']) ? $in['wax_kg'] : 0);
	if ($honey === null) { $err['honey_kg'] = 'Honey net weight must be a non-negative number.'; }
	if ($wax === null) { $err['wax_kg'] = 'Wax weight must be a non-negative number.'; }
	if ($honey !== null && $wax !== null && $honey <= 0 && $wax <= 0) { $err['honey_kg'] = 'Record a positive honey or wax weight.'; }
	$gross = null;
	if (isset($in['gross_comb_kg']) && $in['gross_comb_kg'] !== '') {
		$gross = ehms_lc_decimal($in['gross_comb_kg']);
		if ($gross === null) { $err['gross_comb_kg'] = 'Gross comb weight must be a non-negative number.'; }
		elseif ($honey !== null && $gross < $honey) { $err['gross_comb_kg'] = 'Gross comb weight cannot be less than the honey net weight.'; }
	}
	$method = ehms_fw_text($in, 'method', 60, $err, true);
	$moist = null;
	if (isset($in['moisture_pct']) && $in['moisture_pct'] !== '') {
		if (!is_numeric($in['moisture_pct']) || $in['moisture_pct'] < 0 || $in['moisture_pct'] > 100) { $err['moisture_pct'] = 'Moisture must be between 0 and 100.'; } else { $moist = round((float)$in['moisture_pct'], 2); }
	}
	$notes = ehms_fw_text($in, 'notes', 500, $err);
	$completed = !isset($in['cycle_completed']) || (bool)$in['cycle_completed'];
	$comb = isset($in['comb_condition']) && $in['comb_condition'] !== '' ? $in['comb_condition'] : null;
	ehms_fw_err($err);
	$payload = array('honey_kg' => $honey, 'wax_kg' => $wax, 'method' => $method, 'cycle_completed' => $completed, 'comb_condition' => $comb);
	if (!empty($in['maturity_exception_reason'])) { $payload['maturity_exception_reason'] = $in['maturity_exception_reason']; }
	$hash = ehms_fw_hash('harvest', array('hive' => $hive['uuid'], 'on' => $on, 'p' => $payload, 'g' => $gross, 'm' => $moist, 'n' => $notes));
	$db = honey_db();
	$db->begin_transaction();
	try {
		hone("select id from beehive where id=? for update", array((int)$hive['id']));
		$dup = hone("select id,hive_id,request_hash from harvest where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash || (int)$dup['hive_id'] !== (int)$hive['id']) { throw new ApiError(409, 'uuid_conflict', 'A harvest with this UUID already exists with different content.'); }
			$db->commit();
			return array(ehms_harvest_view(hone("select x.*,h.uuid hive_uuid,h.no hive_no" . EHMS_HARVEST_FROM . " where x.id=?", array((int)$dup['id']))), true);
		}
		list($ev, ) = ehms_lc_append_in_tx($actor, $hive['id'], array('uuid' => $uuid, 'type' => 'HARVEST', 'occurred_on' => $on, 'payload' => $payload), $ip);
		$r = hq("insert into harvest (uuid,hive_id,colony_cycle_no,production_cycle_no,harvested_on,honey_net_kg,wax_kg,gross_comb_kg,method,comb_condition,cycle_completed,moisture_pct,notes,officer_id,request_hash,created_at)
			values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$hive['id'], (int)$ev['colony_cycle_no'], (int)$ev['production_cycle_no'], $on, $honey, $wax, $gross, $method, $comb, $completed ? 1 : 0, $moist, $notes, (int)$actor['id'], $hash, ehms_utc_now()));
		$id = (int)$r[1];
		$batch = sprintf('B%s-%06d', substr($on, 0, 4), $id);
		hq("update harvest set batch_no=? where id=?", array($batch, $id));
		foreach (array('raw_honey' => $honey, 'raw_wax' => $wax) as $item => $qty) {
			if ($qty > 0) { hq("insert into stock_movement (uuid,harvest_id,item,kind,batch_no,qty_kg,actor_client_id,created_at) values (?,?,?,'receipt',?,?,?,?)", array(ehms_new_uuid(), $id, $item, $batch, $qty, (int)$actor['id'], ehms_utc_now())); }
		}
		ehms_audit($actor, 'harvest.create', 'harvest', $uuid, array('hive' => $hive['uuid'], 'batch' => $batch, 'honey_kg' => $honey, 'wax_kg' => $wax), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_harvest_view(hone("select x.*,h.uuid hive_uuid,h.no hive_no" . EHMS_HARVEST_FROM . " where x.id=?", array($id))), false);
}

/* Audited compensating transaction: negative stock movements, a void correction of the HARVEST event, and the record marked reversed. */
function ehms_harvest_reverse($actor, $uuid, $in, $ip)
{
	$h = ehms_harvest_get($actor, $uuid);
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { ehms_fw_err(array('reason' => 'Give a reason (5-255 characters).')); }
	$db = honey_db();
	$db->begin_transaction();
	try {
		$hive = hone("select id,uuid from beehive where id=? for update", array((int)$h['hive_id']));
		$cur = hone("select status from harvest where id=? for update", array((int)$h['id']));
		if ($cur['status'] === 'reversed') { throw new ApiError(409, 'already_reversed', 'This harvest has already been reversed.'); }
		ehms_lc_correct_in_tx($actor, $hive, $h['uuid'], array('void' => true, 'reason' => $reason), $ip);
		foreach (hq("select item,qty_kg,batch_no from stock_movement where harvest_id=? and kind='receipt'", array((int)$h['id'])) as $m) {
			hq("insert into stock_movement (uuid,harvest_id,item,kind,batch_no,qty_kg,actor_client_id,created_at) values (?,?,?,'reversal',?,?,?,?)", array(ehms_new_uuid(), (int)$h['id'], $m['item'], $m['batch_no'], -(float)$m['qty_kg'], (int)$actor['id'], ehms_utc_now()));
		}
		hq("update harvest set status='reversed', reversed_at=?, reversed_by=?, reversal_reason=? where id=?", array(ehms_utc_now(), (int)$actor['id'], $reason, (int)$h['id']));
		ehms_audit($actor, 'harvest.reverse', 'harvest', $h['uuid'], array('reason' => $reason, 'batch' => $h['batch_no']), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_harvest_view(ehms_harvest_get($actor, $uuid));
}

/* Stock on hand from the ledger (receipts net of reversals), by item and by batch. Scoped to the caller's hives. */
function ehms_stock_summary($actor)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$from = " from stock_movement m join harvest x on x.id=m.harvest_id join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid where 1=1 $scope";
	$items = hq("select m.item, round(sum(m.qty_kg),2) qty_kg" . $from . " group by m.item order by m.item", $p);
	$batches = hq("select m.batch_no, m.item, round(sum(m.qty_kg),2) qty_kg, max(x.uuid) harvest_uuid, max(x.harvested_on) harvested_on, max(x.status) status" . $from . " group by m.batch_no, m.item having qty_kg<>0 or max(x.status)='reversed' order by m.batch_no desc limit 200", $p);
	$conv = function ($r) { $r['qty_kg'] = (float)$r['qty_kg']; return $r; };
	return array('items' => array_map($conv, $items), 'batches' => array_map($conv, $batches),
		'note' => 'Raw harvest stock received from own hives. Quality release, processing and packaging stock arrive in later phases.');
}
