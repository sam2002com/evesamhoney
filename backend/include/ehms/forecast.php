<?php
/* Harvest forecast (FR-11). Everything here is an ESTIMATE and is labelled as such: every figure carries its basis,
   sample size and confidence, and hives with no history use the configured fallback yield (flagged as missing data).
   Expected dates come from the lifecycle projection, so they move as soon as an actual event is recorded. */

/* ---- settings ---- */

function ehms_forecast_settings()
{
	$o = array();
	foreach (hq("select name,value,provisional,reason,updated_at from forecast_setting order by name") as $r) {
		$o[$r['name']] = array('value' => (float)$r['value'], 'provisional' => (bool)$r['provisional'], 'reason' => $r['reason'], 'updated_at' => $r['updated_at']);
	}
	return $o;
}

function ehms_forecast_setting_values()
{
	$v = array();
	foreach (ehms_forecast_settings() as $k => $s) { $v[$k] = $s['value']; }
	return $v;
}

function ehms_forecast_settings_update($actor, $in, $ip)
{
	$cur = ehms_forecast_settings();
	$vals = isset($in['settings']) && is_array($in['settings']) ? $in['settings'] : array();
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	$err = array();
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters).'; }
	if (!$vals) { $err['settings'] = 'Send the settings to confirm or change.'; }
	foreach ($vals as $k => $v) {
		if (!isset($cur[$k])) { $err[$k] = 'Unknown setting.'; continue; }
		$ok = is_numeric($v) && $v >= 0;
		if (in_array($k, array('fallback_honey_kg', 'fallback_wax_kg'), true)) { $ok = $ok && $v <= 1000; }
		elseif (in_array($k, array('min_samples_hive', 'min_samples_group'), true)) { $ok = $ok && (int)$v == $v && $v >= 1 && $v <= 50; }
		elseif ($k === 'seasonal_adjust') { $ok = $ok && ($v == 0 || $v == 1); }
		if (!$ok) { $err[$k] = 'Value is out of range.'; }
	}
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	foreach ($vals as $k => $v) {
		hq("update forecast_setting set value=?, provisional=0, reason=?, updated_by=?, updated_at=? where name=?", array(round((float)$v, 2), $reason, (int)$actor['id'], ehms_utc_now(), $k));
	}
	ehms_audit($actor, 'forecast.settings', 'forecast', null, array('settings' => $vals, 'reason' => $reason), $ip);
	return ehms_forecast_settings();
}

/* ---- facts and snapshots, rebuilt from the effective ledger ---- */

function ehms_forecast_yield_models()
{
	$cyc = "select hive_id, colony_cycle_no, production_cycle_no, hive_type_id, sum(honey_kg) honey, sum(wax_kg) wax, max(occurred_on) last_on from hive_harvest_fact
		group by hive_id, colony_cycle_no, production_cycle_no, hive_type_id having max(cycle_completed)=1";
	$m = array('hive' => array(), 'type' => array(), 'month' => array(), 'all' => array('n' => 0, 'honey' => 0.0, 'wax' => 0.0));
	foreach (hq("select hive_id, count(*) n, avg(honey) h, avg(wax) w from ($cyc) c group by hive_id") as $r) { $m['hive'][(int)$r['hive_id']] = array('n' => (int)$r['n'], 'honey' => (float)$r['h'], 'wax' => (float)$r['w']); }
	foreach (hq("select hive_type_id t, count(*) n, avg(honey) h, avg(wax) w from ($cyc) c where hive_type_id is not null group by hive_type_id") as $r) { $m['type'][(int)$r['t']] = array('n' => (int)$r['n'], 'honey' => (float)$r['h'], 'wax' => (float)$r['w']); }
	foreach (hq("select month(last_on) mo, count(*) n, avg(honey) h from ($cyc) c group by month(last_on)") as $r) { $m['month'][(int)$r['mo']] = array('n' => (int)$r['n'], 'honey' => (float)$r['h']); }
	$a = hone("select count(*) n, avg(honey) h, avg(wax) w from ($cyc) c");
	if ((int)$a['n'] > 0) { $m['all'] = array('n' => (int)$a['n'], 'honey' => (float)$a['h'], 'wax' => (float)$a['w']); }
	return $m;
}

