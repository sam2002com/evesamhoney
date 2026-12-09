<?php
/* Farm service (FR-03). Scope derives from the farmer scope; location references are validated here. */

/* Kenya bounding box (lat -5.0..5.5, lng 33.5..42.0). Both coordinates or neither. */
function ehms_validate_gps($in, &$out, &$err, $latKey = 'latitude', $lngKey = 'longitude')
{
	$lat = isset($in[$latKey]) && $in[$latKey] !== '' ? $in[$latKey] : null;
	$lng = isset($in[$lngKey]) && $in[$lngKey] !== '' ? $in[$lngKey] : null;
	if ($lat === null && $lng === null) { $out['lat'] = null; $out['lng'] = null; return; }
	if ($lat === null || $lng === null || !is_numeric($lat) || !is_numeric($lng)) { $err[$latKey] = 'Provide both latitude and longitude as numbers.'; return; }
	if ($lat < -5.0 || $lat > 5.5 || $lng < 33.5 || $lng > 42.0) { $err[$latKey] = 'Coordinates are outside Kenya.'; return; }
	$out['lat'] = round((float)$lat, 7); $out['lng'] = round((float)$lng, 7);
}

/* Validates county/subcounty/ward. Reference ids win; free-text subcounty/ward is accepted only where no reference rows exist yet. */
function ehms_validate_location($in, &$out, &$err)
{
	$cid = isset($in['county_id']) ? $in['county_id'] : null;
	$county = is_numeric($cid) ? hone("select id,name from loc_county where id=?", array((int)$cid)) : null;
	if (!$county) { $err['county_id'] = 'Select a valid county.'; return; }
	$out['county_id'] = (int)$county['id']; $out['county'] = $county['name'];
	$out['subcounty_id'] = null; $out['subcounty'] = null; $out['ward_id'] = null; $out['ward'] = null;

	$hasSub = (int)hone("select count(*) c from loc_subcounty where county_id=?", array($out['county_id']))['c'] > 0;
	$sid = isset($in['subcounty_id']) && $in['subcounty_id'] !== '' ? $in['subcounty_id'] : null;
	if ($hasSub) {
		if ($sid !== null) {
			$s = is_numeric($sid) ? hone("select id,name from loc_subcounty where id=? and county_id=?", array((int)$sid, $out['county_id'])) : null;
			if (!$s) { $err['subcounty_id'] = 'Subcounty does not belong to the selected county.'; return; }
			$out['subcounty_id'] = (int)$s['id']; $out['subcounty'] = $s['name'];
		}
	} else {
		$t = trim((string)(isset($in['subcounty']) ? $in['subcounty'] : ''));
		$out['subcounty'] = $t === '' ? null : mb_substr($t, 0, 100);
	}
	$wid = isset($in['ward_id']) && $in['ward_id'] !== '' ? $in['ward_id'] : null;
	if ($out['subcounty_id'] !== null && (int)hone("select count(*) c from loc_ward where subcounty_id=?", array($out['subcounty_id']))['c'] > 0) {
		if ($wid !== null) {
			$w = is_numeric($wid) ? hone("select id,name from loc_ward where id=? and subcounty_id=?", array((int)$wid, $out['subcounty_id'])) : null;
			if (!$w) { $err['ward_id'] = 'Ward does not belong to the selected subcounty.'; return; }
			$out['ward_id'] = (int)$w['id']; $out['ward'] = $w['name'];
		}
	} else {
		$t = trim((string)(isset($in['ward']) ? $in['ward'] : ''));
		$out['ward'] = $t === '' ? null : mb_substr($t, 0, 100);
	}
}

/* $cur = existing validated values for PATCH (null on create). Returns [values, errors]. */
function ehms_farm_validate($in)
{
	$err = array(); $out = array();
	$name = trim((string)(isset($in['name']) ? $in['name'] : ''));
	if (mb_strlen($name) < 2 || mb_strlen($name) > 150) { $err['name'] = 'Name is required (2-150 characters).'; } else { $out['name'] = $name; }
	$area = isset($in['area']) && $in['area'] !== '' ? $in['area'] : null;
	if ($area !== null && (!is_numeric($area) || $area <= 0 || $area > 1000000)) { $err['area'] = 'Area must be a positive number of acres.'; }
	else { $out['area'] = $area === null ? null : round((float)$area, 2); }
	ehms_validate_location($in, $out, $err);
	ehms_validate_gps($in, $out, $err);
	$acc = isset($in['gps_accuracy_m']) && $in['gps_accuracy_m'] !== '' ? $in['gps_accuracy_m'] : null;
	if ($acc !== null && (!is_numeric($acc) || $acc < 0 || $acc > 100000)) { $err['gps_accuracy_m'] = 'Accuracy must be a non-negative number of metres.'; }
	else { $out['gps_accuracy_m'] = $acc === null ? null : round((float)$acc, 2); }
	return array($out, $err);
}

