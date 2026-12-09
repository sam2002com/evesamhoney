<?php
/* Phase 3 slice 4: hive (FR-05): hierarchy, QR, capacity, chronology, geofence, relocation history, image, scope. */

function type_id($code = 'langstroth') { return (int)hone("select id from hive_type where code=?", array($code))['id']; }
function hive_body($apiaryUuid, $over = array())
{
	return array_merge(array('apiary_uuid' => $apiaryUuid, 'type_id' => type_id(), 'installed_on' => '2025-01-10', 'first_arrival_on' => '2025-01-20',
		'settled_on' => '2025-02-01', 'latitude' => -4.045, 'longitude' => 39.665), $over);
}
function create_hive($token, $body, $key = null)
{
	return api('POST', '/v1/hives', $token, $body, array('Idempotency-Key' => $key ?: new_uuid()));
}
function apiary_for($token, $over = array())
{
	return create_apiary($token, apiary_body(farm_for($token), $over))['body']['data']['uuid'];
}

function test_hive_create_is_idempotent_with_number_type_and_qr()
{
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a);
	$b = hive_body($au); $k = new_uuid();
	$r = create_hive($a, $b, $k);
	assert_eq(201, $r['status']);
	assert_eq(201, create_hive($a, $b, $k)['status']);
	assert_eq(1, (int)hone("select count(*) c from beehive")['c'], 'exactly one hive');
	$d = $r['body']['data'];
	assert_true(preg_match('/^H\d{6}$/', $d['number']) === 1);
	assert_eq('Langstroth', $d['type']['name']);
	assert_true(preg_match('/^evesam:hive:[0-9a-f]{24}$/', $d['qr']) === 1, 'opaque QR payload');
	assert_true(strpos($d['qr'], $d['uuid']) === false && strpos($d['qr'], $d['number']) === false, 'QR does not expose uuid or number');
	assert_eq(1, api('GET', "/v1/apiaries/$au", $a)['body']['data']['hive_count']);
	assert_eq(1, count(api('GET', '/v1/hives', $a, null, array(), array('apiary_uuid' => $au))['body']['data']));
	assert_eq(4, count(api('GET', '/v1/hive-types', $a)['body']['data']));
}

function test_scanning_qr_opens_only_authorised_hives_and_regeneration_revokes_old_code()
{
	$o1 = login_token(mk_client('field_officer')); $o2 = login_token(mk_client('field_officer'));
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($o1);
	$h = create_hive($o1, hive_body($au))['body']['data'];
	$tok = substr($h['qr'], strlen('evesam:hive:'));
	assert_eq($h['uuid'], api('GET', "/v1/hives/by-qr/$tok", $o1)['body']['data']['uuid']);
	assert_eq(404, api('GET', "/v1/hives/by-qr/$tok", $o2)['status'], 'unauthorised scan looks like not found');
	assert_eq(404, api('GET', '/v1/hives/by-qr/zzz', $o1)['status']);
	assert_eq(401, api('GET', "/v1/hives/by-qr/$tok")['status']);
	assert_eq(403, api('POST', "/v1/hives/{$h['uuid']}/qr-regenerate", $o1)['status'], 'only administrator regenerates');
	$n = api('POST', "/v1/hives/{$h['uuid']}/qr-regenerate", $a)['body']['data'];
	assert_true($n['qr'] !== $h['qr']);
	assert_eq(404, api('GET', "/v1/hives/by-qr/$tok", $a)['status'], 'old code no longer resolves');
}

function test_hive_validation_and_date_chronology()
{
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a);
	$e = create_hive($a, hive_body($au, array('type_id' => 999, 'installed_on' => '', 'first_arrival_on' => '2999-01-01')));
	assert_eq(422, $e['status']);
	foreach (array('type_id', 'installed_on', 'first_arrival_on') as $f) { assert_true(isset($e['body']['error']['details'][$f]), "error for $f"); }
	$c = create_hive($a, hive_body($au, array('first_arrival_on' => '2025-01-05')));
	assert_true(isset($c['body']['error']['details']['first_arrival_on']), 'arrival before installation');
	$c = create_hive($a, hive_body($au, array('settled_on' => '2025-01-15')));
	assert_true(isset($c['body']['error']['details']['settled_on']), 'settlement before arrival');
	$c = create_hive($a, hive_body($au, array('honey_chamber_on' => '2025-01-30')));
	assert_true(isset($c['body']['error']['details']['honey_chamber_on']), 'chamber before settlement');
	assert_eq(422, create_hive($a, hive_body(new_uuid()))['status'], 'unknown apiary');
	assert_eq(201, create_hive($a, hive_body($au, array('honey_chamber_on' => '2025-03-01', 'queen_excluder_on' => '2025-03-01')))['status']);
}

