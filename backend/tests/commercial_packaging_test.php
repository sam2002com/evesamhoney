<?php
/* Phase 7C: SKU, packaging runs, finished stock, QR serials, public verification (FR-16). */

/* A released bulk honey lot of about $kg at PROD, made through processing. */
function cg_bulk($t, $kg = 100)
{
	$a = cp_lot($t, $kg);
	$wo = cp_order($t, array(cp_in($a, $kg)))['body']['data']['uuid'];
	cs_post($t, "/v1/processing/orders/$wo/start", array());
	$c = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => $kg)), 'loss_kg' => 0));
	assert_eq(200, $c['status'], json_encode($c['body']));
	$lot = $c['body']['data']['outputs'][0]['lot_uuid'];
	assert_eq(201, cs_sample($t, $lot)['status']);
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'bulk quality approved'))['status']);
	return $lot;
}
function cg_sku($t, $over = array())
{
	$r = cs_post($t, '/v1/skus', array_merge(array('code' => 'H500-' . substr(new_uuid(), 0, 4), 'name' => 'Evesam Honey 500g', 'pack_size_g' => 500, 'shelf_life_days' => 730), $over));
	assert_eq(201, $r['status'], json_encode($r['body']));
	return $r['body']['data']['uuid'];
}
function cg_material($t, $units = 500)
{
	$r = cs_post($t, '/v1/packaging/materials', array('uuid' => new_uuid(), 'name' => 'Jar 500g', 'qty_units' => $units));
	assert_eq(201, $r['status'], json_encode($r['body']));
	return $r['body']['data']['uuid'];
}
function cg_run($t, $sku, $bulk, $mat, $over = array())
{
	return cs_post($t, '/v1/packaging/runs', array_merge(array('uuid' => new_uuid(), 'sku_uuid' => $sku, 'bulk_lot_uuid' => $bulk, 'bulk_kg' => 50, 'packs' => 98, 'material_units' => 100, 'waste_kg' => 1, 'packed_on' => '2027-03-12', 'bulk_location' => 'PROD'), $over));
}

function test_cg_run_consumes_stock_creates_finished_lot_and_serials()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$bulk = cg_bulk($t, 100); $sku = cg_sku($t); $mat = cg_material($t, 500);
	$r = cg_run($t, $sku, $bulk, $mat, array('material_lot_uuid' => $mat));
	assert_eq(201, $r['status'], json_encode($r['body']));
	$v = $r['body']['data'];
	assert_eq(98, $v['packs']);
	assert_eq(49.0, $v['reconciliation']['packed_kg']);
	assert_eq(0.0, $v['reconciliation']['difference_kg']);
	assert_eq(2, $v['reconciliation']['material_waste_units']);
	assert_eq('2029-03-10', $v['expiry_on'], 'best-before from shelf life');
	assert_eq(50.0, api('GET', "/v1/stock/lots/$bulk", $t)['body']['data']['qty_kg']);
	assert_eq(400.0, api('GET', "/v1/stock/lots/$mat", $t)['body']['data']['qty_kg']);
	$fin = api('GET', '/v1/stock/lots/' . $v['finished_lot']['uuid'], $t)['body']['data'];
	assert_eq('finished', $fin['item']); assert_eq('pack', $fin['unit']); assert_eq(98.0, $fin['qty_kg']); assert_eq('released', $fin['status']);
	assert_eq($v['number'], $fin['batch_no']);
	$ser = api('GET', '/v1/packaging/runs/' . $v['uuid'] . '/serials', $t, null, array(), array('per_page' => 100));
	assert_eq(98, $ser['body']['meta']['total']);
	assert_eq(98, count($ser['body']['data']));
	assert_eq(98, (int)hone("select count(distinct qr_token) c from pack_serial")['c']);
}