const EHMS_FARM_SELECT = "select fm.id,fm.uuid,fm.name,fm.status,fm.area,fm.county_id,fm.county,fm.subcounty_id,fm.subcounty,fm.ward_id,fm.ward,
	fm.gps_lat,fm.gps_lng,fm.gps_accuracy_m,fm.created,f.uuid farmer_uuid,f.name farmer_name,f.farmer_no
	from farm fm join farmer f on f.id=fm.farmerid";

function ehms_farm_view($r)
{
	return array('uuid' => $r['uuid'], 'name' => $r['name'] === null ? 'Farm ' . $r['id'] : $r['name'], 'status' => $r['status'],
		'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name'], 'farmer_no' => $r['farmer_no']),
		'area' => $r['area'] === null ? null : (float)$r['area'],
		'county_id' => $r['county_id'] === null ? null : (int)$r['county_id'], 'county' => $r['county'],
		'subcounty_id' => $r['subcounty_id'] === null ? null : (int)$r['subcounty_id'], 'subcounty' => $r['subcounty'],
		'ward_id' => $r['ward_id'] === null ? null : (int)$r['ward_id'], 'ward' => $r['ward'],
		'latitude' => $r['gps_lat'] === null ? null : (float)$r['gps_lat'], 'longitude' => $r['gps_lng'] === null ? null : (float)$r['gps_lng'],
		'gps_accuracy_m' => $r['gps_accuracy_m'] === null ? null : (float)$r['gps_accuracy_m'], 'created' => $r['created']);
}

/* Scope for farms (alias fm). Beekeepers only see farms holding an apiary assigned to them; everyone else follows the farmer scope. */
function ehms_farm_scope($actor)
{
	if ($actor['role'] === 'beekeeper') {
		return array(" and fm.id in (select a.farmid from apiary a where a.id in (select entity_id from assignment where client_id=? and entity_type='apiary'))", array((int)$actor['id']));
	}
	list($s, $p) = ehms_farmer_scope($actor);
	if ($s === '') { return array('', array()); }
	return array(" and fm.farmerid in (select f.id from farmer f where 1=1 $s)", $p);
}

function ehms_farm_list($actor, $page, $perPage, $q, $status, $farmerUuid)
{
	list($scope, $p) = ehms_farm_scope($actor);
	$q = trim((string)$q);
	if ($q !== '') {
		$like = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), $q) . '%';
		$scope .= " and (fm.name like ? or fm.county like ? or fm.subcounty like ? or fm.ward like ? or f.name like ?)";
		$p = array_merge($p, array($like, $like, $like, $like, $like));
	}
	if ($status === 'active' || $status === 'inactive') { $scope .= " and fm.status=?"; $p[] = $status; }
	if ($farmerUuid !== null && $farmerUuid !== '') { $scope .= " and f.uuid=?"; $p[] = strtolower((string)$farmerUuid); }
	$base = " from farm fm join farmer f on f.id=fm.farmerid where 1=1 $scope";
	$total = (int)hone("select count(*) c" . $base, $p)['c'];
	$rows = hq(EHMS_FARM_SELECT . " where 1=1 $scope order by fm.name, fm.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_farm_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* Out-of-scope farms are 404, never 403. */
function ehms_farm_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Farm not found.'); }
	list($scope, $p) = ehms_farm_scope($actor);
	$row = hone(EHMS_FARM_SELECT . " where fm.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Farm not found.'); }
	return $row;
}

function ehms_farm_detail($row)
{
	$v = ehms_farm_view($row);
	$v['apiary_count'] = (int)hone("select count(*) c from apiary where farmid=?", array((int)$row['id']))['c'];
	return $v;
}

function ehms_farm_create($actor, $in, $ip)
{
	list($v, $err) = ehms_farm_validate($in);
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? $in['uuid'] : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$fu = isset($in['farmer_uuid']) ? $in['farmer_uuid'] : '';
	if (!ehms_is_uuid($fu)) { $err['farmer_uuid'] = 'Select a farmer.'; }
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	$uuid = strtolower($uuid);
	try { $farmer = ehms_farmer_get($actor, $fu); }
	catch (ApiError $e) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('farmer_uuid' => 'Farmer not found.')); }
	if ($farmer['status'] !== 'active') { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('farmer_uuid' => 'Farmer is inactive.')); }
	if (hone("select id from farm where uuid=?", array($uuid))) { throw new ApiError(409, 'uuid_conflict', 'A farm with this UUID already exists.'); }
	if (hone("select id from farm where farmerid=? and name=?", array((int)$farmer['id'], $v['name']))) {
		throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('name' => 'This farmer already has a farm with that name.'));
	}
	try {
		hq("insert into farm (uuid,farmerid,name,county_id,county,subcounty_id,subcounty,ward_id,ward,area,gps_lat,gps_lng,gps_accuracy_m) values (?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$farmer['id'], $v['name'], $v['county_id'], $v['county'], $v['subcounty_id'], $v['subcounty'], $v['ward_id'], $v['ward'], $v['area'], $v['lat'], $v['lng'], $v['gps_accuracy_m']));
	} catch (mysqli_sql_exception $e) {
		if ((int)$e->getCode() === 1062) { throw new ApiError(409, 'uuid_conflict', 'A farm with this UUID already exists.'); }
		throw $e;
	}
	ehms_audit($actor, 'farm.create', 'farm', $uuid, array('name' => $v['name'], 'farmer' => $farmer['uuid']), $ip);
	return ehms_farm_get($actor, $uuid);
}