function test_capacity_is_enforced_on_create_reactivate_and_relocate()
{
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a, array('capacity' => 1));
	$h1 = create_hive($a, hive_body($au))['body']['data']['uuid'];
	$full = create_hive($a, hive_body($au));
	assert_eq(422, $full['status']);
	assert_eq('apiary_full', $full['body']['error']['code']);
	api('POST', "/v1/hives/$h1/deactivate", $a);
	$h2 = create_hive($a, hive_body($au))['body']['data']['uuid'];
	assert_eq('apiary_full', api('POST', "/v1/hives/$h1/reactivate", $a)['body']['error']['code'], 'cannot reactivate into a full apiary');
	$other = apiary_for($a, array('name' => 'Other'));
	assert_eq(201, api('POST', "/v1/hives/$h2/relocate", $a, array('apiary_uuid' => $other, 'reason' => 'Rebalancing'), array('Idempotency-Key' => new_uuid()))['status']);
}

function test_relocation_keeps_identity_records_history_and_is_idempotent()
{
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a);
	$dest = apiary_for($a, array('name' => 'South'));
	$h = create_hive($a, hive_body($au))['body']['data'];
	$k = new_uuid();
	$b = array('apiary_uuid' => $dest, 'moved_on' => '2025-06-01', 'reason' => 'Better forage');
	$r = api('POST', "/v1/hives/{$h['uuid']}/relocate", $a, $b, array('Idempotency-Key' => $k));
	assert_eq(201, $r['status']);
	assert_eq(201, api('POST', "/v1/hives/{$h['uuid']}/relocate", $a, $b, array('Idempotency-Key' => $k))['status']);
	$d = $r['body']['data'];
	assert_eq($h['uuid'], $d['uuid']);
	assert_eq($h['number'], $d['number'], 'number survives the move');
	assert_eq($dest, $d['apiary']['uuid']);
	assert_eq(null, $d['latitude'], 'old coordinates cleared');
	assert_eq(1, $d['relocation_count']);
	$hist = api('GET', "/v1/hives/{$h['uuid']}/history", $a)['body']['data'];
	assert_eq(1, count($hist));
	assert_eq($au, $hist[0]['from']['uuid']);
	assert_eq($dest, $hist[0]['to']['uuid']);
	$bad = api('POST', "/v1/hives/{$h['uuid']}/relocate", $a, array('apiary_uuid' => $dest, 'reason' => 'x'), array('Idempotency-Key' => new_uuid()));
	assert_eq(422, $bad['status']);
	assert_true(isset($bad['body']['error']['details']['apiary_uuid']) && isset($bad['body']['error']['details']['reason']), 'same apiary and short reason rejected');
	assert_eq(1, (int)hone("select count(*) c from hive_relocation")['c']);
}

