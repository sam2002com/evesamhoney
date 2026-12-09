<?php
/* Phase 5A: inspection (FR-06), harvest + batch + stock receipt (FR-12), sync (FR-22, AC-04). Reuses lifecycle and forecast helpers. */

function fw_post($token, $path, $body, $key = null) { return api('POST', $path, $token, $body, array('Idempotency-Key' => $key ?: new_uuid())); }
function fw_insp($over = array()) { return array_merge(array('uuid' => new_uuid(), 'inspected_on' => '2027-02-15', 'kind' => 'scheduled', 'colony_condition' => 'good', 'queen_observation' => 'eggs_seen', 'comb_condition' => 'intact', 'honey_maturity' => 'approaching', 'next_inspection_on' => '2027-03-01'), $over); }
function fw_harv($over = array()) { return array_merge(array('uuid' => new_uuid(), 'harvested_on' => '2027-05-01', 'honey_kg' => 12.5, 'wax_kg' => 1.5, 'method' => 'smoke', 'comb_condition' => 'intact', 'gross_comb_kg' => 15), $over); }
function fw_ready_hive($token) { $h = fc_producing($token); lc_ready($token, $h, '2027-05-01'); return $h; }
function fw_moves() { return hq("select item,kind,qty_kg from stock_movement order by id"); }

function test_fw_inspection_records_assessment_and_is_idempotent()
{
	lc_clock('2027-02-20');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$b = fw_insp();
	$r = fw_post($a, "/v1/hives/$h/inspections", $b);
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq($b['uuid'], $r['body']['data']['lifecycle_event_uuid'], 'inspection fed the lifecycle as an assessment');
	assert_eq('2027-02-15', lc_view($a, $h)['projection']['last_inspection_on']);
	$again = fw_post($a, "/v1/hives/$h/inspections", $b);
	assert_eq(200, $again['status'], 'replay returns the first result');
	assert_eq(1, (int)hone("select count(*) c from inspection")['c']);
	assert_eq(1, (int)hone("select count(*) c from hive_event where type='ASSESS'")['c']);
	assert_eq(409, fw_post($a, "/v1/hives/$h/inspections", array_merge($b, array('colony_condition' => 'weak')))['status'], 'same uuid, different content');
	assert_eq(1, (int)api('GET', '/v1/inspections', $a)['body']['meta']['total']);
}

function test_fw_inspection_validation_gps_and_scope()
{
	lc_clock('2027-02-20');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$bad = fw_post($a, "/v1/hives/$h/inspections", array('colony_condition' => 'great', 'inspected_on' => '2027-03-01', 'honey_maturity' => 'x'));
	assert_eq(422, $bad['status']);
	foreach (array('colony_condition', 'inspected_on', 'honey_maturity') as $f) { assert_true(isset($bad['body']['error']['details'][$f]), "error on $f"); }
	assert_eq(422, fw_post($a, "/v1/hives/$h/inspections", fw_insp(array('latitude' => -4.0, 'longitude' => 39.6)))['status'], 'manual GPS needs a reason');
	assert_eq(422, fw_post($a, "/v1/hives/$h/inspections", fw_insp(array('latitude' => 10, 'longitude' => 39.6, 'gps_manual_reason' => 'typed')))['status'], 'outside Kenya');
	$ok = fw_post($a, "/v1/hives/$h/inspections", fw_insp(array('latitude' => -4.0, 'longitude' => 39.6, 'gps_accuracy_m' => 6.5, 'gps_captured_at' => '2027-02-15T08:00:00Z')));
	assert_eq(201, $ok['status'], json_encode($ok['body']));
	assert_eq(6.5, $ok['body']['data']['gps']['accuracy_m']);
	assert_eq(201, fw_post($a, "/v1/hives/$h/inspections", fw_insp(array('latitude' => -4.0, 'longitude' => 39.6, 'gps_manual_reason' => 'No signal under canopy')))['status']);
	$o = login_token(mk_client('field_officer'));
	assert_eq(404, fw_post($o, "/v1/hives/$h/inspections", fw_insp())['status'], 'out of scope');
	assert_eq(403, fw_post(login_token(mk_client('customer')), "/v1/hives/$h/inspections", fw_insp())['status']);
	assert_eq(0, count(api('GET', '/v1/inspections', $o)['body']['data']));
}

