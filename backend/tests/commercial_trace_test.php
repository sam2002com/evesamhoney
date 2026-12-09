<?php
/* Phase 7E: traceability, recall, commercial reports and the AC-05 acceptance flow (FR-13..20). */

/* A delivery released into MAIN: [delivery view, lot uuid, supplier uuid]. */
function ct_delivery($t, $kg, $price, $name)
{
	$s = cs_supplier($t, $name);
	$d = cs_delivery($t, $s, array('net_kg' => $kg, 'unit_price' => $price));
	$lot = $d['lot']['uuid'];
	assert_eq(201, cs_sample($t, $lot)['status']);
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'quality approved'))['status']);
	assert_eq(200, cs_post($t, '/v1/procurement/deliveries/' . $d['uuid'] . '/accept', array())['status']);
	assert_eq(201, cs_post($t, '/v1/stock/transfers', array('lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'MAIN', 'qty_kg' => $kg))['status']);
	return array($d, $lot, $s);
}

/* Two purchased lots (60 kg @ 400 and 40 kg @ 500) blended into 98 kg bulk, packed into 196 x 500 g and 20 packs sold. */
function ct_chain($t)
{
	list($dA, $lotA, $sA) = ct_delivery($t, 60, 400, 'Farmer Group A');
	list($dB, $lotB, $sB) = ct_delivery($t, 40, 500, 'Farmer Group B');
	$wo = cp_order($t, array(cp_in($lotA, 60), cp_in($lotB, 40)));
	assert_eq(201, $wo['status'], json_encode($wo['body']));
	$wu = $wo['body']['data']['uuid'];
	cs_post($t, "/v1/processing/orders/$wu/start", array());
	$c = cs_post($t, "/v1/processing/orders/$wu/complete", array('outputs' => array(array('qty_kg' => 98)), 'loss_kg' => 2));
	assert_eq(200, $c['status'], json_encode($c['body']));
	$bulk = $c['body']['data']['outputs'][0]['lot_uuid'];
	cs_sample($t, $bulk);
	assert_eq(200, cs_post($t, "/v1/stock/lots/$bulk/release", array('reason' => 'bulk approved'))['status']);
	$sku = cg_sku($t, array('list_price' => 600)); $mat = cg_material($t, 300);
	$run = cg_run($t, $sku, $bulk, $mat, array('material_lot_uuid' => $mat, 'bulk_kg' => 98, 'packs' => 196, 'material_units' => 200, 'waste_kg' => 0));
	assert_eq(201, $run['status'], json_encode($run['body']));
	$cust = cd_customer($t);
	$sold = cd_dispatched($t, $cust, $sku, 20);
	return array('dA' => $dA, 'dB' => $dB, 'lotA' => $lotA, 'lotB' => $lotB, 'sA' => $sA, 'sB' => $sB, 'bulk' => $bulk, 'run' => $run['body']['data'], 'sku' => $sku, 'cust' => $cust, 'sold' => $sold, 'wo' => $c['body']['data']);
}

function test_ct_ac05_receive_blend_package_sell_trace_and_reconcile()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$x = ct_chain($t);
	$fin = $x['run']['finished_lot']['uuid'];
	assert_eq(176.0, api('GET', "/v1/stock/lots/$fin", $t)['body']['data']['qty_kg']);
	$serial = hone("select serial from pack_serial order by id limit 1")['serial'];
	$tr = api('GET', "/v1/trace/serial/$serial", $t);
	assert_eq(200, $tr['status'], json_encode($tr['body']));
	$root = $tr['body']['data']['trace'];
	assert_eq('packaging', $root['origin']['type']);
	$blend = $root['inputs'][0];
	assert_eq('processing', $blend['origin']['type']);
	assert_eq(2, count($blend['inputs']), 'the blend traces to both sources');
	$nos = array_map(function ($i) { return $i['origin']['delivery_no']; }, $blend['inputs']);
	sort($nos);
	$want = array($x['dA']['number'], $x['dB']['number']); sort($want);
	assert_eq($want, $nos);
	assert_eq('Farmer Group A', $blend['inputs'][0]['origin']['supplier_name']);
	assert_eq($x['cust'], $tr['body']['data']['distribution'][0]['customer_uuid']);
	foreach (array($x['dA'], $x['dB']) as $d) {
		$down = api('GET', '/v1/trace/deliveries/' . $d['uuid'] . '/down', $t)['body']['data'];
		assert_eq(3, count($down['lots']), 'raw, bulk and finished');
		assert_eq(20, $down['distribution'][0]['packs']);
		assert_eq(176, $down['finished_packs_on_hand']);
	}
	assert_eq(200, api('GET', "/v1/trace/lots/{$x['bulk']}/up", $t)['status']);
	assert_eq(404, api('GET', '/v1/trace/serial/NOPE', $t)['status']);
	/* ledger and payments reconcile */
	assert_eq(0, (int)hone("select count(*) c from (select lot_id from stock_ledger group by lot_id, location_id having sum(qty_kg) < -0.004) x")['c'], 'no negative stock anywhere');
	assert_eq(0.0, round((float)hone("select coalesce(sum(qty_kg),0) q from stock_ledger where item='raw_honey'")['q'], 2), 'raw honey fully consumed by processing');
	assert_eq(0.0, api('GET', '/v1/stock/lots/' . $x['bulk'], $t)['body']['data']['qty_kg']);
	$pa = api('GET', '/v1/suppliers/' . $x['sA'] . '/statement', $t)['body']['data'];
	assert_eq(24000.0, $pa['payable_total']); assert_eq(24000.0, $pa['balance']);
	$p = api('GET', '/v1/payables', $t, null, array(), array('supplier_uuid' => $x['sA']))['body']['data'][0]['uuid'];
	assert_eq(201, cs_post($t, "/v1/payables/$p/payments", array('amount' => 10000, 'method' => 'bank', 'reference' => 'BK1'))['status']);
	assert_eq(14000.0, api('GET', '/v1/suppliers/' . $x['sA'] . '/statement', $t)['body']['data']['balance']);
	$s = api('GET', '/v1/finance/summary', $t)['body']['data'];
	assert_eq(12000.0, $s['revenue_net']);
	assert_eq(true, abs($s['cost_of_goods'] - 4489.8) < 0.05, 'cost of goods ' . $s['cost_of_goods']);
	assert_eq(34000.0, $s['payables']['total_balance']);
}

function test_ct_ac05_rejects_quarantined_and_insufficient_stock()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	$s = cs_supplier($t);
	$q = cs_delivery($t, $s, array('net_kg' => 50))['lot']['uuid'];
	assert_eq(422, cp_order($t, array(cp_in($q, 10, 'QUAR')))['status'], 'quarantined lot cannot be processed');
	list(, $lot) = ct_delivery($t, 10, 400, 'Small Supplier');
	assert_eq(422, cp_order($t, array(cp_in($lot, 10.5)))['status'], 'insufficient stock refused');
	$sku = cg_sku($t, array('list_price' => 600));
	$o = cd_order($t, cd_customer($t, 'Another'), $sku, 5)['body']['data']['uuid'];
	assert_eq(422, cs_post($t, "/v1/sales/orders/$o/confirm", array())['status'], 'no finished stock to sell');
}

