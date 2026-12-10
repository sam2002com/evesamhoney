<?php
/* Apiary service (FR-04): polygon geofence, capacity, secure image storage, scoped reads. */

const EHMS_IMAGE_MAX_BYTES = 5242880;

function ehms_storage_dir($sub)
{
	$dir = dirname(__DIR__, 2) . '/storage/' . $sub;
	if (!is_dir($dir)) { mkdir($dir, 0750, true); }
	$ht = dirname(__DIR__, 2) . '/storage/.htaccess';
	if (!is_file($ht)) { file_put_contents($ht, "Require all denied\n"); }
	return $dir;
}

const EHMS_APIARY_SELECT = "select a.id,a.uuid,a.name,a.no,a.status,a.gps_lat,a.gps_lng,a.gps_accuracy_m,a.polygon,a.capacity,a.established_on,
	a.geofence_override_reason,a.image,a.image_mime,a.image_uploaded_at,a.created,fm.uuid farm_uuid,fm.name farm_name,f.uuid farmer_uuid,f.name farmer_name
	from apiary a join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid";

function ehms_apiary_view($r)
{
	$poly = null;
	if ($r['polygon'] !== null && $r['polygon'] !== '') {
		$poly = array();
		foreach (json_decode($r['polygon'], true) as $p) { $poly[] = array('latitude' => $p[0], 'longitude' => $p[1]); }
	}
	return array('uuid' => $r['uuid'], 'name' => $r['name'], 'number' => $r['no'], 'status' => $r['status'],
		'farm' => array('uuid' => $r['farm_uuid'], 'name' => $r['farm_name']), 'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name']),
		'latitude' => $r['gps_lat'] === null ? null : (float)$r['gps_lat'], 'longitude' => $r['gps_lng'] === null ? null : (float)$r['gps_lng'],
		'gps_accuracy_m' => $r['gps_accuracy_m'] === null ? null : (float)$r['gps_accuracy_m'],
		'polygon' => $poly, 'capacity' => $r['capacity'] === null ? null : (int)$r['capacity'], 'established_on' => $r['established_on'],
		'geofence_override_reason' => $r['geofence_override_reason'], 'has_image' => !empty($r['image']), 'image_uploaded_at' => $r['image_uploaded_at'],
		'created' => $r['created']);
}

/* Alias a. Beekeepers: assigned apiaries only. Others follow the farm scope. */
function ehms_apiary_scope($actor)
{
	if ($actor['role'] === 'beekeeper') {
		list($os, $op) = ehms_org_sql($actor, 'o.branch_id');
		return array(" and a.id in (select entity_id from assignment where client_id=? and entity_type='apiary')"
			. ($os === '' ? '' : " and a.farmid in (select ofm.id from farm ofm join farmer o on o.id=ofm.farmerid where 1=1 $os)"), array_merge(array((int)$actor['id']), $op));
	}
	list($s, $p) = ehms_farm_scope($actor);
	if ($s === '') { return array('', array()); }
	return array(" and a.farmid in (select fm.id from farm fm where 1=1 $s)", $p);
}

