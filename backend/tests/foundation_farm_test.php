<?php
/* Phase 3 slice 2: farm (FR-03): hierarchy, location cascade, GPS, scoped queries. */

function farm_body($farmerUuid, $over = array())
{
	return array_merge(array('farmer_uuid' => $farmerUuid, 'name' => 'Home Farm', 'county_id' => 1, 'area' => 5.5,
		'latitude' => -4.05, 'longitude' => 39.66, 'gps_accuracy_m' => 8), $over);
}
function create_farm($token, $body, $key = null)
{
	return api('POST', '/v1/farms', $token, $body, array('Idempotency-Key' => $key ?: new_uuid()));
}
function seed_locations()
{
	hq("insert into loc_subcounty (county_id,name) values (1,'Changamwe'),(1,'Kisauni'),(2,'Msambweni')");
	$s = hone("select id from loc_subcounty where name='Changamwe'")['id'];
	hq("insert into loc_ward (subcounty_id,name) values (?,'Port Reitz'),(?,'Kipevu')", array($s, $s));
	return (int)$s;
}

function test_farm_is_created_under_a_farmer_and_listed_in_hierarchy()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$r = create_farm($a, farm_body($fu));
	assert_eq(201, $r['status']);
	$d = $r['body']['data'];
	assert_eq($fu, $d['farmer']['uuid']);
	assert_eq('Mombasa', $d['county']);
	assert_eq(5.5, $d['area']);
	assert_eq(0, $d['apiary_count']);
	assert_eq(1, api('GET', "/v1/farmers/$fu", $a)['body']['data']['farm_count']);
	assert_eq(1, count(api('GET', '/v1/farms', $a, null, array(), array('farmer_uuid' => $fu))['body']['data']));
	assert_eq(200, api('GET', '/v1/farms/' . $d['uuid'], $a)['status']);
}

function test_farm_create_is_idempotent_and_validates()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$b = farm_body($fu); $k = new_uuid();
	assert_eq(201, create_farm($a, $b, $k)['status']);
	assert_eq(201, create_farm($a, $b, $k)['status']);
	assert_eq(1, (int)hone("select count(*) c from farm")['c'], 'exactly one farm');
	$e = create_farm($a, farm_body($fu, array('name' => 'X', 'county_id' => 999, 'area' => -1, 'latitude' => 60, 'longitude' => 10)));
	assert_eq(422, $e['status']);
	foreach (array('name', 'county_id', 'area', 'latitude') as $f) { assert_true(isset($e['body']['error']['details'][$f]), "error for $f"); }
	assert_eq(422, create_farm($a, farm_body($fu, array('name' => 'Half GPS', 'longitude' => null)))['status'], 'lat without lng');
	assert_eq(422, create_farm($a, farm_body($fu))['status'], 'duplicate name for same farmer');
}

function test_location_cascade_is_enforced()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$s = seed_locations();
	$ward = (int)hone("select id from loc_ward where name='Kipevu'")['id'];
	$other = (int)hone("select id from loc_subcounty where name='Msambweni'")['id'];
	$ok = create_farm($a, farm_body($fu, array('subcounty_id' => $s, 'ward_id' => $ward)));
	assert_eq(201, $ok['status']);
	assert_eq('Kipevu', $ok['body']['data']['ward']);
	assert_eq(422, create_farm($a, farm_body($fu, array('name' => 'B', 'subcounty_id' => $other)))['status'], 'subcounty of another county');
	assert_eq(422, create_farm($a, farm_body($fu, array('name' => 'C', 'subcounty_id' => $s, 'ward_id' => 99999)))['status'], 'unknown ward');
	assert_eq(2, count(api('GET', '/v1/locations/counties/1/subcounties', $a)['body']['data']));
	assert_eq(2, count(api('GET', "/v1/locations/subcounties/$s/wards", $a)['body']['data']));
}

function test_free_text_location_only_where_reference_data_is_missing()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$r = create_farm($a, farm_body($fu, array('county_id' => 15, 'subcounty' => 'Mwingi', 'ward' => 'Kyuso')));
	assert_eq('Mwingi', $r['body']['data']['subcounty']);
	seed_locations();
	$r2 = create_farm($a, farm_body($fu, array('name' => 'Two', 'subcounty' => 'Invented')));
	assert_eq(201, $r2['status']);
	assert_eq(null, $r2['body']['data']['subcounty'], 'free text ignored once reference data exists');
}

