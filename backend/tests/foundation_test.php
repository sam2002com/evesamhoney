<?php
/* Phase 2 foundation tests: auth, roles, ownership, idempotency, audit, validation, error contract (FR-01, FR-23, NFR-01). */

const TEST_PASSWORD = 'Synthetic#Pass1';

function mk_client($role, $email = null, $opts = array())
{
	static $n = 0; $n++;
	$email = $email ?: "u$n-$role@test.ehms";
	$mobile = isset($opts['mobile']) ? $opts['mobile'] : sprintf('0700%06d', $n);
	$status = isset($opts['status']) ? $opts['status'] : '1';
	hq("insert into client (names,deviceid,mobile,date_created,email,password,client_type,status,ehms_role,farmer_id)
		values (?,?,?,?,?,?,?,?,?,?)",
		array("Test $role $n", '', $mobile, date('Y-m-d'), $email, password_make(TEST_PASSWORD), $role === 'administrator' ? 'director' : 'staff', $status, $role, isset($opts['farmer_id']) ? (string)$opts['farmer_id'] : null));
	return hone("select * from client where email=?", array($email));
}

function api($method, $path, $token = null, $body = null, $headers = array(), $query = array())
{
	$h = array_change_key_case($headers, CASE_LOWER);
	if ($token) { $h['authorization'] = "Bearer $token"; }
	return ehms_api_handle(array('method' => $method, 'path' => $path, 'headers' => $h, 'body' => $body, 'query' => $query, 'ip' => '127.0.0.1'));
}

function login_token($client)
{
	$r = api('POST', '/v1/auth/login', null, array('identifier' => $client['email'], 'password' => TEST_PASSWORD, 'device_label' => 'phpunit'));
	assert_eq(200, $r['status'], 'login status');
	return $r['body']['data']['token'];
}

function new_uuid()
{
	$d = random_bytes(16); $d[6] = chr(ord($d[6]) & 0x0f | 0x40); $d[8] = chr(ord($d[8]) & 0x3f | 0x80);
	return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($d), 4));
}
function farmer_body($over = array())
{
	return array_merge(array('uuid' => new_uuid(), 'name' => 'Wanjiku Mwangi', 'mobile' => '0712345678', 'email' => 'w@example.com'), $over);
}
function create_farmer($token, $body = null, $key = null)
{
	return api('POST', '/v1/farmers', $token, $body ?: farmer_body(), array('Idempotency-Key' => $key ?: new_uuid()));
}

/* ---- authentication ---- */

function test_login_issues_token_stored_hashed()
{
	$c = mk_client('administrator');
	$r = api('POST', '/v1/auth/login', null, array('identifier' => $c['email'], 'password' => TEST_PASSWORD));
	assert_eq(200, $r['status']);
	$tok = $r['body']['data']['token'];
	assert_true(strlen($tok) >= 40, 'token is long');
	assert_eq(0, count(hq("select id from api_token where token_hash=?", array($tok))), 'raw token is never stored');
	assert_eq(1, count(hq("select id from api_token where token_hash=?", array(hash('sha256', $tok)))), 'hash is stored');
	assert_eq('administrator', $r['body']['data']['user']['role']);
}

function test_login_by_mobile_works()
{
	$c = mk_client('field_officer', null, array('mobile' => '0799111222'));
	$r = api('POST', '/v1/auth/login', null, array('identifier' => '0799111222', 'password' => TEST_PASSWORD));
	assert_eq(200, $r['status']);
}

function test_bad_credentials_look_identical_for_unknown_user_and_wrong_password()
{
	$c = mk_client('administrator');
	$a = api('POST', '/v1/auth/login', null, array('identifier' => $c['email'], 'password' => 'wrong'));
	$b = api('POST', '/v1/auth/login', null, array('identifier' => 'nobody@test.ehms', 'password' => 'wrong'));
	assert_eq(401, $a['status']);
	assert_eq(401, $b['status']);
	assert_eq($a['body']['error']['message'], $b['body']['error']['message'], 'no account enumeration');
}

