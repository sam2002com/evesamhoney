<?php
/* Phase 7D: sales (FR-18) and finance (FR-19). Finished stock comes from procurement at KES 450/kg, so a 500 g pack costs KES 225. */

/* A SKU priced at KES 600 and a finished lot of 98 packs at MAIN. Returns [sku_uuid, run view]. */
function cd_stock($t, $over = array(), $sku = null)
{
	$bulk = cg_bulk($t, 100);
	$sku = $sku ?: cg_sku($t, array('list_price' => 600));
	$mat = cg_material($t, 500);
	$r = cg_run($t, $sku, $bulk, $mat, array_merge(array('material_lot_uuid' => $mat), $over));
	assert_eq(201, $r['status'], json_encode($r['body']));
	return array($sku, $r['body']['data']);
}
function cd_customer($t, $name = 'Naivas Ltd')
{
	$r = cs_post($t, '/v1/customers', array('name' => $name, 'kind' => 'wholesale', 'phone' => '0722000111'));
	assert_eq(201, $r['status'], json_encode($r['body']));
	return $r['body']['data']['uuid'];
}
function cd_order($t, $cust, $sku, $qty, $line = array())
{
	return cs_post($t, '/v1/sales/orders', array('uuid' => new_uuid(), 'customer_uuid' => $cust, 'lines' => array(array_merge(array('sku_uuid' => $sku, 'qty' => $qty), $line))));
}
function cd_dispatched($t, $cust, $sku, $qty)
{
	$o = cd_order($t, $cust, $sku, $qty);
	assert_eq(201, $o['status'], json_encode($o['body']));
	$u = $o['body']['data']['uuid'];
	assert_eq(200, cs_post($t, "/v1/sales/orders/$u/confirm", array())['status']);
	$d = cs_post($t, "/v1/sales/orders/$u/dispatch", array());
	assert_eq(200, $d['status'], json_encode($d['body']));
	return $d['body']['data'];
}
function cd_pay($t, $inv, $amount, $ref, $kind = 'payments', $uuid = null)
{
	return cs_post($t, "/v1/sales/invoices/$inv/$kind", array('uuid' => $uuid ?: new_uuid(), 'amount' => $amount, 'method' => 'mpesa', 'reference' => $ref));
}

function test_cd_order_to_dispatch_totals_stock_and_margin()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku, $run) = cd_stock($t);
	$cust = cd_customer($t);
	$o = cd_order($t, $cust, $sku, 10);
	assert_eq(201, $o['status'], json_encode($o['body']));
	$v = $o['body']['data'];
	assert_eq(6000.0, $v['total']); assert_eq('draft', $v['status']);
	assert_eq(98.0, api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['qty_kg'], 'draft reserves nothing');
	$c = cs_post($t, '/v1/sales/orders/' . $v['uuid'] . '/confirm', array());
	assert_eq('confirmed', $c['body']['data']['status']);
	assert_eq(10, $c['body']['data']['reservations'][0]['qty']);
	assert_eq(6000.0, $c['body']['data']['invoice']['total']);
	$inv = $c['body']['data']['invoice']['uuid'];
	assert_eq(98.0, api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['qty_kg'], 'confirm reserves but does not issue');
	$d = cs_post($t, '/v1/sales/orders/' . $v['uuid'] . '/dispatch', array());
	assert_eq('dispatched', $d['body']['data']['status']);
	assert_eq(88.0, api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['qty_kg']);
	assert_eq(200, cs_post($t, '/v1/sales/orders/' . $v['uuid'] . '/dispatch', array())['status'], 'repeat dispatch is harmless');
	assert_eq(1, (int)hone("select count(*) c from stock_ledger where kind='issue' and ref_type='dispatch'")['c'], 'issued once');
	$p = cd_pay($t, $inv, 2500, 'MP1');
	assert_eq(201, $p['status'], json_encode($p['body']));
	assert_eq('partial', $p['body']['data']['status']);
	assert_eq(3500.0, $p['body']['data']['balance']);
	assert_eq('paid', cd_pay($t, $inv, 3500, 'MP2')['body']['data']['status']);
	$s = api('GET', '/v1/finance/summary', $t)['body']['data'];
	assert_eq(6000.0, $s['revenue_net']); assert_eq(2250.0, $s['cost_of_goods']); assert_eq(3750.0, $s['gross_margin']); assert_eq(62.5, $s['gross_margin_pct']);
	assert_eq(6000.0, $s['cash_received_net']); assert_eq(0.0, $s['receivables']);
}