/* One hive's estimate for a harvest expected in the month of $expectedOn. */
function ehms_forecast_estimate($hiveId, $typeId, $expectedOn, $models, $st)
{
	$minH = (int)$st['min_samples_hive']; $minG = (int)$st['min_samples_group'];
	if (isset($models['hive'][$hiveId]) && $models['hive'][$hiveId]['n'] >= $minH) { $src = $models['hive'][$hiveId]; $basis = 'hive_history'; }
	elseif ($typeId !== null && isset($models['type'][$typeId]) && $models['type'][$typeId]['n'] >= $minG) { $src = $models['type'][$typeId]; $basis = 'hive_type_history'; }
	elseif ($models['all']['n'] >= $minG) { $src = $models['all']; $basis = 'all_hives_history'; }
	else { $src = array('n' => 0, 'honey' => (float)$st['fallback_honey_kg'], 'wax' => (float)$st['fallback_wax_kg']); $basis = 'fallback'; }
	$factor = null;
	if ($basis !== 'fallback' && (int)$st['seasonal_adjust'] === 1 && $models['all']['n'] >= $minG && $models['all']['honey'] > 0) {
		$mo = (int)substr($expectedOn, 5, 2);
		if (isset($models['month'][$mo]) && $models['month'][$mo]['n'] >= $minG) { $factor = max(0.5, min(1.5, $models['month'][$mo]['honey'] / $models['all']['honey'])); }
	}
	$k = $factor === null ? 1.0 : $factor;
	$confidence = $basis === 'fallback' ? 'low' : ($basis === 'hive_history' && $src['n'] >= 3 ? 'high' : 'medium');
	return array('honey_kg' => round($src['honey'] * $k, 2), 'wax_kg' => round($src['wax'] * $k, 2), 'basis' => $basis, 'samples' => $src['n'],
		'confidence' => $confidence, 'seasonal_factor' => $factor === null ? null : round($factor, 3));
}

/* Called inside the lifecycle transaction after the projection is saved. Rebuilds this hive's harvest facts from the effective
   ledger, creates the forecast snapshot when a production cycle has started, and fills in the actuals. */
