<?php
/* Phase 3 slice 1: farmer edit, search, deactivation, detail (FR-02). */

function test_farmer_patch_changes_only_supplied_fields_and_audits()
{
	$t = login_token(mk_client('field_officer'));
	$u = create_farmer($t)['body']['data']['uuid'];
	$r = api('PATCH', "/v1/farmers/$u", $t, array('name' => 'New Name', 'uuid' => new_uuid(), 'farmer_no' => 'X'));
	assert_eq(200, $r['status']);
	assert_eq('New Name', $r['body']['data']['name']);
	assert_eq('+254712345678', $r['body']['data']['mobile']);
	assert_eq($u, $r['body']['data']['uuid'], 'uuid immutable');
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='farmer.update' and entity_uuid=?", array($u))['c']);
}

function test_farmer_patch_validates_and_is_scoped_and_permissioned()
{
	$o1 = login_token(mk_client('field_officer')); $o2 = login_token(mk_client('field_officer'));
	$u = create_farmer($o1)['body']['data']['uuid'];
	assert_eq(422, api('PATCH', "/v1/farmers/$u", $o1, array('mobile' => '123'))['status']);
	assert_eq(404, api('PATCH', "/v1/farmers/$u", $o2, array('name' => 'Hijack'))['status']);
	assert_eq(403, api('PATCH', "/v1/farmers/$u", login_token(mk_client('management')), array('name' => 'Nope'))['status']);
}

function test_only_administrator_can_deactivate_and_reactivate_and_history_is_kept()
{
	$o = login_token(mk_client('field_officer'));
	$a = login_token(mk_client('administrator'));
	$u = create_farmer($o)['body']['data']['uuid'];
	assert_eq(403, api('POST', "/v1/farmers/$u/deactivate", $o)['status']);
	$r = api('POST', "/v1/farmers/$u/deactivate", $a);
	assert_eq(200, $r['status']);
	assert_eq('inactive', $r['body']['data']['status']);
	assert_eq(200, api('GET', "/v1/farmers/$u", $a)['status'], 'record still readable');
	assert_eq('active', api('POST', "/v1/farmers/$u/reactivate", $a)['body']['data']['status']);
}

function test_farmer_search_and_status_filter()
{
	$a = login_token(mk_client('administrator'));
	create_farmer($a, farmer_body(array('name' => 'Alpha Farmer', 'mobile' => '0711111111')));
	$u = create_farmer($a, farmer_body(array('name' => 'Beta Farmer', 'mobile' => '0722222222')))['body']['data']['uuid'];
	assert_eq(1, count(api('GET', '/v1/farmers', $a, null, array(), array('q' => 'alpha'))['body']['data']));
	assert_eq(1, count(api('GET', '/v1/farmers', $a, null, array(), array('q' => '0722222222'))['body']['data']));
	assert_eq(0, count(api('GET', '/v1/farmers', $a, null, array(), array('q' => '100%'))['body']['data']), 'wildcards are escaped');
	api('POST', "/v1/farmers/$u/deactivate", $a);
	assert_eq(1, count(api('GET', '/v1/farmers', $a, null, array(), array('status' => 'inactive'))['body']['data']));
	assert_eq(1, count(api('GET', '/v1/farmers', $a, null, array(), array('status' => 'active'))['body']['data']));
}

function test_farmer_detail_reports_linked_farm_count()
{
	$a = login_token(mk_client('administrator'));
	$u = create_farmer($a)['body']['data']['uuid'];
	assert_eq(0, api('GET', "/v1/farmers/$u", $a)['body']['data']['farm_count']);
}