function test_fw_inspection_cannot_claim_ready_when_the_lifecycle_disagrees_and_saves_nothing()
{
	lc_clock('2027-02-20');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a); lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20'));
	$r = fw_post($a, "/v1/hives/$h/inspections", fw_insp(array('honey_maturity' => 'ready')));
	assert_eq(422, $r['status']);
	assert_eq(0, (int)hone("select count(*) c from inspection")['c'], 'atomic: no inspection without its assessment');
}

function test_fw_harvest_is_atomic_batches_and_receives_stock_once()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	$b = fw_harv();
	$k = new_uuid();
	$r = fw_post($a, "/v1/hives/$h/harvests", $b, $k);
	assert_eq(201, $r['status'], json_encode($r['body']));
	$v = $r['body']['data'];
	assert_true(preg_match('/^B2027-\d{6}$/', $v['batch_no']) === 1, 'batch number');
	assert_eq(12.5, $v['honey_net_kg']);
	assert_eq(array(array('raw_honey', 'receipt', 12.5), array('raw_wax', 'receipt', 1.5)), array_map(function ($m) { return array($m['item'], $m['kind'], (float)$m['qty_kg']); }, fw_moves()));
	$s = fw_post($a, "/v1/hives/$h/harvests", $b, $k);
	assert_eq(201, $s['status'], 'same key replays the stored response');
	assert_eq($v['batch_no'], $s['body']['data']['batch_no']);
	$t = fw_post($a, "/v1/hives/$h/harvests", $b);
	assert_eq(200, $t['status'], 'same harvest uuid with a new key still replays');
	assert_eq($v['batch_no'], $t['body']['data']['batch_no']);
	assert_eq(1, (int)hone("select count(*) c from harvest")['c']);
	assert_eq(2, (int)hone("select count(*) c from stock_movement")['c'], 'exactly one receipt');
	assert_eq(1, (int)hone("select count(*) c from hive_event where type='HARVEST'")['c']);
	assert_eq(409, fw_post($a, "/v1/hives/$h/harvests", array_merge($b, array('honey_kg' => 99, 'gross_comb_kg' => 120)))['status']);
	$tot = api('GET', '/v1/stock/summary', $a)['body']['data'];
	assert_eq(12.5, (float)array_values(array_filter($tot['items'], function ($i) { return $i['item'] === 'raw_honey'; }))[0]['qty_kg']);
}

function test_fw_ac03_comb_condition_sets_next_assessment_and_partial_keeps_cycle_open()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	assert_eq(201, fw_post($a, "/v1/hives/$h/harvests", fw_harv(array('honey_kg' => 5, 'cycle_completed' => false, 'comb_condition' => null)))['status']);
	assert_eq('producing', lc_view($a, $h)['projection']['state']);
	assert_eq(0, (int)hone("select count(*) c from hive_lifecycle where production_cycle_no=2")['c'], 'cycle not closed by a partial harvest');
	assert_eq(201, fw_post($a, "/v1/hives/$h/harvests", fw_harv(array('harvested_on' => '2027-05-01', 'honey_kg' => 7)))['status']);
	assert_eq('2027-06-30', lc_view($a, $h)['projection']['next_task']['due_on'], 'intact comb: +60 days (AC-03)');
	assert_eq(2, (int)hone("select count(*) c from harvest")['c']);
}