function ehms_apiary_list($actor, $page, $perPage, $q, $status, $farmUuid)
{
	list($scope, $p) = ehms_apiary_scope($actor);
	$q = trim((string)$q);
	if ($q !== '') {
		$like = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), $q) . '%';
		$scope .= " and (a.name like ? or a.no like ? or fm.name like ? or f.name like ?)";
		$p = array_merge($p, array($like, $like, $like, $like));
	}
	if ($status === 'active' || $status === 'inactive') { $scope .= " and a.status=?"; $p[] = $status; }
	if ($farmUuid !== null && $farmUuid !== '') { $scope .= " and fm.uuid=?"; $p[] = strtolower((string)$farmUuid); }
	$total = (int)hone("select count(*) c from apiary a join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid where 1=1 $scope", $p)['c'];
	$rows = hq(EHMS_APIARY_SELECT . " where 1=1 $scope order by a.name, a.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_apiary_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_apiary_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Apiary not found.'); }
	list($scope, $p) = ehms_apiary_scope($actor);
	$row = hone(EHMS_APIARY_SELECT . " where a.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Apiary not found.'); }
	return $row;
}

function ehms_apiary_detail($row)
{
	$v = ehms_apiary_view($row);
	$v['hive_count'] = (int)hone("select count(*) c from beehive where apiaryid=?", array((int)$row['id']))['c'];
	return $v;
}

/* Returns [values, errors]. $in is the full merged input. */
function ehms_apiary_validate($in, $actor)
{
	$err = array(); $out = array();
	$name = trim((string)(isset($in['name']) ? $in['name'] : ''));
	if (mb_strlen($name) < 2 || mb_strlen($name) > 150) { $err['name'] = 'Name is required (2-150 characters).'; } else { $out['name'] = $name; }
	ehms_validate_gps($in, $out, $err);
	$acc = isset($in['gps_accuracy_m']) && $in['gps_accuracy_m'] !== '' ? $in['gps_accuracy_m'] : null;
	if ($acc !== null && (!is_numeric($acc) || $acc < 0 || $acc > 100000)) { $err['gps_accuracy_m'] = 'Accuracy must be a non-negative number of metres.'; }
	else { $out['gps_accuracy_m'] = $acc === null ? null : round((float)$acc, 2); }

	$out['ring'] = null;
	if (isset($in['polygon']) && $in['polygon'] !== null && $in['polygon'] !== array()) {
		list($ring, $e) = ehms_polygon_parse($in['polygon']);
		if ($e) { $err['polygon'] = $e; } else { $out['ring'] = $ring; }
	}
	$cap = isset($in['capacity']) && $in['capacity'] !== '' ? $in['capacity'] : null;
	if ($cap !== null && (!is_numeric($cap) || (int)$cap != $cap || $cap < 1 || $cap > 10000)) { $err['capacity'] = 'Capacity must be a whole number of hives (1-10000).'; }
	else { $out['capacity'] = $cap === null ? null : (int)$cap; }
	$est = isset($in['established_on']) && $in['established_on'] !== '' ? $in['established_on'] : null;
	if ($est !== null && (!honey_valid_date($est) || $est > ehms_today_nairobi())) { $err['established_on'] = 'Enter a valid past date (YYYY-MM-DD).'; }
	else { $out['established_on'] = $est; }

	/* Geofence: the apiary's own point must fall inside its polygon, unless an authorised user gives a reason. */
	$out['override'] = null;
	$reason = trim((string)(isset($in['override_reason']) ? $in['override_reason'] : ''));
	if (!$err && $out['ring'] !== null && $out['lat'] !== null && !ehms_point_in_ring($out['lat'], $out['lng'], $out['ring'])) {
		if ($reason === '') { $err['latitude'] = 'The captured point is outside the apiary boundary. An authorised user may override with a reason.'; $out['outside'] = true; }
		elseif (!ehms_can_role($actor['role'], 'apiary', 'override_geofence')) { throw new ApiError(403, 'forbidden', 'You are not allowed to override the geofence.'); }
		elseif (mb_strlen($reason) < 5) { $err['override_reason'] = 'Give a reason of at least 5 characters.'; }
		else { $out['override'] = mb_substr($reason, 0, 255); }
	}
	return array($out, $err);
}

function ehms_apiary_create($actor, $in, $ip)
{
	list($v, $err) = ehms_apiary_validate($in, $actor);
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? $in['uuid'] : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$fu = isset($in['farm_uuid']) ? $in['farm_uuid'] : '';
	if (!ehms_is_uuid($fu)) { $err['farm_uuid'] = 'Select a farm.'; }
	if ($err) { throw new ApiError(422, !empty($v['outside']) && count($err) === 1 ? 'outside_geofence' : 'validation_failed', 'Some fields are invalid.', $err); }
	$uuid = strtolower($uuid);
	try { $farm = ehms_farm_get($actor, $fu); }
	catch (ApiError $e) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('farm_uuid' => 'Farm not found.')); }
	if ($farm['status'] !== 'active') { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('farm_uuid' => 'Farm is inactive.')); }
	if (hone("select id from apiary where uuid=?", array($uuid))) { throw new ApiError(409, 'uuid_conflict', 'An apiary with this UUID already exists.'); }
	$farmId = (int)hone("select id from farm where uuid=?", array($farm['uuid']))['id'];
	if (hone("select id from apiary where farmid=? and name=?", array($farmId, $v['name']))) {
		throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('name' => 'This farm already has an apiary with that name.'));
	}
	$db = honey_db();
	$db->begin_transaction();
	try {
		$r = hq("insert into apiary (uuid,farmid,name,no,gps_lat,gps_lng,gps_accuracy_m,polygon,capacity,established_on,geofence_override_reason,created_by) values (?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, $farmId, $v['name'], 'TMP' . bin2hex(random_bytes(6)), $v['lat'], $v['lng'], $v['gps_accuracy_m'],
				$v['ring'] === null ? null : json_encode($v['ring']), $v['capacity'], $v['established_on'], $v['override'], (int)$actor['id']));
		$id = (int)$r[1];
		hq("update apiary set no=? where id=?", array(sprintf('A%06d', $id), $id));
		ehms_audit($actor, 'apiary.create', 'apiary', $uuid, array('name' => $v['name'], 'farm' => $farm['uuid']), $ip);
		if ($v['override'] !== null) { ehms_audit($actor, 'apiary.geofence_override', 'apiary', $uuid, array('reason' => $v['override']), $ip); }
		$db->commit();
	} catch (Throwable $e) {
		$db->rollback();
		if ($e instanceof mysqli_sql_exception && (int)$e->getCode() === 1062) { throw new ApiError(409, 'uuid_conflict', 'An apiary with this UUID already exists.'); }
		throw $e;
	}
	return ehms_apiary_get($actor, $uuid);
}

