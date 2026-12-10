<?php
/* Hive service (FR-05): master data, QR identifier, capacity, geofence, relocation history, image.
   Lifecycle stage columns are untouched here; the Phase 4 event ledger will own them. */

const EHMS_HIVE_SELECT = "select h.id,h.uuid,h.no,h.status,h.type_id,t.name type_name,h.date_installed,h.first_arrival_on,h.date_bees_settled,
	h.queen_excluder_on,h.honey_chamber_on,h.gps_lat,h.gps_lng,h.gps_accuracy_m,h.geofence_override_reason,h.qr_token,h.image,h.image_mime,
	h.image_uploaded_at,h.created,a.id apiary_id,a.uuid apiary_uuid,a.name apiary_name,a.polygon,a.capacity,fm.uuid farm_uuid,fm.name farm_name,
	f.uuid farmer_uuid,f.name farmer_name
	from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid
	left join hive_type t on t.id=h.type_id";

function ehms_hive_view($r)
{
	$n = function ($v) { return $v === null ? null : (float)$v; };
	return array('uuid' => $r['uuid'], 'number' => $r['no'], 'status' => $r['status'],
		'type' => $r['type_id'] === null ? null : array('id' => (int)$r['type_id'], 'name' => $r['type_name']),
		'apiary' => array('uuid' => $r['apiary_uuid'], 'name' => $r['apiary_name']), 'farm' => array('uuid' => $r['farm_uuid'], 'name' => $r['farm_name']),
		'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name']),
		'installed_on' => $r['date_installed'], 'first_arrival_on' => $r['first_arrival_on'], 'settled_on' => $r['date_bees_settled'],
		'queen_excluder_on' => $r['queen_excluder_on'], 'honey_chamber_on' => $r['honey_chamber_on'],
		'latitude' => $n($r['gps_lat']), 'longitude' => $n($r['gps_lng']), 'gps_accuracy_m' => $n($r['gps_accuracy_m']),
		'geofence_override_reason' => $r['geofence_override_reason'], 'qr' => 'evesam:hive:' . $r['qr_token'],
		'has_image' => !empty($r['image']), 'image_uploaded_at' => $r['image_uploaded_at'], 'created' => $r['created']);
}

/* Alias h. Follows the apiary scope. */
function ehms_hive_scope($actor)
{
	list($s, $p) = ehms_apiary_scope($actor);
	if ($s === '') { return array('', array()); }
	return array(" and h.apiaryid in (select a.id from apiary a where 1=1 $s)", $p);
}