function test_hive_point_outside_apiary_boundary_needs_authorised_override()
{
	$a = login_token(mk_client('administrator'));
	$o = login_token(mk_client('field_officer'));
	$fu = create_farmer($o)['body']['data']['uuid'];
	$fm = create_farm($o, farm_body($fu))['body']['data']['uuid'];
	$au = create_apiary($o, apiary_body($fm))['body']['data']['uuid'];
	$out = hive_body($au, array('latitude' => -4.3, 'longitude' => 39.9));
	$r = create_hive($o, $out);
	assert_eq('outside_geofence', $r['body']['error']['code']);
	assert_eq(403, create_hive($o, $out + array('override_reason' => 'Hive on the neighbouring plot'))['status']);
	$ok = create_hive($a, $out + array('override_reason' => 'Hive on the neighbouring plot'));
	assert_eq(201, $ok['status']);
	assert_eq('Hive on the neighbouring plot', $ok['body']['data']['geofence_override_reason']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='hive.geofence_override'")['c']);
}

function test_hive_patch_keeps_untouched_fields_and_status_rules()
{
	$a = login_token(mk_client('administrator'));
	$h = create_hive($a, hive_body(apiary_for($a)))['body']['data'];
	$other = type_id('log');
	$r = api('PATCH', "/v1/hives/{$h['uuid']}", $a, array('type_id' => $other, 'number' => 'HACK', 'apiary_uuid' => new_uuid()));
	assert_eq(200, $r['status']);
	assert_eq('Log hive', $r['body']['data']['type']['name']);
	assert_eq($h['number'], $r['body']['data']['number'], 'number immutable');
	assert_eq($h['apiary']['uuid'], $r['body']['data']['apiary']['uuid'], 'apiary changes only through relocate');
	assert_eq('2025-01-10', $r['body']['data']['installed_on']);
	$d = api('PATCH', "/v1/hives/{$h['uuid']}", $a, array('honey_chamber_on' => '2025-03-15'));
	assert_eq(422, $d['status'], 'dates are owned by the lifecycle ledger');
	assert_eq('use_lifecycle_events', $d['body']['error']['code']);
	assert_eq('inactive', api('POST', "/v1/hives/{$h['uuid']}/deactivate", $a)['body']['data']['status']);
	assert_eq('active', api('POST', "/v1/hives/{$h['uuid']}/reactivate", $a)['body']['data']['status']);
	hq("update beehive set status='retired' where uuid=?", array($h['uuid']));
	assert_eq('invalid_state', api('POST', "/v1/hives/{$h['uuid']}/deactivate", $a)['body']['error']['code']);
}

function test_hive_image_pipeline_and_auth()
{
	$a = login_token(mk_client('administrator'));
	$h = create_hive($a, hive_body(apiary_for($a)))['body']['data']['uuid'];
	assert_eq(422, api('PUT', "/v1/hives/$h/image", $a, array('image_base64' => base64_encode('<?php echo 1;')))['status']);
	$r = api('PUT', "/v1/hives/$h/image", $a, array('image_base64' => tiny_png_b64('<?php system($_GET[1]); ?>')));
	assert_eq(200, $r['status']);
	$g = api('GET', "/v1/hives/$h/image", $a);
	assert_eq('image/png', $g['headers']['Content-Type']);
	assert_true(strpos($g['raw'], '<?php') === false, 'payload stripped');
	assert_eq(401, api('GET', "/v1/hives/$h/image")['status']);
}

function test_hive_scope_and_permissions()
{
	$o1 = login_token(mk_client('field_officer')); $o2 = login_token(mk_client('field_officer'));
	$au = apiary_for($o1);
	$h = create_hive($o1, hive_body($au))['body']['data']['uuid'];
	assert_eq(404, api('GET', "/v1/hives/$h", $o2)['status']);
	assert_eq(0, count(api('GET', '/v1/hives', $o2)['body']['data']));
	assert_eq(404, api('GET', "/v1/hives/$h/history", $o2)['status']);
	assert_eq(404, api('PATCH', "/v1/hives/$h", $o2, array('honey_chamber_on' => '2025-03-01'))['status']);
	assert_eq(422, create_hive($o2, hive_body($au))['status'], 'cannot add to an unassigned apiary');
	$mg = login_token(mk_client('management'));
	assert_eq(1, count(api('GET', '/v1/hives', $mg)['body']['data']));
	assert_eq(403, create_hive($mg, hive_body($au))['status']);
	assert_eq(403, api('POST', "/v1/hives/$h/deactivate", $o1)['status']);
	$bk = mk_client('beekeeper'); $bt = login_token($bk);
	assert_eq(0, count(api('GET', '/v1/hives', $bt)['body']['data']));
	hq("insert into assignment (client_id,entity_type,entity_id) values (?,'apiary',?)", array((int)$bk['id'], (int)hone("select id from apiary where uuid=?", array($au))['id']));
	assert_eq(1, count(api('GET', '/v1/hives', $bt)['body']['data']));
	assert_eq(403, api('POST', "/v1/hives/$h/relocate", $bt, array('apiary_uuid' => $au, 'reason' => 'abc'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(403, api('GET', '/v1/hives', login_token(mk_client('customer')))['status']);
}
