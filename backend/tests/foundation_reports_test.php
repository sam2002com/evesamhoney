<?php
/* Phase 6: reports reconcile to source records, exports respect scope and match totals, zero denominators are N/A (FR-21, AC-06). */

function rp_get($token, $name, $q = array(), $raw = false) { return api('GET', "/v1/reports/$name", $token, null, array(), $q); }
function rp_data($token, $name, $q = array()) { $r = rp_get($token, $name, $q); assert_eq(200, $r['status'], json_encode($r['body'])); return $r['body']['data']; }
function rp_harvested($token, $kg, $wax = 1, $on = '2027-05-01', $chamber = '2027-01-31')
{
	$h = fc_producing($token, $chamber);
	lc_ready($token, $h, $on);
	assert_eq(201, fw_post($token, "/v1/hives/$h/harvests", fw_harv(array('honey_kg' => $kg, 'wax_kg' => $wax, 'harvested_on' => $on, 'gross_comb_kg' => null)))['status']);
	return $h;
}
function rp_row($rep, $key, $val) { foreach ($rep['rows'] as $r) { if ($r[$key] === $val) { return $r; } } return null; }

function test_rp_production_reconciles_to_the_stock_ledger_and_excludes_reversals()
{
	lc_clock('2027-06-10');
	$a = login_token(mk_client('administrator'));
	rp_harvested($a, 10, 1); rp_harvested($a, 20, 2); $x = rp_harvested($a, 5, 0.5);
	$rev = hone("select h.uuid from harvest h join beehive b on b.id=h.hive_id where b.uuid=?", array($x))['uuid'];
	assert_eq(200, fw_post($a, "/v1/harvests/$rev/reverse", array('reason' => 'Wrong hive entered'))['status']);
	$r = rp_data($a, 'production', array('group_by' => 'month'));
	assert_eq(2, $r['totals']['harvests']);
	assert_eq(30.0, (float)$r['totals']['honey_kg']);
	assert_eq(3.0, (float)$r['totals']['wax_kg']);
	assert_eq(15.0, (float)$r['totals']['honey_per_harvest_kg']);
	$sum = 0; foreach ($r['rows'] as $row) { $sum += $row['honey_kg']; }
	assert_eq(30.0, (float)$sum, 'rows add up to the totals');
	$ledger = (float)hone("select sum(qty_kg) q from stock_movement where item='raw_honey'")['q'];
	assert_eq($ledger, (float)$r['totals']['honey_kg'], 'report equals the stock ledger');
	$s = api('GET', '/v1/stock/summary', $a)['body']['data']['items'];
	assert_eq(30.0, (float)array_values(array_filter($s, function ($i) { return $i['item'] === 'raw_honey'; }))[0]['qty_kg']);
	$none = rp_data($a, 'production', array('from' => '2027-07-01'));
	assert_eq(0, $none['totals']['harvests']);
	assert_true($none['totals']['honey_per_harvest_kg'] === null, 'zero denominator is N/A, not 0');
}

function test_rp_exports_reconcile_with_json_totals_and_are_audited()
{
	lc_clock('2027-06-10');
	$a = login_token(mk_client('administrator'));
	rp_harvested($a, 10); rp_harvested($a, 20);
	$json = rp_data($a, 'production', array('group_by' => 'month'));
	$csv = rp_get($a, 'production', array('group_by' => 'month', 'format' => 'csv'));
	assert_eq(200, $csv['status']);
	assert_true(strpos($csv['headers']['Content-Type'], 'text/csv') === 0);
	$lines = array_map('str_getcsv', array_values(array_filter(explode("\n", $csv['raw']), 'strlen')));
	$total = null; foreach ($lines as $l) { if ($l[0] === 'TOTAL') { $total = $l; } }
	assert_true($total !== null, 'totals row present');
	assert_eq(number_format($json['totals']['honey_kg'], 2, '.', ''), $total[3], 'CSV honey total equals JSON total');
	$x = rp_get($a, 'production', array('format' => 'xlsx'));
	assert_eq('PK', substr($x['raw'], 0, 2), 'xlsx is a zip');
	$z = new ZipArchive(); $tmp = tempnam(sys_get_temp_dir(), 'x'); file_put_contents($tmp, $x['raw']); assert_true($z->open($tmp) === true);
	assert_true(strpos($z->getFromName('xl/worksheets/sheet1.xml'), '30') !== false); $z->close(); unlink($tmp);
	$p = rp_get($a, 'production', array('format' => 'pdf'));
	assert_eq('%PDF', substr($p['raw'], 0, 4)); assert_true(strpos($p['raw'], '%%EOF') !== false);
	assert_eq(3, (int)hone("select count(*) c from audit_log where action='report.export'")['c']);
	assert_eq(422, rp_get($a, 'production', array('format' => 'doc'))['status']);
}

