<?php
/* Phase 7E: commercial reports. Same shape as the hive reports (columns, rows, totals, basis) so the existing CSV/XLSX/PDF writers export them. */

const EHMS_COMMERCIAL_REPORTS = array('stock_on_hand', 'expiring_stock', 'production_yield', 'sales_by_sku', 'receivables');

function ehms_commercial_report($name, $q)
{
	if (!in_array($name, EHMS_COMMERCIAL_REPORTS, true)) { throw new ApiError(404, 'not_found', 'Unknown report.'); }
	$today = ehms_today_nairobi();
	list($from, $to) = ehms_finance_range($q);
	$filters = array();
	foreach (array('from', 'to') as $k) { if (!empty($q[$k]) && ehms_lc_valid_date($q[$k])) { $filters[$k] = $q[$k]; } }
	$col = function ($key, $label, $type = 'text') { return array('key' => $key, 'label' => $label, 'type' => $type); };
	$rep = array('as_of' => $today, 'filters' => $filters);
	if ($name === 'stock_on_hand') {
		$rep['title'] = 'Stock on hand by lot';
		$rep['basis'] = 'Quantity is the sum of the immutable ledger. Lots with nothing on hand are omitted. Honey and wax are in kg; packaging and finished goods in units.';
		$rep['columns'] = array($col('lot_no', 'Lot'), $col('item', 'Item'), $col('batch_no', 'Batch'), $col('status', 'Status'), $col('unit', 'Unit'), $col('qty', 'Quantity', 'dec'), $col('expiry_on', 'Best before', 'date'));
		$rows = array();
		foreach (hq("select l.* from stock_lot l order by l.item, l.id") as $l) {
			$qty = ehms_stock_balance($l['id']);
			if ($qty > 0.004 && (empty($q['item']) || $q['item'] === $l['item'])) { $rows[] = array('lot_no' => $l['lot_no'], 'item' => $l['item'], 'batch_no' => $l['batch_no'], 'status' => $l['status'], 'unit' => $l['unit'], 'qty' => $qty, 'expiry_on' => $l['expiry_on']); }
		}
		if (!empty($q['item'])) { $rep['filters']['item'] = (string)$q['item']; }
		$rep['rows'] = $rows; $rep['totals'] = array();
		return $rep;
	}
	if ($name === 'expiring_stock') {
		$days = isset($q['days']) && is_numeric($q['days']) && $q['days'] >= 0 && $q['days'] <= 3650 ? (int)$q['days'] : 90;
		$limit = gmdate('Y-m-d', strtotime($today . " +$days days"));
		$rep['filters']['days'] = (string)$days;
		$rep['title'] = 'Stock expiring within ' . $days . ' days';
		$rep['basis'] = 'Lots with stock on hand and a best-before date on or before ' . $limit . '. Negative days left means already expired.';
		$rep['columns'] = array($col('lot_no', 'Lot'), $col('item', 'Item'), $col('status', 'Status'), $col('expiry_on', 'Best before', 'date'), $col('days_left', 'Days left', 'int'), $col('qty', 'Quantity', 'dec'), $col('unit', 'Unit'));
		$rows = array();
		foreach (hq("select * from stock_lot where expiry_on is not null and expiry_on<=? order by expiry_on, id", array($limit)) as $l) {
			$qty = ehms_stock_balance($l['id']);
			if ($qty > 0.004) { $rows[] = array('lot_no' => $l['lot_no'], 'item' => $l['item'], 'status' => $l['status'], 'expiry_on' => $l['expiry_on'], 'days_left' => (int)round((strtotime($l['expiry_on']) - strtotime($today)) / 86400), 'qty' => $qty, 'unit' => $l['unit']); }
		}
		$rep['rows'] = $rows; $rep['totals'] = array();
		return $rep;
	}
	if ($name === 'production_yield') {
		$rep['title'] = 'Processing yield';
		$rep['basis'] = 'Completed work orders by completion date. Yield = output kg / input kg. Loss is the declared loss; the balance is within the approved tolerance.';
		$rep['columns'] = array($col('no', 'Work order'), $col('completed_on', 'Completed', 'date'), $col('family', 'Product'), $col('input_kg', 'Input kg', 'dec'), $col('output_kg', 'Output kg', 'dec'), $col('loss_kg', 'Loss kg', 'dec'), $col('yield', 'Yield', 'rate'));
		$rows = array(); $ti = 0; $to2 = 0; $tl = 0;
		foreach (hq("select * from work_order where status='completed' and date(completed_at)>=? and date(completed_at)<=? order by id", array($from, $to)) as $w) {
			$rows[] = array('no' => $w['no'], 'completed_on' => substr($w['completed_at'], 0, 10), 'family' => $w['family'], 'input_kg' => (float)$w['input_kg'], 'output_kg' => (float)$w['output_kg'], 'loss_kg' => (float)$w['loss_kg'], 'yield' => (float)$w['input_kg'] > 0 ? (float)$w['output_kg'] / (float)$w['input_kg'] : null);
			$ti += (float)$w['input_kg']; $to2 += (float)$w['output_kg']; $tl += (float)$w['loss_kg'];
		}
		$rep['rows'] = $rows; $rep['totals'] = array('input_kg' => round($ti, 2), 'output_kg' => round($to2, 2), 'loss_kg' => round($tl, 2), 'yield' => $ti > 0 ? $to2 / $ti : null);
		return $rep;
	}
	if ($name === 'sales_by_sku') {
		$rep['title'] = 'Sales by SKU';
		$rep['basis'] = 'Dispatched orders by dispatch date, revenue net of tax and before credit notes; cost of goods per the provisional costing rule.';
		$rep['columns'] = array($col('code', 'SKU'), $col('name', 'Product'), $col('packs', 'Packs', 'int'), $col('revenue', 'Revenue (KES)', 'dec'), $col('cogs', 'Cost of goods (KES)', 'dec'), $col('margin', 'Gross margin (KES)', 'dec'), $col('margin_pct', 'Margin', 'rate'));
		$rows = array(); $tp = 0; $tr = 0; $tc = 0;
		foreach (hq("select s.code,s.name,sum(l.qty) packs,sum(l.net_amount) rev,sum(l.qty*l.cogs_unit) cogs from sales_order_line l join sales_order o on o.id=l.order_id join sku s on s.id=l.sku_id where o.status='dispatched' and date(o.dispatched_at)>=? and date(o.dispatched_at)<=? group by s.id order by s.code", array($from, $to)) as $r) {
			$rev = round((float)$r['rev'], 2); $c = round((float)$r['cogs'], 2);
			$rows[] = array('code' => $r['code'], 'name' => $r['name'], 'packs' => (int)$r['packs'], 'revenue' => $rev, 'cogs' => $c, 'margin' => round($rev - $c, 2), 'margin_pct' => $rev > 0 ? ($rev - $c) / $rev : null);
			$tp += (int)$r['packs']; $tr += $rev; $tc += $c;
		}
		$rep['rows'] = $rows; $rep['totals'] = array('packs' => $tp, 'revenue' => round($tr, 2), 'cogs' => round($tc, 2), 'margin' => round($tr - $tc, 2), 'margin_pct' => $tr > 0 ? ($tr - $tc) / $tr : null);
		return $rep;
	}
	$rep['title'] = 'Receivables (open invoices)';
	$rep['basis'] = 'Invoices with a balance after payments and credit notes; void invoices excluded. Age is days since the invoice date.';
	$rep['columns'] = array($col('no', 'Invoice'), $col('customer', 'Customer'), $col('issued_on', 'Issued', 'date'), $col('age_days', 'Age (days)', 'int'), $col('total', 'Total (KES)', 'dec'), $col('credited', 'Credited (KES)', 'dec'), $col('paid', 'Paid (KES)', 'dec'), $col('balance', 'Balance (KES)', 'dec'));
	$rows = array(); $tb = 0;
	foreach (hq("select i.*,c.name cname from invoice i join customer c on c.id=i.customer_id where i.void=0 order by i.issued_on, i.id") as $i) {
		$n = ehms_invoice_numbers($i);
		if ($n['balance'] > 0.004) { $rows[] = array('no' => $i['no'], 'customer' => $i['cname'], 'issued_on' => $i['issued_on'], 'age_days' => (int)round((strtotime($today) - strtotime($i['issued_on'])) / 86400), 'total' => (float)$i['total'], 'credited' => (float)$i['credited'], 'paid' => $n['paid'] - $n['refunded'], 'balance' => $n['balance']); $tb += $n['balance']; }
	}
	$rep['rows'] = $rows; $rep['totals'] = array('balance' => round($tb, 2));
	return $rep;
}
