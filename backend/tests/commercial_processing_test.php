<?php
/* Phase 7B: processing work orders, genealogy, mass balance (FR-15). */

/* A released raw-honey lot of $kg at MAIN. */
function cp_lot($t, $kg = 100, $item = 'raw_honey')
{
	$s = cs_supplier($t, 'Supplier ' . substr(new_uuid(), 0, 6));
	$d = cs_delivery($t, $s, array('net_kg' => $kg, 'item' => $item));
	$lot = $d['lot']['uuid'];
	cs_sample($t, $lot, $item === 'raw_honey' ? array() : array('moisture_pct' => null));
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'quality approved'))['status']);
	assert_eq(201, cs_post($t, '/v1/stock/transfers', array('lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'MAIN', 'qty_kg' => $kg))['status']);
	return $lot;
}
function cp_order($t, $inputs, $over = array())
{
	return cs_post($t, '/v1/processing/orders', array_merge(array('uuid' => new_uuid(), 'planned_on' => '2027-03-10', 'operator' => 'J. Otieno', 'inputs' => $inputs), $over));
}
function cp_in($lot, $qty, $loc = 'MAIN') { return array('lot_uuid' => $lot, 'location' => $loc, 'qty_kg' => $qty); }

function test_cp_full_flow_with_genealogy_and_yield()
{
	lc_clock('2027-03-12');
	$t = cs_tok('administrator');
	$a = cp_lot($t, 60); $b = cp_lot($t, 40);
	$o = cp_order($t, array(cp_in($a, 60), cp_in($b, 30)));
	assert_eq(201, $o['status'], json_encode($o['body']));
	$wo = $o['body']['data']['uuid'];
	assert_eq('draft', $o['body']['data']['status']);
	assert_eq(90.0, $o['body']['data']['input_kg']);
	assert_eq(60.0, api('GET', "/v1/stock/lots/$a", $t)['body']['data']['qty_kg'], 'a draft does not move stock');
	$s = cs_post($t, "/v1/processing/orders/$wo/start", array());
	assert_eq(200, $s['status'], json_encode($s['body']));
	assert_eq('in_progress', $s['body']['data']['status']);
	assert_eq(0.0, api('GET', "/v1/stock/lots/$a", $t)['body']['data']['qty_kg'], 'inputs issued');
	assert_eq(10.0, api('GET', "/v1/stock/lots/$b", $t)['body']['data']['qty_kg']);
	foreach (array('extraction', 'filtering', 'settling') as $k) { assert_eq(201, cs_post($t, "/v1/processing/orders/$wo/steps", array('kind' => $k, 'performed_on' => '2027-03-11', 'operator' => 'J. Otieno'))['status']); }
	$c = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 50), array('qty_kg' => 35)), 'loss_kg' => 5));
	assert_eq(200, $c['status'], json_encode($c['body']));
	$v = $c['body']['data'];
	assert_eq('completed', $v['status']);
	assert_eq(85.0, $v['output_kg']);
	assert_eq(94.44, $v['yield_pct']);
	assert_eq(2, count($v['outputs']));
	assert_eq(2, count($v['inputs']));
	assert_eq(3, count($v['steps']));
	$lot = api('GET', '/v1/stock/lots/' . $v['outputs'][0]['lot_uuid'], $t)['body']['data'];
	assert_eq('bulk_honey', $lot['item']);
	assert_eq('quarantine', $lot['status']);
	assert_eq(array('PROD' => 50.0), $lot['locations']);
	assert_eq($v['number'], $lot['batch_no']);
	$again = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 1)), 'loss_kg' => 0));
	assert_eq(200, $again['status'], 'repeat complete returns the finished order');
	assert_eq(85.0, $again['body']['data']['output_kg']);
	assert_eq(2, (int)hone("select count(*) c from work_order_output")['c'], 'no duplicate output lots');
}

function test_cp_mass_balance_tolerance_enforced()
{
	lc_clock('2027-03-12');
	$t = cs_tok('administrator');
	$a = cp_lot($t, 100);
	$wo = cp_order($t, array(cp_in($a, 100)))['body']['data']['uuid'];
	cs_post($t, "/v1/processing/orders/$wo/start", array());
	$x = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 80)), 'loss_kg' => 5));
	assert_eq(422, $x['status']);
	assert_eq('mass_balance_failed', $x['body']['error']['code']);
	assert_eq(15.0, $x['body']['error']['details']['difference_kg']);
	$y = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 120)), 'loss_kg' => 0));
	assert_eq(422, $y['status'], 'output cannot exceed input beyond tolerance');
	assert_eq(0, (int)hone("select count(*) c from work_order_output")['c'], 'nothing persisted');
	assert_eq('in_progress', api('GET', "/v1/processing/orders/$wo", $t)['body']['data']['status']);
	$ok = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 97)), 'loss_kg' => 2));
	assert_eq(200, $ok['status'], 'within 2% tolerance');
}

function test_cp_inputs_must_be_released_enough_and_single_family()
{
	lc_clock('2027-03-12');
	$t = cs_tok('administrator');
	$s = cs_supplier($t);
	$q = cs_delivery($t, $s, array('net_kg' => 50))['lot']['uuid'];
	$r = cp_order($t, array(cp_in($q, 10, 'QUAR')));
	assert_eq(422, $r['status'], 'quarantined lot refused');
	$a = cp_lot($t, 20);
	assert_eq(422, cp_order($t, array(cp_in($a, 20.01)))['status'], 'more than available');
	assert_eq(422, cp_order($t, array(cp_in($a, 5), cp_in($a, 5)))['status'], 'duplicate lot');
	assert_eq(422, cp_order($t, array())['status']);
	$w = cp_lot($t, 10, 'raw_wax');
	assert_eq(422, cp_order($t, array(cp_in($a, 5), cp_in($w, 5)))['status'], 'honey and wax not mixed');
	assert_eq(201, cp_order($t, array(cp_in($w, 10)))['status']);
	assert_eq(0, (int)hone("select count(*) c from stock_ledger where kind='issue'")['c']);
}