function test_inactive_and_roleless_accounts_cannot_log_in()
{
	$off = mk_client('administrator', null, array('status' => '0'));
	assert_eq(401, api('POST', '/v1/auth/login', null, array('identifier' => $off['email'], 'password' => TEST_PASSWORD))['status']);
	$none = mk_client('administrator');
	hq("update client set ehms_role=NULL where id=?", array((int)$none['id']));
	assert_eq(401, api('POST', '/v1/auth/login', null, array('identifier' => $none['email'], 'password' => TEST_PASSWORD))['status']);
}

function test_login_is_rate_limited()
{
	$c = mk_client('administrator');
	hq("delete from rate_limit");
	$last = 0;
	for ($i = 0; $i < 12; $i++) { $last = api('POST', '/v1/auth/login', null, array('identifier' => $c['email'], 'password' => 'bad'))['status']; }
	assert_eq(429, $last, 'throttled after repeated failures');
}

function test_requests_without_valid_token_are_401()
{
	assert_eq(401, api('GET', '/v1/farmers')['status'], 'no token');
	assert_eq(401, api('GET', '/v1/farmers', 'garbage')['status'], 'bad token');
	$c = mk_client('administrator');
	$tok = login_token($c);
	hq("update api_token set expires_at=DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 MINUTE) where token_hash=?", array(hash('sha256', $tok)));
	assert_eq(401, api('GET', '/v1/farmers', $tok)['status'], 'expired');
}

function test_logout_revokes_token()
{
	$tok = login_token(mk_client('administrator'));
	assert_eq(200, api('GET', '/v1/me', $tok)['status']);
	assert_eq(200, api('POST', '/v1/auth/logout', $tok)['status']);
	assert_eq(401, api('GET', '/v1/me', $tok)['status']);
}

function test_deactivating_account_kills_existing_tokens()
{
	$c = mk_client('administrator');
	$tok = login_token($c);
	hq("update client set status='0' where id=?", array((int)$c['id']));
	assert_eq(401, api('GET', '/v1/me', $tok)['status']);
}

function test_me_reports_permissions_for_role_aware_ui()
{
	$r = api('GET', '/v1/me', login_token(mk_client('field_officer')));
	assert_eq('field_officer', $r['body']['data']['role']);
	$p = $r['body']['data']['permissions']['farmer'];
	assert_true(in_array('create', $p) && !in_array('deactivate', $p), 'officer can create, cannot deactivate');
}

/* ---- roles / authorization (server side, independent of the UI) ---- */

function test_role_permission_matrix()
{
	assert_true(ehms_can_role('administrator', 'farmer', 'deactivate'));
	assert_true(ehms_can_role('management', 'farmer', 'read'));
	assert_true(!ehms_can_role('management', 'farmer', 'create'), 'management is read-only');
	assert_true(ehms_can_role('field_officer', 'farmer', 'create'));
	assert_true(!ehms_can_role('beekeeper', 'farmer', 'create'));
	assert_true(!ehms_can_role('storekeeper', 'farmer', 'read'));
	assert_true(!ehms_can_role('customer', 'farmer', 'read'));
	assert_true(!ehms_can_role('nonsense', 'farmer', 'read'), 'unknown role has nothing');
}

function test_role_without_permission_gets_403_and_audit_entry()
{
	$c = mk_client('storekeeper');
	$r = api('GET', '/v1/farmers', login_token($c));
	assert_eq(403, $r['status']);
	assert_eq('forbidden', $r['body']['error']['code']);
	assert_eq(1, count(hq("select id from audit_log where action='auth.denied' and actor_client_id=?", array((int)$c['id']))));
	assert_eq(403, create_farmer(login_token(mk_client('beekeeper')))['status'], 'beekeeper cannot create farmers');
}

/* ---- ownership scoping ---- */

function test_field_officer_sees_only_assigned_farmers()
{
	$o1 = mk_client('field_officer'); $o2 = mk_client('field_officer');
	$t1 = login_token($o1); $t2 = login_token($o2);
	$f = create_farmer($t1);
	assert_eq(201, $f['status']);
	$uuid = $f['body']['data']['uuid'];
	assert_eq(200, api('GET', "/v1/farmers/$uuid", $t1)['status']);
	assert_eq(404, api('GET', "/v1/farmers/$uuid", $t2)['status'], 'other officer gets 404, not 403 (no leakage)');
	assert_eq(1, count(api('GET', '/v1/farmers', $t1)['body']['data']));
	assert_eq(0, count(api('GET', '/v1/farmers', $t2)['body']['data']));
	$admin = login_token(mk_client('administrator'));
	assert_eq(1, count(api('GET', '/v1/farmers', $admin)['body']['data']), 'admin sees all');
	assert_eq(1, count(api('GET', '/v1/farmers', login_token(mk_client('management')))['body']['data']), 'management sees all');
}

