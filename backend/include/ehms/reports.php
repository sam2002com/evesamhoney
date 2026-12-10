<?php
/* Phase 6: scoped reports (FR-21, AC-06). Every report is built from one scoped hive dataset so numbers reconcile across reports and exports.
   Rates use documented denominators and are null (shown as N/A) when the denominator is zero. */

const EHMS_REPORT_CAP = 20000;

function ehms_report_catalogue()
{
	return array(
		'farmers' => array('Farmer production and ranking', 'Farmers with farms, apiaries, active hives, harvests, honey and wax, ranked by honey. Earnings and payments arrive with the finance module (Release 2).'),
		'farms' => array('Farm productivity', 'Farms with apiaries, capacity, active hives, occupancy and honey per active hive.'),
		'apiaries' => array('Apiary occupancy and productivity', 'Capacity, installed and occupied active hives, occupancy and yield per apiary.'),
		'hives' => array('Hive register and lifecycle', 'Per hive: state, lifecycle dates and durations, inspections, overdue tasks, harvests and unproductive flag.'),
		'production' => array('Honey and wax production', 'Totals by day, month, year, month of year (seasonal), farmer, farm, apiary, hive type or comb condition.'),
		'lifecycle' => array('Colonisation, settlement and abandonment', 'Colonisation rate and duration, settlement duration and abandonment by apiary, farm, farmer, type or county.'),
		'comb_retention' => array('Comb retention comparison', 'Completed harvests by comb condition: count, average honey and average days to the next completed harvest.'),
		'overdue_tasks' => array('Overdue lifecycle tasks', 'Open tasks past their due date with days overdue.'),
		'forecast_variance' => array('Forecast versus actual', 'The forecast made at cycle start against the recorded harvest, with data coverage.'),
	);
}

function ehms_rep_err($f, $m) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array($f => $m)); }

function ehms_rep_ratio($num, $den) { return $den > 0 ? round($num / $den, 4) : null; }
function ehms_rep_div($num, $den, $d = 2) { return $den > 0 ? round($num / $den, $d) : null; }
function ehms_rep_days($a, $b) { return $a && $b ? (int)round((strtotime($b) - strtotime($a)) / 86400) : null; }
function ehms_rep_avg($vals) { $v = array_values(array_filter($vals, function ($x) { return $x !== null; })); return $v ? round(array_sum($v) / count($v), 1) : null; }

function ehms_rep_filters($q)
{
	$f = array('from' => null, 'to' => null);
	foreach (array('from', 'to') as $k) {
		if (isset($q[$k]) && $q[$k] !== '') { if (!ehms_lc_valid_date($q[$k])) { ehms_rep_err($k, 'Enter a valid date (YYYY-MM-DD).'); } $f[$k] = $q[$k]; }
	}
	if ($f['from'] && $f['to'] && $f['from'] > $f['to']) { ehms_rep_err('from', 'The start date is after the end date.'); }
	return $f;
}

