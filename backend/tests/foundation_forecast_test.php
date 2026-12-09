<?php
/* Phase 4C: harvest forecast (FR-11). Uses the lifecycle helpers from foundation_lifecycle_test.php. */

function fc_producing($token, $chamberOn = '2027-01-31', $installed = '2026-12-01', $arrival = '2026-12-20', $settled = '2027-01-01')
{
	$h = lc_hive($token, $installed);
	lc_ok(lc_post($token, $h, 'ARRIVAL', $arrival));
	lc_ok(lc_post($token, $h, 'SETTLED', $settled));
	lc_ok(lc_post($token, $h, 'CHAMBER_INSTALLED', $chamberOn));
	return $h;
}
function fc_expected($h) { return hone("select l.expected_harvest_on e from hive_lifecycle l join beehive b on b.id=l.hive_id where b.uuid=?", array($h))['e']; }
function fc_summary($token, $q = array()) { $r = api('GET', '/v1/forecast/summary', $token, null, array(), $q); assert_eq(200, $r['status'], json_encode($r['body'])); return $r['body']['data']; }
function fc_harvest($token, $h, $on, $kg, $extra = array()) { lc_ready($token, $h, $on); return lc_ok(lc_post($token, $h, 'HARVEST', $on, array_merge(array('honey_kg' => $kg, 'wax_kg' => 1), $extra))); }

function test_fc_estimates_are_labelled_and_fallback_is_flagged_as_missing_data()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$s = fc_summary($a);
	assert_true($s['is_estimate'] === true && $s['note'] !== '', 'labelled as an estimate');
	assert_eq(1, $s['totals']['hives']);
	assert_eq(8.0, (float)$s['totals']['honey_kg'], 'configured fallback yield');
	assert_eq(1, $s['coverage']['fallback']);
	assert_eq(0.0, (float)$s['coverage']['history_coverage'], 'no history, all fallback');
	assert_true($s['settings_provisional'] === true, 'placeholders flagged for approval');
	$l = api('GET', '/v1/forecast/hives', $a)['body']['data'][0];
	assert_eq('fallback', $l['estimate']['basis']);
	assert_eq('low', $l['estimate']['confidence']);
	assert_eq(fc_expected($h), $l['expected_on']);
}

function test_fc_history_takes_precedence_and_raises_confidence()
{
	lc_clock('2028-06-01');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	fc_harvest($a, $h, '2027-05-01', 20);
	// second cycle: comb intact assessment, then a fresh production cycle is open for this hive
	$r = lc_view($a, $h);
	assert_eq('producing', $r['projection']['state'], 'cycle reopened after a completed harvest');
	$l = api('GET', '/v1/forecast/hives', $a, null, array(), array('hive_uuid' => $h))['body']['data'];
	$one = array_values(array_filter($l, function ($x) use ($h) { return $x['hive']['uuid'] === $h; }));
	assert_eq(1, count($one));
	assert_eq('fallback', $one[0]['estimate']['basis'], 'one sample is below the hive minimum of 2');
	fc_harvest($a, $h, '2027-12-01', 10);
	$one = api('GET', '/v1/forecast/hives', $a)['body']['data'][0];
	assert_eq('hive_history', $one['estimate']['basis']);
	assert_eq(2, $one['estimate']['samples']);
	assert_eq('medium', $one['estimate']['confidence']);
}