function test_rp_exports_respect_permissions_and_scope_and_neutralise_formulas()
{
	lc_clock('2027-06-10');
	$a = login_token(mk_client('administrator'));
	rp_harvested($a, 10);
	hq("update farmer set name='=HYPERLINK(\"http://x\")'");
	$csv = rp_get($a, 'farmers', array('format' => 'csv'))['raw'];
	assert_true(strpos($csv, "'=HYPERLINK") !== false && strpos($csv, ',=HYPERLINK') === false, 'formula neutralised');
	$b = login_token(mk_client('beekeeper'));
	assert_eq(200, rp_get($b, 'farmers')['status']);
	assert_eq(403, rp_get($b, 'farmers', array('format' => 'csv'))['status'], 'read is not export');
	assert_eq(403, rp_get(login_token(mk_client('customer')), 'farmers')['status']);
	$o = login_token(mk_client('field_officer'));
	$fo = rp_data($o, 'farmers'); assert_eq(0, count($fo['rows']), 'officer sees only assigned farmers');
	assert_eq(0, rp_data($o, 'production')['totals']['harvests']);
	assert_eq(0, (int)rp_data($o, 'hives')['totals']['hives']);
	assert_true(strpos(rp_get($o, 'farmers', array('format' => 'csv'))['raw'], 'HYPERLINK') === false, 'export is scoped');
	assert_eq(422, rp_get($a, 'production', array('from' => 'nope'))['status']);
	assert_eq(422, rp_get($a, 'production', array('from' => '2027-02-01', 'to' => '2027-01-01'))['status']);
	assert_eq(404, rp_get($a, 'nonsense')['status']);
	assert_eq(9, count(api('GET', '/v1/reports', $a)['body']['data']));
}

function test_rp_farmers_rank_by_honey_and_farms_apiaries_drill_down()
{
	lc_clock('2027-06-10');
	$a = login_token(mk_client('administrator'));
	rp_harvested($a, 10); rp_harvested($a, 30);
	create_farmer($a);                                   // a registered farmer with nothing yet
	$f = rp_data($a, 'farmers');
	assert_eq(3, count($f['rows']));
	assert_eq(30.0, $f['rows'][0]['honey_kg']); assert_eq(1, $f['rows'][0]['rank']); assert_eq(2, $f['rows'][1]['rank']);
	assert_true($f['rows'][2]['rank'] === null && $f['rows'][2]['honey_per_active_hive_kg'] === null, 'no harvests: unranked, N/A yield');
	assert_eq(40.0, (float)$f['totals']['honey_kg']);
	$farms = rp_data($a, 'farms', $f['rows'][0]['drill']['filters']);
	assert_eq(1, count($farms['rows'])); assert_eq(30.0, $farms['rows'][0]['honey_kg']);
	$ap = rp_data($a, 'apiaries', $farms['rows'][0]['drill']['filters']);
	assert_eq(1, count($ap['rows']));
	$hv = rp_data($a, 'hives', $ap['rows'][0]['drill']['filters']);
	assert_eq(1, count($hv['rows'])); assert_eq(30.0, $hv['rows'][0]['honey_kg']);
	$all = rp_data($a, 'hives');
	assert_eq($hv['rows'][0]['hive_uuid'] !== null, true);
	assert_eq(2, $all['totals']['hives']); assert_eq(40.0, (float)$all['totals']['honey_kg'], 'hive report totals match the farmer report');
}