/* Scoped hive dataset with per-hive harvest, inspection and overdue aggregates. Harvests: posted only, dated by harvested_on within from..to. */
function ehms_rep_dataset($actor, $q)
{
	$f = ehms_rep_filters($q);
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1 $scope";
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
	if (!empty($q['county_id'])) { $w .= " and fm.county_id=?"; $p[] = (int)$q['county_id']; }
	if (!empty($q['hive_type_id'])) { $w .= " and h.type_id=?"; $p[] = (int)$q['hive_type_id']; }
	if (!empty($q['status'])) { $w .= " and h.status=?"; $p[] = (string)$q['status']; }
	if (!empty($q['state'])) { $w .= " and l.state=?"; $p[] = (string)$q['state']; }
	$from = " from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_type ty on ty.id=h.type_id left join hive_lifecycle l on l.hive_id=h.id";
	$hives = hq("select h.id,h.uuid,h.no,h.status hstatus,h.type_id,ty.name type_name,h.date_installed,h.first_arrival_on,h.date_bees_settled,h.honey_chamber_on,
		a.id aid,a.uuid auuid,a.name aname,a.capacity,fm.id fid,fm.uuid fuuid,fm.name fname,fm.county_id,f.id farmer_id,f.uuid farmer_uuid,f.name farmer_name,l.state,l.production_cycle_no" . $from . $w . " order by h.id limit " . EHMS_REPORT_CAP, $p);
	if (count($hives) >= EHMS_REPORT_CAP) { throw new ApiError(422, 'report_too_large', 'Too many hives for one report; narrow the filters.'); }
	$hw = ''; $hp = array();
	if ($f['from']) { $hw .= " and x.harvested_on>=?"; $hp[] = $f['from']; }
	if ($f['to']) { $hw .= " and x.harvested_on<=?"; $hp[] = $f['to']; }
	$har = array();
	foreach (hq("select x.hive_id, count(*) n, sum(x.honey_net_kg) honey, sum(x.wax_kg) wax from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid
		left join hive_lifecycle l on l.hive_id=h.id" . $w . " and x.status='posted'" . $hw . " group by x.hive_id", array_merge($p, $hp)) as $r) { $har[(int)$r['hive_id']] = $r; }
	$allHar = array();
	foreach (hq("select x.hive_id, count(*) n from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id" . $w . " and x.status='posted' group by x.hive_id", $p) as $r) { $allHar[(int)$r['hive_id']] = (int)$r['n']; }
	$ip = array(); $iw = '';
	if ($f['from']) { $iw .= " and i.inspected_on>=?"; $ip[] = $f['from']; }
	if ($f['to']) { $iw .= " and i.inspected_on<=?"; $ip[] = $f['to']; }
	$insp = array();
	foreach (hq("select i.hive_id, count(*) n, max(i.inspected_on) last_on from inspection i join beehive h on h.id=i.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id" . $w . $iw . " group by i.hive_id", array_merge($p, $ip)) as $r) { $insp[(int)$r['hive_id']] = $r; }
	$today = ehms_today_nairobi();
	$over = array();
	foreach (hq("select t.hive_id, count(*) n from hive_task t join beehive h on h.id=t.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id" . $w . " and t.status='open' and t.due_on<'$today' group by t.hive_id", $p) as $r) { $over[(int)$r['hive_id']] = (int)$r['n']; }
	$ab = array();
	foreach (hq("select e.hive_id, count(*) n from hive_event e join beehive h on h.id=e.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id" . $w . " and e.type='ABANDON' and e.id not in (select corrects_event_id from hive_event where type='CORRECTION' and corrects_event_id is not null and payload like '%\"void\":true%') group by e.hive_id", $p) as $r) { $ab[(int)$r['hive_id']] = (int)$r['n']; }
	foreach ($hives as &$h) {
		$id = (int)$h['id'];
		$h['harvests'] = isset($har[$id]) ? (int)$har[$id]['n'] : 0;
		$h['honey_kg'] = isset($har[$id]) ? (float)$har[$id]['honey'] : 0.0;
		$h['wax_kg'] = isset($har[$id]) ? (float)$har[$id]['wax'] : 0.0;
		$h['harvests_ever'] = isset($allHar[$id]) ? $allHar[$id] : 0;
		$h['inspections'] = isset($insp[$id]) ? (int)$insp[$id]['n'] : 0;
		$h['last_inspection_on'] = isset($insp[$id]) ? $insp[$id]['last_on'] : null;
		$h['overdue_tasks'] = isset($over[$id]) ? $over[$id] : 0;
		$h['abandonments'] = isset($ab[$id]) ? $ab[$id] : 0;
		$h['active'] = $h['hstatus'] === 'active';
		$h['occupied'] = $h['active'] && in_array($h['state'], array('colonisation_initiated', 'colony_developing', 'producing'), true);
	}
	unset($h);
	return array($hives, $f, $q, $today);
}

function ehms_rep_col($key, $label, $type = 'text') { return array('key' => $key, 'label' => $label, 'type' => $type); }

/* Registry rows (farmers/farms/apiaries) so entities without hives still appear. */
function ehms_rep_registry($actor, $level, $q)
{
	if ($level === 'farmer') {
		list($s, $p) = ehms_farmer_scope($actor);
		$w = " where 1=1 $s";
		if (!empty($q['farmer_uuid'])) { $w .= " and f.uuid=?"; $p[] = strtolower((string)$q['farmer_uuid']); }
		if (!empty($q['county_id'])) { $w .= " and exists (select 1 from farm x where x.farmerid=f.id and x.county_id=?)"; $p[] = (int)$q['county_id']; }
		return hq("select f.id,f.uuid,f.name from farmer f" . $w . " order by f.id", $p);
	}
	if ($level === 'farm') {
		list($s, $p) = ehms_farm_scope($actor);
		$w = " where 1=1 $s";
		foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
		if (!empty($q['county_id'])) { $w .= " and fm.county_id=?"; $p[] = (int)$q['county_id']; }
		return hq("select fm.id,fm.uuid,fm.name,f.name farmer_name,fm.county_id,c.name county from farm fm join farmer f on f.id=fm.farmerid left join loc_county c on c.id=fm.county_id" . $w . " order by fm.id", $p);
	}
	list($s, $p) = ehms_apiary_scope($actor);
	$w = " where 1=1 $s";
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
	if (!empty($q['county_id'])) { $w .= " and fm.county_id=?"; $p[] = (int)$q['county_id']; }
	return hq("select a.id,a.uuid,a.name,a.capacity,fm.name farm_name,f.name farmer_name from apiary a join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid" . $w . " order by a.id", $p);
}

function ehms_rep_sum($rows, $keys) { $t = array(); foreach ($keys as $k) { $t[$k] = 0; foreach ($rows as $r) { $t[$k] += (float)$r[$k]; } $t[$k] = round($t[$k], 2); } return $t; }

function ehms_report_farmers($actor, $q)
{
	list($hives, $f) = ehms_rep_dataset($actor, $q);
	$g = array();
	foreach ($hives as $h) {
		$k = (int)$h['farmer_id'];
		if (!isset($g[$k])) { $g[$k] = array('farms' => array(), 'apiaries' => array(), 'active_hives' => 0, 'harvests' => 0, 'honey_kg' => 0.0, 'wax_kg' => 0.0); }
		$g[$k]['farms'][$h['fid']] = 1; $g[$k]['apiaries'][$h['aid']] = 1;
		if ($h['active']) { $g[$k]['active_hives']++; }
		$g[$k]['harvests'] += $h['harvests']; $g[$k]['honey_kg'] += $h['honey_kg']; $g[$k]['wax_kg'] += $h['wax_kg'];
	}
	$rows = array();
	$hasHiveFilter = !empty($q['apiary_uuid']) || !empty($q['hive_uuid']) || !empty($q['hive_type_id']) || !empty($q['state']) || !empty($q['status']);
	foreach (ehms_rep_registry($actor, 'farmer', $q) as $r) {
		$d = isset($g[(int)$r['id']]) ? $g[(int)$r['id']] : null;
		if ($d === null && $hasHiveFilter) { continue; }
		$farms = (int)hone("select count(*) c from farm where farmerid=?", array((int)$r['id']))['c'];
		$rows[] = array('farmer_uuid' => $r['uuid'], 'farmer' => $r['name'], 'farms' => $farms, 'apiaries' => $d ? count($d['apiaries']) : 0, 'active_hives' => $d ? $d['active_hives'] : 0,
			'harvests' => $d ? $d['harvests'] : 0, 'honey_kg' => $d ? round($d['honey_kg'], 2) : 0.0, 'wax_kg' => $d ? round($d['wax_kg'], 2) : 0.0, 'honey_per_active_hive_kg' => null, 'rank' => null,
			'drill' => array('report' => 'farms', 'filters' => array('farmer_uuid' => $r['uuid'])));
	}
	usort($rows, function ($a, $b) { return $b['honey_kg'] <=> $a['honey_kg'] ?: strcmp($a['farmer'], $b['farmer']); });
	$rank = 0; $prev = null; $i = 0;
	foreach ($rows as &$r) { $i++; if ($r['honey_kg'] !== $prev) { $rank = $i; $prev = $r['honey_kg']; } $r['rank'] = $r['honey_kg'] > 0 ? $rank : null; $r['honey_per_active_hive_kg'] = ehms_rep_div($r['honey_kg'], $r['active_hives']); }
	unset($r);
	$cols = array(ehms_rep_col('rank', 'Rank', 'int'), ehms_rep_col('farmer', 'Farmer'), ehms_rep_col('farms', 'Farms', 'int'), ehms_rep_col('apiaries', 'Apiaries with hives', 'int'), ehms_rep_col('active_hives', 'Active hives', 'int'),
		ehms_rep_col('harvests', 'Harvests', 'int'), ehms_rep_col('honey_kg', 'Honey net kg', 'dec'), ehms_rep_col('wax_kg', 'Wax kg', 'dec'), ehms_rep_col('honey_per_active_hive_kg', 'Honey kg per active hive', 'dec'));
	$t = ehms_rep_sum($rows, array('farms', 'apiaries', 'active_hives', 'harvests', 'honey_kg', 'wax_kg'));
	$t['honey_per_active_hive_kg'] = ehms_rep_div($t['honey_kg'], $t['active_hives']);
	return array('columns' => $cols, 'rows' => $rows, 'totals' => $t, 'basis' => 'Harvests are posted harvests (reversed excluded) dated by harvest date' . ($f['from'] || $f['to'] ? ' within the date range' : ', all time') . '. Honey per active hive = honey net kg / active hives (N/A when there are none). Earnings and payments: not available until Release 2.');
}

function ehms_report_farms($actor, $q)
{
	list($hives) = ehms_rep_dataset($actor, $q);
	$g = array();
	foreach ($hives as $h) {
		$k = (int)$h['fid'];
		if (!isset($g[$k])) { $g[$k] = array('apiaries' => array(), 'cap' => array(), 'active' => 0, 'occupied' => 0, 'harvests' => 0, 'honey' => 0.0, 'wax' => 0.0); }
		$g[$k]['apiaries'][$h['aid']] = 1; $g[$k]['cap'][$h['aid']] = $h['capacity'];
		if ($h['active']) { $g[$k]['active']++; } if ($h['occupied']) { $g[$k]['occupied']++; }
		$g[$k]['harvests'] += $h['harvests']; $g[$k]['honey'] += $h['honey_kg']; $g[$k]['wax'] += $h['wax_kg'];
	}
	$hasHiveFilter = !empty($q['apiary_uuid']) || !empty($q['hive_uuid']) || !empty($q['hive_type_id']) || !empty($q['state']) || !empty($q['status']);
	$rows = array();
	foreach (ehms_rep_registry($actor, 'farm', $q) as $r) {
		$d = isset($g[(int)$r['id']]) ? $g[(int)$r['id']] : null;
		if ($d === null && $hasHiveFilter) { continue; }
		$apiaries = (int)hone("select count(*) c from apiary where farmid=?", array((int)$r['id']))['c'];
		$cap = (int)hone("select coalesce(sum(capacity),0) c from apiary where farmid=?", array((int)$r['id']))['c'];
		$act = $d ? $d['active'] : 0; $occ = $d ? $d['occupied'] : 0;
		$rows[] = array('farm_uuid' => $r['uuid'], 'farm' => $r['name'], 'farmer' => $r['farmer_name'], 'county' => $r['county'], 'apiaries' => $apiaries, 'capacity' => $cap, 'active_hives' => $act, 'occupied_hives' => $occ,
			'occupancy' => ehms_rep_ratio($occ, $act), 'harvests' => $d ? $d['harvests'] : 0, 'honey_kg' => $d ? round($d['honey'], 2) : 0.0, 'wax_kg' => $d ? round($d['wax'], 2) : 0.0,
			'honey_per_active_hive_kg' => ehms_rep_div($d ? $d['honey'] : 0, $act), 'drill' => array('report' => 'apiaries', 'filters' => array('farm_uuid' => $r['uuid'])));
	}
	$cols = array(ehms_rep_col('farm', 'Farm'), ehms_rep_col('farmer', 'Farmer'), ehms_rep_col('county', 'County'), ehms_rep_col('apiaries', 'Apiaries', 'int'), ehms_rep_col('capacity', 'Capacity (hives)', 'int'),
		ehms_rep_col('active_hives', 'Active hives', 'int'), ehms_rep_col('occupied_hives', 'Occupied hives', 'int'), ehms_rep_col('occupancy', 'Occupancy', 'rate'), ehms_rep_col('harvests', 'Harvests', 'int'),
		ehms_rep_col('honey_kg', 'Honey net kg', 'dec'), ehms_rep_col('wax_kg', 'Wax kg', 'dec'), ehms_rep_col('honey_per_active_hive_kg', 'Honey kg per active hive', 'dec'));
	$t = ehms_rep_sum($rows, array('apiaries', 'capacity', 'active_hives', 'occupied_hives', 'harvests', 'honey_kg', 'wax_kg'));
	$t['occupancy'] = ehms_rep_ratio($t['occupied_hives'], $t['active_hives']); $t['honey_per_active_hive_kg'] = ehms_rep_div($t['honey_kg'], $t['active_hives']);
	return array('columns' => $cols, 'rows' => $rows, 'totals' => $t, 'basis' => 'Occupancy = occupied active hives / installed active hives (occupied = colonisation initiated, developing or producing). Totals are sums of the rows; rates are recomputed from the summed numerators and denominators.');
}

function ehms_report_apiaries($actor, $q)
{
	list($hives) = ehms_rep_dataset($actor, $q);
	$g = array();
	foreach ($hives as $h) {
		$k = (int)$h['aid'];
		if (!isset($g[$k])) { $g[$k] = array('active' => 0, 'occupied' => 0, 'harvests' => 0, 'honey' => 0.0, 'wax' => 0.0); }
		if ($h['active']) { $g[$k]['active']++; } if ($h['occupied']) { $g[$k]['occupied']++; }
		$g[$k]['harvests'] += $h['harvests']; $g[$k]['honey'] += $h['honey_kg']; $g[$k]['wax'] += $h['wax_kg'];
	}
	$hasHiveFilter = !empty($q['hive_uuid']) || !empty($q['hive_type_id']) || !empty($q['state']) || !empty($q['status']);
	$rows = array();
	foreach (ehms_rep_registry($actor, 'apiary', $q) as $r) {
		$d = isset($g[(int)$r['id']]) ? $g[(int)$r['id']] : null;
		if ($d === null && $hasHiveFilter) { continue; }
		$act = $d ? $d['active'] : 0; $occ = $d ? $d['occupied'] : 0; $cap = $r['capacity'] === null ? null : (int)$r['capacity'];
		$rows[] = array('apiary_uuid' => $r['uuid'], 'apiary' => $r['name'], 'farm' => $r['farm_name'], 'farmer' => $r['farmer_name'], 'capacity' => $cap, 'active_hives' => $act, 'occupied_hives' => $occ,
			'occupancy' => ehms_rep_ratio($occ, $act), 'capacity_used' => $cap ? ehms_rep_ratio($act, $cap) : null, 'harvests' => $d ? $d['harvests'] : 0, 'honey_kg' => $d ? round($d['honey'], 2) : 0.0,
			'wax_kg' => $d ? round($d['wax'], 2) : 0.0, 'honey_per_active_hive_kg' => ehms_rep_div($d ? $d['honey'] : 0, $act), 'drill' => array('report' => 'hives', 'filters' => array('apiary_uuid' => $r['uuid'])));
	}
	$cols = array(ehms_rep_col('apiary', 'Apiary'), ehms_rep_col('farm', 'Farm'), ehms_rep_col('farmer', 'Farmer'), ehms_rep_col('capacity', 'Capacity', 'int'), ehms_rep_col('active_hives', 'Active hives', 'int'),
		ehms_rep_col('occupied_hives', 'Occupied hives', 'int'), ehms_rep_col('occupancy', 'Occupancy', 'rate'), ehms_rep_col('capacity_used', 'Capacity used', 'rate'), ehms_rep_col('harvests', 'Harvests', 'int'),
		ehms_rep_col('honey_kg', 'Honey net kg', 'dec'), ehms_rep_col('wax_kg', 'Wax kg', 'dec'), ehms_rep_col('honey_per_active_hive_kg', 'Honey kg per active hive', 'dec'));
	$t = ehms_rep_sum($rows, array('active_hives', 'occupied_hives', 'harvests', 'honey_kg', 'wax_kg'));
	$capSum = 0; foreach ($rows as $r) { if ($r['capacity'] !== null) { $capSum += $r['capacity']; } }
	$t['capacity'] = $capSum; $t['occupancy'] = ehms_rep_ratio($t['occupied_hives'], $t['active_hives']); $t['capacity_used'] = ehms_rep_ratio($t['active_hives'], $capSum);
	$t['honey_per_active_hive_kg'] = ehms_rep_div($t['honey_kg'], $t['active_hives']);
	return array('columns' => $cols, 'rows' => $rows, 'totals' => $t, 'basis' => 'Occupancy = occupied active hives / installed active hives. Capacity used = active hives / capacity (N/A when no capacity is set). Capacity total counts only apiaries with a capacity.');
}

function ehms_report_hives($actor, $q)
{
	list($hives, $f, , $today) = ehms_rep_dataset($actor, $q);
	$rows = array();
	foreach ($hives as $h) {
		$ageDays = ehms_rep_days($h['date_installed'], $today);
		$unproductive = $h['active'] && in_array($h['state'], array('colony_developing', 'producing'), true) && $h['harvests_ever'] === 0 && $ageDays !== null && $ageDays > 365;
		$rows[] = array('hive_uuid' => $h['uuid'], 'hive' => $h['no'], 'type' => $h['type_name'], 'apiary' => $h['aname'], 'farm' => $h['fname'], 'farmer' => $h['farmer_name'], 'status' => $h['hstatus'], 'state' => $h['state'],
			'installed_on' => $h['date_installed'], 'first_arrival_on' => $h['first_arrival_on'], 'settled_on' => $h['date_bees_settled'], 'chamber_on' => $h['honey_chamber_on'],
			'colonisation_days' => ehms_rep_days($h['date_installed'], $h['first_arrival_on']), 'settlement_days' => ehms_rep_days($h['first_arrival_on'], $h['date_bees_settled']),
			'inspections' => $h['inspections'], 'last_inspection_on' => $h['last_inspection_on'], 'overdue_tasks' => $h['overdue_tasks'], 'abandonments' => $h['abandonments'],
			'harvests' => $h['harvests'], 'honey_kg' => round($h['honey_kg'], 2), 'wax_kg' => round($h['wax_kg'], 2), 'unproductive' => $unproductive ? 'Yes' : 'No', 'drill' => array('hive_timeline' => $h['uuid']));
	}
	$cols = array(ehms_rep_col('hive', 'Hive'), ehms_rep_col('type', 'Type'), ehms_rep_col('apiary', 'Apiary'), ehms_rep_col('farm', 'Farm'), ehms_rep_col('farmer', 'Farmer'), ehms_rep_col('status', 'Status'), ehms_rep_col('state', 'Lifecycle state'),
		ehms_rep_col('installed_on', 'Installed', 'date'), ehms_rep_col('first_arrival_on', 'First arrival', 'date'), ehms_rep_col('settled_on', 'Settled', 'date'), ehms_rep_col('chamber_on', 'Chamber', 'date'),
		ehms_rep_col('colonisation_days', 'Days to colonise', 'int'), ehms_rep_col('settlement_days', 'Days to settle', 'int'), ehms_rep_col('inspections', 'Inspections', 'int'), ehms_rep_col('last_inspection_on', 'Last inspection', 'date'),
		ehms_rep_col('overdue_tasks', 'Overdue tasks', 'int'), ehms_rep_col('abandonments', 'Abandonments', 'int'), ehms_rep_col('harvests', 'Harvests', 'int'), ehms_rep_col('honey_kg', 'Honey net kg', 'dec'),
		ehms_rep_col('wax_kg', 'Wax kg', 'dec'), ehms_rep_col('unproductive', 'Unproductive'));
	$t = ehms_rep_sum($rows, array('inspections', 'overdue_tasks', 'abandonments', 'harvests', 'honey_kg', 'wax_kg'));
	$t['hives'] = count($rows); $t['unproductive'] = count(array_filter($rows, function ($r) { return $r['unproductive'] === 'Yes'; }));
	return array('columns' => $cols, 'rows' => $rows, 'totals' => $t, 'basis' => 'Inspections and harvests count within the date range if one is given. Unproductive = active hive that is developing or producing, installed more than 365 days ago, with no posted harvest ever. Overdue tasks are open tasks past due today. Durations are N/A when a date is missing.');
}

function ehms_report_production($actor, $q)
{
	$f = ehms_rep_filters($q);
	$by = isset($q['group_by']) ? $q['group_by'] : 'month';
	$keys = array('day', 'month', 'year', 'month_of_year', 'farmer', 'farm', 'apiary', 'type', 'comb');
	if (!in_array($by, $keys, true)) { ehms_rep_err('group_by', 'Use ' . implode(', ', $keys) . '.'); }
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1 $scope and x.status='posted'";
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
	if (!empty($q['county_id'])) { $w .= " and fm.county_id=?"; $p[] = (int)$q['county_id']; }
	if (!empty($q['hive_type_id'])) { $w .= " and h.type_id=?"; $p[] = (int)$q['hive_type_id']; }
	if (!empty($q['batch_no'])) { $w .= " and x.batch_no=?"; $p[] = (string)$q['batch_no']; }
	if ($f['from']) { $w .= " and x.harvested_on>=?"; $p[] = $f['from']; }
	if ($f['to']) { $w .= " and x.harvested_on<=?"; $p[] = $f['to']; }
	$map = array('day' => array("x.harvested_on", "x.harvested_on"), 'month' => array("date_format(x.harvested_on,'%Y-%m')", "date_format(x.harvested_on,'%Y-%m')"), 'year' => array("year(x.harvested_on)", "year(x.harvested_on)"),
		'month_of_year' => array("month(x.harvested_on)", "lpad(month(x.harvested_on),2,'0')"), 'farmer' => array('f.uuid', 'f.name'), 'farm' => array('fm.uuid', 'fm.name'), 'apiary' => array('a.uuid', 'a.name'),
		'type' => array("coalesce(ty.id,0)", "coalesce(ty.name,'Unspecified')"), 'comb' => array("coalesce(x.comb_condition,'partial harvest')", "coalesce(x.comb_condition,'partial harvest')"));
	list($kx, $lx) = $map[$by];
	$rows = hq("select $kx k, $lx label, count(*) harvests, count(distinct x.hive_id) hives, round(sum(x.honey_net_kg),2) honey_kg, round(sum(x.wax_kg),2) wax_kg from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid
		join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_type ty on ty.id=h.type_id" . $w . " group by k, label order by k limit " . EHMS_REPORT_CAP, $p);
	$out = array(); $tot = array('harvests' => 0, 'honey_kg' => 0.0, 'wax_kg' => 0.0);
	foreach ($rows as $r) {
		$out[] = array('period' => (string)$r['label'], 'harvests' => (int)$r['harvests'], 'hives_harvested' => (int)$r['hives'], 'honey_kg' => (float)$r['honey_kg'], 'wax_kg' => (float)$r['wax_kg'],
			'honey_per_harvest_kg' => ehms_rep_div((float)$r['honey_kg'], (int)$r['harvests']), 'honey_per_hive_kg' => ehms_rep_div((float)$r['honey_kg'], (int)$r['hives']),
			'drill' => in_array($by, array('farmer', 'farm', 'apiary'), true) ? array('report' => 'hives', 'filters' => array($by . '_uuid' => $r['k'])) : null);
		$tot['harvests'] += (int)$r['harvests']; $tot['honey_kg'] += (float)$r['honey_kg']; $tot['wax_kg'] += (float)$r['wax_kg'];
	}
	$hv = (int)hone("select count(distinct x.hive_id) c from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_type ty on ty.id=h.type_id" . $w, $p)['c'];
	$tot['honey_kg'] = round($tot['honey_kg'], 2); $tot['wax_kg'] = round($tot['wax_kg'], 2); $tot['hives_harvested'] = $hv;
	$tot['honey_per_harvest_kg'] = ehms_rep_div($tot['honey_kg'], $tot['harvests']); $tot['honey_per_hive_kg'] = ehms_rep_div($tot['honey_kg'], $hv);
	$cols = array(ehms_rep_col('period', ucfirst(str_replace('_', ' ', $by))), ehms_rep_col('harvests', 'Harvests', 'int'), ehms_rep_col('hives_harvested', 'Hives harvested', 'int'), ehms_rep_col('honey_kg', 'Honey net kg', 'dec'),
		ehms_rep_col('wax_kg', 'Wax kg', 'dec'), ehms_rep_col('honey_per_harvest_kg', 'Honey kg per harvest', 'dec'), ehms_rep_col('honey_per_hive_kg', 'Honey kg per hive harvested', 'dec'));
	return array('columns' => $cols, 'rows' => $out, 'totals' => $tot, 'basis' => 'Posted harvests only (reversed excluded), dated by harvest date. Yield per harvest = net honey kg / harvest count; per hive = net honey kg / distinct hives harvested; both N/A when the denominator is zero. In the totals row hives harvested is the distinct count across the whole selection, not the sum of the rows. month_of_year groups all years together for seasonal trends.');
}

function ehms_report_lifecycle($actor, $q)
{
	list($hives) = ehms_rep_dataset($actor, $q);
	$by = isset($q['group_by']) ? $q['group_by'] : 'apiary';
	if (!in_array($by, array('apiary', 'farm', 'farmer', 'type', 'county'), true)) { ehms_rep_err('group_by', 'Use apiary, farm, farmer, type or county.'); }
	$counties = array(); foreach (hq("select id,name from loc_county") as $c) { $counties[(int)$c['id']] = $c['name']; }
	$g = array();
	foreach ($hives as $h) {
		switch ($by) {
			case 'apiary': $k = $h['auuid']; $l = $h['aname']; break;
			case 'farm': $k = $h['fuuid']; $l = $h['fname']; break;
			case 'farmer': $k = $h['farmer_uuid']; $l = $h['farmer_name']; break;
			case 'type': $k = (string)$h['type_id']; $l = $h['type_name'] ?: 'Unspecified'; break;
			default: $k = (string)$h['county_id']; $l = isset($counties[(int)$h['county_id']]) ? $counties[(int)$h['county_id']] : 'Unspecified';
		}
		if (!isset($g[$k])) { $g[$k] = array('label' => $l, 'installed' => 0, 'colonised' => 0, 'settled' => 0, 'abandoned' => 0, 'colDays' => array(), 'setDays' => array()); }
		$g[$k]['installed']++;
		if ($h['first_arrival_on']) { $g[$k]['colonised']++; $g[$k]['colDays'][] = ehms_rep_days($h['date_installed'], $h['first_arrival_on']); }
		if ($h['date_bees_settled']) { $g[$k]['settled']++; $g[$k]['setDays'][] = ehms_rep_days($h['first_arrival_on'], $h['date_bees_settled']); }
		if ($h['abandonments'] > 0) { $g[$k]['abandoned']++; }
	}
	$rows = array(); $T = array('installed' => 0, 'colonised' => 0, 'settled' => 0, 'abandoned' => 0); $allCol = array(); $allSet = array();
	foreach ($g as $k => $d) {
		$rows[] = array('group' => $d['label'], 'hives' => $d['installed'], 'colonised' => $d['colonised'], 'colonisation_rate' => ehms_rep_ratio($d['colonised'], $d['installed']), 'avg_days_to_colonise' => ehms_rep_avg($d['colDays']),
			'settled' => $d['settled'], 'avg_days_to_settle' => ehms_rep_avg($d['setDays']), 'abandoned_hives' => $d['abandoned'], 'abandonment_rate' => ehms_rep_ratio($d['abandoned'], $d['colonised']),
			'drill' => $by === 'apiary' ? array('report' => 'hives', 'filters' => array('apiary_uuid' => $k)) : ($by === 'farm' ? array('report' => 'hives', 'filters' => array('farm_uuid' => $k)) : ($by === 'farmer' ? array('report' => 'hives', 'filters' => array('farmer_uuid' => $k)) : null)));
		$T['installed'] += $d['installed']; $T['colonised'] += $d['colonised']; $T['settled'] += $d['settled']; $T['abandoned'] += $d['abandoned'];
		$allCol = array_merge($allCol, $d['colDays']); $allSet = array_merge($allSet, $d['setDays']);
	}
	usort($rows, function ($a, $b) { return strcmp($a['group'], $b['group']); });
	$t = array('hives' => $T['installed'], 'colonised' => $T['colonised'], 'colonisation_rate' => ehms_rep_ratio($T['colonised'], $T['installed']), 'avg_days_to_colonise' => ehms_rep_avg($allCol), 'settled' => $T['settled'],
		'avg_days_to_settle' => ehms_rep_avg($allSet), 'abandoned_hives' => $T['abandoned'], 'abandonment_rate' => ehms_rep_ratio($T['abandoned'], $T['colonised']));
	$cols = array(ehms_rep_col('group', ucfirst($by)), ehms_rep_col('hives', 'Installed hives', 'int'), ehms_rep_col('colonised', 'Colonised', 'int'), ehms_rep_col('colonisation_rate', 'Colonisation rate', 'rate'),
		ehms_rep_col('avg_days_to_colonise', 'Avg days to colonise', 'dec'), ehms_rep_col('settled', 'Settled', 'int'), ehms_rep_col('avg_days_to_settle', 'Avg days to settle', 'dec'),
		ehms_rep_col('abandoned_hives', 'Hives abandoned', 'int'), ehms_rep_col('abandonment_rate', 'Abandonment rate', 'rate'));
	return array('columns' => $cols, 'rows' => $rows, 'totals' => $t, 'basis' => 'Colonisation rate = hives with a recorded first bee arrival / installed hives. Days to colonise = install to first arrival; days to settle = first arrival to settled. Abandonment rate = hives ever abandoned / colonised hives. Averages skip hives with missing dates.');
}

function ehms_report_comb_retention($actor, $q)
{
	$f = ehms_rep_filters($q);
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1 $scope and x.status='posted' and x.cycle_completed=1";
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); } }
	if (!empty($q['hive_type_id'])) { $w .= " and h.type_id=?"; $p[] = (int)$q['hive_type_id']; }
	$rows = hq("select x.hive_id,x.harvested_on,x.honey_net_kg,x.comb_condition from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid" . $w . " order by x.hive_id, x.harvested_on, x.id limit " . EHMS_REPORT_CAP, $p);
	$byHive = array(); foreach ($rows as $r) { $byHive[(int)$r['hive_id']][] = $r; }
	$g = array();
	foreach ($byHive as $list) {
		foreach ($list as $i => $r) {
			if (($f['from'] && $r['harvested_on'] < $f['from']) || ($f['to'] && $r['harvested_on'] > $f['to'])) { continue; }
			$c = $r['comb_condition'] ?: 'unspecified';
			if (!isset($g[$c])) { $g[$c] = array('n' => 0, 'honey' => 0.0, 'gaps' => array()); }
			$g[$c]['n']++; $g[$c]['honey'] += (float)$r['honey_net_kg'];
			if (isset($list[$i + 1])) { $g[$c]['gaps'][] = ehms_rep_days($r['harvested_on'], $list[$i + 1]['harvested_on']); }
		}
	}
	ksort($g);
	$out = array(); $n = 0; $honey = 0.0; $gaps = array();
	foreach ($g as $c => $d) {
		$out[] = array('comb_condition' => $c, 'harvests' => $d['n'], 'honey_kg' => round($d['honey'], 2), 'avg_honey_per_harvest_kg' => ehms_rep_div($d['honey'], $d['n']), 'avg_days_to_next_harvest' => ehms_rep_avg($d['gaps']), 'with_next_harvest' => count($d['gaps']), 'drill' => null);
		$n += $d['n']; $honey += $d['honey']; $gaps = array_merge($gaps, $d['gaps']);
	}
	$cols = array(ehms_rep_col('comb_condition', 'Comb condition'), ehms_rep_col('harvests', 'Completed harvests', 'int'), ehms_rep_col('honey_kg', 'Honey net kg', 'dec'), ehms_rep_col('avg_honey_per_harvest_kg', 'Avg honey kg per harvest', 'dec'),
		ehms_rep_col('with_next_harvest', 'With a later harvest', 'int'), ehms_rep_col('avg_days_to_next_harvest', 'Avg days to next completed harvest', 'dec'));
	return array('columns' => $cols, 'rows' => $out, 'totals' => array('harvests' => $n, 'honey_kg' => round($honey, 2), 'avg_honey_per_harvest_kg' => ehms_rep_div($honey, $n), 'with_next_harvest' => count($gaps), 'avg_days_to_next_harvest' => ehms_rep_avg($gaps)),
		'basis' => 'Completed harvests only. Days to next = days until the same hive\'s next completed harvest (hives without a later harvest are not averaged). Observational comparison, not proof that one comb practice causes the difference.');
}

function ehms_report_overdue_tasks($actor, $q)
{
	$q2 = array_merge($q, array('status' => 'overdue'));
	list($rows) = ehms_task_list($actor, $q2, 1, 5000);
	$out = array();
	foreach ($rows as $r) {
		$out[] = array('task' => $r['label'], 'hive' => $r['hive']['number'], 'apiary' => $r['apiary']['name'], 'farm' => $r['farm']['name'], 'farmer' => $r['farmer']['name'], 'state' => $r['state'], 'due_on' => $r['due_on'],
			'days_overdue' => $r['days_overdue'], 'drill' => array('hive_timeline' => $r['hive']['uuid']));
	}
	$cols = array(ehms_rep_col('task', 'Task'), ehms_rep_col('hive', 'Hive'), ehms_rep_col('apiary', 'Apiary'), ehms_rep_col('farm', 'Farm'), ehms_rep_col('farmer', 'Farmer'), ehms_rep_col('state', 'State'), ehms_rep_col('due_on', 'Due', 'date'), ehms_rep_col('days_overdue', 'Days overdue', 'int'));
	$days = array_map(function ($r) { return $r['days_overdue']; }, $out);
	return array('columns' => $cols, 'rows' => $out, 'totals' => array('tasks' => count($out), 'max_days_overdue' => $days ? max($days) : null), 'basis' => 'Open tasks whose due date is before today (Africa/Nairobi).');
}

function ehms_report_forecast_variance($actor, $q)
{
	$a = ehms_forecast_accuracy($actor, $q);
	$f = ehms_rep_filters($q);
	$out = array();
	foreach ($a['items'] as $i) {
		if (($f['from'] && $i['expected_on'] < $f['from']) || ($f['to'] && $i['expected_on'] > $f['to'])) { continue; }
		$out[] = array('hive' => $i['hive']['number'], 'cycle' => $i['colony_cycle_no'] . '.' . $i['production_cycle_no'], 'forecast_made_on' => $i['forecast_made_on'], 'expected_on' => $i['expected_on'], 'basis' => $i['basis'],
			'estimate_honey_kg' => $i['estimate_honey_kg'], 'actual_on' => $i['actual_on'], 'actual_honey_kg' => $i['actual_honey_kg'], 'variance_days' => $i['variance_days'], 'variance_honey_kg' => $i['variance_honey_kg'],
			'status' => $i['completed'] ? 'Completed' : 'No actual yet', 'drill' => array('hive_timeline' => $i['hive']['uuid']));
	}
	$done = array_values(array_filter($out, function ($r) { return $r['status'] === 'Completed'; }));
	$cols = array(ehms_rep_col('hive', 'Hive'), ehms_rep_col('cycle', 'Cycle'), ehms_rep_col('forecast_made_on', 'Forecast made', 'date'), ehms_rep_col('expected_on', 'Expected', 'date'), ehms_rep_col('basis', 'Estimate basis'),
		ehms_rep_col('estimate_honey_kg', 'Estimated honey kg', 'dec'), ehms_rep_col('actual_on', 'Actual date', 'date'), ehms_rep_col('actual_honey_kg', 'Actual honey kg', 'dec'), ehms_rep_col('variance_days', 'Variance days', 'int'),
		ehms_rep_col('variance_honey_kg', 'Variance honey kg', 'dec'), ehms_rep_col('status', 'Status'));
	$vd = array_map(function ($r) { return abs($r['variance_days']); }, $done); $vk = array_map(function ($r) { return abs($r['variance_honey_kg']); }, $done);
	return array('columns' => $cols, 'rows' => $out, 'totals' => array('forecasts' => count($out), 'with_actual' => count($done), 'data_coverage' => ehms_rep_ratio(count($done), count($out)),
		'mean_abs_error_days' => $vd ? round(array_sum($vd) / count($vd), 2) : null, 'mean_abs_error_honey_kg' => $vk ? round(array_sum($vk) / count($vk), 2) : null),
		'basis' => 'Forecast snapshots taken when each production cycle started, filtered by expected date. Only completed cycles have an actual; data coverage = cycles with an actual / forecasts made. Errors are N/A until there is at least one actual.');
}

function ehms_report_run($actor, $name, $q)
{
	$cat = ehms_report_catalogue();
	if (!isset($cat[$name])) { throw new ApiError(404, 'not_found', 'Unknown report.'); }
	$r = call_user_func('ehms_report_' . $name, ehms_org_filtered($actor, $q), $q);
	$f = ehms_rep_filters($q);
	return array_merge(array('report' => $name, 'title' => $cat[$name][0], 'as_of' => ehms_today_nairobi(), 'generated_at' => ehms_utc_now(),
		'filters' => array_filter(array_intersect_key($q, array_flip(array('from', 'to', 'county_id', 'farmer_uuid', 'farm_uuid', 'apiary_uuid', 'hive_uuid', 'hive_type_id', 'state', 'status', 'group_by', 'batch_no', 'company_id', 'branch_id'))), function ($v) { return $v !== '' && $v !== null; })), $r);
}