function ehms_forecast_refresh($hiveId, $p, $rules)
{
	$today = ehms_today_nairobi();
	$ctx = ehms_hive_rule_context($hiveId);
	$q = ehms_lc_initial();
	hq("delete from hive_harvest_fact where hive_id=?", array((int)$hiveId));
	foreach (ehms_lc_effective(ehms_lc_rows($hiveId)) as $e) {
		if ($e['type'] === 'HARVEST') {
			hq("insert into hive_harvest_fact (hive_id,event_uuid,colony_cycle_no,production_cycle_no,occurred_on,honey_kg,wax_kg,cycle_completed,hive_type_id,county_id) values (?,?,?,?,?,?,?,?,?,?)",
				array((int)$hiveId, $e['uuid'], $q['colony_cycle_no'], $q['production_cycle_no'], $e['occurred_on'], $e['payload']['honey_kg'], $e['payload']['wax_kg'],
					!isset($e['payload']['cycle_completed']) || $e['payload']['cycle_completed'] ? 1 : 0, $ctx['type_id'], $ctx['county_id']));
		}
		list($q, ) = ehms_lc_apply($q, $e, $rules, '9999-12-31');
	}
	if ($p['state'] === 'producing' && $p['production_cycle_no'] > 0 && $p['next_task']
		&& !hone("select id from hive_forecast where hive_id=? and colony_cycle_no=? and production_cycle_no=?", array((int)$hiveId, $p['colony_cycle_no'], $p['production_cycle_no']))) {
		$expected = ehms_lc_expected_harvest($p, $rules);
		if ($expected !== null) {
			$est = ehms_forecast_estimate((int)$hiveId, $ctx['type_id'], $expected, ehms_forecast_yield_models(), ehms_forecast_setting_values());
			hq("insert into hive_forecast (hive_id,colony_cycle_no,production_cycle_no,made_on,expected_on,est_honey_kg,est_wax_kg,basis,n_samples,seasonal_factor) values (?,?,?,?,?,?,?,?,?,?)",
				array((int)$hiveId, $p['colony_cycle_no'], $p['production_cycle_no'], $today, $expected, $est['honey_kg'], $est['wax_kg'], $est['basis'], $est['samples'], $est['seasonal_factor']));
		}
	}
	/* actuals: only a COMPLETED cycle has an actual date; kilograms accumulate across partial harvests */
	foreach (hq("select id,colony_cycle_no,production_cycle_no from hive_forecast where hive_id=?", array((int)$hiveId)) as $f) {
		$a = hone("select sum(honey_kg) h, sum(wax_kg) w, max(cycle_completed) done, max(occurred_on) last_on from hive_harvest_fact where hive_id=? and colony_cycle_no=? and production_cycle_no=?",
			array((int)$hiveId, (int)$f['colony_cycle_no'], (int)$f['production_cycle_no']));
		if ($a['h'] === null) { hq("update hive_forecast set actual_on=null, actual_honey_kg=null, actual_wax_kg=null where id=?", array((int)$f['id'])); }
		else { hq("update hive_forecast set actual_on=?, actual_honey_kg=?, actual_wax_kg=? where id=?", array((int)$a['done'] === 1 ? $a['last_on'] : null, $a['h'], $a['w'], (int)$f['id'])); }
	}
}

/* ---- reading forecasts ---- */

const EHMS_FORECAST_FROM = " from hive_lifecycle l join beehive h on h.id=l.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid
	left join hive_type ty on ty.id=h.type_id";

function ehms_forecast_filters($actor, $q)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where l.forecast_active=1 and h.status='active' and l.expected_harvest_on is not null" . $scope;
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid') as $k => $col) {
		if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); }
	}
	if (!empty($q['type_id']) && is_numeric($q['type_id'])) { $w .= " and h.type_id=?"; $p[] = (int)$q['type_id']; }
	return array($w, $p);
}

function ehms_forecast_rows($actor, $q)
{
	$today = ehms_today_nairobi();
	list($w, $p) = ehms_forecast_filters($actor, $q);
	$models = ehms_forecast_yield_models(); $st = ehms_forecast_setting_values();
	$rows = hq("select h.id,h.uuid,h.no,h.type_id,ty.name type_name,l.state,l.expected_harvest_on,l.production_cycle_no,l.next_task_code,a.uuid apiary_uuid,a.name apiary_name,
		fm.uuid farm_uuid,fm.name farm_name,f.uuid farmer_uuid,f.name farmer_name" . EHMS_FORECAST_FROM . $w . " order by l.expected_harvest_on, h.id", $p);
	$out = array();
	foreach ($rows as $r) {
		$est = ehms_forecast_estimate((int)$r['id'], $r['type_id'] === null ? null : (int)$r['type_id'], $r['expected_harvest_on'], $models, $st);
		$out[] = array('hive' => array('uuid' => $r['uuid'], 'number' => $r['no']), 'type' => $r['type_name'], 'apiary' => array('uuid' => $r['apiary_uuid'], 'name' => $r['apiary_name']),
			'farm' => array('uuid' => $r['farm_uuid'], 'name' => $r['farm_name']), 'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name']),
			'state' => $r['state'], 'expected_on' => $r['expected_harvest_on'], 'overdue' => $r['expected_harvest_on'] < $today,
			'days_overdue' => max(0, (int)((strtotime($today) - strtotime($r['expected_harvest_on'])) / 86400)),
			'in_production' => $r['state'] === 'producing', 'estimate' => $est, 'is_estimate' => true);
	}
	return $out;
}

