<?php
/* Phase 3 slice 3: apiary (FR-04): polygon geofence, override, capacity, image, scope. */

function square($lat = -4.05, $lng = 39.66, $d = 0.01)
{
	return array(array('latitude' => $lat, 'longitude' => $lng), array('latitude' => $lat, 'longitude' => $lng + $d),
		array('latitude' => $lat + $d, 'longitude' => $lng + $d), array('latitude' => $lat + $d, 'longitude' => $lng));
}
function apiary_body($farmUuid, $over = array())
{
	return array_merge(array('farm_uuid' => $farmUuid, 'name' => 'North Apiary', 'latitude' => -4.045, 'longitude' => 39.665,
		'polygon' => square(), 'capacity' => 20, 'established_on' => '2025-01-10'), $over);
}
function create_apiary($token, $body, $key = null)
{
	return api('POST', '/v1/apiaries', $token, $body, array('Idempotency-Key' => $key ?: new_uuid()));
}
function farm_for($token)
{
	$fu = create_farmer($token)['body']['data']['uuid'];
	return create_farm($token, farm_body($fu))['body']['data']['uuid'];
}
function tiny_png_b64($extra = '')
{
	$im = imagecreatetruecolor(8, 8); ob_start(); imagepng($im); $b = ob_get_clean();
	return base64_encode($b . $extra);
}

function test_geometry_point_in_polygon_and_validation()
{
	list($ring, $e) = ehms_polygon_parse(square());
	assert_eq(null, $e);
	assert_true(ehms_point_in_ring(-4.045, 39.665, $ring), 'inside');
	assert_true(!ehms_point_in_ring(-4.06, 39.665, $ring), 'outside');
	assert_true(ehms_point_in_ring(-4.05, 39.665, $ring), 'boundary counts as inside');
	$bowtie = array(array('latitude' => -4.05, 'longitude' => 39.66), array('latitude' => -4.04, 'longitude' => 39.67),
		array('latitude' => -4.05, 'longitude' => 39.67), array('latitude' => -4.04, 'longitude' => 39.66));
	assert_true(ehms_polygon_parse($bowtie)[1] !== null, 'self-intersecting rejected');
	assert_true(ehms_polygon_parse(array_slice(square(), 0, 2))[1] !== null, 'too few points');
	$line = array(array('latitude' => -4.05, 'longitude' => 39.66), array('latitude' => -4.05, 'longitude' => 39.67), array('latitude' => -4.05, 'longitude' => 39.68));
	assert_true(ehms_polygon_parse($line)[1] !== null, 'zero-area rejected');
	$far = square(); $far[0]['latitude'] = 50;
	assert_true(ehms_polygon_parse($far)[1] !== null, 'outside Kenya rejected');
	$closed = square(); $closed[] = $closed[0];
	assert_eq(4, count(ehms_polygon_parse($closed)[0]), 'closed ring stored open');
}

function test_apiary_create_under_farm_is_idempotent_with_generated_number()
{
	$a = login_token(mk_client('administrator'));
	$fm = farm_for($a);
	$b = apiary_body($fm); $k = new_uuid();
	$r = create_apiary($a, $b, $k);
	assert_eq(201, $r['status']);
	assert_eq(201, create_apiary($a, $b, $k)['status']);
	assert_eq(1, (int)hone("select count(*) c from apiary")['c']);
	$d = $r['body']['data'];
	assert_true(preg_match('/^A\d{6}$/', $d['number']) === 1, 'number generated');
	assert_eq(4, count($d['polygon']));
	assert_eq(20, $d['capacity']);
	assert_eq(0, $d['hive_count']);
	assert_eq(1, api('GET', "/v1/farms/$fm", $a)['body']['data']['apiary_count']);
	assert_eq(1, count(api('GET', '/v1/apiaries', $a, null, array(), array('farm_uuid' => $fm))['body']['data']));
	assert_eq(422, create_apiary($a, $b)['status'], 'duplicate name on the same farm');
}

function test_apiary_validation_errors()
{
	$a = login_token(mk_client('administrator'));
	$fm = farm_for($a);
	$e = create_apiary($a, apiary_body($fm, array('name' => 'X', 'capacity' => 0, 'established_on' => '2999-01-01', 'polygon' => array(array('latitude' => 1, 'longitude' => 36)))));
	assert_eq(422, $e['status']);
	foreach (array('name', 'capacity', 'established_on', 'polygon') as $f) { assert_true(isset($e['body']['error']['details'][$f]), "error for $f"); }
	assert_eq(422, create_apiary($a, apiary_body(new_uuid(), array('name' => 'Y')))['status'], 'unknown farm');
}

