<?php
/* Reports menu: overview, hive and commercial report lists, and a details page per row.
   Every figure comes from include/ehms reports, so pages, exports and the app reconcile. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

const WR_PER_PAGE = 50;

/* page => [report, icon, filters] */
$wrPages = array(
	'report-farmers' => array('farmers', 'fa-users', array('from', 'to')),
	'report-farms' => array('farms', 'fa-home', array('from', 'to')),
	'report-apiaries' => array('apiaries', 'fa-th-large', array('from', 'to')),
	'report-hives' => array('hives', 'fa-cubes', array('from', 'to')),
	'report-production' => array('production', 'fa-balance-scale', array('from', 'to', 'group_by')),
	'report-lifecycle' => array('lifecycle', 'fa-refresh', array('group_by')),
	'report-comb' => array('comb_retention', 'fa-clone', array('from', 'to')),
	'report-overdue' => array('overdue_tasks', 'fa-clock-o', array()),
	'report-forecast' => array('forecast_variance', 'fa-line-chart', array('from', 'to')),
	'report-commercial' => array('', 'fa-shopping-cart', array()),
);
$wrCommercial = array('stock_on_hand' => array('Stock on hand', array()), 'expiring_stock' => array('Expiring stock', array('days')),
	'production_yield' => array('Processing yield', array('from', 'to')), 'sales_by_sku' => array('Sales by product', array('from', 'to')), 'receivables' => array('Receivables', array()));
$wrGroups = array(
	'production' => array('month' => 'Month', 'day' => 'Day', 'year' => 'Year', 'month_of_year' => 'Season (month of year)', 'farmer' => 'Farmer', 'farm' => 'Farm', 'apiary' => 'Apiary', 'type' => 'Hive type', 'comb' => 'Comb condition'),
	'lifecycle' => array('apiary' => 'Apiary', 'farm' => 'Farm', 'farmer' => 'Farmer', 'type' => 'Hive type', 'county' => 'County'),
);

/* Reports too wide to scan list only these; the details page and exports keep every field. */
$wrListColumns = array('hives' => array('hive', 'apiary', 'farmer', 'status', 'state', 'last_inspection_on', 'overdue_tasks', 'honey_kg'));
$slim = function ($report, $columns) use ($wrListColumns) {
	if (!isset($wrListColumns[$report])) { return $columns; }
	return array_values(array_filter($columns, function ($c) use ($wrListColumns, $report) { return in_array($c['key'], $wrListColumns[$report], true); }));
};

$page = (string)@$_REQUEST['act'];
if ($page !== 'honey-reports' && !isset($wrPages[$page])) { $page = 'honey-reports'; }
$actor = array('id' => (int)@$_SESSION['myid'], 'role' => 'management', 'farmer_id' => 0);
$url = function ($q) { return "home.php?" . encryptGET($q); };
$text = function ($k) { return is_string(@$_REQUEST[$k]) ? trim($_REQUEST[$k]) : ''; };
$q = array();
foreach (array('from', 'to', 'group_by', 'days') as $k) { if ($text($k) !== '') { $q[$k] = $text($k); } }

/* General, one company or one branch. Stock and sales reports are not tied to branches. */
$scope = $page === 'report-commercial' ? null : ehms_org_choice($text('scope'));
if ($scope) { $q[$scope[0]] = $scope[1]; }
$scopeSelect = function () use ($text) {
	$h = '<label>Company or branch<select class="form-control" name="scope">';
	foreach (ehms_org_options(ehms_web_actor()) as $k => $v) { $h .= '<option value="' . hh($k) . '"' . ($k === $text('scope') ? ' selected' : '') . '>' . hh($v) . '</option>'; }
	return $h . '</select></label>';
};

$cname = $page === 'report-commercial' ? (isset($wrCommercial[$text('r')]) ? $text('r') : 'stock_on_hand') : '';
$name = $page === 'honey-reports' ? '' : $wrPages[$page][0];
$base = "act=$page" . ($cname ? "&r=$cname" : "");
foreach ($q as $k => $v) { if ($k !== 'company_id' && $k !== 'branch_id') { $base .= "&$k=" . urlencode($v); } }
if ($scope) { $base .= "&scope=" . urlencode($text('scope')); }