function test_farmer_role_sees_only_own_record()
{
	$admin = login_token(mk_client('administrator'));
	$a = create_farmer($admin); $b = create_farmer($admin, farmer_body(array('name' => 'Other Farmer')));
	$mine = hone("select id from farmer where uuid=?", array($a['body']['data']['uuid']));
	$ft = login_token(mk_client('farmer', null, array('farmer_id' => $mine['id'])));
	$list = api('GET', '/v1/farmers', $ft)['body']['data'];
	assert_eq(1, count($list));
	assert_eq($a['body']['data']['uuid'], $list[0]['uuid']);
	assert_eq(404, api('GET', '/v1/farmers/' . $b['body']['data']['uuid'], $ft)['status']);
	assert_eq(403, create_farmer($ft)['status'], 'a farmer cannot register farmers');
}

function test_beekeeper_scope_follows_assigned_apiaries()
{
	$admin = login_token(mk_client('administrator'));
	$a = create_farmer($admin); $b = create_farmer($admin, farmer_body(array('name' => 'No Access')));
	$fa = hone("select id from farmer where uuid=?", array($a['body']['data']['uuid']));
	$farm = honey_save('farm', 0, array('farmerid' => $fa['id'], 'county' => 'Kitui'));
	$apiary = honey_save('apiary', 0, array('farmid' => $farm, 'name' => 'A', 'no' => 'A1'));
	$bk = mk_client('beekeeper');
	hq("insert into assignment (client_id,entity_type,entity_id) values (?,'apiary',?)", array((int)$bk['id'], (int)$apiary));
	$list = api('GET', '/v1/farmers', login_token($bk))['body']['data'];
	assert_eq(1, count($list), 'only the farmer who owns an assigned apiary');
	assert_eq($a['body']['data']['uuid'], $list[0]['uuid']);
}

/* ---- idempotency, validation, audit ---- */

function test_create_requires_idempotency_key()
{
	$r = api('POST', '/v1/farmers', login_token(mk_client('administrator')), farmer_body());
	assert_eq(400, $r['status']);
	assert_eq('idempotency_key_required', $r['body']['error']['code']);
}

function test_duplicate_submission_creates_exactly_one_row_and_replays_response()
{
	$t = login_token(mk_client('field_officer'));
	$body = farmer_body(); $key = new_uuid();
	$r1 = create_farmer($t, $body, $key);
	$r2 = create_farmer($t, $body, $key);
	assert_eq(201, $r1['status']);
	assert_eq(201, $r2['status']);
	assert_eq($r1['body']['data']['uuid'], $r2['body']['data']['uuid']);
	assert_eq('true', $r2['headers']['Idempotent-Replay']);
	assert_eq(1, hone("select count(*) c from farmer")['c']);
	assert_eq(1, hone("select count(*) c from audit_log where action='farmer.create'")['c'], 'replay is not audited twice');
}

function test_same_key_with_different_request_is_409()
{
	$t = login_token(mk_client('administrator')); $key = new_uuid();
	assert_eq(201, create_farmer($t, farmer_body(), $key)['status']);
	$r = create_farmer($t, farmer_body(array('name' => 'Different')), $key);
	assert_eq(409, $r['status']);
	assert_eq('idempotency_conflict', $r['body']['error']['code']);
}

function test_reused_resource_uuid_is_409()
{
	$t = login_token(mk_client('administrator')); $u = new_uuid();
	assert_eq(201, create_farmer($t, farmer_body(array('uuid' => $u)))['status']);
	$r = create_farmer($t, farmer_body(array('uuid' => $u, 'name' => 'Clash')));
	assert_eq(409, $r['status']);
	assert_eq('uuid_conflict', $r['body']['error']['code']);
	assert_eq(1, hone("select count(*) c from farmer")['c']);
}