function test_cg_run_idempotent_and_conflict()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$bulk = cg_bulk($t, 100); $sku = cg_sku($t); $mat = cg_material($t);
	$b = array('uuid' => new_uuid(), 'sku_uuid' => $sku, 'bulk_lot_uuid' => $bulk, 'material_lot_uuid' => $mat, 'bulk_kg' => 10, 'packs' => 20, 'packed_on' => '2027-03-12', 'bulk_location' => 'PROD');
	assert_eq(201, cs_post($t, '/v1/packaging/runs', $b)['status']);
	assert_eq(200, cs_post($t, '/v1/packaging/runs', $b)['status'], 'replay');
	assert_eq(409, cs_post($t, '/v1/packaging/runs', array_merge($b, array('packs' => 19, 'bulk_kg' => 9.5)))['status']);
	assert_eq(1, (int)hone("select count(*) c from packaging_run")['c']);
	assert_eq(20, (int)hone("select count(*) c from pack_serial")['c']);
	assert_eq(90.0, api('GET', "/v1/stock/lots/$bulk", $t)['body']['data']['qty_kg'], 'consumed once');
}

function test_cg_weight_reconciliation_and_stock_guards()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$bulk = cg_bulk($t, 100); $sku = cg_sku($t); $mat = cg_material($t, 50);
	$base = array('material_lot_uuid' => $mat, 'bulk_location' => 'PROD', 'packed_on' => '2027-03-12');
	$x = cg_run($t, $sku, $bulk, $mat, array_merge($base, array('bulk_kg' => 50, 'packs' => 80, 'waste_kg' => 0)));
	assert_eq(422, $x['status']); assert_eq('weight_reconciliation_failed', $x['body']['error']['code']);
	assert_eq(10.0, $x['body']['error']['details']['difference_kg']);
	assert_eq(422, cg_run($t, $sku, $bulk, $mat, array_merge($base, array('bulk_kg' => 100.5, 'packs' => 201, 'waste_kg' => 0)))['status'], 'more than the lot holds');
	assert_eq(422, cg_run($t, $sku, $bulk, $mat, array_merge($base, array('bulk_kg' => 40, 'packs' => 80, 'material_units' => 79)))['status'], 'a unit per pack');
	$short = cg_run($t, $sku, $bulk, $mat, array_merge($base, array('bulk_kg' => 40, 'packs' => 80, 'material_units' => 80, 'waste_kg' => 0)));
	assert_eq(422, $short['status'], 'only 50 jars in stock');
	assert_eq('insufficient_stock', $short['body']['error']['code']);
	assert_eq(100.0, api('GET', "/v1/stock/lots/$bulk", $t)['body']['data']['qty_kg'], 'rolled back: bulk untouched');
	assert_eq(0, (int)hone("select count(*) c from packaging_run")['c'] + (int)hone("select count(*) c from pack_serial")['c']);
	assert_eq(422, cg_run($t, $sku, $bulk, $mat, array_merge($base, array('packs' => 0)))['status']);
}

function test_cg_only_released_bulk_honey_and_active_sku()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$sku = cg_sku($t); $mat = cg_material($t);
	$a = cp_lot($t, 30);
	$wo = cp_order($t, array(cp_in($a, 30)))['body']['data']['uuid'];
	cs_post($t, "/v1/processing/orders/$wo/start", array());
	$q = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 30)), 'loss_kg' => 0))['body']['data']['outputs'][0]['lot_uuid'];
	$base = array('material_lot_uuid' => $mat, 'bulk_location' => 'PROD', 'bulk_kg' => 5, 'packs' => 10, 'waste_kg' => 0);
	assert_eq(422, cg_run($t, $sku, $q, $mat, $base)['status'], 'quarantined bulk refused');
	assert_eq(422, cg_run($t, $sku, $a, $mat, $base)['status'], 'raw honey is not bulk honey');
	$bulk = cg_bulk($t, 20);
	assert_eq(200, api('PATCH', "/v1/skus/$sku", $t, array('status' => 'inactive'))['status']);
	assert_eq(422, cg_run($t, $sku, $bulk, $mat, $base)['status'], 'inactive sku');
	assert_eq(0, (int)hone("select count(*) c from packaging_run")['c']);
}

function test_cg_sku_rules()
{
	$t = cs_tok('administrator');
	$s = cg_sku($t, array('code' => 'SKU1'));
	assert_eq(422, cs_post($t, '/v1/skus', array('code' => 'SKU1', 'name' => 'Dup', 'pack_size_g' => 250))['status'], 'duplicate code');
	assert_eq(422, cs_post($t, '/v1/skus', array('code' => 'X', 'name' => 'Bad', 'pack_size_g' => 0))['status']);
	assert_eq(422, cs_post($t, '/v1/skus', array('code' => 'X', 'name' => 'Bad', 'pack_size_g' => 250.5))['status']);
	assert_eq(1, (int)api('GET', '/v1/skus', $t)['body']['meta']['total']);
}