function test_ct_recall_quarantines_descendants_blocks_dispatch_and_closes_with_actions()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator'); $qo = cs_tok('quality_officer');
	$x = ct_chain($t);
	$fin = $x['run']['finished_lot']['uuid'];
	$pending = cd_order($t, $x['cust'], $x['sku'], 10)['body']['data']['uuid'];
	assert_eq(200, cs_post($t, "/v1/sales/orders/$pending/confirm", array())['status']);
	$ru = new_uuid();
	$r = cs_post($qo, '/v1/recalls', array('uuid' => $ru, 'lot_uuid' => $x['lotA'], 'reason' => 'pesticide residue reported'));
	assert_eq(201, $r['status'], json_encode($r['body']));
	$v = $r['body']['data'];
	assert_eq(3, count($v['lots']), 'raw lot, blended bulk lot and finished lot');
	foreach ($v['lots'] as $l) { assert_eq('recalled', $l['status']); }
	assert_eq(20, $v['distribution'][0]['packs'], 'customer who received packs');
	assert_eq($pending, $v['blocked_orders'][0]['order_uuid']);
	assert_eq(200, cs_post($qo, '/v1/recalls', array('uuid' => $ru, 'lot_uuid' => $x['lotA'], 'reason' => 'pesticide residue reported'))['status'], 'replay');
	assert_eq(409, cs_post($qo, '/v1/recalls', array('uuid' => $ru, 'lot_uuid' => $x['lotA'], 'reason' => 'different reason entirely'))['status']);
	assert_eq('recalled', api('GET', "/v1/stock/lots/$fin", $t)['body']['data']['status']);
	$d = cs_post($t, "/v1/sales/orders/$pending/dispatch", array());
	assert_eq(422, $d['status']); assert_eq('lot_not_released', $d['body']['error']['code']);
	$o2 = cd_order($t, $x['cust'], $x['sku'], 1)['body']['data']['uuid'];
	assert_eq(422, cs_post($t, "/v1/sales/orders/$o2/confirm", array())['status'], 'recalled stock cannot be reserved');
	$tok = hone("select qr_token from pack_serial order by id limit 1")['qr_token'];
	assert_eq('recalled', api('GET', "/v1/public/verify/$tok", null)['body']['data']['status']);
	$c = cs_post($qo, "/v1/recalls/$ru/close", array('note' => 'all done now'));
	assert_eq(422, $c['status']); assert_eq('recall_open_items', $c['body']['error']['code']);
	assert_eq(422, cs_post($qo, "/v1/recalls/$ru/actions", array('action' => 'stock_disposed'))['status'], 'needs a lot');
	assert_eq(201, cs_post($qo, "/v1/recalls/$ru/actions", array('uuid' => new_uuid(), 'action' => 'customer_notified', 'note' => 'phoned customer'))['status']);
	$disp = cs_post($qo, "/v1/stock/lots/$fin/dispose", array('reason' => 'recalled stock destroyed', 'action' => 'dispose', 'qty_kg' => 176, 'location' => 'MAIN'));
	assert_eq(200, $disp['status'], json_encode($disp['body']));
	$au = new_uuid();
	assert_eq(201, cs_post($qo, "/v1/recalls/$ru/actions", array('uuid' => $au, 'action' => 'stock_disposed', 'lot_uuid' => $fin, 'note' => 'witnessed'))['status']);
	assert_eq(200, cs_post($qo, "/v1/recalls/$ru/actions", array('uuid' => $au, 'action' => 'stock_disposed', 'lot_uuid' => $fin, 'note' => 'witnessed'))['status'], 'replay');
	$ok = cs_post($qo, "/v1/recalls/$ru/close", array('note' => 'all stock destroyed'));
	assert_eq(200, $ok['status'], json_encode($ok['body']));
	assert_eq('closed', $ok['body']['data']['status']);
	assert_eq(422, cs_post($qo, "/v1/recalls/$ru/actions", array('action' => 'note', 'note' => 'late note'))['status'], 'closed recall takes no actions');
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='recall.open'")['c']);
}