function test_farm_scope_and_permissions()
{
	$c1 = mk_client('field_officer'); $c2 = mk_client('field_officer');
	$o1 = login_token($c1); $o2 = login_token($c2);
	$fu = create_farmer($o1)['body']['data']['uuid'];
	$fid = (int)hone("select id from farmer where uuid=?", array($fu))['id'];
	$fm = create_farm($o1, farm_body($fu))['body']['data']['uuid'];
	assert_eq(404, api('GET', "/v1/farms/$fm", $o2)['status']);
	assert_eq(0, count(api('GET', '/v1/farms', $o2)['body']['data']));
	assert_eq(422, create_farm($o2, farm_body($fu, array('name' => 'Steal')))['status'], 'cannot add a farm to an unassigned farmer');
	assert_eq(404, api('PATCH', "/v1/farms/$fm", $o2, array('name' => 'Hijack'))['status']);
	$mg = login_token(mk_client('management'));
	assert_eq(1, count(api('GET', '/v1/farms', $mg)['body']['data']));
	assert_eq(403, create_farm($mg, farm_body($fu, array('name' => 'M')))['status']);
	$own = login_token(mk_client('farmer', null, array('farmer_id' => $fid)));
	assert_eq(1, count(api('GET', '/v1/farms', $own)['body']['data']));
	assert_eq(403, api('PATCH', "/v1/farms/$fm", $own, array('name' => 'Mine'))['status']);
	$other = login_token(mk_client('farmer', null, array('farmer_id' => $fid + 1000)));
	assert_eq(0, count(api('GET', '/v1/farms', $other)['body']['data']));
	assert_eq(403, api('GET', '/v1/farms', login_token(mk_client('customer')))['status']);
}

function test_beekeeper_sees_only_farms_with_assigned_apiaries()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$f1 = create_farm($a, farm_body($fu))['body']['data']['uuid'];
	create_farm($a, farm_body($fu, array('name' => 'Second')));
	$bk = mk_client('beekeeper'); $bt = login_token($bk);
	assert_eq(0, count(api('GET', '/v1/farms', $bt)['body']['data']));
	$fid = (int)hone("select id from farm where uuid=?", array($f1))['id'];
	hq("insert into apiary (farmid,name,no,uuid) values (?,?,?,?)", array($fid, 'A1', 'A-1', new_uuid()));
	$aid = (int)hone("select id from apiary")['id'];
	hq("insert into assignment (client_id,entity_type,entity_id) values (?,'apiary',?)", array((int)$bk['id'], $aid));
	$l = api('GET', '/v1/farms', $bt)['body']['data'];
	assert_eq(1, count($l));
	assert_eq($f1, $l[0]['uuid']);
	assert_eq(1, api('GET', "/v1/farms/$f1", $bt)['body']['data']['apiary_count']);
}

function test_farm_patch_location_reset_and_deactivation()
{
	$a = login_token(mk_client('administrator'));
	$fu = create_farmer($a)['body']['data']['uuid'];
	$s = seed_locations();
	$fm = create_farm($a, farm_body($fu, array('subcounty_id' => $s)))['body']['data']['uuid'];
	$r = api('PATCH', "/v1/farms/$fm", $a, array('area' => 9));
	assert_eq(9.0, $r['body']['data']['area']);
	assert_eq($s, $r['body']['data']['subcounty_id'], 'untouched fields kept');
	$r = api('PATCH', "/v1/farms/$fm", $a, array('county_id' => 2));
	assert_eq(null, $r['body']['data']['subcounty_id'], 'changing county clears subcounty');
	assert_eq('Kwale', $r['body']['data']['county']);
	assert_eq(2, (int)hone("select count(*) c from audit_log where action='farm.update'")['c'], 'one audit row per patch');
	assert_eq('inactive', api('POST', "/v1/farms/$fm/deactivate", $a)['body']['data']['status']);
	assert_eq(403, api('POST', "/v1/farms/$fm/deactivate", login_token(mk_client('field_officer')))['status']);
	$f2 = create_farmer($a)['body']['data']['uuid'];
	api('POST', "/v1/farmers/$f2/deactivate", $a);
	assert_eq(422, create_farm($a, farm_body($f2))['status'], 'inactive farmer cannot get new farms');
}