function ehms_forecast_missing($actor, $q)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where h.status='active'" . $scope;
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid') as $k => $col) {
		if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); }
	}
	return (int)hone("select count(*) c from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid left join hive_lifecycle l on l.hive_id=h.id"
		. $w . " and (l.hive_id is null or (l.forecast_active=1 and l.expected_harvest_on is null))", $p)['c'];
}

function ehms_forecast_summary($actor, $q)
{
	$today = ehms_today_nairobi();
	$rows = ehms_forecast_rows($actor, $q);
	$from = !empty($q['from']) && ehms_lc_valid_date($q['from']) ? $q['from'] : null;
	$to = !empty($q['to']) && ehms_lc_valid_date($q['to']) ? $q['to'] : null;
	$by = isset($q['group_by']) ? $q['group_by'] : 'month';
	if (!in_array($by, array('month', 'farmer', 'farm', 'apiary', 'type'), true)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('group_by' => 'Use month, farmer, farm, apiary or type.')); }
	$tot = array('hives' => 0, 'honey_kg' => 0.0, 'wax_kg' => 0.0); $over = array('hives' => 0, 'honey_kg' => 0.0, 'wax_kg' => 0.0);
	$basis = array('hive_history' => 0, 'hive_type_history' => 0, 'all_hives_history' => 0, 'fallback' => 0);
	$buckets = array();
	foreach ($rows as $r) {
		$e = $r['estimate'];
		if ($r['overdue']) { $over['hives']++; $over['honey_kg'] += $e['honey_kg']; $over['wax_kg'] += $e['wax_kg']; continue; }
		if (($from && $r['expected_on'] < $from) || ($to && $r['expected_on'] > $to)) { continue; }
		$key = $label = null;
		switch ($by) {
			case 'month': $key = $label = substr($r['expected_on'], 0, 7); break;
			case 'farmer': $key = $r['farmer']['uuid']; $label = $r['farmer']['name']; break;
			case 'farm': $key = $r['farm']['uuid']; $label = $r['farm']['name']; break;
			case 'apiary': $key = $r['apiary']['uuid']; $label = $r['apiary']['name']; break;
			case 'type': $key = $label = $r['type'] === null ? 'unspecified' : $r['type']; break;
		}
		if (!isset($buckets[$key])) { $buckets[$key] = array('key' => $key, 'label' => $label, 'hives' => 0, 'honey_kg' => 0.0, 'wax_kg' => 0.0, 'fallback_hives' => 0); }
		$b = &$buckets[$key];
		$b['hives']++; $b['honey_kg'] += $e['honey_kg']; $b['wax_kg'] += $e['wax_kg']; if ($e['basis'] === 'fallback') { $b['fallback_hives']++; }
		unset($b);
		$tot['hives']++; $tot['honey_kg'] += $e['honey_kg']; $tot['wax_kg'] += $e['wax_kg']; $basis[$e['basis']]++;
	}
	ksort($buckets);
	$round = function ($a) { $a['honey_kg'] = round($a['honey_kg'], 2); $a['wax_kg'] = round($a['wax_kg'], 2); return $a; };
	$withHistory = $tot['hives'] - $basis['fallback'];
	return array('as_of' => $today, 'is_estimate' => true, 'group_by' => $by,
		'note' => 'Estimates from expected harvest-assessment dates and historical yields; not a measurement or guarantee. Hives without history use the configured fallback yield.',
		'totals' => $round($tot), 'overdue' => $round($over), 'buckets' => array_map($round, array_values($buckets)),
		'coverage' => array('forecast_hives' => $tot['hives'], 'with_history' => $withHistory, 'fallback' => $basis['fallback'], 'basis' => $basis,
			'history_coverage' => $tot['hives'] > 0 ? round($withHistory / $tot['hives'], 3) : null,
			'missing_schedule_hives' => ehms_forecast_missing($actor, $q)),
		'settings_provisional' => (bool)hone("select max(provisional) p from forecast_setting")['p']);
}

