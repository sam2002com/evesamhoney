<?php
/* Business cards for the web dashboard. Each card needs the same permission as the matching app screen. */

/* App role first; a web director without one gets the read-only management view. */
function ehms_dashboard_role($clientId, $webRole)
{
	$r = hone("select ehms_role from client where id=?", array((int)$clientId));
	if ($r && (string)$r['ehms_role'] !== '') { return $r['ehms_role']; }
	return $webRole === 'director' ? 'management' : '';
}

function ehms_dashboard_cards($role)
{
	$cards = array();
	$today = ehms_today_nairobi();
	$n = function ($v, $d = 0) { return number_format((float)$v, $d); };
	if (ehms_can_role($role, 'stock', 'read')) {
		$s = hone("select coalesce(sum(case when l.item in ('raw_honey','bulk_honey') then g.qty_kg end),0) honey,
			coalesce(sum(case when l.item='finished' then g.qty_kg end),0) packs
			from stock_ledger g join stock_lot l on l.id=g.lot_id");
		$cards[] = array('key' => 'stock', 'label' => 'Honey in stock', 'icon' => 'fa-archive', 'value' => $n($s['honey'], 1), 'unit' => 'kg', 'note' => $n($s['packs']) . ' finished packs');
	}
	if (ehms_can_role($role, 'quality', 'read')) {
		$c = (int)hone("select count(*) c from stock_lot l where l.status='quarantine' and (select coalesce(sum(qty_kg),0) from stock_ledger where lot_id=l.id)>0")['c'];
		$cards[] = array('key' => 'quality', 'label' => 'Lots awaiting quality check', 'icon' => 'fa-flask', 'value' => $n($c), 'unit' => '', 'note' => $c ? 'Held in quarantine' : 'Nothing in quarantine');
	}
	if (ehms_can_role($role, 'sales', 'read')) {
		$s = hone("select coalesce(sum(total),0) t, count(*) c from sales_order where status='dispatched' and date(dispatched_at + interval 3 hour)>=?", array(substr($today, 0, 8) . '01'));
		$cards[] = array('key' => 'sales', 'label' => 'Sales dispatched this month', 'icon' => 'fa-shopping-cart', 'value' => $n($s['t']), 'unit' => 'KES', 'note' => (int)$s['c'] . ' order' . ($s['c'] == 1 ? '' : 's'));
		/* Invoices carry no due date, so age is counted from the issue date. */
		$owed = 0.0; $open = 0; $old = 0;
		foreach (hq("select * from invoice where void=0") as $i) {
			$b = ehms_invoice_numbers($i)['balance'];
			if ($b > 0.004) { $owed += $b; $open++; if (strtotime($today) - strtotime($i['issued_on']) > 30 * 86400) { $old++; } }
		}
		$cards[] = array('key' => 'receivables', 'label' => 'Owed by customers', 'icon' => 'fa-file-text-o', 'value' => $n($owed), 'unit' => 'KES',
			'note' => $open . ' unpaid, ' . $old . ' over 30 days old', 'alert' => $old > 0);
	}
	if (ehms_can_role($role, 'payable', 'read')) {
		$p = hone("select coalesce(sum(amount),0) - coalesce((select sum(amount) from payable_payment),0) b from payable");
		$cards[] = array('key' => 'payables', 'label' => 'Owed to suppliers', 'icon' => 'fa-money', 'value' => $n($p['b']), 'unit' => 'KES', 'note' => 'Unpaid deliveries');
	}
	return $cards;
}
