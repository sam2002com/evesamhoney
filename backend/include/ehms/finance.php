<?php
/* Phase 7D: expenses with farm/apiary/batch allocation, margins and operating profit (FR-19). Not a statutory accounting system.
   Costing rule (provisional until the owner approves it): see ehms_lot_cost_per_kg in sales.php. Revenue is net of tax and counted when an order is dispatched, less credit notes. */

const EHMS_EXPENSE_CATEGORIES = array('labour', 'transport', 'packaging', 'utilities', 'equipment', 'marketing', 'other');

function ehms_expense_view($r)
{
	return array('uuid' => $r['uuid'], 'number' => $r['no'], 'category' => $r['category'], 'amount' => (float)$r['amount'], 'expense_on' => $r['expense_on'], 'payee' => $r['payee'], 'reference' => $r['reference'], 'description' => $r['description'],
		'farm_uuid' => $r['farm_uuid'], 'apiary_uuid' => $r['apiary_uuid'], 'batch_no' => $r['batch_no'], 'currency' => 'KES');
}

const EHMS_EXPENSE_SELECT = "select e.*,f.uuid farm_uuid,a.uuid apiary_uuid from expense e left join farm f on f.id=e.farm_id left join apiary a on a.id=e.apiary_id";

function ehms_expense_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['category'])) { $w .= " and e.category=?"; $p[] = (string)$q['category']; }
	if (!empty($q['batch_no'])) { $w .= " and e.batch_no=?"; $p[] = (string)$q['batch_no']; }
	if (!empty($q['from']) && ehms_lc_valid_date($q['from'])) { $w .= " and e.expense_on>=?"; $p[] = $q['from']; }
	if (!empty($q['to']) && ehms_lc_valid_date($q['to'])) { $w .= " and e.expense_on<=?"; $p[] = $q['to']; }
	$total = (int)hone("select count(*) c from expense e" . $w, $p)['c'];
	$sum = (float)hone("select coalesce(sum(amount),0) s from expense e" . $w, $p)['s'];
	$rows = hq(EHMS_EXPENSE_SELECT . $w . " order by e.expense_on desc, e.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_expense_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total, 'amount' => round($sum, 2), 'currency' => 'KES'));
}

function ehms_expense_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$cat = isset($in['category']) ? $in['category'] : '';
	if (!in_array($cat, EHMS_EXPENSE_CATEGORIES, true)) { $err['category'] = 'Use ' . implode(', ', EHMS_EXPENSE_CATEGORIES) . '.'; }
	$amount = isset($in['amount']) && is_numeric($in['amount']) ? round((float)$in['amount'], 2) : null;
	if ($amount === null || $amount <= 0 || $amount > 1000000000) { $err['amount'] = 'Amount must be a positive number.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['expense_on']) && $in['expense_on'] !== '' ? $in['expense_on'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['expense_on'] = 'Enter a valid date that is not in the future.'; }
	$payee = ehms_fw_text($in, 'payee', 120, $err); $ref = ehms_fw_text($in, 'reference', 60, $err); $desc = ehms_fw_text($in, 'description', 255, $err);
	$farm = null; $apiary = null;
	if (!empty($in['farm_uuid'])) { $farm = ehms_is_uuid((string)$in['farm_uuid']) ? hone("select id from farm where uuid=?", array(strtolower((string)$in['farm_uuid']))) : null; if (!$farm) { $err['farm_uuid'] = 'Farm not found.'; } }
	if (!empty($in['apiary_uuid'])) { $apiary = ehms_is_uuid((string)$in['apiary_uuid']) ? hone("select id from apiary where uuid=?", array(strtolower((string)$in['apiary_uuid']))) : null; if (!$apiary) { $err['apiary_uuid'] = 'Apiary not found.'; } }
	$batch = ehms_fw_text($in, 'batch_no', 30, $err);
	if ($batch !== null && !hone("select id from harvest where batch_no=? union select id from packaging_run where no=? union select id from work_order where no=? union select id from procurement_delivery where no=?", array($batch, $batch, $batch, $batch))) { $err['batch_no'] = 'Unknown batch number.'; }
	ehms_fw_err($err);
	$hash = ehms_fw_hash('exp', array($cat, $amount, $on, $payee, $ref, $desc, $farm ? $farm['id'] : null, $apiary ? $apiary['id'] : null, $batch));
	$dup = hone("select id,request_hash from expense where uuid=?", array($uuid));
	if ($dup) {
		if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'An expense with this UUID already exists with different content.'); }
		return array(ehms_expense_view(hone(EHMS_EXPENSE_SELECT . " where e.id=?", array((int)$dup['id']))), true);
	}
	$r = hq("insert into expense (uuid,category,amount,expense_on,payee,reference,description,farm_id,apiary_id,batch_no,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?,?)",
		array($uuid, $cat, $amount, $on, $payee, $ref, $desc, $farm ? (int)$farm['id'] : null, $apiary ? (int)$apiary['id'] : null, $batch, $hash, (int)$actor['id'], ehms_utc_now()));
	hq("update expense set no=? where id=?", array(sprintf('EX%06d', (int)$r[1]), (int)$r[1]));
	ehms_audit($actor, 'finance.expense', 'expense', $uuid, array('category' => $cat, 'amount' => $amount), $ip);
	return array(ehms_expense_view(hone(EHMS_EXPENSE_SELECT . " where e.id=?", array((int)$r[1]))), false);
}

function ehms_finance_range($q)
{
	$from = !empty($q['from']) && ehms_lc_valid_date($q['from']) ? $q['from'] : '1970-01-01';
	$to = !empty($q['to']) && ehms_lc_valid_date($q['to']) ? $q['to'] : '2999-12-31';
	return array($from, $to);
}