function test_cd_vat_is_a_setting_and_discount_needs_approval()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator'); $sales = cs_tok('sales_officer');
	list($sku) = cd_stock($t);
	$cust = cd_customer($t);
	assert_eq(200, api('PUT', '/v1/sales/settings', $t, array('settings' => array('vat_rate_pct' => 16), 'reason' => 'VAT confirmed by accountant'))['status']);
	$o = cd_order($t, $cust, $sku, 10, array('discount_pct' => 5));
	assert_eq(5700.0, $o['body']['data']['subtotal'] - $o['body']['data']['discount_total']);
	assert_eq(912.0, $o['body']['data']['tax_total']); assert_eq(6612.0, $o['body']['data']['total']);
	assert_eq(422, cd_order($sales, $cust, $sku, 1, array('discount_pct' => 15))['status'], 'above the limit needs approval');
	assert_eq(201, cd_order($sales, $cust, $sku, 1, array('discount_pct' => 10))['status']);
	assert_eq(201, cd_order($t, $cust, $sku, 1, array('discount_pct' => 15))['status'], 'administrator may approve');
	assert_eq(403, api('PUT', '/v1/sales/settings', $sales, array('settings' => array('max_discount_pct' => 90), 'reason' => 'not mine'))['status']);
}

function test_cd_reservations_prevent_overselling_and_cancel_releases()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku, $run) = cd_stock($t);
	$cust = cd_customer($t);
	$a = cd_order($t, $cust, $sku, 60)['body']['data']['uuid'];
	$b = cd_order($t, $cust, $sku, 60)['body']['data']['uuid'];
	assert_eq(200, cs_post($t, "/v1/sales/orders/$a/confirm", array())['status']);
	$x = cs_post($t, "/v1/sales/orders/$b/confirm", array());
	assert_eq(422, $x['status']); assert_eq('insufficient_stock', $x['body']['error']['code']);
	assert_eq(22, $x['body']['error']['details'][hone("select code from sku")['code']]['short_by']);
	assert_eq('draft', api('GET', "/v1/sales/orders/$b", $t)['body']['data']['status']);
	assert_eq(0, (int)hone("select count(*) c from invoice where order_id=(select id from sales_order where uuid=?)", array($b))['c'], 'no invoice for a failed confirm');
	assert_eq(200, cs_post($t, "/v1/sales/orders/$a/cancel", array('reason' => 'customer changed mind'))['status']);
	assert_eq('void', api('GET', '/v1/sales/invoices', $t)['body']['data'][0]['status']);
	assert_eq(200, cs_post($t, "/v1/sales/orders/$b/confirm", array())['status'], 'released stock can be reserved again');
	assert_eq(422, cs_post($t, "/v1/sales/orders/$a/dispatch", array())['status'], 'cancelled order cannot dispatch');
}

function test_cd_first_expiry_first_out_and_expired_lots_excluded()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku, $late) = cd_stock($t, array('expiry_on' => '2027-12-01'));
	list(, $early) = cd_stock($t, array('expiry_on' => '2027-09-01'), $sku);
	$cust = cd_customer($t);
	$o = cd_order($t, $cust, $sku, 5)['body']['data']['uuid'];
	$c = cs_post($t, "/v1/sales/orders/$o/confirm", array())['body']['data'];
	assert_eq($early['finished_lot']['lot_no'], $c['reservations'][0]['lot_no'], 'earliest expiry first');
	$big = cd_order($t, $cust, $sku, 150)['body']['data']['uuid'];
	$bc = cs_post($t, "/v1/sales/orders/$big/confirm", array());
	assert_eq(200, $bc['status'], json_encode($bc['body']));
	assert_eq(2, count($bc['body']['data']['reservations']), 'spans both lots, earliest first');
	assert_eq(93, $bc['body']['data']['reservations'][0]['qty']);
}

function test_cd_dispatch_blocked_for_recalled_or_expired_lot()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku, $run) = cd_stock($t, array('expiry_on' => '2027-06-01'));
	$cust = cd_customer($t);
	$o = cd_order($t, $cust, $sku, 5)['body']['data']['uuid'];
	cs_post($t, "/v1/sales/orders/$o/confirm", array());
	hq("update stock_lot set status='recalled' where uuid=?", array($run['finished_lot']['uuid']));
	$x = cs_post($t, "/v1/sales/orders/$o/dispatch", array());
	assert_eq(422, $x['status']); assert_eq('lot_not_released', $x['body']['error']['code']);
	assert_eq(98.0, api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['qty_kg']);
	hq("update stock_lot set status='released' where uuid=?", array($run['finished_lot']['uuid']));
	lc_clock('2027-07-01');
	$y = cs_post($t, "/v1/sales/orders/$o/dispatch", array());
	assert_eq('lot_expired', $y['body']['error']['code']);
	$o2 = cd_order($t, $cust, $sku, 1)['body']['data']['uuid'];
	assert_eq(422, cs_post($t, "/v1/sales/orders/$o2/confirm", array())['status'], 'expired stock cannot be reserved');
}