function ehms_forecast_list($actor, $q, $page, $perPage)
{
	$rows = ehms_forecast_rows($actor, $q);
	if (isset($q['overdue'])) { $want = (bool)$q['overdue']; $rows = array_values(array_filter($rows, function ($r) use ($want) { return $r['overdue'] === $want; })); }
	return array(array_slice($rows, ($page - 1) * $perPage, $perPage), array('page' => $page, 'per_page' => $perPage, 'total' => count($rows), 'as_of' => ehms_today_nairobi()));
}

/* Actual versus the forecast as made when each cycle started. Only cycles with a completed harvest have an actual. */
function ehms_forecast_accuracy($actor, $q)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where 1=1" . $scope;
	foreach (array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid') as $k => $col) {
		if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); }
	}
	$rows = hq("select h.uuid hive_uuid,h.no,x.colony_cycle_no,x.production_cycle_no,x.made_on,x.expected_on,x.est_honey_kg,x.est_wax_kg,x.basis,x.n_samples,x.actual_on,x.actual_honey_kg,x.actual_wax_kg
		from hive_forecast x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid" . $w . " order by x.expected_on, x.id limit 1000", $p);
	$items = array(); $n = 0; $dAbs = $dBias = $kAbs = $kBias = $pct = 0.0; $np = 0;
	foreach ($rows as $r) {
		$done = $r['actual_on'] !== null;
		$it = array('hive' => array('uuid' => $r['hive_uuid'], 'number' => $r['no']), 'colony_cycle_no' => (int)$r['colony_cycle_no'], 'production_cycle_no' => (int)$r['production_cycle_no'],
			'forecast_made_on' => $r['made_on'], 'expected_on' => $r['expected_on'], 'estimate_honey_kg' => (float)$r['est_honey_kg'], 'estimate_wax_kg' => (float)$r['est_wax_kg'],
			'basis' => $r['basis'], 'samples' => (int)$r['n_samples'], 'actual_on' => $r['actual_on'], 'actual_honey_kg' => $r['actual_honey_kg'] === null ? null : (float)$r['actual_honey_kg'],
			'actual_wax_kg' => $r['actual_wax_kg'] === null ? null : (float)$r['actual_wax_kg'], 'completed' => $done, 'variance_days' => null, 'variance_honey_kg' => null);
		if ($done) {
			$d = (int)round((strtotime($r['actual_on']) - strtotime($r['expected_on'])) / 86400);
			$k = round((float)$r['actual_honey_kg'] - (float)$r['est_honey_kg'], 2);
			$it['variance_days'] = $d; $it['variance_honey_kg'] = $k;
			$n++; $dAbs += abs($d); $dBias += $d; $kAbs += abs($k); $kBias += $k;
			if ((float)$r['actual_honey_kg'] > 0) { $pct += abs($k) / (float)$r['actual_honey_kg']; $np++; }
		}
		$items[] = $it;
	}
	$total = count($items);
	return array('as_of' => ehms_today_nairobi(), 'forecasts_made' => $total, 'with_actual' => $n,
		'data_coverage' => $total > 0 ? round($n / $total, 3) : null,
		'mean_abs_error_days' => $n ? round($dAbs / $n, 2) : null, 'mean_bias_days' => $n ? round($dBias / $n, 2) : null,
		'mean_abs_error_honey_kg' => $n ? round($kAbs / $n, 2) : null, 'mean_bias_honey_kg' => $n ? round($kBias / $n, 2) : null,
		'mean_abs_pct_error_honey' => $np ? round($pct / $np, 3) : null, 'items' => $items);
}