/* One query set; every figure is derived from orders, invoices, payments, expenses and payables, never stored. */
function ehms_finance_summary($q)
{
	list($from, $to) = ehms_finance_range($q);
	$d = " o.status='dispatched' and date(o.dispatched_at)>=? and date(o.dispatched_at)<=?"; $dp = array($from, $to);
	$rev = hone("select coalesce(sum(l.net_amount),0) r, coalesce(sum(l.qty*l.cogs_unit),0) c from sales_order_line l join sales_order o on o.id=l.order_id where" . $d, $dp);
	$ret = hone("select coalesce(sum(r.credit_net),0) c from sales_return r join sales_order o on o.id=r.order_id where" . $d, $dp);
	$retCogs = hone("select coalesce(sum(l.restocked_qty*l.cogs_unit),0) c from sales_order_line l join sales_order o on o.id=l.order_id where" . $d, $dp);
	$revenue = round((float)$rev['r'] - (float)$ret['c'], 2);
	$cogs = round((float)$rev['c'] - (float)$retCogs['c'], 2);
	$gross = round($revenue - $cogs, 2);
	$exp = hq("select category, round(sum(amount),2) amount from expense where expense_on>=? and expense_on<=? group by category order by category", array($from, $to));
	$expTotal = 0.0; foreach ($exp as $e) { $expTotal += (float)$e['amount']; }
	$expTotal = round($expTotal, 2);
	$cash = hone("select coalesce(sum(case when p.kind='payment' then p.amount else -p.amount end),0) c from invoice_payment p where p.paid_on>=? and p.paid_on<=?", array($from, $to));
	$recv = 0.0;
	foreach (hq("select * from invoice where void=0") as $inv) { $recv += ehms_invoice_numbers($inv)['balance']; }
	$pay = hone("select coalesce(sum(p.amount),0) a, coalesce(sum((select coalesce(sum(amount),0) from payable_payment where payable_id=p.id)),0) paid from payable p");
	$farmerPay = hone("select coalesce(sum(p.amount),0) a, coalesce(sum((select coalesce(sum(amount),0) from payable_payment where payable_id=p.id)),0) paid from payable p join supplier s on s.id=p.supplier_id where s.farmer_id is not null");
	return array('period' => array('from' => $from === '1970-01-01' ? null : $from, 'to' => $to === '2999-12-31' ? null : $to), 'currency' => 'KES',
		'revenue_net' => $revenue, 'cost_of_goods' => $cogs, 'gross_margin' => $gross, 'gross_margin_pct' => $revenue > 0 ? round($gross / $revenue * 100, 2) : null,
		'expenses' => array_map(function ($e) { return array('category' => $e['category'], 'amount' => (float)$e['amount']); }, $exp), 'expenses_total' => $expTotal,
		'operating_profit' => round($gross - $expTotal, 2), 'cash_received_net' => round((float)$cash['c'], 2), 'receivables' => round($recv, 2),
		'payables' => array('total_balance' => round((float)$pay['a'] - (float)$pay['paid'], 2), 'farmer_balance' => round((float)$farmerPay['a'] - (float)$farmerPay['paid'], 2)),
		'costing_rule' => 'Purchased honey at agreed price; own-harvest honey at zero; processing spreads input cost over output kg; packs carry bulk cost per kg; packaging material and expenses are not capitalised. Provisional until approved by the owner.');
}

/* Gross margin per finished batch plus expenses allocated to farms, apiaries and batches. */
function ehms_finance_margins($q)
{
	list($from, $to) = ehms_finance_range($q);
	$batches = array_map(function ($b) { $rev = round((float)$b['revenue'], 2); $c = round((float)$b['cogs'], 2); return array('batch_no' => $b['batch_no'], 'packs' => (int)$b['packs'], 'revenue_net' => $rev, 'cost_of_goods' => $c, 'gross_margin' => round($rev - $c, 2), 'gross_margin_pct' => $rev > 0 ? round(($rev - $c) / $rev * 100, 2) : null); },
		hq("select pr.no batch_no, sum(x.qty) packs, sum(l.net_amount*x.qty/l.qty) revenue, sum(x.qty*l.cogs_unit) cogs from sales_order_line l join sales_order o on o.id=l.order_id join sales_reservation x on x.line_id=l.id join packaging_run pr on pr.finished_lot_id=x.lot_id
			where o.status='dispatched' and date(o.dispatched_at)>=? and date(o.dispatched_at)<=? and x.state='dispatched' group by pr.no order by pr.no", array($from, $to)));
	$alloc = array(
		'by_farm' => hq("select f.uuid farm_uuid, round(sum(e.amount),2) amount from expense e join farm f on f.id=e.farm_id where e.expense_on>=? and e.expense_on<=? group by f.uuid", array($from, $to)),
		'by_apiary' => hq("select a.uuid apiary_uuid, round(sum(e.amount),2) amount from expense e join apiary a on a.id=e.apiary_id where e.expense_on>=? and e.expense_on<=? group by a.uuid", array($from, $to)),
		'by_batch' => hq("select e.batch_no, round(sum(e.amount),2) amount from expense e where e.batch_no is not null and e.expense_on>=? and e.expense_on<=? group by e.batch_no", array($from, $to)),
	);
	foreach ($alloc as $k => $rows) { $alloc[$k] = array_map(function ($r) { $r['amount'] = (float)$r['amount']; return $r; }, $rows); }
	return array('currency' => 'KES', 'batches' => $batches, 'allocated_expenses' => $alloc);
}