function test_point_outside_polygon_warns_and_only_authorised_override_with_reason_passes()
{
	$a = login_token(mk_client('administrator'));
	$o = login_token(mk_client('field_officer'));
	$fu = create_farmer($o)['body']['data']['uuid'];
	$fm = create_farm($o, farm_body($fu))['body']['data']['uuid'];
	$out = apiary_body($fm, array('latitude' => -4.2, 'longitude' => 39.9));
	$r = create_apiary($o, $out);
	assert_eq(422, $r['status']);
	assert_eq('outside_geofence', $r['body']['error']['code']);
	assert_eq(403, create_apiary($o, $out + array('override_reason' => 'Boundary is wrong'))['status'], 'field officer cannot override');
	assert_eq(422, create_apiary($a, $out + array('override_reason' => 'no'))['status'], 'reason too short');
	$ok = create_apiary($a, $out + array('override_reason' => 'GPS drift near the boundary'));
	assert_eq(201, $ok['status']);
	assert_eq('GPS drift near the boundary', $ok['body']['data']['geofence_override_reason']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='apiary.geofence_override'")['c']);
}

function test_apiary_patch_rechecks_geofence_and_keeps_untouched_fields()
{
	$a = login_token(mk_client('administrator'));
	$u = create_apiary($a, apiary_body(farm_for($a)))['body']['data']['uuid'];
	$r = api('PATCH', "/v1/apiaries/$u", $a, array('capacity' => 30));
	assert_eq(30, $r['body']['data']['capacity']);
	assert_eq(4, count($r['body']['data']['polygon']));
	$bad = api('PATCH', "/v1/apiaries/$u", $a, array('latitude' => -4.5, 'longitude' => 39.9));
	assert_eq('outside_geofence', $bad['body']['error']['code']);
	assert_eq(200, api('PATCH', "/v1/apiaries/$u", $a, array('latitude' => -4.5, 'longitude' => 39.9, 'override_reason' => 'Relocated colony point'))['status']);
	assert_eq('inactive', api('POST', "/v1/apiaries/$u/deactivate", $a)['body']['data']['status']);
}

function test_apiary_image_is_validated_reencoded_stored_privately_and_served_with_auth()
{
	$a = login_token(mk_client('administrator'));
	$u = create_apiary($a, apiary_body(farm_for($a)))['body']['data']['uuid'];
	assert_eq(422, api('PUT', "/v1/apiaries/$u/image", $a, array('image_base64' => base64_encode('<?php echo 1;')))['status'], 'not an image');
	assert_eq(422, api('PUT', "/v1/apiaries/$u/image", $a, array('image_base64' => '!!!'))['status']);
	$r = api('PUT', "/v1/apiaries/$u/image", $a, array('image_base64' => tiny_png_b64('<?php system($_GET[1]); ?>')));
	assert_eq(200, $r['status']);
	assert_true($r['body']['data']['has_image']);
	$g = api('GET', "/v1/apiaries/$u/image", $a);
	assert_eq('image/png', $g['headers']['Content-Type']);
	assert_true(strpos($g['raw'], '<?php') === false, 'trailing payload stripped by re-encoding');
	assert_true(@imagecreatefromstring($g['raw']) !== false, 'served bytes are a valid image');
	$row = hone("select image from apiary where uuid=?", array($u));
	assert_true(strpos($row['image'], 'storage:') === 0, 'stored outside the web-served uploads folder');
	assert_eq(401, api('GET', "/v1/apiaries/$u/image")['status'], 'no token, no image');
}

function test_apiary_scope_and_permissions()
{
	$o1 = login_token(mk_client('field_officer')); $o2 = login_token(mk_client('field_officer'));
	$fm = farm_for($o1);
	$u = create_apiary($o1, apiary_body($fm))['body']['data']['uuid'];
	assert_eq(404, api('GET', "/v1/apiaries/$u", $o2)['status']);
	assert_eq(404, api('GET', "/v1/apiaries/$u/image", $o2)['status']);
	assert_eq(404, api('PUT', "/v1/apiaries/$u/image", $o2, array('image_base64' => tiny_png_b64()))['status']);
	assert_eq(0, count(api('GET', '/v1/apiaries', $o2)['body']['data']));
	assert_eq(422, create_apiary($o2, apiary_body($fm, array('name' => 'Steal')))['status'], 'cannot add to an unassigned farm');
	$mg = login_token(mk_client('management'));
	assert_eq(1, count(api('GET', '/v1/apiaries', $mg)['body']['data']));
	assert_eq(403, create_apiary($mg, apiary_body($fm, array('name' => 'M')))['status']);
	assert_eq(403, api('POST', "/v1/apiaries/$u/deactivate", $o1)['status']);
	$bk = mk_client('beekeeper'); $bt = login_token($bk);
	assert_eq(0, count(api('GET', '/v1/apiaries', $bt)['body']['data']));
	hq("insert into assignment (client_id,entity_type,entity_id) values (?,'apiary',?)", array((int)$bk['id'], (int)hone("select id from apiary where uuid=?", array($u))['id']));
	assert_eq(1, count(api('GET', '/v1/apiaries', $bt)['body']['data']));
	assert_eq(403, api('PATCH', "/v1/apiaries/$u", $bt, array('capacity' => 5))['status'], 'beekeeper is read-only on apiary master data');
}