function test_cd_payments_rules()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku) = cd_stock($t);
	$o = cd_order($t, cd_customer($t), $sku, 1)['body']['data']['uuid'];
	$inv = cs_post($t, "/v1/sales/orders/$o/confirm", array())['body']['data']['invoice']['uuid'];
	$u = new_uuid();
	assert_eq(201, cd_pay($t, $inv, 200, 'R1', 'payments', $u)['status']);
	assert_eq(200, cd_pay($t, $inv, 200, 'R1', 'payments', $u)['status'], 'same payment uuid replays');
	assert_eq(409, cd_pay($t, $inv, 50, 'R1')['status'], 'duplicate reference');
	assert_eq(422, cd_pay($t, $inv, 400.01, 'R2')['status'], 'more than the balance');
	assert_eq(422, cd_pay($t, $inv, 0, 'R3')['status']);
	assert_eq(1, (int)hone("select count(*) c from invoice_payment")['c']);
	cs_post($t, "/v1/sales/orders/$o/cancel", array('reason' => 'paid in error'));
	$c = cs_post($t, "/v1/sales/orders/$o/cancel", array('reason' => 'paid in error'));
	assert_eq(422, $c['status'], 'cancel refused while payments exist');
	assert_eq('has_payments', $c['body']['error']['code']);
}

function test_cd_returns_credit_restock_and_refund_authority()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator'); $sales = cs_tok('sales_officer'); $acc = cs_tok('accountant');
	list($sku, $run) = cd_stock($t);
	$cust = cd_customer($t);
	$o = cd_dispatched($t, $cust, $sku, 10);
	$ou = $o['uuid']; $line = $o['lines'][0]['line_id']; $inv = $o['invoice']['uuid'];
	assert_eq(422, cs_post($t, "/v1/sales/orders/$ou/returns", array('reason' => 'x', 'lines' => array(array('line_id' => $line, 'qty' => 1))))['status'], 'reason too short');
	assert_eq(422, cs_post($t, "/v1/sales/orders/$ou/returns", array('reason' => 'damaged jar', 'lines' => array(array('line_id' => $line, 'qty' => 11))))['status'], 'more than sold');
	cd_pay($t, $inv, 6000, 'FULL');
	$rt = array('uuid' => new_uuid(), 'reason' => 'jars leaking', 'restock' => true, 'lines' => array(array('line_id' => $line, 'qty' => 2)));
	$r = cs_post($sales, "/v1/sales/orders/$ou/returns", $rt);
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq(2, $r['body']['data']['lines'][0]['returned_qty']);
	assert_eq(200, cs_post($sales, "/v1/sales/orders/$ou/returns", $rt)['status'], 'replay');
	assert_eq(409, cs_post($sales, "/v1/sales/orders/$ou/returns", array_merge($rt, array('reason' => 'different reason')))['status']);
	$iv = api('GET', "/v1/sales/invoices/$inv", $t)['body']['data'];
	assert_eq(1200.0, $iv['credited']); assert_eq('refund_due', $iv['status']); assert_eq(1200.0, $iv['refund_due']);
	assert_eq(array('MAIN' => 0.0 + 88.0, 'QUAR' => 2.0), array_map('floatval', api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['locations']), 'restocked packs wait in quarantine');
	assert_eq(403, cd_pay($sales, $inv, 100, 'RF0', 'refunds')['status'], 'sales officer cannot refund');
	assert_eq(422, cd_pay($acc, $inv, 1200.01, 'RF1', 'refunds')['status'], 'more than refund due');
	$f = cd_pay($acc, $inv, 1200, 'RF2', 'refunds');
	assert_eq(201, $f['status'], json_encode($f['body']));
	assert_eq('paid', $f['body']['data']['status']);
	$s = api('GET', '/v1/finance/summary', $t)['body']['data'];
	assert_eq(4800.0, $s['revenue_net']); assert_eq(1800.0, $s['cost_of_goods'], 'restocked packs reverse their cost');
}