$run = function ($report, $filters) use ($actor) { return ehms_report_run($actor, $report, $filters); };
/* A report row is identified by what it is about, not by its position. */
$rowKey = function ($r) {
	$id = array();
	foreach (array('farmer_uuid', 'farm_uuid', 'apiary_uuid', 'hive_uuid', 'period', 'group', 'comb_condition', 'task', 'due_on', 'cycle', 'forecast_made_on', 'lot_no', 'no', 'code') as $k) { if (isset($r[$k])) { $id[] = $r[$k]; } }
	if (!empty($r['drill'])) { $id[] = json_encode($r['drill']); }
	return substr(md5(implode('|', $id)), 0, 16);
};

$table = function ($rep, $rows, $link = null, $totals = true) use ($rowKey) {
	if (!$rows) { return '<div class="fp-empty">No records for this selection.</div>'; }
	$num = function ($c) { return in_array($c['type'], array('int', 'dec', 'rate'), true); };
	$o = '<div class="fp-scroll"><table class="fp-table rp-table"><thead><tr>';
	foreach ($rep['columns'] as $c) { $o .= '<th' . ($num($c) ? ' class="rp-n"' : '') . '>' . hh($c['label']) . '</th>'; }
	$o .= '</tr></thead><tbody>';
	foreach ($rows as $r) {
		$href = $link ? $link($r) : '';
		$o .= $href ? '<tr class="um-open" data-href="' . hh($href) . '">' : '<tr>';
		foreach ($rep['columns'] as $i => $c) {
			$v = ehms_export_cell($c, isset($r[$c['key']]) ? $r[$c['key']] : null);
			$v = hh($v);
			if ($href && $i === ($rep['columns'][0]['key'] === 'rank' ? 1 : 0)) { $v = '<a class="fp-link" href="' . hh($href) . '">' . ($v === '' ? 'View' : $v) . '</a>'; }
			$o .= '<td' . ($num($c) ? ' class="rp-n"' : '') . '>' . $v . '</td>';
		}
		$o .= '</tr>';
	}
	$o .= '</tbody>';
	if ($totals && !empty($rep['totals'])) {
		$o .= '<tfoot><tr>';
		foreach ($rep['columns'] as $i => $c) {
			$o .= '<td' . ($num($c) ? ' class="rp-n"' : '') . '>' . ($i === 0 ? 'Total' : (array_key_exists($c['key'], $rep['totals']) ? hh(ehms_export_cell($c, $rep['totals'][$c['key']])) : '')) . '</td>';
		}
		$o .= '</tr></tfoot>';
	}
	return $o . '</table></div>';
};

$send = function ($rep, $format, $slug) use ($actor) {
	list($bytes, $mime, $ext) = call_user_func('ehms_export_' . $format, $rep);
	ehms_audit($actor, 'report.export', 'report', null, array('report' => $slug, 'format' => $format, 'rows' => count($rep['rows'])), @$_SERVER['REMOTE_ADDR']);
	while (ob_get_level()) { ob_end_clean(); }
	header("Content-Type: $mime");
	header('Content-Disposition: attachment; filename="evesam_' . $slug . '_' . ehms_today_nairobi() . '.' . $ext . '"');
	header('Cache-Control: private, no-store');
	echo $bytes;
	exit;
};
$exportButtons = function ($qs) use ($url) {
	$o = '';
	foreach (array('csv' => 'CSV', 'xlsx' => 'Excel', 'pdf' => 'PDF') as $f => $label) { $o .= '<a class="btn btn-default" href="' . hh($url("$qs&export=$f")) . '"><i class="fa fa-download"></i> ' . $label . '</a>'; }
	return $o . '<button type="button" class="btn btn-default" onclick="window.print()"><i class="fa fa-print"></i> Print</button>';
};
$export = in_array($text('export'), array('csv', 'xlsx', 'pdf'), true) ? $text('export') : '';

$card = function ($icon, $value, $label) { return '<div class="fp-card"><i class="fa ' . $icon . '"></i><b>' . hh($value) . '</b><span>' . hh($label) . '</span></div>'; };
$panel = function ($title, $html) { return '<div class="fp-card rp-block"><h3>' . hh($title) . '</h3>' . $html . '</div>'; };
$head = function ($icon, $title, $sub, $actions) {
	return '<div class="fp-card rp-head"><span class="rp-icon"><i class="fa ' . $icon . '"></i></span><div class="fp-name"><h1>' . hh($title) . '</h1><p>' . hh($sub) . '</p></div><div class="fp-actions">' . $actions . '</div></div>';
};