function test_cp_competing_orders_cannot_overdraw_and_cancel_restores()
{
	lc_clock('2027-03-12');
	$t = cs_tok('administrator');
	$a = cp_lot($t, 100);
	$w1 = cp_order($t, array(cp_in($a, 70)))['body']['data']['uuid'];
	$w2 = cp_order($t, array(cp_in($a, 70)))['body']['data']['uuid'];
	assert_eq(200, cs_post($t, "/v1/processing/orders/$w1/start", array())['status']);
	$x = cs_post($t, "/v1/processing/orders/$w2/start", array());
	assert_eq(422, $x['status'], 'second start would overdraw the lot');
	assert_eq('insufficient_stock', $x['body']['error']['code']);
	assert_eq('draft', api('GET', "/v1/processing/orders/$w2", $t)['body']['data']['status']);
	assert_eq(30.0, api('GET', "/v1/stock/lots/$a", $t)['body']['data']['qty_kg']);
	assert_eq(422, cs_post($t, "/v1/processing/orders/$w1/cancel", array('reason' => 'x'))['status'], 'reason too short');
	assert_eq(200, cs_post($t, "/v1/processing/orders/$w1/cancel", array('reason' => 'wrong lot selected'))['status']);
	assert_eq(100.0, api('GET', "/v1/stock/lots/$a", $t)['body']['data']['qty_kg'], 'cancel returns the issued stock');
	assert_eq(200, cs_post($t, "/v1/processing/orders/$w2/start", array())['status']);
	assert_eq(422, cs_post($t, "/v1/processing/orders/$w1/start", array())['status'], 'cancelled order cannot start');
}

function test_cp_steps_validation_and_idempotency_and_tolerance_setting()
{
	lc_clock('2027-03-12');
	$t = cs_tok('administrator');
	$a = cp_lot($t, 10);
	$b = array('uuid' => new_uuid(), 'inputs' => array(cp_in($a, 10)), 'planned_on' => '2027-03-10');
	assert_eq(201, cs_post($t, '/v1/processing/orders', $b)['status']);
	assert_eq(200, cs_post($t, '/v1/processing/orders', $b)['status'], 'same uuid replays');
	assert_eq(409, cs_post($t, '/v1/processing/orders', array_merge($b, array('planned_on' => '2027-03-11')))['status']);
	assert_eq(1, (int)hone("select count(*) c from work_order")['c']);
	$wo = $b['uuid'];
	assert_eq(422, cs_post($t, "/v1/processing/orders/$wo/steps", array('kind' => 'extraction'))['status'], 'not started yet');
	cs_post($t, "/v1/processing/orders/$wo/start", array());
	assert_eq(422, cs_post($t, "/v1/processing/orders/$wo/steps", array('kind' => 'dancing'))['status']);
	$su = new_uuid(); $sb = array('uuid' => $su, 'kind' => 'blending', 'performed_on' => '2027-03-11');
	assert_eq(201, cs_post($t, "/v1/processing/orders/$wo/steps", $sb)['status']);
	assert_eq(200, cs_post($t, "/v1/processing/orders/$wo/steps", $sb)['status']);
	assert_eq(1, (int)hone("select count(*) c from work_order_step")['c']);
	$s = api('GET', '/v1/processing/settings', $t)['body']['data'];
	assert_eq(true, $s['mass_balance_tolerance_pct']['provisional']);
	assert_eq(422, api('PUT', '/v1/processing/settings', $t, array('settings' => array('mass_balance_tolerance_pct' => 1)))['status'], 'reason required');
	$u = api('PUT', '/v1/processing/settings', $t, array('settings' => array('mass_balance_tolerance_pct' => 0.5), 'reason' => 'Approved by owner 2027'));
	assert_eq(200, $u['status'], json_encode($u['body']));
	assert_eq(false, $u['body']['data']['mass_balance_tolerance_pct']['provisional']);
	$x = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 9.8)), 'loss_kg' => 0));
	assert_eq(422, $x['status'], '2% difference is outside the new 0.5% tolerance');
}

function test_cp_permissions()
{
	lc_clock('2027-03-12');
	$admin = cs_tok('administrator');
	$a = cp_lot($admin, 10);
	$prod = cs_tok('production_officer'); $store = cs_tok('storekeeper'); $fo = cs_tok('field_officer'); $acc = cs_tok('accountant');
	$o = cp_order($prod, array(cp_in($a, 10)));
	assert_eq(201, $o['status'], json_encode($o['body']));
	$wo = $o['body']['data']['uuid'];
	assert_eq(403, cp_order($store, array(cp_in($a, 1)))['status']);
	assert_eq(200, api('GET', "/v1/processing/orders/$wo", $store)['status'], 'storekeeper can read');
	assert_eq(403, cs_post($store, "/v1/processing/orders/$wo/start", array())['status']);
	assert_eq(403, api('GET', '/v1/processing/orders', $fo)['status']);
	assert_eq(403, api('GET', '/v1/processing/orders', $acc)['status']);
	assert_eq(403, api('PUT', '/v1/processing/settings', $prod, array('settings' => array('mass_balance_tolerance_pct' => 5), 'reason' => 'trying it'))['status']);
	assert_eq(200, cs_post($prod, "/v1/processing/orders/$wo/start", array())['status']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='processing.start'")['c']);
}