function test_cd_return_before_dispatch_and_without_restock()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku, $run) = cd_stock($t);
	$cust = cd_customer($t);
	$o = cd_order($t, $cust, $sku, 4)['body']['data'];
	assert_eq(422, cs_post($t, '/v1/sales/orders/' . $o['uuid'] . '/returns', array('reason' => 'not shipped yet', 'lines' => array(array('line_id' => $o['lines'][0]['line_id'], 'qty' => 1))))['status']);
	$d = cd_dispatched($t, $cust, $sku, 4);
	$r = cs_post($t, '/v1/sales/orders/' . $d['uuid'] . '/returns', array('reason' => 'customer unhappy', 'lines' => array(array('line_id' => $d['lines'][0]['line_id'], 'qty' => 1))));
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq(94.0, api('GET', '/v1/stock/lots/' . $run['finished_lot']['uuid'], $t)['body']['data']['qty_kg'], 'no restock, no stock back');
	assert_eq(0, (int)hone("select count(*) c from stock_ledger where kind='return_in'")['c']);
}

function test_cd_expenses_allocation_margins_and_summary()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator'); $acc = cs_tok('accountant');
	list($sku, $run) = cd_stock($t);
	cd_dispatched($t, cd_customer($t), $sku, 10);
	$e = array('uuid' => new_uuid(), 'category' => 'transport', 'amount' => 800, 'expense_on' => '2027-03-13', 'payee' => 'Boda Co', 'reference' => 'TR-1', 'batch_no' => $run['number']);
	$r = cs_post($acc, '/v1/finance/expenses', $e);
	assert_eq(201, $r['status'], json_encode($r['body']));
	assert_eq(200, cs_post($acc, '/v1/finance/expenses', $e)['status'], 'replay');
	assert_eq(409, cs_post($acc, '/v1/finance/expenses', array_merge($e, array('amount' => 900)))['status']);
	assert_eq(422, cs_post($acc, '/v1/finance/expenses', array_merge($e, array('uuid' => new_uuid(), 'batch_no' => 'PK999999')))['status'], 'unknown batch');
	assert_eq(422, cs_post($acc, '/v1/finance/expenses', array('category' => 'magic', 'amount' => 5))['status']);
	assert_eq(422, cs_post($acc, '/v1/finance/expenses', array('category' => 'labour', 'amount' => -5))['status']);
	assert_eq(1, (int)api('GET', '/v1/finance/expenses', $acc)['body']['meta']['total']);
	$s = api('GET', '/v1/finance/summary', $acc)['body']['data'];
	assert_eq(800.0, $s['expenses_total']); assert_eq(3750.0, $s['gross_margin']); assert_eq(2950.0, $s['operating_profit']);
	$out = api('GET', '/v1/finance/summary', $acc, null, array(), array('from' => '2999-01-01'))['body']['data'];
	assert_eq(0.0, $out['revenue_net'], 'date filter');
	$m = api('GET', '/v1/finance/margins', $acc)['body']['data'];
	assert_eq($run['number'], $m['batches'][0]['batch_no']); assert_eq(10, $m['batches'][0]['packs']); assert_eq(3750.0, $m['batches'][0]['gross_margin']);
	assert_eq(800.0, $m['allocated_expenses']['by_batch'][0]['amount']);
}

function test_cd_sales_permissions()
{
	lc_clock('2027-03-14');
	$admin = cs_tok('administrator');
	list($sku) = cd_stock($admin);
	$cust = cd_customer($admin);
	$store = cs_tok('storekeeper'); $fo = cs_tok('field_officer'); $sales = cs_tok('sales_officer'); $mgr = cs_tok('management');
	assert_eq(403, cd_order($store, $cust, $sku, 1)['status'], 'storekeeper cannot sell');
	$o = cd_order($sales, $cust, $sku, 2)['body']['data']['uuid'];
	assert_eq(200, cs_post($sales, "/v1/sales/orders/$o/confirm", array())['status']);
	assert_eq(403, cs_post($sales, "/v1/sales/orders/$o/dispatch", array())['status'], 'sales officer does not dispatch');
	assert_eq(200, cs_post($store, "/v1/sales/orders/$o/dispatch", array())['status'], 'storekeeper dispatches');
	assert_eq(403, api('GET', '/v1/sales/orders', $fo)['status']);
	assert_eq(403, api('GET', '/v1/finance/summary', $sales)['status']);
	assert_eq(200, api('GET', '/v1/finance/summary', $mgr)['status']);
	assert_eq(403, cs_post($mgr, '/v1/finance/expenses', array('category' => 'other', 'amount' => 5))['status']);
	assert_eq(401, api('GET', '/v1/customers', null)['status']);
}