function ehms_apiary_update($actor, $uuid, $in, $ip)
{
	$cur = ehms_apiary_get($actor, $uuid);
	$view = ehms_apiary_view($cur);
	$base = array('name' => $view['name'], 'latitude' => $view['latitude'], 'longitude' => $view['longitude'], 'gps_accuracy_m' => $view['gps_accuracy_m'],
		'polygon' => $view['polygon'], 'capacity' => $view['capacity'], 'established_on' => $view['established_on']);
	$allowed = array_intersect_key($in, $base + array('override_reason' => 1));
	list($v, $err) = ehms_apiary_validate(array_merge($base, $allowed), $actor);
	if (!$err && $v['name'] !== $cur['name'] && hone("select id from apiary where farmid=(select farmid from apiary where id=?) and name=? and id<>?", array((int)$cur['id'], $v['name'], (int)$cur['id']))) {
		$err['name'] = 'This farm already has an apiary with that name.';
	}
	if ($err) { throw new ApiError(422, !empty($v['outside']) && count($err) === 1 ? 'outside_geofence' : 'validation_failed', 'Some fields are invalid.', $err); }
	$keepReason = $v['override'] === null && !array_intersect(array('latitude', 'longitude', 'polygon'), array_keys($allowed)) ? $cur['geofence_override_reason'] : $v['override'];
	hq("update apiary set name=?,gps_lat=?,gps_lng=?,gps_accuracy_m=?,polygon=?,capacity=?,established_on=?,geofence_override_reason=? where id=?",
		array($v['name'], $v['lat'], $v['lng'], $v['gps_accuracy_m'], $v['ring'] === null ? null : json_encode($v['ring']), $v['capacity'], $v['established_on'], $keepReason, (int)$cur['id']));
	ehms_audit($actor, 'apiary.update', 'apiary', $cur['uuid'], array('fields' => array_keys($allowed)), $ip);
	if ($v['override'] !== null) { ehms_audit($actor, 'apiary.geofence_override', 'apiary', $cur['uuid'], array('reason' => $v['override']), $ip); }
	return ehms_apiary_get($actor, $cur['uuid']);
}