function ehms_hive_list($actor, $page, $perPage, $q, $status, $apiaryUuid, $typeId)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$q = trim((string)$q);
	if ($q !== '') {
		$like = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), $q) . '%';
		$scope .= " and (h.no like ? or a.name like ? or fm.name like ? or f.name like ?)";
		$p = array_merge($p, array($like, $like, $like, $like));
	}
	if (in_array($status, array('active', 'inactive', 'abandoned', 'retired'), true)) { $scope .= " and h.status=?"; $p[] = $status; }
	if ($apiaryUuid !== null && $apiaryUuid !== '') { $scope .= " and a.uuid=?"; $p[] = strtolower((string)$apiaryUuid); }
	if (is_numeric($typeId)) { $scope .= " and h.type_id=?"; $p[] = (int)$typeId; }
	$from = " from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid where 1=1 $scope";
	$total = (int)hone("select count(*) c" . $from, $p)['c'];
	$rows = hq(EHMS_HIVE_SELECT . " where 1=1 $scope order by h.no, h.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_hive_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_hive_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Hive not found.'); }
	list($scope, $p) = ehms_hive_scope($actor);
	$row = hone(EHMS_HIVE_SELECT . " where h.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Hive not found.'); }
	return $row;
}

/* Scanning a QR resolves through the same scope rules, so an unauthorised scan is a plain 404. */
function ehms_hive_get_by_qr($actor, $token)
{
	if (!preg_match('/^[0-9a-f]{24}$/', (string)$token)) { throw new ApiError(404, 'not_found', 'Hive not found.'); }
	list($scope, $p) = ehms_hive_scope($actor);
	$row = hone(EHMS_HIVE_SELECT . " where h.qr_token=? $scope", array_merge(array($token), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Hive not found.'); }
	return $row;
}

function ehms_hive_detail($row)
{
	$v = ehms_hive_view($row);
	$v['relocation_count'] = (int)hone("select count(*) c from hive_relocation where hive_id=?", array((int)$row['id']))['c'];
	return $v;
}

function ehms_hive_types() { return hq("select id,code,name from hive_type where active=1 order by name"); }

/* Active hives in the apiary, optionally ignoring one (the hive being edited or moved). */
function ehms_apiary_has_room($apiaryId, $capacity, $ignoreHiveId = 0)
{
	if ($capacity === null) { return true; }
	return (int)hone("select count(*) c from beehive where apiaryid=? and status='active' and id<>?", array((int)$apiaryId, (int)$ignoreHiveId))['c'] < (int)$capacity;
}

function ehms_hive_validate($in, $actor, $polygonJson)
{
	$err = array(); $out = array();
	$tid = isset($in['type_id']) && $in['type_id'] !== '' ? $in['type_id'] : null;
	if ($tid === null) { $err['type_id'] = 'Select a hive type.'; }
	elseif (!is_numeric($tid) || !hone("select id from hive_type where id=? and active=1", array((int)$tid))) { $err['type_id'] = 'Select a valid hive type.'; }
	else { $out['type_id'] = (int)$tid; }

	$today = ehms_today_nairobi();
	$dates = array('installed_on' => true, 'first_arrival_on' => false, 'settled_on' => false, 'queen_excluder_on' => false, 'honey_chamber_on' => false);
	foreach ($dates as $k => $required) {
		$v = isset($in[$k]) && $in[$k] !== '' ? $in[$k] : null;
		if ($v === null) { if ($required) { $err[$k] = 'This date is required.'; } $out[$k] = null; continue; }
		if (!honey_valid_date($v) || $v > $today) { $err[$k] = 'Enter a valid date that is not in the future (YYYY-MM-DD).'; continue; }
		$out[$k] = $v;
	}
	/* Chronology: installed <= first arrival <= settled <= honey chamber; excluder not before installation. */
	$prev = null;
	foreach (array('installed_on', 'first_arrival_on', 'settled_on', 'honey_chamber_on') as $k) {
		if (!empty($out[$k]) && !isset($err[$k])) {
			if ($prev !== null && $out[$k] < $out[$prev]) { $err[$k] = 'Cannot be before the ' . str_replace('_', ' ', preg_replace('/_on$/', '', $prev)) . ' date.'; }
			$prev = $k;
		}
	}
	if (!empty($out['settled_on']) && empty($out['first_arrival_on'])) { $err['settled_on'] = 'Record the first bee arrival before settlement.'; }
	if (!empty($out['honey_chamber_on']) && empty($out['settled_on'])) { $err['honey_chamber_on'] = 'Record settlement before the honey chamber.'; }
	if (!empty($out['queen_excluder_on']) && empty($out['honey_chamber_on']) && !isset($err['queen_excluder_on'])) { $err['queen_excluder_on'] = 'The queen excluder is recorded with the honey chamber.'; }
	if (!empty($out['queen_excluder_on']) && !empty($out['installed_on']) && !isset($err['queen_excluder_on']) && $out['queen_excluder_on'] < $out['installed_on']) {
		$err['queen_excluder_on'] = 'Cannot be before the installation date.';
	}

	ehms_validate_gps($in, $out, $err);
	$acc = isset($in['gps_accuracy_m']) && $in['gps_accuracy_m'] !== '' ? $in['gps_accuracy_m'] : null;
	if ($acc !== null && (!is_numeric($acc) || $acc < 0 || $acc > 100000)) { $err['gps_accuracy_m'] = 'Accuracy must be a non-negative number of metres.'; }
	else { $out['gps_accuracy_m'] = $acc === null ? null : round((float)$acc, 2); }

	/* Hive point outside the apiary boundary: warn, then allow an authorised override with a reason. */
	$out['override'] = null; $out['outside'] = false;
	$reason = trim((string)(isset($in['override_reason']) ? $in['override_reason'] : ''));
	if (!isset($err['latitude']) && $out['lat'] !== null && $polygonJson) {
		if (!ehms_point_in_ring($out['lat'], $out['lng'], json_decode($polygonJson, true))) {
			if ($reason === '') { $err['latitude'] = 'The hive point is outside the apiary boundary. An authorised user may override with a reason.'; $out['outside'] = true; }
			elseif (!ehms_can_role($actor['role'], 'hive', 'override_geofence')) { throw new ApiError(403, 'forbidden', 'You are not allowed to override the geofence.'); }
			elseif (mb_strlen($reason) < 5) { $err['override_reason'] = 'Give a reason of at least 5 characters.'; }
			else { $out['override'] = mb_substr($reason, 0, 255); }
		}
	}
	return array($out, $err);
}

function ehms_hive_fail($v, $err)
{
	throw new ApiError(422, !empty($v['outside']) && count($err) === 1 ? 'outside_geofence' : 'validation_failed', 'Some fields are invalid.', $err);
}

function ehms_hive_create($actor, $in, $ip)
{
	$au = isset($in['apiary_uuid']) ? $in['apiary_uuid'] : '';
	$apiary = null;
	if (ehms_is_uuid($au)) { try { $apiary = ehms_apiary_get($actor, $au); } catch (ApiError $e) { $apiary = null; } }
	list($v, $err) = ehms_hive_validate($in, $actor, $apiary ? $apiary['polygon'] : null);
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? $in['uuid'] : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	if (!$apiary) { $err['apiary_uuid'] = 'Apiary not found.'; }
	elseif ($apiary['status'] !== 'active') { $err['apiary_uuid'] = 'Apiary is inactive.'; }
	if ($err) { ehms_hive_fail($v, $err); }
	$uuid = strtolower($uuid);
	if (hone("select id from beehive where uuid=?", array($uuid))) { throw new ApiError(409, 'uuid_conflict', 'A hive with this UUID already exists.'); }
	$db = honey_db();
	$db->begin_transaction();
	try {
		$lock = hone("select id,capacity from apiary where id=? for update", array((int)$apiary['id']));      // serialises capacity checks
		if (!ehms_apiary_has_room($lock['id'], $lock['capacity'])) { throw new ApiError(422, 'apiary_full', 'The apiary has reached its capacity.', array('apiary_uuid' => 'Apiary is at capacity.')); }
		$due = date('Y-m-d', strtotime($v['installed_on'] . ' +' . honey_stage_duration(1) . ' days'));
		$r = hq("insert into beehive (uuid,apiaryid,no,type_id,date_installed,first_arrival_on,date_bees_settled,queen_excluder_on,honey_chamber_on,gps_lat,gps_lng,gps_accuracy_m,
			geofence_override_reason,qr_token,stage_no,stage_started,stage_due,created_by) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,1,?,?,?)",
			array($uuid, (int)$apiary['id'], 'TMP' . bin2hex(random_bytes(6)), $v['type_id'], $v['installed_on'], $v['first_arrival_on'], $v['settled_on'], $v['queen_excluder_on'],
				$v['honey_chamber_on'], $v['lat'], $v['lng'], $v['gps_accuracy_m'], $v['override'], bin2hex(random_bytes(12)), $v['installed_on'], $due, (int)$actor['id']));
		$id = (int)$r[1];
		hq("update beehive set no=? where id=?", array(sprintf('H%06d', $id), $id));
		hq("insert into beehive_stage_log (beehiveid,stage_no,started) values (?,1,?)", array($id, $v['installed_on']));
		$chain = array(array('INSTALL', $v['installed_on'], array()));
		if ($v['first_arrival_on']) { $chain[] = array('ARRIVAL', $v['first_arrival_on'], array('bees_observed' => true)); }
		if ($v['settled_on']) { $chain[] = array('SETTLED', $v['settled_on'], array()); }
		if ($v['honey_chamber_on']) { $chain[] = array('CHAMBER_INSTALLED', $v['honey_chamber_on'], array('queen_excluder_on' => $v['queen_excluder_on'])); }
		foreach ($chain as $c) { ehms_lc_append_in_tx($actor, $id, array('type' => $c[0], 'occurred_on' => $c[1], 'payload' => $c[2]), $ip, true); }
		ehms_audit($actor, 'hive.create', 'hive', $uuid, array('apiary' => $apiary['uuid']), $ip);
		if ($v['override'] !== null) { ehms_audit($actor, 'hive.geofence_override', 'hive', $uuid, array('reason' => $v['override']), $ip); }
		$db->commit();
	} catch (Throwable $e) {
		$db->rollback();
		if ($e instanceof mysqli_sql_exception && (int)$e->getCode() === 1062) { throw new ApiError(409, 'uuid_conflict', 'A hive with this UUID already exists.'); }
		throw $e;
	}
	return ehms_hive_get($actor, $uuid);
}

/* The apiary and number never change here (use relocate). */
function ehms_hive_update($actor, $uuid, $in, $ip)
{
	$cur = ehms_hive_get($actor, $uuid);
	$locked = array();
	foreach (array('installed_on', 'first_arrival_on', 'settled_on', 'queen_excluder_on', 'honey_chamber_on') as $k) {
		if (array_key_exists($k, $in)) { $locked[$k] = 'Dates come from lifecycle events. Record a new event or correct an existing one.'; }
	}
	if ($locked) { throw new ApiError(422, 'use_lifecycle_events', 'Some fields are invalid.', $locked); }
	$base = array('type_id' => $cur['type_id'], 'installed_on' => $cur['date_installed'], 'first_arrival_on' => $cur['first_arrival_on'], 'settled_on' => $cur['date_bees_settled'],
		'queen_excluder_on' => $cur['queen_excluder_on'], 'honey_chamber_on' => $cur['honey_chamber_on'], 'latitude' => $cur['gps_lat'], 'longitude' => $cur['gps_lng'],
		'gps_accuracy_m' => $cur['gps_accuracy_m']);
	$allowed = array_intersect_key($in, $base + array('override_reason' => 1));
	list($v, $err) = ehms_hive_validate(array_merge($base, $allowed), $actor, $cur['polygon']);
	if ($err) { ehms_hive_fail($v, $err); }
	$gpsTouched = (bool)array_intersect(array('latitude', 'longitude'), array_keys($allowed));
	$reason = $v['override'] !== null ? $v['override'] : ($gpsTouched ? null : $cur['geofence_override_reason']);
	hq("update beehive set type_id=?,date_installed=?,first_arrival_on=?,date_bees_settled=?,queen_excluder_on=?,honey_chamber_on=?,gps_lat=?,gps_lng=?,gps_accuracy_m=?,geofence_override_reason=? where id=?",
		array($v['type_id'], $v['installed_on'], $v['first_arrival_on'], $v['settled_on'], $v['queen_excluder_on'], $v['honey_chamber_on'], $v['lat'], $v['lng'], $v['gps_accuracy_m'], $reason, (int)$cur['id']));
	ehms_audit($actor, 'hive.update', 'hive', $cur['uuid'], array('fields' => array_keys($allowed)), $ip);
	if ($v['override'] !== null) { ehms_audit($actor, 'hive.geofence_override', 'hive', $cur['uuid'], array('reason' => $v['override']), $ip); }
	return ehms_hive_get($actor, $cur['uuid']);
}

function ehms_hive_set_status($actor, $uuid, $status, $ip)
{
	$cur = ehms_hive_get($actor, $uuid);
	if ($cur['status'] === $status) { return $cur; }
	if ($cur['status'] !== 'active' && $cur['status'] !== 'inactive') { throw new ApiError(422, 'invalid_state', 'Abandoned or retired hives are changed through lifecycle events.'); }
	if ($status === 'active' && !ehms_apiary_has_room($cur['apiary_id'], $cur['capacity'], $cur['id'])) { throw new ApiError(422, 'apiary_full', 'The apiary has reached its capacity.'); }
	hq("update beehive set status=? where id=?", array($status, (int)$cur['id']));
	ehms_audit($actor, $status === 'inactive' ? 'hive.deactivate' : 'hive.reactivate', 'hive', $cur['uuid'], array(), $ip);
	return ehms_hive_get($actor, $cur['uuid']);
}

/* Change the QR identifier (lost or leaked label). The old code stops resolving immediately. */
function ehms_hive_regenerate_qr($actor, $uuid, $ip)
{
	$cur = ehms_hive_get($actor, $uuid);
	hq("update beehive set qr_token=? where id=?", array(bin2hex(random_bytes(12)), (int)$cur['id']));
	ehms_audit($actor, 'hive.qr_regenerate', 'hive', $cur['uuid'], array(), $ip);
	return ehms_hive_get($actor, $cur['uuid']);
}

function ehms_hive_relocate($actor, $uuid, $in, $ip)
{
	$cur = ehms_hive_get($actor, $uuid);
	$err = array();
	$au = isset($in['apiary_uuid']) ? $in['apiary_uuid'] : '';
	$dest = null;
	if (ehms_is_uuid($au)) { try { $dest = ehms_apiary_get($actor, $au); } catch (ApiError $e) { $dest = null; } }
	if (!$dest) { $err['apiary_uuid'] = 'Destination apiary not found.'; }
	elseif ($dest['status'] !== 'active') { $err['apiary_uuid'] = 'Destination apiary is inactive.'; }
	elseif ((int)$dest['id'] === (int)$cur['apiary_id']) { $err['apiary_uuid'] = 'The hive is already in this apiary.'; }
	$on = isset($in['moved_on']) && $in['moved_on'] !== '' ? $in['moved_on'] : ehms_today_nairobi();
	if (!honey_valid_date($on) || $on > ehms_today_nairobi()) { $err['moved_on'] = 'Enter a valid date that is not in the future.'; }
	elseif ($on < $cur['date_installed']) { $err['moved_on'] = 'Cannot be before the installation date.'; }
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 3 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (3-255 characters).'; }
	$ruuid = isset($in['uuid']) && $in['uuid'] !== '' ? $in['uuid'] : ehms_new_uuid();
	if (!ehms_is_uuid($ruuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	$db = honey_db();
	$db->begin_transaction();
	try {
		$lock = hone("select id,capacity from apiary where id=? for update", array((int)$dest['id']));
		if ($cur['status'] === 'active' && !ehms_apiary_has_room($lock['id'], $lock['capacity'])) { throw new ApiError(422, 'apiary_full', 'The destination apiary has reached its capacity.', array('apiary_uuid' => 'Apiary is at capacity.')); }
		hq("insert into hive_relocation (uuid,hive_id,from_apiary_id,to_apiary_id,moved_on,reason,actor_client_id,recorded_at) values (?,?,?,?,?,?,?,?)",
			array(strtolower($ruuid), (int)$cur['id'], (int)$cur['apiary_id'], (int)$dest['id'], $on, $reason, (int)$actor['id'], ehms_utc_now()));
		hq("update beehive set apiaryid=?, gps_lat=null, gps_lng=null, gps_accuracy_m=null, geofence_override_reason=null where id=?", array((int)$dest['id'], (int)$cur['id']));
		ehms_audit($actor, 'hive.relocate', 'hive', $cur['uuid'], array('from' => $cur['apiary_uuid'], 'to' => $dest['uuid'], 'reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) {
		$db->rollback();
		if ($e instanceof mysqli_sql_exception && (int)$e->getCode() === 1062) { throw new ApiError(409, 'uuid_conflict', 'A relocation with this UUID already exists.'); }
		throw $e;
	}
	return ehms_hive_get($actor, $cur['uuid']);
}

/* Oldest first. */
function ehms_hive_history($actor, $uuid)
{
	$cur = ehms_hive_get($actor, $uuid);
	$rows = hq("select r.uuid,r.moved_on,r.reason,r.recorded_at,fa.uuid from_uuid,fa.name from_name,ta.uuid to_uuid,ta.name to_name
		from hive_relocation r join apiary fa on fa.id=r.from_apiary_id join apiary ta on ta.id=r.to_apiary_id where r.hive_id=? order by r.id", array((int)$cur['id']));
	return array_map(function ($r) {
		return array('uuid' => $r['uuid'], 'moved_on' => $r['moved_on'], 'reason' => $r['reason'], 'recorded_at' => $r['recorded_at'],
			'from' => array('uuid' => $r['from_uuid'], 'name' => $r['from_name']), 'to' => array('uuid' => $r['to_uuid'], 'name' => $r['to_name']));
	}, $rows);
}

function ehms_hive_set_image($actor, $uuid, $in, $ip)
{
	$cur = ehms_hive_get($actor, $uuid);
	list($clean, $mime, $ext) = ehms_image_prepare($in);
	$ref = ehms_image_write('hive', $cur['uuid'], $clean, $ext, $cur['image']);
	hq("update beehive set image=?,image_mime=?,image_bytes=?,image_sha256=?,image_uploaded_at=?,image_uploaded_by=? where id=?",
		array($ref, $mime, strlen($clean), hash('sha256', $clean), ehms_utc_now(), (int)$actor['id'], (int)$cur['id']));
	ehms_audit($actor, 'hive.image', 'hive', $cur['uuid'], array('bytes' => strlen($clean)), $ip);
	return ehms_hive_get($actor, $cur['uuid']);
}

function ehms_hive_image($actor, $uuid)
{
	$cur = ehms_hive_get($actor, $uuid);
	return ehms_image_read('hive', $cur['image'], $cur['image_mime']);
}