try {

/* ---- Overview ---- */
if ($page === 'honey-reports') {
	$farmers = $run('farmers', $q);
	$apiaries = $run('apiaries', $q);
	$months = $run('production', array_merge($q, array('group_by' => 'month')));
	$hives = $run('hives', $q);
	$states = array();
	foreach ($hives['rows'] as $r) { $s = $r['state'] ?: 'not started'; $states[$s] = (isset($states[$s]) ? $states[$s] : 0) + 1; }
	arsort($states);

	echo '<section class="fp rp">' . $head('fa-bar-chart', 'Reports overview', 'As of ' . $farmers['as_of'], '<button type="button" class="btn btn-default" onclick="window.print()"><i class="fa fa-print"></i> Print</button>');
	echo '<form class="fp-card rp-filter" method="get" action="home.php"><input type="hidden" name="act" value="honey-reports">'
		. '<label>From<input class="form-control" type="date" name="from" value="' . hh($text('from')) . '"></label><label>To<input class="form-control" type="date" name="to" value="' . hh($text('to')) . '"></label>' . $scopeSelect()
		. '<button class="btn btn-primary" type="submit">Apply</button></form>';
	echo '<div class="fp-stats">' . $card('fa-balance-scale', number_format((float)$months['totals']['honey_kg'], 2), 'Honey (kg)') . $card('fa-tint', number_format((float)$months['totals']['wax_kg'], 2), 'Wax (kg)')
		. $card('fa-cubes', count($hives['rows']), 'Hives') . $card('fa-users', count($farmers['rows']), 'Farmers') . '</div>';
	echo '<div class="rp-links">';
	foreach ($wrPages as $slug => $p) {
		if (!is_allowed($slug)) { continue; }
		$meta = $p[0] ? ehms_report_catalogue()[$p[0]] : array('Stock and sales', 'Stock on hand, expiry, processing yield, sales and receivables.');
		echo '<a class="fp-card" href="' . hh($url("act=$slug")) . '"><i class="fa ' . $p[1] . '"></i><b>' . hh($meta[0]) . '</b><span>' . hh($meta[1]) . '</span></a>';
	}
	echo '</div>';
	$stateRows = array(); foreach ($states as $s => $n) { $stateRows[] = array('state' => str_replace('_', ' ', $s), 'hives' => $n); }
	echo $panel('Hives by lifecycle state', $table(array('columns' => array(ehms_rep_col('state', 'State'), ehms_rep_col('hives', 'Hives', 'int')), 'totals' => array('hives' => count($hives['rows']))), $stateRows));
	echo $panel('Harvest by month', $table($months, array_slice(array_reverse($months['rows']), 0, 12), function ($r) use ($url, $rowKey) { return $url("act=report-production&group_by=month&do=view&key=" . $rowKey($r)); }, false));
	echo $panel('Top farmers', $table($farmers, array_slice($farmers['rows'], 0, 5), function ($r) use ($url, $rowKey) { return $url("act=report-farmers&do=view&key=" . $rowKey($r)); }, false));
	echo '</section>';
	return;
}

$rep = $cname ? ehms_commercial_report($cname, $q) : $run($name, $q);
$icon = $wrPages[$page][1];
$self = function ($r) use ($url, $base, $rowKey) { return $url("$base&do=view&key=" . $rowKey($r)); };

/* ---- List ---- */
if ($text('do') !== 'view') {
	if ($export) { $send($rep, $export, $cname ?: $name); }
	echo '<section class="fp rp">' . $head($icon, $rep['title'], 'As of ' . $rep['as_of'] . ' · ' . count($rep['rows']) . (count($rep['rows']) === 1 ? ' record' : ' records'), $exportButtons($base));
	if ($cname) {
		echo '<div class="rp-switch">';
		foreach ($wrCommercial as $k => $v) { echo '<a class="' . ($k === $cname ? 'on' : '') . '" href="' . hh($url("act=report-commercial&r=$k")) . '">' . hh($v[0]) . '</a>'; }
		echo '</div>';
	}
	$filters = $cname ? $wrCommercial[$cname][1] : $wrPages[$page][2];
	if ($filters || !$cname) {
		echo '<form class="fp-card rp-filter" method="get" action="home.php"><input type="hidden" name="act" value="' . $page . '">' . ($cname ? '<input type="hidden" name="r" value="' . $cname . '">' : '');
		foreach ($filters as $f) {
			if ($f === 'group_by') {
				$cur = isset($q['group_by']) ? $q['group_by'] : key($wrGroups[$name]);
				echo '<label>Group by<select class="form-control" name="group_by">';
				foreach ($wrGroups[$name] as $k => $v) { echo '<option value="' . $k . '"' . ($k === $cur ? ' selected' : '') . '>' . hh($v) . '</option>'; }
				echo '</select></label>';
			} elseif ($f === 'days') {
				echo '<label>Within days<input class="form-control" type="number" min="0" max="3650" name="days" value="' . hh($text('days') === '' ? '90' : $text('days')) . '"></label>';
			} else {
				echo '<label>' . ucfirst($f) . '<input class="form-control" type="date" name="' . $f . '" value="' . hh($text($f)) . '"></label>';
			}
		}
		if (!$cname) { echo $scopeSelect(); }
		echo '<button class="btn btn-primary" type="submit">Apply</button> <a class="btn btn-default" href="' . hh($url("act=$page" . ($cname ? "&r=$cname" : ""))) . '">Clear</a></form>';
	}
	$pages = max(1, (int)ceil(count($rep['rows']) / WR_PER_PAGE));
	$p = min($pages, max(1, (int)$text('p')));
	echo '<div class="fp-card rp-block">' . $table(array_merge($rep, array('columns' => $slim($name, $rep['columns']))), array_slice($rep['rows'], ($p - 1) * WR_PER_PAGE, WR_PER_PAGE), $self);
	if ($pages > 1) {
		echo '<div class="rp-pager">' . ($p > 1 ? '<a href="' . hh($url("$base&p=" . ($p - 1))) . '">&larr; Previous</a>' : '<span></span>') . '<span>Page ' . $p . ' of ' . $pages . '</span>' . ($p < $pages ? '<a href="' . hh($url("$base&p=" . ($p + 1))) . '">Next &rarr;</a>' : '<span></span>') . '</div>';
	}
	echo '</div><p class="rp-basis"><i class="fa fa-info-circle"></i> ' . hh($rep['basis']) . '</p></section>';
	return;
}

/* ---- Details of one row ---- */
$row = null;
foreach ($rep['rows'] as $r) { if ($rowKey($r) === $text('key')) { $row = $r; break; } }
if (!$row) { echo '<section class="fp rp"><div class="fp-card fp-empty">This record is no longer in the report. <a href="' . hh($url($base)) . '">Back to the report</a></div></section>'; return; }

$col = function ($k, $l, $t = 'text') { return ehms_rep_col($k, $l, $t); };
$sub = array(); /* [title, columns, rows, link] */
$open = null;   /* [act, id] of the full record */
$idOf = function ($tbl, $uuid) { $x = hone("select id from `$tbl` where uuid=?", array($uuid)); return $x ? (int)$x['id'] : 0; };
$childLink = function ($slug) use ($url, $rowKey, $q) {
	return function ($r) use ($url, $rowKey, $q, $slug) {
		$qs = "act=$slug"; foreach (array('from', 'to') as $k) { if (isset($q[$k])) { $qs .= "&$k=" . urlencode($q[$k]); } }
		return $url("$qs&do=view&key=" . $rowKey($r));
	};
};
$hiveLink = $childLink('report-hives');

$harvests = function ($where, $params, $dated = true) use ($q, $col) {
	if ($dated) {
		if (!empty($q['from'])) { $where .= " and x.harvested_on>=?"; $params[] = $q['from']; }
		if (!empty($q['to'])) { $where .= " and x.harvested_on<=?"; $params[] = $q['to']; }
	}
	$rows = hq("select x.harvested_on,h.no hive,a.name apiary,f.name farmer,x.batch_no,x.honey_net_kg,x.wax_kg,x.comb_condition from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid
		join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_type ty on ty.id=h.type_id where x.status='posted' and $where order by x.harvested_on desc, x.id desc limit 500", $params);
	return array('Harvests', array($col('harvested_on', 'Date', 'date'), $col('hive', 'Hive'), $col('apiary', 'Apiary'), $col('farmer', 'Farmer'), $col('batch_no', 'Batch'), $col('honey_net_kg', 'Honey net kg', 'dec'), $col('wax_kg', 'Wax kg', 'dec'), $col('comb_condition', 'Comb')), $rows, null);
};
$drillReport = function ($title, $report, $extra, $slug) use ($run, $q, $childLink, $slim) {
	$r = $run($report, array_merge(array_intersect_key($q, array_flip(array('from', 'to'))), $extra));
	return array($title, $slim($report, $r['columns']), $r['rows'], $childLink($slug));
};
$hiveSubs = function ($uuid) use ($idOf, $harvests, $col, &$sub, &$open) {
	$id = $idOf('beehive', $uuid);
	$open = array('view-beehive', $id);
	$sub[] = $harvests("x.hive_id=?", array($id));
	$sub[] = array('Inspections', array($col('inspected_on', 'Date', 'date'), $col('kind', 'Kind'), $col('colony_condition', 'Colony'), $col('pests_disease', 'Pests and disease'), $col('action_taken', 'Action taken')),
		hq("select * from inspection where hive_id=? order by inspected_on desc, id desc limit 100", array($id)), null);
	$sub[] = array('Tasks', array($col('code', 'Task'), $col('due_on', 'Due', 'date'), $col('status', 'Status'), $col('closed_on', 'Closed', 'date')),
		hq("select * from hive_task where hive_id=? order by status='open' desc, due_on desc limit 100", array($id)), null);
};

switch ($cname ?: $name) {
	case 'farmers':
		$open = array('view-farmer', $idOf('farmer', $row['farmer_uuid']));
		$sub[] = $drillReport('Farms', 'farms', array('farmer_uuid' => $row['farmer_uuid']), 'report-farms');
		$sub[] = $harvests("f.uuid=?", array($row['farmer_uuid']));
		break;
	case 'farms':
		$open = array('view-farm', $idOf('farm', $row['farm_uuid']));
		$sub[] = $drillReport('Apiaries', 'apiaries', array('farm_uuid' => $row['farm_uuid']), 'report-apiaries');
		$sub[] = $harvests("fm.uuid=?", array($row['farm_uuid']));
		break;
	case 'apiaries':
		$open = array('view-apiary', $idOf('apiary', $row['apiary_uuid']));
		$sub[] = $drillReport('Hives', 'hives', array('apiary_uuid' => $row['apiary_uuid']), 'report-hives');
		$sub[] = $harvests("a.uuid=?", array($row['apiary_uuid']));
		break;
	case 'hives':
		$hiveSubs($row['hive_uuid']);
		break;
	case 'overdue_tasks':
	case 'forecast_variance':
		$hiveSubs($row['drill']['hive_timeline']);
		break;
	case 'production':
		$by = isset($q['group_by']) ? $q['group_by'] : 'month';
		$map = array('day' => "x.harvested_on", 'month' => "date_format(x.harvested_on,'%Y-%m')", 'year' => "year(x.harvested_on)", 'month_of_year' => "lpad(month(x.harvested_on),2,'0')",
			'type' => "coalesce(ty.name,'Unspecified')", 'comb' => "coalesce(x.comb_condition,'partial harvest')");
		if (isset($map[$by])) { $sub[] = $harvests($map[$by] . "=?", array($row['period'])); }
		else { $uuid = $row['drill']['filters'][$by . '_uuid']; $al = array('farmer' => 'f', 'farm' => 'fm', 'apiary' => 'a'); $sub[] = $harvests($al[$by] . ".uuid=?", array($uuid)); }
		break;
	case 'lifecycle':
		$by = isset($q['group_by']) ? $q['group_by'] : 'apiary';
		if (!empty($row['drill'])) {
			$sub[] = $drillReport('Hives', 'hives', $row['drill']['filters'], 'report-hives');
		} else {
			$all = $run('hives', array()); $ids = array();
			if ($by === 'county') {
				foreach (hq("select h.uuid from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid left join loc_county c on c.id=fm.county_id where coalesce(c.name,'Unspecified')=?", array($row['group'])) as $x) { $ids[$x['uuid']] = 1; }
			}
			$rows = array_values(array_filter($all['rows'], function ($r) use ($by, $row, $ids) { return $by === 'county' ? isset($ids[$r['hive_uuid']]) : ($r['type'] ?: 'Unspecified') === $row['group']; }));
			$sub[] = array('Hives', $all['columns'], $rows, $hiveLink);
		}
		break;
	case 'comb_retention':
		$sub[] = $harvests("x.cycle_completed=1 and coalesce(x.comb_condition,'unspecified')=?", array($row['comb_condition']));
		break;
	case 'stock_on_hand':
	case 'expiring_stock':
		$sub[] = array('Stock movements', array($col('created_at', 'When'), $col('kind', 'Kind'), $col('qty_kg', 'Quantity', 'dec'), $col('ref_type', 'Source'), $col('reason', 'Reason')),
			hq("select g.* from stock_ledger g join stock_lot l on l.id=g.lot_id where l.lot_no=? order by g.id desc limit 500", array($row['lot_no'])), null);
		break;
	case 'production_yield':
		foreach (array('work_order_input' => 'Inputs', 'work_order_output' => 'Outputs') as $t => $label) {
			$sub[] = array($label, array($col('lot_no', 'Lot'), $col('item', 'Item'), $col('qty_kg', 'Quantity', 'dec')),
				hq("select l.lot_no,l.item,i.qty_kg from $t i join work_order w on w.id=i.work_order_id join stock_lot l on l.id=i.lot_id where w.no=? order by i.id", array($row['no'])), null);
		}
		break;
	case 'sales_by_sku':
		list($from, $to) = ehms_finance_range($q);
		$sub[] = array('Dispatched order lines', array($col('no', 'Order'), $col('customer', 'Customer'), $col('dispatched_at', 'Dispatched'), $col('qty', 'Packs', 'int'), $col('net_amount', 'Revenue (KES)', 'dec')),
			hq("select o.no,c.name customer,o.dispatched_at,l.qty,l.net_amount from sales_order_line l join sales_order o on o.id=l.order_id join sku s on s.id=l.sku_id join customer c on c.id=o.customer_id
				where s.code=? and o.status='dispatched' and date(o.dispatched_at)>=? and date(o.dispatched_at)<=? order by o.dispatched_at desc limit 500", array($row['code'], $from, $to)), null);
		break;
	case 'receivables':
		$sub[] = array('Payments and refunds', array($col('paid_on', 'Date', 'date'), $col('kind', 'Kind'), $col('method', 'Method'), $col('reference', 'Reference'), $col('amount', 'Amount (KES)', 'dec')),
			hq("select p.* from invoice_payment p join invoice i on i.id=p.invoice_id where i.no=? order by p.paid_on desc, p.id desc", array($row['no'])), null);
		break;
}

$titleCol = $rep['columns'][0]['key'] === 'rank' ? $rep['columns'][1] : $rep['columns'][0];
$title = $titleCol['key'] === 'hive' ? 'Hive ' . $row['hive'] : (string)$row[$titleCol['key']];
$one = array_merge($rep, array('title' => $rep['title'] . ' - ' . $title, 'rows' => array($row), 'totals' => array()));
$self = "$base&do=view&key=" . $rowKey($row);
if ($export) { $send($one, $export, ($cname ?: $name) . '_record'); }

$actions = $exportButtons($self);
if ($open && $open[1] && is_allowed($open[0])) { $actions .= '<a class="btn btn-primary" href="' . hh($url("act={$open[0]}&do=view&id={$open[1]}")) . '"><i class="fa fa-external-link"></i> Open full record</a>'; }

echo '<section class="fp rp"><a class="fp-back" href="' . hh($url($base)) . '"><i class="fa fa-arrow-left"></i> ' . hh($rep['title']) . '</a>' . $head($icon, $title, $rep['title'] . ' · as of ' . $rep['as_of'], $actions);
$icons = array('int' => 'fa-hashtag', 'dec' => 'fa-balance-scale', 'rate' => 'fa-percent');
$stats = ''; $n = 0; $fields = '';
foreach ($rep['columns'] as $c) {
	$v = ehms_export_cell($c, isset($row[$c['key']]) ? $row[$c['key']] : null);
	if (isset($icons[$c['type']]) && $n < 4 && !in_array($c['key'], array('rank', 'age_days'), true)) { $stats .= $card($icons[$c['type']], $v, $c['label']); $n++; }
	$fields .= '<div><span>' . hh($c['label']) . '</span><b>' . hh($v === '' ? '-' : $v) . '</b></div>';
}
if ($stats) { echo '<div class="fp-stats">' . $stats . '</div>'; }
echo '<div class="fp-card fp-panel"><h3>All figures</h3><div class="rp-facts">' . $fields . '</div></div>';
foreach ($sub as $s) { echo $panel($s[0] . ' (' . count($s[2]) . ')', $table(array('columns' => $s[1], 'totals' => array()), $s[2], $s[3], false)); }
echo '<p class="rp-basis"><i class="fa fa-info-circle"></i> ' . hh($rep['basis']) . '</p></section>';

} catch (ApiError $e) {
	$detail = property_exists($e, 'fields') && $e->fields ? implode(' ', (array)$e->fields) : $e->getMessage();
	echo '<section class="fp rp"><div class="fp-note fp-bad">' . hh($detail) . '</div><a class="fp-back" href="' . hh($url("act=$page")) . '"><i class="fa fa-arrow-left"></i> Reset the report</a></section>';
}