function ehms_apiary_set_status($actor, $uuid, $status, $ip)
{
	$cur = ehms_apiary_get($actor, $uuid);
	if ($cur['status'] !== $status) {
		hq("update apiary set status=? where id=?", array($status, (int)$cur['id']));
		ehms_audit($actor, $status === 'inactive' ? 'apiary.deactivate' : 'apiary.reactivate', 'apiary', $cur['uuid'], array(), $ip);
	}
	return ehms_apiary_get($actor, $cur['uuid']);
}

/* Image upload (base64 JSON). Bytes are verified, decoded and re-encoded with GD, which drops metadata and any
   embedded payload, then stored outside the web root and served only through an authenticated endpoint.
   Returns [clean bytes, mime, extension]; shared by apiary and hive. */
function ehms_image_prepare($in)
{
	$bad = function ($m) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('image_base64' => $m)); };
	$b64 = isset($in['image_base64']) ? (string)$in['image_base64'] : '';
	if ($b64 === '' || strlen($b64) > EHMS_IMAGE_MAX_BYTES * 1.4) { $bad('Provide a JPEG or PNG up to 5 MB.'); }
	$bin = base64_decode($b64, true);
	$info = $bin === false || strlen($bin) > EHMS_IMAGE_MAX_BYTES ? false : @getimagesizefromstring($bin);
	if (!$info || !in_array($info[2], array(IMAGETYPE_JPEG, IMAGETYPE_PNG), true) || $info[0] * $info[1] > 40000000) { $bad('Provide a JPEG or PNG up to 5 MB.'); }
	$img = @imagecreatefromstring($bin);
	if (!$img) { $bad('The image could not be read.'); }
	$isJpeg = $info[2] === IMAGETYPE_JPEG;
	ob_start();
	if ($isJpeg) { imagejpeg($img, null, 85); } else { imagepng($img); }
	$clean = ob_get_clean();
	imagedestroy($img);
	return array($clean, $isJpeg ? 'image/jpeg' : 'image/png', $isJpeg ? '.jpg' : '.png');
}

/* Writes the file and returns the stored reference; removes the previous file when $old is a storage reference. */
function ehms_image_write($sub, $uuid, $clean, $ext, $old)
{
	$dir = ehms_storage_dir($sub);
	$name = $uuid . '_' . bin2hex(random_bytes(4)) . $ext;
	file_put_contents("$dir/$name", $clean);
	if ($old && strpos($old, 'storage:') === 0 && is_file("$dir/" . basename(substr($old, 8)))) { @unlink("$dir/" . basename(substr($old, 8))); }
	return 'storage:' . $name;
}

function ehms_image_read($sub, $ref, $mime)
{
	if (empty($ref) || strpos($ref, 'storage:') !== 0) { throw new ApiError(404, 'not_found', 'No image.'); }
	$path = ehms_storage_dir($sub) . '/' . basename(substr($ref, 8));
	if (!is_file($path)) { throw new ApiError(404, 'not_found', 'No image.'); }
	return array(file_get_contents($path), $mime);
}

function ehms_apiary_set_image($actor, $uuid, $in, $ip)
{
	$cur = ehms_apiary_get($actor, $uuid);
	list($clean, $mime, $ext) = ehms_image_prepare($in);
	$ref = ehms_image_write('apiary', $cur['uuid'], $clean, $ext, $cur['image']);
	hq("update apiary set image=?,image_mime=?,image_bytes=?,image_sha256=?,image_uploaded_at=?,image_uploaded_by=? where id=?",
		array($ref, $mime, strlen($clean), hash('sha256', $clean), ehms_utc_now(), (int)$actor['id'], (int)$cur['id']));
	ehms_audit($actor, 'apiary.image', 'apiary', $cur['uuid'], array('bytes' => strlen($clean)), $ip);
	return ehms_apiary_get($actor, $cur['uuid']);
}

/* Returns [bytes, mime] for an apiary in scope, or throws 404. Legacy prototype uploads (uploads/apiary/..) are not served here. */
function ehms_apiary_image($actor, $uuid)
{
	$cur = ehms_apiary_get($actor, $uuid);
	return ehms_image_read('apiary', $cur['image'], $cur['image_mime']);
}