function test_fw_harvest_validation_maturity_and_exception_authority()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);                      // producing but never assessed ready
	$r = fw_post($a, "/v1/hives/$h/harvests", fw_harv());
	assert_eq(422, $r['status']);
	assert_eq('maturity_not_confirmed', $r['body']['error']['code']);
	assert_eq(0, (int)hone("select count(*) c from harvest")['c'] + (int)hone("select count(*) c from stock_movement")['c'], 'nothing persisted');
	foreach (array(array('honey_kg' => 0, 'wax_kg' => 0), array('honey_kg' => -1), array('gross_comb_kg' => 5), array('moisture_pct' => 120), array('method' => '')) as $bad) {
		assert_eq(422, fw_post($a, "/v1/hives/$h/harvests", fw_harv($bad))['status'], json_encode($bad));
	}
	$ex = fw_post($a, "/v1/hives/$h/harvests", fw_harv(array('maturity_exception_reason' => 'Flow ending, owner approved early harvest')));
	assert_eq(201, $ex['status'], json_encode($ex['body']));
}

function test_fw_reversal_is_a_compensating_audited_transaction()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	$v = fw_post($a, "/v1/hives/$h/harvests", fw_harv())['body']['data'];
	$o = login_token(mk_client('field_officer'));
	assert_eq(403, fw_post($o, "/v1/harvests/{$v['uuid']}/reverse", array('reason' => 'Entered twice'))['status'], 'administrator only');
	assert_eq(422, fw_post($a, "/v1/harvests/{$v['uuid']}/reverse", array())['status'], 'reason required');
	$r = fw_post($a, "/v1/harvests/{$v['uuid']}/reverse", array('reason' => 'Weighed on the wrong hive'));
	assert_eq(200, $r['status'], json_encode($r['body']));
	assert_eq('reversed', $r['body']['data']['status']);
	assert_eq(0.0, (float)hone("select sum(qty_kg) q from stock_movement")['q'], 'ledger nets to zero');
	assert_eq(4, (int)hone("select count(*) c from stock_movement")['c'], 'history kept, nothing deleted');
	assert_eq(0, (int)hone("select count(*) c from hive_harvest_fact")['c'], 'lifecycle event voided');
	assert_eq(409, fw_post($a, "/v1/harvests/{$v['uuid']}/reverse", array('reason' => 'Again please'))['status']);
	assert_true((int)hone("select count(*) c from audit_log where action='harvest.reverse'")['c'] === 1);
}

function test_fw_images_are_validated_scoped_and_served_with_auth()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	$v = fw_post($a, "/v1/hives/$h/harvests", fw_harv())['body']['data'];
	assert_eq(422, fw_post($a, "/v1/harvests/{$v['uuid']}/images", array('image_base64' => 'AAAA'))['status']);
	$img = fw_post($a, "/v1/harvests/{$v['uuid']}/images", array('uuid' => new_uuid(), 'image_base64' => tiny_png_b64()));
	assert_eq(201, $img['status'], json_encode($img['body']));
	$iu = $img['body']['data']['uuid'];
	assert_eq(1, count(api('GET', "/v1/harvests/{$v['uuid']}/images", $a)['body']['data']));
	$g = api('GET', "/v1/harvests/{$v['uuid']}/images/$iu", $a);
	assert_eq(200, $g['status']); assert_true(isset($g['raw']) && strlen($g['raw']) > 10);
	assert_eq(404, api('GET', "/v1/harvests/{$v['uuid']}/images/$iu", login_token(mk_client('field_officer')))['status'], 'out of scope');
	assert_eq(401, api('GET', "/v1/harvests/{$v['uuid']}/images/$iu")['status']);
}

