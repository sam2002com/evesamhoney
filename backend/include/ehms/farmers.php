<?php
/* Farmer service (FR-02). Validation, creation and scoped reads live here, not in controllers or the app. */

/* Kenyan mobile: 07xx/01xx xxxxxx, 2547.., +2547.. -> +254XXXXXXXXX. Returns null when invalid. */
function ehms_normalise_mobile($s)
{
	$d = preg_replace('/[\s\-().]/', '', (string)$s);
	if (preg_match('/^(?:\+?254|0)([71]\d{8})$/', $d, $m)) { return '+254' . $m[1]; }
	return null;
}

/* Returns [clean values, field errors]. */
function ehms_farmer_validate($in)
{
	$err = array(); $out = array();
	$uuid = isset($in['uuid']) ? $in['uuid'] : null;
	if ($uuid === null || $uuid === '') { $out['uuid'] = ehms_new_uuid(); }
	elseif (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	else { $out['uuid'] = strtolower($uuid); }

	$name = trim((string)(isset($in['name']) ? $in['name'] : ''));
	if (mb_strlen($name) < 2 || mb_strlen($name) > 150) { $err['name'] = 'Name is required (2-150 characters).'; } else { $out['name'] = $name; }

	$mobile = ehms_normalise_mobile(isset($in['mobile']) ? $in['mobile'] : '');
	if ($mobile === null) { $err['mobile'] = 'Enter a valid Kenyan mobile number.'; } else { $out['mobile'] = $mobile; }

	$email = trim((string)(isset($in['email']) ? $in['email'] : ''));
	if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) { $err['email'] = 'Enter a valid email address.'; }
	else { $out['email'] = $email === '' ? null : $email; }
	return array($out, $err);
}

function ehms_farmer_view($r)
{
	return array('uuid' => $r['uuid'], 'farmer_no' => $r['farmer_no'], 'name' => $r['name'], 'email' => $r['email'],
		'mobile' => $r['mobile'], 'registered_on' => $r['registered_on'], 'status' => $r['status'],
		'branch_id' => $r['branch_id'] === null ? null : (int)$r['branch_id'], 'branch' => $r['branch'], 'company' => $r['company'], 'added_by' => $r['added_by']);
}

const EHMS_FARMER_COLS = "f.id,f.uuid,f.farmer_no,f.name,f.email,f.mobile,f.registered_on,f.status,f.branch_id,
	(select name from branch where id=f.branch_id) branch,
	(select c.name from branch b join company c on c.id=b.companyid where b.id=f.branch_id) company,
	(select names from client where id=f.created_by) added_by";

function ehms_farmer_list($actor, $page, $perPage, $q = '', $status = '')
{
	list($scope, $p) = ehms_farmer_scope($actor);
	$q = trim((string)$q);
	if ($q !== '') {
		$like = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), $q) . '%';
		$nm = ehms_normalise_mobile($q);
		$scope .= " and (f.name like ? or f.farmer_no like ? or f.mobile like ? or f.email like ? or f.mobile=?)";
		$p = array_merge($p, array($like, $like, $like, $like, $nm === null ? '' : $nm));
	}
	if ($status === 'active' || $status === 'inactive') { $scope .= " and f.status=?"; $p[] = $status; }
	$total = (int)hone("select count(*) c from farmer f where 1=1 $scope", $p)['c'];
	$rows = hq("select " . EHMS_FARMER_COLS . " from farmer f where 1=1 $scope order by f.name, f.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_farmer_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* A farmer outside the caller's scope is reported as 404, never 403, so existence is not leaked. */
function ehms_farmer_get($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Farmer not found.'); }
	list($scope, $p) = ehms_farmer_scope($actor);
	$row = hone("select " . EHMS_FARMER_COLS . " from farmer f where f.uuid=? $scope", array_merge(array(strtolower($uuid)), $p));
	if (!$row) { throw new ApiError(404, 'not_found', 'Farmer not found.'); }
	return $row;
}

function ehms_farmer_create($actor, $in, $ip)
{
	list($v, $err) = ehms_farmer_validate($in);
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	if (hone("select id from farmer where uuid=?", array($v['uuid']))) {
		throw new ApiError(409, 'uuid_conflict', 'A farmer with this UUID already exists.');
	}
	$branch = ehms_pick_branch($actor, isset($in['branch_id']) ? $in['branch_id'] : null);
	$db = honey_db();
	$db->begin_transaction();
	try {
		$r = hq("insert into farmer (uuid,name,email,mobile,registered_on,branch_id,created_by) values (?,?,?,?,?,?,?)",
			array($v['uuid'], $v['name'], $v['email'], $v['mobile'], ehms_today_nairobi(), $branch, (int)$actor['id']));
		$id = (int)$r[1];
		hq("update farmer set farmer_no=? where id=?", array(sprintf('F%06d', $id), $id));
		if ($actor['role'] === 'field_officer') {
			hq("insert into assignment (client_id,entity_type,entity_id) values (?,'farmer',?)", array((int)$actor['id'], $id));
		}
		ehms_audit($actor, 'farmer.create', 'farmer', $v['uuid'], array('name' => $v['name']), $ip);
		$db->commit();
	} catch (Throwable $e) {
		$db->rollback();
		if ($e instanceof mysqli_sql_exception && (int)$e->getCode() === 1062) { throw new ApiError(409, 'uuid_conflict', 'A farmer with this UUID already exists.'); }
		throw $e;
	}
	return ehms_farmer_get($actor, $v['uuid']);
}

/* Partial update: only supplied fields change; uuid, farmer_no and registration date are immutable. */
function ehms_farmer_update($actor, $uuid, $in, $ip)
{
	$cur = ehms_farmer_get($actor, $uuid);
	$merged = array_merge(array('name' => $cur['name'], 'mobile' => $cur['mobile'], 'email' => $cur['email']),
		array_intersect_key($in, array('name' => 1, 'mobile' => 1, 'email' => 1)));
	$merged['uuid'] = $cur['uuid'];
	list($v, $err) = ehms_farmer_validate($merged);
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	$changed = array();
	foreach (array('name', 'mobile', 'email') as $k) { if ((string)$v[$k] !== (string)$cur[$k]) { $changed[$k] = array($cur[$k], $v[$k]); } }
	if ($changed) {
		hq("update farmer set name=?, mobile=?, email=? where id=?", array($v['name'], $v['mobile'], $v['email'], (int)$cur['id']));
		ehms_audit($actor, 'farmer.update', 'farmer', $cur['uuid'], array('changed' => $changed), $ip);
	}
	return ehms_farmer_get($actor, $cur['uuid']);
}

/* Soft deactivation only: history and linked farms are preserved. */
function ehms_farmer_set_status($actor, $uuid, $status, $ip)
{
	$cur = ehms_farmer_get($actor, $uuid);
	if ($cur['status'] !== $status) {
		hq("update farmer set status=? where id=?", array($status, (int)$cur['id']));
		ehms_audit($actor, $status === 'inactive' ? 'farmer.deactivate' : 'farmer.reactivate', 'farmer', $cur['uuid'], array(), $ip);
	}
	return ehms_farmer_get($actor, $cur['uuid']);
}

/* Detail view: the record plus linked farm count (farms/production lists arrive with later slices). */
function ehms_farmer_detail($row)
{
	$v = ehms_farmer_view($row);
	$v['farm_count'] = (int)hone("select count(*) c from farm where farmerid=?", array((int)$row['id']))['c'];
	return $v;
}