function test_fc_inactive_abandoned_and_retired_hives_are_excluded()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$keep = fc_producing($a);
	$ab = fc_producing($a);
	$re = fc_producing($a);
	assert_eq(3, fc_summary($a)['totals']['hives']);
	lc_ok(lc_post($a, $ab, 'ABANDON', '2027-02-10'));
	lc_ok(lc_post($a, $re, 'RETIRE', '2027-02-10'));
	$s = fc_summary($a);
	assert_eq(1, $s['totals']['hives'], 'abandoned and retired hives drop out');
	$rows = api('GET', '/v1/forecast/hives', $a)['body']['data'];
	assert_eq($keep, $rows[0]['hive']['uuid']);
	$inactive = fc_producing($a);
	assert_eq(2, fc_summary($a)['totals']['hives']);
	assert_eq(200, api('POST', "/v1/hives/$inactive/deactivate", $a, array('reason' => 'Decommissioned'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(1, fc_summary($a)['totals']['hives'], 'deactivated hive excluded');
}

function test_fc_overdue_forecasts_are_reported_separately()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$exp = fc_expected($h);
	lc_clock(date('Y-m-d', strtotime($exp . ' +10 days')));
	$s = fc_summary($a);
	assert_eq(0, $s['totals']['hives'], 'overdue hives are not mixed into the scheduled totals');
	assert_eq(1, $s['overdue']['hives']);
	$od = api('GET', '/v1/forecast/hives', $a, null, array(), array('overdue' => '1'))['body']; assert_true(isset($od['meta']), json_encode($od));
	assert_eq(1, $od['meta']['total']);
	assert_eq(10, $od['data'][0]['days_overdue']);
	assert_true($od['data'][0]['overdue'] === true);
}

function test_fc_recalculates_after_actual_events_and_corrections()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$before = fc_expected($h);
	// a deferral assessment pushes the expected date; the forecast follows the projection
	lc_ok(lc_post($a, $h, 'ASSESS', '2027-02-14', array('outcome' => 'deferred', 'reason' => 'Nectar flow delayed', 'next_assessment_on' => '2027-05-20')));
	$after = fc_expected($h);
	assert_true($after !== $before, 'deferral shifts the expected harvest date');
	assert_eq($after, api('GET', '/v1/forecast/hives', $a)['body']['data'][0]['expected_on']);
	// harvest facts are rebuilt from the ledger and follow a void correction
	lc_clock('2027-06-01');
	$r = fc_harvest($a, $h, '2027-05-01', 15);
	assert_eq(1, (int)hone("select count(*) c from hive_harvest_fact")['c']);
	$ev = hone("select uuid from hive_event where type='HARVEST'")['uuid'];
	$c = api('POST', "/v1/hives/$h/events/$ev/correct", $a, array('void' => true, 'reason' => 'Entered on the wrong hive'), array('Idempotency-Key' => new_uuid()));
	assert_true(in_array($c['status'], array(200, 201), true), 'correction accepted ' . json_encode($c['body']));
	assert_eq(0, (int)hone("select count(*) c from hive_harvest_fact")['c'], 'voided harvest leaves no yield fact');
}

function test_fc_accuracy_compares_actual_against_the_forecast_made_at_cycle_start()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	$f = hone("select * from hive_forecast")['made_on'];
	assert_eq('2027-02-15', $f, 'snapshot taken when the cycle started producing');
	$acc = api('GET', '/v1/forecast/accuracy', $a)['body']['data'];
	assert_eq(1, $acc['forecasts_made']);
	assert_eq(0, $acc['with_actual']);
	assert_eq(0.0, (float)$acc['data_coverage']);
	assert_true($acc['mean_abs_error_days'] === null, 'no actuals, no accuracy claimed');
	lc_clock('2027-06-01');
	fc_harvest($a, $h, '2027-05-01', 14);
	$acc = api('GET', '/v1/forecast/accuracy', $a)['body']['data'];
	assert_eq(1, $acc['with_actual']);
	$it = $acc['items'][0];
	assert_true($it['completed'] === true);
	assert_eq(14.0, $it['actual_honey_kg']);
	assert_eq(6.0, (float)$it['variance_honey_kg'], '14 actual versus the 8 kg fallback');
	assert_eq(2, $acc['forecasts_made'], 'the next production cycle is forecast as soon as it starts');
	assert_eq(0.5, (float)$acc['data_coverage']);
	// the snapshot is not rewritten by later recalculations
	assert_eq(8.0, (float)hone("select est_honey_kg e from hive_forecast where production_cycle_no=1")['e']);
}

function test_fc_partial_harvest_does_not_complete_the_forecast_cycle()
{
	lc_clock('2027-06-01');
	$a = login_token(mk_client('administrator'));
	$h = fc_producing($a);
	fc_harvest($a, $h, '2027-05-01', 5, array('cycle_completed' => false));
	$f = hone("select actual_on,actual_honey_kg from hive_forecast");
	assert_true($f['actual_on'] === null, 'cycle still open');
	assert_eq(5.0, (float)$f['actual_honey_kg']);
	assert_eq(0, (int)hone("select cycle_completed c from hive_harvest_fact")['c']);
	assert_eq(0, api('GET', '/v1/forecast/accuracy', $a)['body']['data']['with_actual']);
}