function test_fw_sync_applies_in_order_replays_and_reports_conflicts_without_overwriting()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	$i1 = fw_insp(array('inspected_on' => '2027-05-01', 'honey_maturity' => 'ready', 'next_inspection_on' => '2027-06-01')); $hv = fw_harv();
	$o1 = new_uuid(); $o2 = new_uuid(); $o3 = new_uuid(); $img = new_uuid();
	$ops = array(
		array('op_uuid' => $o1, 'type' => 'inspection', 'data' => array_merge($i1, array('hive_uuid' => $h))),
		array('op_uuid' => $o2, 'type' => 'harvest', 'depends_on' => $o1, 'data' => array_merge($hv, array('hive_uuid' => $h))),
		array('op_uuid' => $o3, 'type' => 'harvest_image', 'depends_on' => $o2, 'data' => array('owner_uuid' => $hv['uuid'], 'uuid' => $img, 'image_base64' => tiny_png_b64())),
	);
	$r = fw_post($a, '/v1/sync/push', array('ops' => $ops));
	assert_eq(200, $r['status'], json_encode($r['body']));
	$st = array_map(function ($x) { return $x['status']; }, $r['body']['data']['results']);
	assert_eq(array('applied', 'applied', 'applied'), $st, json_encode($r['body']['data']));
	$again = array_map(function ($x) { return $x['status']; }, fw_post($a, '/v1/sync/push', array('ops' => $ops))['body']['data']['results']);
	assert_eq(array('replayed', 'replayed', 'replayed'), $again, 'a retry after a lost response changes nothing');
	assert_eq(1, (int)hone("select count(*) c from harvest")['c']);
	assert_eq(2, (int)hone("select count(*) c from stock_movement")['c']);
	// the server moved on: a second harvest on a hive that is no longer ready is a conflict, never an overwrite
	$c = fw_post($a, '/v1/sync/push', array('ops' => array(array('op_uuid' => new_uuid(), 'type' => 'harvest', 'data' => array_merge(fw_harv(array('harvested_on' => '2027-05-02')), array('hive_uuid' => $h))))));
	assert_eq('conflict', $c['body']['data']['results'][0]['status'], json_encode($c['body']['data']));
	assert_eq(1, (int)hone("select count(*) c from harvest")['c']);
	// same op id, different content
	$d = fw_post($a, '/v1/sync/push', array('ops' => array(array_merge($ops[0], array('data' => array_merge($ops[0]['data'], array('notes' => 'edited')))))));
	assert_eq('conflict', $d['body']['data']['results'][0]['status']);
	// pending / failed dependencies
	$p = fw_post($a, '/v1/sync/push', array('ops' => array(array('op_uuid' => new_uuid(), 'type' => 'inspection', 'depends_on' => new_uuid(), 'data' => fw_insp(array('hive_uuid' => $h))))));
	assert_eq('blocked', $p['body']['data']['results'][0]['status']);
}

function test_fw_sync_blocks_unauthorised_and_out_of_scope_records_and_failed_parents_cascade()
{
	lc_clock('2027-05-02');
	$a = login_token(mk_client('administrator'));
	$h = fw_ready_hive($a);
	$o = login_token(mk_client('field_officer'));
	$op = new_uuid();
	$r = fw_post($o, '/v1/sync/push', array('ops' => array(array('op_uuid' => $op, 'type' => 'harvest', 'data' => array_merge(fw_harv(), array('hive_uuid' => $h))))));
	assert_eq('rejected', $r['body']['data']['results'][0]['status'], 'out of scope looks like not found');
	assert_eq(0, (int)hone("select count(*) c from harvest")['c']);
	$child = fw_post($o, '/v1/sync/push', array('ops' => array(array('op_uuid' => new_uuid(), 'type' => 'harvest_image', 'depends_on' => $op, 'data' => array('owner_uuid' => new_uuid(), 'image_base64' => tiny_png_b64())))));
	assert_eq('dependency_failed', $child['body']['data']['results'][0]['code']);
	$f = login_token(mk_client('farmer'));
	assert_eq(403, fw_post($f, '/v1/sync/push', array('ops' => array()))['status'], 'role without sync permission');
	assert_eq(422, fw_post($a, '/v1/sync/push', array('ops' => array()))['status']);
}

function test_fw_sync_bootstrap_returns_only_assigned_hives()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	fc_producing($a);
	$o = login_token(mk_client('field_officer'));
	assert_eq(1, api('GET', '/v1/sync/bootstrap', $a)['body']['meta']['total']);
	$b = api('GET', '/v1/sync/bootstrap', $o)['body'];
	assert_eq(0, $b['meta']['total']);
	$hv = api('GET', '/v1/sync/bootstrap', $a)['body']['data'][0];
	assert_eq('producing', $hv['state']);
	assert_true(strpos($hv['qr'], 'evesam:hive:') === 0);
}