/* PATCH: location fields are replaced as a group when county_id is supplied; the farmer cannot change. */
function ehms_farm_update($actor, $uuid, $in, $ip)
{
	$cur = ehms_farm_get($actor, $uuid);
	$base = array('name' => $cur['name'] === null ? 'Farm ' . $cur['id'] : $cur['name'], 'area' => $cur['area'], 'county_id' => $cur['county_id'], 'subcounty_id' => $cur['subcounty_id'],
		'subcounty' => $cur['subcounty'], 'ward_id' => $cur['ward_id'], 'ward' => $cur['ward'], 'latitude' => $cur['gps_lat'],
		'longitude' => $cur['gps_lng'], 'gps_accuracy_m' => $cur['gps_accuracy_m']);
	$allowed = array_intersect_key($in, $base);
	if (isset($allowed['county_id']) && (int)$allowed['county_id'] !== (int)$cur['county_id']) {
		$base['subcounty_id'] = $base['ward_id'] = $base['subcounty'] = $base['ward'] = null;
	}
	if (isset($allowed['subcounty_id']) && (int)$allowed['subcounty_id'] !== (int)$cur['subcounty_id']) { $base['ward_id'] = $base['ward'] = null; }
	list($v, $err) = ehms_farm_validate(array_merge($base, $allowed));
	if (!$err && $v['name'] !== $cur['name'] && hone("select id from farm where farmerid=(select farmerid from farm where id=?) and name=? and id<>?", array((int)$cur['id'], $v['name'], (int)$cur['id']))) {
		$err['name'] = 'This farmer already has a farm with that name.';
	}
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	hq("update farm set name=?,county_id=?,county=?,subcounty_id=?,subcounty=?,ward_id=?,ward=?,area=?,gps_lat=?,gps_lng=?,gps_accuracy_m=? where id=?",
		array($v['name'], $v['county_id'], $v['county'], $v['subcounty_id'], $v['subcounty'], $v['ward_id'], $v['ward'], $v['area'], $v['lat'], $v['lng'], $v['gps_accuracy_m'], (int)$cur['id']));
	ehms_audit($actor, 'farm.update', 'farm', $cur['uuid'], array('fields' => array_keys($allowed)), $ip);
	return ehms_farm_get($actor, $cur['uuid']);
}

function ehms_farm_set_status($actor, $uuid, $status, $ip)
{
	$cur = ehms_farm_get($actor, $uuid);
	if ($cur['status'] !== $status) {
		hq("update farm set status=? where id=?", array($status, (int)$cur['id']));
		ehms_audit($actor, $status === 'inactive' ? 'farm.deactivate' : 'farm.reactivate', 'farm', $cur['uuid'], array(), $ip);
	}
	return ehms_farm_get($actor, $cur['uuid']);
}