function test_rp_occupancy_uses_installed_active_hives_and_handles_zero_denominators()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a, array('capacity' => 10));
	$mk = function ($installed) use ($a, $au) {
		$r = create_hive($a, hive_body($au, array('installed_on' => $installed, 'first_arrival_on' => null, 'settled_on' => null, 'latitude' => null, 'longitude' => null)));
		assert_eq(201, $r['status']); return $r['body']['data']['uuid'];
	};
	$h1 = $mk('2026-12-01'); lc_ok(lc_post($a, $h1, 'ARRIVAL', '2026-12-20'));       // occupied
	$h2 = $mk('2026-12-01');                                                          // installed, awaiting bees
	$h3 = $mk('2026-12-01'); lc_ok(lc_post($a, $h3, 'ARRIVAL', '2026-12-20')); lc_ok(lc_post($a, $h3, 'ABANDON', '2026-12-25'));
	$r = rp_data($a, 'apiaries');
	$row = $r['rows'][0];
	assert_eq(2, $row['active_hives'], 'abandoned hive is not an installed active hive');
	assert_eq(1, $row['occupied_hives']);
	assert_eq(0.5, $row['occupancy']);
	assert_eq(0.2, $row['capacity_used']);
	assert_true($row['honey_per_active_hive_kg'] === 0.0 || $row['honey_per_active_hive_kg'] === 0 , 'no harvests is 0 kg over a positive denominator');
	$empty = apiary_for($a);
	$r2 = rp_data($a, 'apiaries'); $e = rp_row($r2, 'apiary_uuid', $empty);
	assert_true($e['occupancy'] === null && $e['honey_per_active_hive_kg'] === null, 'no hives: N/A');
	assert_eq(0.0, (float)$e['capacity_used'], 'capacity is set, so 0 of capacity is a real zero');
	$csv = rp_get($a, 'apiaries', array('format' => 'csv'))['raw'];
	assert_true(strpos($csv, 'N/A') !== false, 'exports show N/A');
	$lc = rp_data($a, 'lifecycle');
	$t = $lc['totals'];
	assert_eq(3, $t['hives']); assert_eq(2, $t['colonised']); assert_eq(0.6667, $t['colonisation_rate']); assert_eq(19.0, (float)$t['avg_days_to_colonise']);
	assert_eq(1, $t['abandoned_hives']); assert_eq(0.5, $t['abandonment_rate']);
}

function test_rp_hive_report_durations_overdue_tasks_and_unproductive_flag()
{
	lc_clock('2028-06-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2026-12-01'); lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20')); lc_ok(lc_post($a, $h, 'SETTLED', '2027-01-01'));
	$r = rp_data($a, 'hives');
	$row = $r['rows'][0];
	assert_eq(19, $row['colonisation_days']); assert_eq(12, $row['settlement_days']);
	assert_eq('Yes', $row['unproductive'], 'developing, over a year old, never harvested');
	assert_true($row['overdue_tasks'] >= 1, 'the chamber assessment is long overdue');
	$ov = rp_data($a, 'overdue_tasks');
	assert_eq($row['overdue_tasks'], $ov['totals']['tasks']);
	assert_true($ov['rows'][0]['days_overdue'] > 300);
	$csv = rp_get($a, 'hives', array('format' => 'csv'))['raw'];
	assert_true(strpos($csv, 'TOTAL') !== false);
	assert_eq(0, rp_data($a, 'hives', array('state' => 'producing'))['totals']['hives'], 'state filter');
}

function test_rp_comb_retention_and_forecast_variance()
{
	lc_clock('2027-12-20');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	lc_ready($a, $h, '2027-05-01'); fw_post($a, "/v1/hives/$h/harvests", fw_harv(array('harvested_on' => '2027-05-01', 'honey_kg' => 10, 'gross_comb_kg' => null)));
	lc_ready($a, $h, '2027-07-01'); fw_post($a, "/v1/hives/$h/harvests", fw_harv(array('harvested_on' => '2027-07-01', 'honey_kg' => 6, 'comb_condition' => 'partial', 'gross_comb_kg' => null)));
	$c = rp_data($a, 'comb_retention');
	$intact = rp_row($c, 'comb_condition', 'intact');
	assert_eq(1, $intact['harvests']); assert_eq(61.0, (float)$intact['avg_days_to_next_harvest']);
	$partial = rp_row($c, 'comb_condition', 'partial');
	assert_true($partial['avg_days_to_next_harvest'] === null, 'no later harvest: N/A');
	assert_eq(2, $c['totals']['harvests']); assert_eq(16.0, (float)$c['totals']['honey_kg']);
	$v = rp_data($a, 'forecast_variance');
	assert_eq(3, $v['totals']['forecasts']); assert_eq(0.6667, $v['totals']['data_coverage'], 'two completed cycles of three; the third just started');
	assert_true($v['totals']['mean_abs_error_honey_kg'] !== null);
	$only = rp_data($a, 'forecast_variance', array('from' => '2030-01-01'));
	assert_eq(0, $only['totals']['forecasts']); assert_true($only['totals']['data_coverage'] === null);
	$by = rp_data($a, 'production', array('group_by' => 'comb'));
	assert_eq(2, count($by['rows']));
	assert_eq(422, rp_get($a, 'production', array('group_by' => 'bogus'))['status']);
	assert_eq(2, count(rp_data($a, 'production', array('group_by' => 'month_of_year'))['rows']));
}