function test_fc_seasonal_adjustment_applies_only_with_enough_month_samples()
{
	lc_clock('2029-01-01');
	$a = login_token(mk_client('administrator'));
	$st = hone("select value from forecast_setting where name='seasonal_adjust'");
	assert_eq(1, (int)$st['value']);
	$m = ehms_forecast_yield_models();
	$e = ehms_forecast_estimate(0, null, '2029-03-10', $m, ehms_forecast_setting_values());
	assert_true($e['seasonal_factor'] === null && $e['basis'] === 'fallback', 'no factor on fallback estimates');
	// synthetic history: 3 harvests in March at 20 kg, 3 in October at 10 kg
	$m = array('hive' => array(), 'type' => array(), 'all' => array('n' => 6, 'honey' => 15.0, 'wax' => 1.0),
		'month' => array(3 => array('n' => 3, 'honey' => 20.0, 'wax' => 1.0), 10 => array('n' => 3, 'honey' => 10.0, 'wax' => 1.0)));
	$e = ehms_forecast_estimate(0, null, '2029-03-10', $m, ehms_forecast_setting_values());
	assert_eq('all_hives_history', $e['basis']);
	assert_eq(1.333, (float)$e['seasonal_factor']);
	assert_eq(20.0, (float)$e['honey_kg']);
	$e = ehms_forecast_estimate(0, null, '2029-07-10', $m, ehms_forecast_setting_values());
	assert_true($e['seasonal_factor'] === null, 'month without enough samples is not adjusted');
	assert_eq(15.0, (float)$e['honey_kg']);
}

function test_fc_settings_validate_require_permission_reason_and_audit()
{
	$a = login_token(mk_client('administrator'));
	$b = login_token(mk_client('beekeeper'));
	$g = api('GET', '/v1/forecast/settings', $b);
	assert_eq(200, $g['status'], 'read allowed');
	$put = function ($t, $body) { return api('PUT', '/v1/forecast/settings', $t, $body); };
	assert_eq(403, $put($b, array('settings' => array('fallback_honey_kg' => 9), 'reason' => 'x'))['status'], 'only administrators configure');
	assert_eq(422, $put($a, array('settings' => array('fallback_honey_kg' => 9)))['status'], 'reason required');
	assert_eq(422, $put($a, array('settings' => array('fallback_honey_kg' => -1), 'reason' => 'bad reason'))['status'], 'negative rejected');
	assert_eq(422, $put($a, array('settings' => array('min_samples_hive' => 0), 'reason' => 'bad reason'))['status'], 'minimum samples at least 1');
	$ok = $put($a, array('settings' => array('fallback_honey_kg' => 9.5), 'reason' => 'Owner-approved average'));
	assert_eq(200, $ok['status'], json_encode($ok['body']));
	assert_eq(9.5, (float)hone("select value v from forecast_setting where name='fallback_honey_kg'")['v']);
	assert_eq(0, (int)hone("select provisional p from forecast_setting where name='fallback_honey_kg'")['p'], 'approved value is no longer provisional');
	assert_true((int)hone("select count(*) c from audit_log where action like '%forecast%'")['c'] >= 1, 'change audited');
}

function test_fc_scope_is_enforced_and_customers_have_no_access()
{
	lc_clock('2027-02-15');
	$a = login_token(mk_client('administrator'));
	fc_producing($a);
	$o = mk_client('field_officer'); $ot = login_token($o);
	assert_eq(0, fc_summary($ot)['totals']['hives'], 'a field officer sees only assigned farmers');
	assert_eq(0, api('GET', '/v1/forecast/accuracy', $ot)['body']['data']['forecasts_made']);
	assert_eq(403, api('GET', '/v1/forecast/summary', login_token(mk_client('customer')))['status']);
	assert_eq(422, api('GET', '/v1/forecast/summary', $a, null, array(), array('group_by' => 'bogus'))['status']);
	assert_eq(1, fc_summary($a, array('group_by' => 'type'))['totals']['hives']);
}
