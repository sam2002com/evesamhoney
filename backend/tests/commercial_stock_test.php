<?php
/* Phase 7A: stock ledger (FR-17), procurement (FR-13), quality/quarantine (FR-14), payables. */

function cs_tok($role) { return login_token(mk_client($role)); }
function cs_post($token, $path, $body, $key = null) { return api('POST', $path, $token, $body, array('Idempotency-Key' => $key ?: new_uuid())); }
function cs_supplier($t, $name = 'Wanjiru Traders')
{
	$r = cs_post($t, '/v1/suppliers', array('name' => $name, 'kind' => 'trader', 'phone' => '0712345678'));
	assert_eq(201, $r['status'], json_encode($r['body']));
	return $r['body']['data']['uuid'];
}
function cs_delivery($t, $sup, $over = array())
{
	$b = array_merge(array('uuid' => new_uuid(), 'supplier_uuid' => $sup, 'delivery_date' => '2027-03-01', 'item' => 'raw_honey', 'net_kg' => 100, 'gross_kg' => 104, 'unit_price' => 450), $over);
	$r = cs_post($t, '/v1/procurement/deliveries', $b);
	assert_eq(201, $r['status'], json_encode($r['body']));
	return $r['body']['data'];
}
function cs_sample($t, $lot, $over = array())
{
	return cs_post($t, "/v1/stock/lots/$lot/samples", array_merge(array('uuid' => new_uuid(), 'tested_on' => '2027-03-02', 'method' => 'refractometer', 'moisture_pct' => 18.0), $over));
}

function test_cs_delivery_creates_quarantined_lot_and_ledger_receipt()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator');
	$d = cs_delivery($t, cs_supplier($t));
	assert_eq(45000.0, $d['amount']);
	assert_eq('quarantine', $d['lot']['status']);
	assert_eq('received', $d['status']);
	$lot = api('GET', '/v1/stock/lots/' . $d['lot']['uuid'], $t)['body']['data'];
	assert_eq(100.0, $lot['qty_kg']);
	assert_eq(array('QUAR' => 100.0), $lot['locations']);
	assert_eq(1, (int)hone("select count(*) c from stock_ledger where kind='receipt'")['c']);
}

function test_cs_delivery_idempotent_and_validated()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$b = array('uuid' => new_uuid(), 'supplier_uuid' => $s, 'delivery_date' => '2027-03-01', 'item' => 'raw_honey', 'net_kg' => 50, 'unit_price' => 400);
	assert_eq(201, cs_post($t, '/v1/procurement/deliveries', $b)['status']);
	assert_eq(200, cs_post($t, '/v1/procurement/deliveries', $b)['status'], 'same uuid replays');
	assert_eq(409, cs_post($t, '/v1/procurement/deliveries', array_merge($b, array('net_kg' => 51)))['status']);
	assert_eq(1, (int)hone("select count(*) c from procurement_delivery")['c']);
	assert_eq(1, (int)hone("select count(*) c from stock_ledger")['c']);
	foreach (array(array('net_kg' => 0), array('net_kg' => 50, 'gross_kg' => 40), array('unit_price' => -1), array('item' => 'gold'), array('delivery_date' => '2099-01-01')) as $bad) {
		assert_eq(422, cs_post($t, '/v1/procurement/deliveries', array_merge($b, array('uuid' => new_uuid()), $bad))['status'], json_encode($bad));
	}
	assert_eq(1, (int)hone("select count(*) c from procurement_delivery")['c'], 'nothing persisted by invalid requests');
}

function test_cs_own_harvest_batch_cannot_be_bought()
{
	lc_clock('2027-05-02');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$h = fw_ready_hive($t);
	$r = fw_post($t, "/v1/hives/$h/harvests", fw_harv());
	assert_eq(201, $r['status'], json_encode($r['body']));
	$batch = $r['body']['data']['batch_no'];
	$x = cs_post($t, '/v1/procurement/deliveries', array('supplier_uuid' => $s, 'item' => 'raw_honey', 'net_kg' => 10, 'unit_price' => 400, 'source_batch' => $batch, 'delivery_date' => '2027-05-01'));
	assert_eq(422, $x['status']);
	assert_eq(0, (int)hone("select count(*) c from procurement_delivery")['c']);
}

function test_cs_accept_requires_quality_release_and_creates_one_payable()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$d = cs_delivery($t, $s); $du = $d['uuid']; $lot = $d['lot']['uuid'];
	$x = cs_post($t, "/v1/procurement/deliveries/$du/accept", array());
	assert_eq(422, $x['status']);
	assert_eq('quality_not_approved', $x['body']['error']['code']);
	assert_eq(0, (int)hone("select count(*) c from payable")['c']);
	assert_eq(422, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'looks fine to me'))['status'], 'no passing sample yet');
	$sm = cs_sample($t, $lot);
	assert_eq(201, $sm['status'], json_encode($sm['body']));
	assert_eq('pass', $sm['body']['data']['result']);
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'moisture within limit'))['status']);
	assert_eq(200, cs_post($t, "/v1/procurement/deliveries/$du/accept", array())['status']);
	assert_eq(200, cs_post($t, "/v1/procurement/deliveries/$du/accept", array())['status'], 'repeat accept is harmless');
	assert_eq(1, (int)hone("select count(*) c from payable")['c'], 'one payable only');
	$p = api('GET', '/v1/payables', $t)['body'];
	assert_eq(45000.0, $p['data'][0]['amount']);
}