function test_idempotency_keys_are_per_client()
{
	$t1 = login_token(mk_client('field_officer')); $t2 = login_token(mk_client('field_officer')); $key = new_uuid();
	$a = create_farmer($t1, farmer_body(), $key); $b = create_farmer($t2, farmer_body(), $key);
	assert_eq(201, $a['status']); assert_eq(201, $b['status']);
	assert_true($a['body']['data']['uuid'] !== $b['body']['data']['uuid']);
}

function test_validation_errors_are_422_with_field_details()
{
	$t = login_token(mk_client('administrator'));
	$r = create_farmer($t, farmer_body(array('name' => '', 'mobile' => '12', 'email' => 'bad', 'uuid' => 'not-a-uuid')));
	assert_eq(422, $r['status']);
	assert_eq('validation_failed', $r['body']['error']['code']);
	$d = $r['body']['error']['details'];
	assert_true(isset($d['name']) && isset($d['mobile']) && isset($d['email']) && isset($d['uuid']), 'every bad field reported');
	assert_eq(0, hone("select count(*) c from farmer")['c'], 'nothing written');
}

function test_mobile_is_normalised_and_farmer_number_assigned()
{
	$r = create_farmer(login_token(mk_client('administrator')), farmer_body(array('mobile' => '0712 345 678')));
	assert_eq('+254712345678', $r['body']['data']['mobile']);
	assert_true(preg_match('/^F\d{6}$/', $r['body']['data']['farmer_no']) === 1);
	assert_eq('active', $r['body']['data']['status']);
}

function test_create_writes_audit_trail_with_actor()
{
	$c = mk_client('field_officer');
	$r = create_farmer(login_token($c));
	$row = hone("select * from audit_log where action='farmer.create'");
	assert_eq($c['id'], $row['actor_client_id']);
	assert_eq('field_officer', $row['actor_role']);
	assert_eq($r['body']['data']['uuid'], $row['entity_uuid']);
}

function test_field_officer_who_creates_a_farmer_is_assigned_to_it()
{
	$c = mk_client('field_officer');
	$r = create_farmer(login_token($c));
	$f = hone("select id from farmer where uuid=?", array($r['body']['data']['uuid']));
	assert_eq(1, hone("select count(*) c from assignment where client_id=? and entity_type='farmer' and entity_id=?", array((int)$c['id'], (int)$f['id']))['c']);
}

/* ---- contract basics ---- */

function test_unknown_route_404_and_wrong_method_405()
{
	$t = login_token(mk_client('administrator'));
	assert_eq(404, api('GET', '/v1/nothing', $t)['status']);
	assert_eq(404, api('GET', '/v2/farmers', $t)['status'], 'only v1 exists');
	assert_eq(405, api('DELETE', '/v1/farmers', $t)['status']);
}

function test_list_is_paginated()
{
	$t = login_token(mk_client('administrator'));
	for ($i = 0; $i < 5; $i++) { create_farmer($t, farmer_body(array('name' => "F$i"))); }
	$r = api('GET', '/v1/farmers', $t, null, array(), array('per_page' => '2', 'page' => '2'));
	assert_eq(2, count($r['body']['data']));
	assert_eq(5, $r['body']['meta']['total']);
	assert_eq(2, $r['body']['meta']['page']);
	assert_eq(100, ehms_per_page('1000'), 'per_page is capped');
}

function test_counties_reference_data()
{
	$r = api('GET', '/v1/locations/counties', login_token(mk_client('field_officer')));
	assert_eq(200, $r['status']);
	assert_eq(47, count($r['body']['data']));
	assert_eq(401, api('GET', '/v1/locations/counties')['status']);
}

function test_server_errors_do_not_leak_internals()
{
	$r = ehms_api_handle(array('method' => 'POST', 'path' => '/v1/auth/login', 'headers' => array(), 'body' => 'not-an-array', 'query' => array(), 'ip' => '127.0.0.1'));
	assert_eq(400, $r['status']);
	assert_true(strpos(json_encode($r['body']), 'mysqli') === false);
}

function test_only_administrator_holds_legacy_honey_permissions()
{
	foreach (ehms_roles() as $r) {
		$expect = $r === 'administrator';
		assert_eq($expect, ehms_can_role($r, 'beehive', 'read'), "beehive.read for $r");
		assert_eq($expect, ehms_can_role($r, 'report', 'read'), "report.read for $r");
	}
}