function test_ct_commercial_reports_and_exports()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator'); $store = cs_tok('storekeeper'); $acc = cs_tok('accountant'); $fo = cs_tok('field_officer');
	$x = ct_chain($t);
	$r = api('GET', '/v1/commercial-reports/stock_on_hand', $t, null, array(), array('item' => 'finished'))['body'];
	assert_eq(1, $r['meta']['total'], 'only the finished lot holds stock');
	assert_eq(176.0, $r['data']['rows'][0]['qty']);
	$e = api('GET', '/v1/commercial-reports/expiring_stock', $t, null, array(), array('days' => 900))['body'];
	assert_eq(1, $e['meta']['total']);
	assert_eq(0, api('GET', '/v1/commercial-reports/expiring_stock', $t, null, array(), array('days' => 30))['body']['meta']['total']);
	$y = api('GET', '/v1/commercial-reports/production_yield', $t)['body']['data'];
	assert_eq(100.0, $y['totals']['input_kg']); assert_eq(98.0, $y['totals']['output_kg']); assert_eq(0.98, $y['totals']['yield']);
	$s = api('GET', '/v1/commercial-reports/sales_by_sku', $t)['body']['data'];
	assert_eq(20, $s['totals']['packs']); assert_eq(12000.0, $s['totals']['revenue']);
	$rc = api('GET', '/v1/commercial-reports/receivables', $acc)['body']['data'];
	assert_eq(12000.0, $rc['totals']['balance']);
	$csv = api('GET', '/v1/commercial-reports/receivables', $acc, null, array(), array('format' => 'csv'));
	assert_eq(200, $csv['status']);
	assert_eq(true, strpos((string)@$csv['raw'], 'TOTAL') !== false, 'csv has the totals row');
	assert_eq(403, api('GET', '/v1/commercial-reports/receivables', $store, null, array(), array('format' => 'csv'))['status'], 'storekeeper cannot export');
	assert_eq(200, api('GET', '/v1/commercial-reports/stock_on_hand', $store)['status']);
	assert_eq(403, api('GET', '/v1/commercial-reports/stock_on_hand', $fo)['status']);
	assert_eq(404, api('GET', '/v1/commercial-reports/nonsense', $t)['status']);
	assert_eq(403, api('GET', "/v1/trace/lots/{$x['bulk']}/up", $fo)['status']);
	assert_eq(403, cs_post(cs_tok('sales_officer'), '/v1/recalls', array('lot_uuid' => $x['bulk'], 'reason' => 'not allowed here'))['status']);
	assert_eq(200, api('GET', '/v1/recalls', cs_tok('sales_officer'))['status']);
}