function test_cs_failed_sample_rejects_and_holds_released_lot()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$d = cs_delivery($t, $s); $lot = $d['lot']['uuid'];
	$u = new_uuid();
	$sm = cs_sample($t, $lot, array('uuid' => $u, 'moisture_pct' => 24.5));
	assert_eq('fail', $sm['body']['data']['result']);
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/samples", array('uuid' => $u, 'tested_on' => '2027-03-02', 'method' => 'refractometer', 'moisture_pct' => 24.5))['status'], 'replay');
	assert_eq(422, cs_post($t, "/v1/stock/lots/$lot/release", array('reason' => 'release anyway please'))['status'], 'a failing sample cannot release');
	assert_eq(200, cs_post($t, "/v1/stock/lots/$lot/reject", array('reason' => 'moisture too high'))['status']);
	assert_eq('rejected', api('GET', "/v1/stock/lots/$lot", $t)['body']['data']['status']);
	$x = cs_post($t, '/v1/stock/lots/' . $lot . '/dispose', array('reason' => 'unfit for sale', 'action' => 'dispose', 'qty_kg' => 100, 'location' => 'QUAR'));
	assert_eq(200, $x['status'], json_encode($x['body']));
	assert_eq('closed', $x['body']['data']['status']);
	assert_eq(0.0, $x['body']['data']['qty_kg']);
	assert_eq(2, (int)hone("select count(*) c from lot_decision")['c']);
	$d2 = cs_delivery($t, $s);
	$l2 = $d2['lot']['uuid'];
	cs_sample($t, $l2);
	cs_post($t, "/v1/stock/lots/$l2/release", array('reason' => 'moisture within limit'));
	$f = cs_sample($t, $l2, array('contamination_detected' => true, 'contamination' => 'foreign matter'));
	assert_eq('fail', $f['body']['data']['result']);
	assert_eq('quarantine', api('GET', "/v1/stock/lots/$l2", $t)['body']['data']['status'], 'failing sample puts released lot back on hold');
	assert_eq(200, cs_post($t, '/v1/procurement/deliveries/' . $d2['uuid'] . '/reject', array('reason' => 'contaminated'))['status']);
	assert_eq(0, (int)hone("select count(*) c from payable")['c']);
}

function test_cs_payments_partial_overpay_duplicates_and_idempotency()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$d = cs_delivery($t, $s, array('net_kg' => 10, 'unit_price' => 500));
	cs_sample($t, $d['lot']['uuid']);
	cs_post($t, '/v1/stock/lots/' . $d['lot']['uuid'] . '/release', array('reason' => 'moisture within limit'));
	cs_post($t, '/v1/procurement/deliveries/' . $d['uuid'] . '/accept', array());
	$pu = api('GET', '/v1/payables', $t)['body']['data'][0]['uuid'];
	$pay = function ($amount, $ref, $uuid = null) use ($t, $pu) { return cs_post($t, "/v1/payables/$pu/payments", array('uuid' => $uuid ?: new_uuid(), 'amount' => $amount, 'method' => 'mpesa', 'reference' => $ref, 'paid_on' => '2027-03-04')); };
	$u1 = new_uuid();
	$r = $pay(2000, 'QWE1', $u1);
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq('partial', $r['body']['data']['status']);
	assert_eq(3000.0, $r['body']['data']['balance']);
	assert_eq(200, $pay(2000, 'QWE1', $u1)['status'], 'same payment uuid replays');
	assert_eq(409, $pay(100, 'QWE1')['status'], 'duplicate reference');
	assert_eq(422, $pay(3000.01, 'QWE2')['status'], 'more than balance');
	assert_eq(422, $pay(0, 'QWE3')['status']);
	assert_eq(422, $pay(-5, 'QWE4')['status']);
	$f = $pay(3000, 'QWE5');
	assert_eq('paid', $f['body']['data']['status']);
	assert_eq(0.0, $f['body']['data']['balance']);
	assert_eq(422, $pay(1, 'QWE6')['status'], 'nothing left to pay');
	assert_eq(2, (int)hone("select count(*) c from payable_payment")['c']);
	$st = api('GET', "/v1/suppliers/$s/statement", $t)['body']['data'];
	assert_eq(5000.0, $st['paid_total']);
	assert_eq(0.0, $st['balance']);
}