function test_cg_public_verification_origin_flagging_and_privacy()
{
	lc_clock('2027-05-02');
	$t = cs_tok('administrator');
	$h = fw_ready_hive($t);
	$hv = fw_post($t, "/v1/hives/$h/harvests", fw_harv(array('honey_kg' => 20, 'wax_kg' => 0, 'gross_comb_kg' => 30)));
	assert_eq(201, $hv['status'], json_encode($hv['body']));
	$raw = null;
	foreach (api('GET', '/v1/stock/lots', $t, null, array(), array('item' => 'raw_honey'))['body']['data'] as $l) { $raw = $l['uuid']; }
	cs_sample($t, $raw, array('tested_on' => '2027-05-02'));
	cs_post($t, "/v1/stock/lots/$raw/release", array('reason' => 'quality approved'));
	cs_post($t, '/v1/stock/transfers', array('lot_uuid' => $raw, 'from' => 'FIELD', 'to' => 'MAIN', 'qty_kg' => 20));
	$wo = cp_order($t, array(cp_in($raw, 20)))['body']['data']['uuid'];
	cs_post($t, "/v1/processing/orders/$wo/start", array());
	$bulk = cs_post($t, "/v1/processing/orders/$wo/complete", array('outputs' => array(array('qty_kg' => 20)), 'loss_kg' => 0))['body']['data']['outputs'][0]['lot_uuid'];
	cs_sample($t, $bulk, array('tested_on' => '2027-05-02')); cs_post($t, "/v1/stock/lots/$bulk/release", array('reason' => 'bulk approved'));
	$mat = cg_material($t);
	$run = cg_run($t, cg_sku($t), $bulk, $mat, array('material_lot_uuid' => $mat, 'bulk_kg' => 10, 'packs' => 20, 'waste_kg' => 0, 'packed_on' => '2027-05-02'));
	assert_eq(201, $run['status'], json_encode($run['body']));
	$tok = hone("select qr_token from pack_serial order by id limit 1")['qr_token'];
	$r = api('GET', "/v1/public/verify/$tok", null);
	assert_eq(200, $r['status'], json_encode($r['body']));
	$d = $r['body']['data'];
	assert_eq('approved', $d['status']);
	assert_eq(1, count($d['origin']['counties']));
	assert_eq(false, $d['origin']['includes_purchased_honey']);
	assert_eq(1, $d['times_scanned']);
	$flat = json_encode($d);
	foreach (array('farmer', 'phone', 'gps', 'lat', 'lng') as $leak) { assert_eq(false, stripos($flat, $leak) !== false, "no $leak in public data"); }
	for ($i = 0; $i < 4; $i++) { $d = api('GET', "/v1/public/verify/$tok", null)['body']['data']; }
	assert_eq(5, $d['times_scanned']);
	assert_eq(true, $d['flagged_for_review']);
	assert_eq(404, api('GET', '/v1/public/verify/' . str_repeat('a', 24), null)['status']);
	assert_eq(404, api('GET', '/v1/public/verify/short', null)['status']);
	lc_clock('2027-05-02');
}

function test_cg_packaging_permissions()
{
	lc_clock('2027-03-14');
	$admin = cs_tok('administrator');
	$sku = cg_sku($admin);
	$prod = cs_tok('production_officer'); $store = cs_tok('storekeeper'); $fo = cs_tok('field_officer'); $mgr = cs_tok('management');
	assert_eq(201, cs_post($store, '/v1/packaging/materials', array('name' => 'Lid', 'qty_units' => 10))['status'], 'storekeeper receives material');
	assert_eq(403, cs_post($store, '/v1/skus', array('code' => 'Q', 'name' => 'Q', 'pack_size_g' => 100))['status']);
	assert_eq(201, cs_post($prod, '/v1/skus', array('code' => 'P1', 'name' => 'P', 'pack_size_g' => 100))['status']);
	assert_eq(403, cs_post($store, '/v1/packaging/runs', array('sku_uuid' => $sku))['status']);
	assert_eq(200, api('GET', '/v1/packaging/runs', $mgr)['status']);
	assert_eq(403, api('GET', '/v1/packaging/runs', $fo)['status']);
	assert_eq(401, api('GET', '/v1/skus', null)['status']);
}