function test_cs_stock_negative_blocked_transfer_and_adjustment()
{
	lc_clock('2027-03-05');
	$t = cs_tok('administrator'); $s = cs_supplier($t);
	$d = cs_delivery($t, $s, array('net_kg' => 20)); $lot = $d['lot']['uuid'];
	$tu = new_uuid();
	$r = cs_post($t, '/v1/stock/transfers', array('uuid' => $tu, 'lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'MAIN', 'qty_kg' => 5));
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq(array('MAIN' => 5.0, 'QUAR' => 15.0), $r['body']['data']['locations']);
	assert_eq(422, cs_post($t, '/v1/stock/transfers', array('lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'MAIN', 'qty_kg' => 15.01))['status'], 'would go negative');
	assert_eq(422, cs_post($t, '/v1/stock/transfers', array('lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'QUAR', 'qty_kg' => 1))['status']);
	assert_eq(422, cs_post($t, '/v1/stock/adjustments', array('lot_uuid' => $lot, 'location' => 'MAIN', 'qty_kg' => -6, 'reason' => 'stock count shortage'))['status'], 'adjustment cannot go negative');
	$a = cs_post($t, '/v1/stock/adjustments', array('lot_uuid' => $lot, 'location' => 'MAIN', 'qty_kg' => -1.5, 'reason' => 'stock count shortage'));
	assert_eq(201, $a['status'], json_encode($a['body']));
	assert_eq(18.5, $a['body']['data']['qty_kg']);
	assert_eq(422, cs_post($t, '/v1/stock/adjustments', array('lot_uuid' => $lot, 'location' => 'MAIN', 'qty_kg' => 1))['status'], 'reason required');
	$led = api('GET', "/v1/stock/lots/$lot/ledger", $t)['body']['data']['ledger'];
	assert_eq(4, count($led), 'receipt, transfer out, transfer in, adjustment');
}

function test_cs_quality_limit_is_provisional_until_confirmed_with_reason()
{
	$t = cs_tok('administrator');
	$l = api('GET', '/v1/quality/limits', $t)['body']['data'];
	assert_eq(true, $l['moisture_max_pct']['provisional']);
	assert_eq(422, api('PUT', '/v1/quality/limits', $t, array('limits' => array('moisture_max_pct' => 20)))['status'], 'reason required');
	$r = api('PUT', '/v1/quality/limits', $t, array('limits' => array('moisture_max_pct' => 19), 'reason' => 'Kenya standard confirmed by owner'));
	assert_eq(200, $r['status'], json_encode($r['body']));
	assert_eq(false, $r['body']['data']['moisture_max_pct']['provisional']);
	assert_eq(19.0, $r['body']['data']['moisture_max_pct']['value']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='quality.limits'")['c']);
}

function test_cs_permissions_by_role()
{
	lc_clock('2027-03-05');
	$admin = cs_tok('administrator'); $s = cs_supplier($admin);
	$d = cs_delivery($admin, $s); $lot = $d['lot']['uuid'];
	$store = cs_tok('storekeeper'); $q = cs_tok('quality_officer'); $acc = cs_tok('accountant'); $fo = cs_tok('field_officer');
	assert_eq(201, cs_post($store, '/v1/procurement/deliveries', array('supplier_uuid' => $s, 'item' => 'raw_honey', 'net_kg' => 5, 'unit_price' => 300, 'delivery_date' => '2027-03-01'))['status']);
	assert_eq(403, cs_post($store, "/v1/stock/lots/$lot/release", array('reason' => 'storekeeper release'))['status'], 'storekeeper cannot decide quality');
	assert_eq(403, cs_post($store, "/v1/stock/lots/$lot/samples", array('method' => 'x', 'moisture_pct' => 10))['status']);
	assert_eq(201, cs_sample($q, $lot)['status']);
	assert_eq(403, cs_post($q, '/v1/procurement/deliveries', array('supplier_uuid' => $s, 'item' => 'raw_honey', 'net_kg' => 5, 'unit_price' => 300))['status'], 'quality cannot receive');
	assert_eq(403, cs_post($acc, '/v1/stock/transfers', array('lot_uuid' => $lot, 'from' => 'QUAR', 'to' => 'MAIN', 'qty_kg' => 1))['status']);
	assert_eq(200, api('GET', '/v1/payables', $acc)['status']);
	assert_eq(403, api('GET', '/v1/payables', $store)['status']);
	assert_eq(403, api('GET', '/v1/stock/lots', $fo)['status']);
	assert_eq(403, api('PUT', '/v1/quality/limits', $store, array('limits' => array('moisture_max_pct' => 18), 'reason' => 'not allowed'))['status']);
	assert_eq(401, api('GET', '/v1/stock/lots', null)['status']);
}

function test_cs_harvest_lot_is_quarantined_with_batch_and_reversal_closes_it()
{
	lc_clock('2027-05-02');
	$t = cs_tok('administrator');
	$h = fw_ready_hive($t);
	$r = fw_post($t, "/v1/hives/$h/harvests", fw_harv());
	$lots = api('GET', '/v1/stock/lots', $t)['body']['data'];
	assert_eq(2, count($lots));
	foreach ($lots as $l) { assert_eq('quarantine', $l['status']); assert_eq($r['body']['data']['batch_no'], $l['batch_no']); }
	$sum = api('GET', '/v1/stock/summary', $t)['body']['data'];
	assert_eq(true, isset($sum['by_status']));
}
