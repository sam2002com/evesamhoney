<?php
/* Phase 4A: lifecycle ledger, corrections, rules and API (FR-07..FR-09, AC-02, AC-03). The clock is injected via $GLOBALS['EHMS_TODAY']. */

function lc_clock($d) { $GLOBALS['EHMS_TODAY'] = $d; }

/* A hive with only an installation event (no arrival yet), created under a fresh admin-visible apiary. */
function lc_hive($token, $installed = '2026-12-01', $over = array())
{
	$au = apiary_for($token);
	$r = create_hive($token, hive_body($au, array_merge(array('installed_on' => $installed, 'first_arrival_on' => null, 'settled_on' => null, 'latitude' => null, 'longitude' => null), $over)));
	assert_eq(201, $r['status'], 'hive created');
	return $r['body']['data']['uuid'];
}
function lc_post($token, $hive, $type, $on, $payload = array(), $extra = array(), $key = null)
{
	$defaults = array('ARRIVAL' => array('bees_observed' => true),
		'HARVEST' => array('honey_kg' => 12.5, 'wax_kg' => 1, 'method' => 'smoke', 'comb_condition' => 'intact'),
		'ABANDON' => array('reason' => 'Colony absconded'), 'RETIRE' => array('reason' => 'Hive destroyed'), 'ASSESS' => array('outcome' => 'observed'));
	$p = array_merge(isset($defaults[$type]) ? $defaults[$type] : array(), $payload);
	return api('POST', "/v1/hives/$hive/events", $token, array_merge(array('type' => $type, 'occurred_on' => $on, 'payload' => $p), $extra), array('Idempotency-Key' => $key ?: new_uuid()));
}
function lc_ready($token, $hive, $on)
{
	return lc_post($token, $hive, 'ASSESS', $on, array('outcome' => 'ready', 'maturity_verified' => true, 'colony_condition' => 'good'));
}
function lc_view($token, $hive) { return api('GET', "/v1/hives/$hive/lifecycle", $token)['body']['data']; }
function lc_ok($r, $msg = '') { assert_eq(201, $r['status'], $msg . ' ' . json_encode(@$r['body']['error'])); return $r; }
function rule_body($over = array())
{
	return array_merge(array('scope' => 'global', 'effective_from' => ehms_today_nairobi(), 'reason' => 'Season adjustment', 'd_arrival_assessment' => 30,
		'd_arrival_to_settlement' => 14, 'd_settlement_to_chamber' => 30, 'd_first_harvest' => 90, 'd_comb_intact' => 60, 'd_comb_partial' => 75,
		'd_comb_removed' => 90, 'd_inspection' => 14, 'd_alert_lead' => 7), $over);
}
function post_rule($token, $body) { return api('POST', '/v1/lifecycle/rules', $token, $body, array('Idempotency-Key' => new_uuid())); }

function test_lcs_hive_creation_writes_ledger_events_and_mirrors_dates()
{
	lc_clock('2026-12-09');
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a);
	$h = create_hive($a, hive_body($au))['body']['data'];
	$t = lc_view($a, $h['uuid']);
	assert_eq(3, count($t['events']), 'INSTALL, ARRIVAL, SETTLED');
	assert_eq('colony_developing', $t['projection']['state']);
	assert_eq('CHAMBER_ASSESSMENT', $t['projection']['next_task']['code']);
	assert_eq('2025-03-03', $t['projection']['next_task']['due_on'], 'settled 1 Feb 2025 + 30');
	assert_eq('2025-02-01', $h['settled_on']);
	assert_true($t['projection']['rule']['provisional'], 'seeded defaults are flagged as awaiting approval');
	$row = hone("select state,next_due_on,expected_harvest_on,forecast_active from hive_lifecycle h join beehive b on b.id=h.hive_id where b.uuid=?", array($h['uuid']));
	assert_eq('colony_developing', $row['state']);
	assert_eq('2025-06-01', $row['expected_harvest_on'], 'projected harvest assessment indexed for forecasts');
}

function test_lcs_ac02_projection_and_delayed_installation_shift()
{
	lc_clock('2027-06-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2026-12-01');
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20'));
	lc_ok(lc_post($a, $h, 'SETTLED', '2027-01-01'));
	$p = lc_view($a, $h)['projection'];
	assert_eq('2027-01-31', $p['next_task']['due_on']);
	assert_eq('2027-05-01', $p['expected_harvest_on'], 'harvest assessment if the chamber is installed as projected');
	lc_ok(lc_post($a, $h, 'CHAMBER_INSTALLED', '2027-02-10'));
	$p = lc_view($a, $h)['projection'];
	assert_eq('HARVEST_ASSESSMENT', $p['next_task']['code']);
	assert_eq('2027-05-11', $p['next_task']['due_on'], 'delayed chamber installation shifts the assessment');
	assert_eq('2027-01-31', hone("select projected_on from hive_event where type='CHAMBER_INSTALLED'")['projected_on'], 'projected date stored apart from the actual one');
	assert_eq('2027-02-10', hone("select occurred_on from hive_event where type='CHAMBER_INSTALLED'")['occurred_on']);
}

function test_lcs_ac03_harvest_cycle_partial_and_duplicate_submission()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2026-12-01');
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20')); lc_ok(lc_post($a, $h, 'SETTLED', '2027-01-01')); lc_ok(lc_post($a, $h, 'CHAMBER_INSTALLED', '2027-01-31'));
	$p = lc_view($a, $h)['projection'];
	assert_eq(false, $p['maturity_confirmed'], 'due date alone does not mark ready');
	$no = lc_post($a, $h, 'HARVEST', '2027-05-01');
	assert_eq('maturity_not_confirmed', $no['body']['error']['code']);
	lc_ok(lc_ready($a, $h, '2027-05-01'));
	$part = lc_ok(lc_post($a, $h, 'HARVEST', '2027-05-01', array('cycle_completed' => false, 'comb_condition' => null, 'honey_kg' => 5)));
	assert_eq(1, lc_view($a, $h)['projection']['production_cycle_no'], 'partial harvest keeps the cycle open');
	$body = array('type' => 'HARVEST', 'occurred_on' => '2027-05-02', 'uuid' => new_uuid(), 'payload' => array('honey_kg' => 7, 'wax_kg' => 1, 'method' => 'smoke', 'comb_condition' => 'partial'));
	$k = new_uuid();
	$r1 = api('POST', "/v1/hives/$h/events", $a, $body, array('Idempotency-Key' => $k));
	$r2 = api('POST', "/v1/hives/$h/events", $a, $body, array('Idempotency-Key' => $k));
	$r3 = api('POST', "/v1/hives/$h/events", $a, $body, array('Idempotency-Key' => new_uuid()));
	assert_eq(201, $r1['status']); assert_eq(201, $r2['status']); assert_eq(201, $r3['status'], 'same event uuid, new key: prior result returned');
	assert_eq(2, (int)hone("select count(*) c from hive_event where type='HARVEST'")['c'], 'duplicate submission creates exactly one harvest event');
	$p = lc_view($a, $h)['projection'];
	assert_eq(2, $p['production_cycle_no']);
	assert_eq('2027-07-16', $p['next_task']['due_on'], 'partial comb: 2 May + 75');
	assert_eq(2, $p['harvest_count']);
	$clash = $body; $clash['payload']['honey_kg'] = 99;
	assert_eq(409, api('POST', "/v1/hives/$h/events", $a, $clash, array('Idempotency-Key' => new_uuid()))['status'], 'same uuid, different content');
}

function test_lcs_maturity_exception_needs_authority_and_reason()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$o = login_token(mk_client('field_officer'));
	$fu = create_farmer($o)['body']['data']['uuid'];
	$fm = create_farm($o, farm_body($fu))['body']['data']['uuid'];
	$au = create_apiary($o, apiary_body($fm))['body']['data']['uuid'];
	$h = create_hive($o, hive_body($au, array('installed_on' => '2026-12-01', 'first_arrival_on' => '2026-12-20', 'settled_on' => '2027-01-01', 'latitude' => null, 'longitude' => null)))['body']['data']['uuid'];
	lc_ok(lc_post($o, $h, 'CHAMBER_INSTALLED', '2027-01-31'));
	$ex = array('maturity_exception_reason' => 'Supervisor verified capped honey');
	assert_eq(403, lc_post($o, $h, 'HARVEST', '2027-05-01', $ex)['status'], 'field officer cannot authorise an exception');
	lc_ok(lc_post($a, $h, 'HARVEST', '2027-05-01', $ex));
	assert_eq(1, lc_view($a, $h)['projection']['harvest_count']);
}

function test_lcs_ready_assessment_validation_and_deferral()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a);
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20')); lc_ok(lc_post($a, $h, 'SETTLED', '2027-01-01')); lc_ok(lc_post($a, $h, 'CHAMBER_INSTALLED', '2027-01-31'));
	assert_eq('maturity_not_verified', api('POST', "/v1/hives/$h/events", $a, array('type' => 'ASSESS', 'occurred_on' => '2027-05-01', 'payload' => array('outcome' => 'ready', 'colony_condition' => 'good')), array('Idempotency-Key' => new_uuid()))['body']['error']['code']);
	assert_eq('colony_condition_not_acceptable', lc_post($a, $h, 'ASSESS', '2027-05-01', array('outcome' => 'ready', 'maturity_verified' => true, 'colony_condition' => 'weak'))['body']['error']['code']);
	lc_ok(lc_post($a, $h, 'ASSESS', '2027-05-01', array('outcome' => 'deferred', 'reason' => 'Honey not capped', 'next_assessment_on' => '2027-05-15', 'colony_condition' => 'good')));
	$p = lc_view($a, $h)['projection'];
	assert_eq('2027-05-15', $p['next_task']['due_on']);
	assert_true($p['next_task']['deferred']);
	assert_eq('overdue', $p['next_task']['status'], 'clock is 1 Aug: overdue, yet the hive is still producing');
	assert_eq('producing', $p['state'], 'time passing changes task status, not the state');
}

function test_lcs_invalid_chronology_transition_and_stale_writes_are_rejected_without_side_effects()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2027-01-10');
	assert_eq('invalid_transition', lc_post($a, $h, 'SETTLED', '2027-01-12')['body']['error']['code'], 'skipping arrival');
	assert_eq('invalid_transition', lc_post($a, $h, 'INSTALL', '2027-01-12')['body']['error']['code'], 'a second concurrent install loses cleanly');
	assert_eq('invalid_chronology', lc_post($a, $h, 'ARRIVAL', '2027-01-05')['body']['error']['code'], 'before installation');
	assert_eq('invalid_chronology', lc_post($a, $h, 'ARRIVAL', '2027-09-01')['body']['error']['code'], 'future');
	assert_eq(1, (int)hone("select count(*) c from hive_event")['c'], 'nothing was written by the rejected requests');
	assert_eq(422, lc_post($a, $h, 'RECALCULATE', '2027-01-12')['status'], 'recalculate has its own endpoint');
}

function test_lcs_corrections_append_rebuild_projection_and_keep_history()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$o = login_token(mk_client('field_officer'));
	$h = lc_hive($a);
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20'));
	$arr = hone("select uuid from hive_event where type='ARRIVAL'")['uuid'];
	lc_ok(lc_post($a, $h, 'SETTLED', '2027-01-05'));
	$before = hone("select * from hive_event where uuid=?", array($arr));
	assert_eq(403, api('POST', "/v1/hives/$h/events/$arr/correct", $o, array('occurred_on' => '2026-12-22', 'reason' => 'Wrong date entered'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(422, api('POST', "/v1/hives/$h/events/$arr/correct", $a, array('occurred_on' => '2026-12-22'), array('Idempotency-Key' => new_uuid()))['status'], 'reason required');
	$ok = api('POST', "/v1/hives/$h/events/$arr/correct", $a, array('occurred_on' => '2026-12-22', 'reason' => 'Wrong date entered'), array('Idempotency-Key' => new_uuid()));
	assert_eq(201, $ok['status']);
	$t = $ok['body']['data']['timeline'];
	assert_eq('2026-12-22', $t['projection']['dates']['arrival_on']);
	assert_eq(4, count($t['events']), 'history grows; nothing is deleted');
	$orig = array_values(array_filter($t['events'], function ($e) { return $e['type'] === 'ARRIVAL'; }))[0];
	assert_true(isset($orig['superseded_by']) && $orig['effective_occurred_on'] === '2026-12-22');
	$after = hone("select * from hive_event where uuid=?", array($arr));
	assert_eq($before, $after, 'the original ledger row is untouched');
	$bad = api('POST', "/v1/hives/$h/events/$arr/correct", $a, array('occurred_on' => '2027-02-01', 'reason' => 'Trying to move past settlement'), array('Idempotency-Key' => new_uuid()));
	assert_eq('correction_invalid', $bad['body']['error']['code'], 'a correction that breaks chronology is refused');
	$void = api('POST', "/v1/hives/$h/events/$arr/correct", $a, array('void' => true, 'reason' => 'Entered on the wrong hive'), array('Idempotency-Key' => new_uuid()));
	assert_eq('correction_invalid', $void['body']['error']['code'], 'cannot remove an event later events depend on');
	assert_eq(4, (int)hone("select count(*) c from hive_event")['c'], 'refused corrections leave no rows');
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='lifecycle.correct'")['c']);
}

function test_lcs_voiding_a_trailing_event_is_a_correction_not_a_deletion()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a);
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20'));
	$arr = hone("select uuid from hive_event where type='ARRIVAL'")['uuid'];
	$r = api('POST', "/v1/hives/$h/events/$arr/correct", $a, array('void' => true, 'reason' => 'Entered on the wrong hive'), array('Idempotency-Key' => new_uuid()));
	assert_eq(201, $r['status']);
	assert_eq('awaiting_colonisation', $r['body']['data']['timeline']['projection']['state']);
	assert_eq(null, hone("select first_arrival_on from beehive where uuid=?", array($h))['first_arrival_on'], 'mirrored hive date follows the corrected ledger');
	assert_eq(3, (int)hone("select count(*) c from hive_event")['c']);
}

function test_lcs_abandonment_and_reoccupation_with_status_mirroring_and_capacity()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$au = apiary_for($a, array('capacity' => 1));
	$h = create_hive($a, hive_body($au, array('installed_on' => '2026-12-01', 'first_arrival_on' => '2026-12-20', 'settled_on' => '2027-01-01', 'latitude' => null, 'longitude' => null)))['body']['data']['uuid'];
	lc_ok(lc_post($a, $h, 'CHAMBER_INSTALLED', '2027-01-31'));
	lc_ok(lc_post($a, $h, 'ABANDON', '2027-03-01'));
	$t = lc_view($a, $h)['projection'];
	assert_eq('abandoned', $t['state']);
	assert_eq(false, $t['forecast_active']);
	assert_eq(null, $t['expected_harvest_on']);
	assert_eq('abandoned', hone("select status from beehive where uuid=?", array($h))['status']);
	assert_eq(0, (int)hone("select forecast_active c from hive_lifecycle")['c'] );
	$other = create_hive($a, hive_body($au, array('installed_on' => '2027-03-05', 'first_arrival_on' => null, 'settled_on' => null, 'latitude' => null, 'longitude' => null)));
	assert_eq(201, $other['status'], 'an abandoned hive frees its slot');
	assert_eq('apiary_full', lc_post($a, $h, 'REOCCUPY', '2027-04-01', array('chamber_present' => true))['body']['error']['code'], 'reoccupation respects capacity');
	hq("update beehive set status='inactive' where uuid=?", array($other['body']['data']['uuid']));
	lc_ok(lc_post($a, $h, 'REOCCUPY', '2027-04-01', array('chamber_present' => true)));
	$t = lc_view($a, $h)['projection'];
	assert_eq(2, $t['colony_cycle_no']);
	assert_eq('colonisation_initiated', $t['state']);
	assert_eq('active', hone("select status from beehive where uuid=?", array($h))['status']);
}

function test_lcs_retirement_is_final_and_recorded()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a);
	lc_ok(lc_post($a, $h, 'RETIRE', '2027-02-01'));
	assert_eq('retired', hone("select status from beehive where uuid=?", array($h))['status']);
	assert_eq('invalid_transition', lc_post($a, $h, 'ARRIVAL', '2027-02-02')['body']['error']['code']);
	assert_eq(null, lc_view($a, $h)['projection']['next_task']);
}

function test_lcs_scope_and_permissions_for_events()
{
	lc_clock('2027-08-01');
	$o1 = login_token(mk_client('field_officer')); $o2 = login_token(mk_client('field_officer'));
	$h = lc_hive($o1);
	assert_eq(404, lc_post($o2, $h, 'ARRIVAL', '2026-12-20')['status'], 'unassigned officer cannot record');
	assert_eq(404, api('GET', "/v1/hives/$h/lifecycle", $o2)['status']);
	lc_ok(lc_post($o1, $h, 'ARRIVAL', '2026-12-20'));
	assert_eq(200, api('GET', "/v1/hives/$h/lifecycle", login_token(mk_client('management')))['status']);
	assert_eq(403, lc_post(login_token(mk_client('management')), $h, 'SETTLED', '2027-01-01')['status'], 'management is read-only');
	assert_eq(403, lc_post(login_token(mk_client('customer')), $h, 'SETTLED', '2027-01-01')['status']);
	$bk = mk_client('beekeeper'); $bt = login_token($bk);
	assert_eq(404, lc_post($bt, $h, 'SETTLED', '2027-01-01')['status'], 'unassigned beekeeper');
	hq("insert into assignment (client_id,entity_type,entity_id) values (?,'apiary',?)", array((int)$bk['id'], (int)hone("select apiaryid a from beehive where uuid=?", array($h))['a']));
	lc_ok(lc_post($bt, $h, 'SETTLED', '2027-01-01'));
	assert_eq(403, api('POST', "/v1/hives/$h/lifecycle/recalculate", $bt, array('reason' => 'Because'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(401, api('POST', "/v1/hives/$h/events", null, array('type' => 'ASSESS'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(400, api('POST', "/v1/hives/$h/events", $bt, array('type' => 'ASSESS', 'payload' => array('outcome' => 'observed')))['body']['error']['code'] === 'idempotency_key_required' ? 400 : 0, 'key required');
}

function test_lcs_rule_precedence_hive_override_over_type_county_season_over_global()
{
	lc_clock('2027-06-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2027-06-01');
	$hu = (int)hone("select id from beehive where uuid=?", array($h))['id'];
	$resolve = function () use ($a, $h) { return api('GET', '/v1/lifecycle/rules/resolve', $a, null, array(), array('hive_uuid' => $h))['body']['data']; };
	assert_eq('global', $resolve()['scope']);
	$type = post_rule($a, rule_body(array('scope' => 'match', 'hive_type_id' => type_id(), 'd_first_harvest' => 80)));
	assert_eq(201, $type['status']);
	assert_eq('match', $resolve()['scope']);
	$both = post_rule($a, rule_body(array('scope' => 'match', 'hive_type_id' => type_id(), 'county_id' => 1, 'd_first_harvest' => 70)));
	assert_eq(201, $both['status']);
	assert_eq(70, $resolve()['d_first_harvest'], 'more specific type+county beats type only');
	$season = post_rule($a, rule_body(array('scope' => 'match', 'season_from' => 5, 'season_to' => 7, 'county_id' => 2, 'd_first_harvest' => 60)));
	assert_eq(201, $season['status'], 'a different county does not clash');
	$ov = post_rule($a, rule_body(array('scope' => 'hive', 'hive_uuid' => $h, 'd_first_harvest' => 50, 'reason' => 'Strong colony, shorter cycle')));
	assert_eq(201, $ov['status']);
	assert_eq('hive', $resolve()['scope']);
	assert_eq(50, $resolve()['d_first_harvest'], 'hive override wins');
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='lifecycle.rule_create' and detail like '%hive%'")['c'] > 0 ? 1 : 0);
}

function test_lcs_ambiguous_rules_are_rejected_and_guarded_at_resolution()
{
	lc_clock('2027-06-01');
	$a = login_token(mk_client('administrator'));
	assert_eq(201, post_rule($a, rule_body(array('scope' => 'match', 'hive_type_id' => type_id(), 'season_from' => 3, 'season_to' => 6)))['status']);
	$r = post_rule($a, rule_body(array('scope' => 'match', 'county_id' => 1, 'season_from' => 5, 'season_to' => 8)));
	assert_eq('ambiguous_rule', $r['body']['error']['code'], 'type+season and county+season can both match one hive');
	assert_eq(201, post_rule($a, rule_body(array('scope' => 'match', 'county_id' => 1, 'season_from' => 9, 'season_to' => 12)))['status'], 'disjoint seasons are fine');
	assert_eq(201, post_rule($a, rule_body(array('scope' => 'match', 'hive_type_id' => type_id(), 'season_from' => 3, 'season_to' => 6, 'd_first_harvest' => 85)))['status'], 'same key: a new version');
	assert_eq(2, (int)hone("select max(version) v from lifecycle_rule where scope='match' and hive_type_id=? and season_from=3", array(type_id()))['v']);
	/* force an ambiguity directly (e.g. bad import) to prove resolution refuses to guess */
	lc_clock('2027-06-02');
	$h = lc_hive($a, '2027-06-02');
	hq("insert into lifecycle_rule (scope,county_id,season_from,season_to,version,effective_from,d_arrival_assessment,d_arrival_to_settlement,d_settlement_to_chamber,d_first_harvest,d_comb_intact,d_comb_partial,d_comb_removed,d_inspection,d_alert_lead,reason,created_at)
		values ('match',1,3,6,1,'2020-01-01',1,1,1,1,1,1,1,1,1,'forced overlap',utc_timestamp())");
	$res = api('GET', '/v1/lifecycle/rules/resolve', $a, null, array(), array('hive_uuid' => $h, 'date' => '2027-06-02'));
	assert_eq('ambiguous_rule', $res['body']['error']['code']);
}

function test_lcs_rule_validation_permissions_approval_and_no_backdating()
{
	lc_clock('2027-06-01');
	$a = login_token(mk_client('administrator'));
	$o = login_token(mk_client('field_officer'));
	assert_eq(403, post_rule($o, rule_body())['status'], 'only administrators manage rules');
	assert_eq(200, api('GET', '/v1/lifecycle/rules', $o)['status']);
	$bad = post_rule($a, rule_body(array('d_first_harvest' => -1, 'effective_from' => '2027-05-31', 'reason' => 'x')));
	assert_eq(422, $bad['status']);
	foreach (array('d_first_harvest', 'effective_from', 'reason') as $f) { assert_true(isset($bad['body']['error']['details'][$f]), "error for $f"); }
	assert_eq(201, post_rule($a, rule_body(array('d_alert_lead' => 0)))['status'], 'zero durations are allowed');
	assert_eq(422, post_rule($a, rule_body(array('scope' => 'match')))['status'], 'a match rule needs a criterion');
	assert_eq(403, post_rule($o, rule_body(array('scope' => 'hive')))['status']);
	$seed = hone("select id from lifecycle_rule where scope='global' and version=1")['id'];
	assert_eq(403, api('POST', "/v1/lifecycle/rules/$seed/approve", $o)['status']);
	$ap = api('POST', "/v1/lifecycle/rules/$seed/approve", $a);
	assert_eq(false, $ap['body']['data']['provisional']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='lifecycle.rule_approve'")['c']);
}

function test_lcs_new_rule_version_affects_only_new_cycles_until_explicit_recalculation()
{
	lc_clock('2027-05-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2027-05-01');
	assert_eq('2027-05-31', lc_view($a, $h)['projection']['next_task']['due_on'], 'install + 30 under the default rule');
	lc_clock('2027-06-01');
	assert_eq(201, post_rule($a, rule_body(array('d_arrival_assessment' => 10)))['status']);
	assert_eq('2027-05-31', lc_view($a, $h)['projection']['next_task']['due_on'], 'the running cycle keeps the rule it started with');
	$o = login_token(mk_client('field_officer'));
	assert_eq(403, api('POST', "/v1/hives/$h/lifecycle/recalculate", $o, array('reason' => 'Apply new rule'), array('Idempotency-Key' => new_uuid()))['status']);
	assert_eq(422, api('POST', "/v1/hives/$h/lifecycle/recalculate", $a, array(), array('Idempotency-Key' => new_uuid()))['status'], 'reason required');
	$r = api('POST', "/v1/hives/$h/lifecycle/recalculate", $a, array('reason' => 'Apply the shorter arrival window'), array('Idempotency-Key' => new_uuid()));
	assert_eq(201, $r['status']);
	assert_eq('2027-05-11', $r['body']['data']['projection']['next_task']['due_on'], 'explicit recalculation anchors on the actual install date');
	assert_eq(2, $r['body']['data']['projection']['rule']['version']);
	assert_eq(1, (int)hone("select count(*) c from hive_event where type='RECALCULATE'")['c']);
	$h2 = lc_hive($a, '2027-06-01');
	assert_eq('2027-06-11', lc_view($a, $h2)['projection']['next_task']['due_on'], 'a new cycle uses the new rule from the start');
}

function test_lcs_rule_effective_dates_are_respected_per_event_date()
{
	lc_clock('2027-05-25');
	$a = login_token(mk_client('administrator'));
	assert_eq(201, post_rule($a, rule_body(array('effective_from' => '2027-06-01', 'd_arrival_assessment' => 10)))['status']);
	$early = lc_hive($a, '2027-05-20');
	assert_eq('2027-06-19', lc_view($a, $early)['projection']['next_task']['due_on'], 'installed before the effective date: old rule');
	lc_clock('2027-06-02');
	$late = lc_hive($a, '2027-06-02');
	assert_eq('2027-06-12', lc_view($a, $late)['projection']['next_task']['due_on'], 'installed after the effective date: new rule');
}

function test_lcs_ledger_audit_and_timeline_contents()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a);
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2026-12-20', array(), array('evidence_note' => 'Photo taken by beekeeper')));
	$t = lc_view($a, $h);
	$ev = $t['events'][1];
	assert_eq('ARRIVAL', $ev['type']);
	assert_eq('Photo taken by beekeeper', $ev['evidence_note']);
	assert_eq('2026-12-31', $ev['projected_on'], 'install 1 Dec + 30');
	assert_true($ev['recorded_at'] !== null && $ev['actor_id'] !== null);
	assert_true(count($t['projection']['milestones']) === 3, 'settlement, chamber and harvest projections');
	assert_true(1 <= (int)hone("select count(*) c from audit_log where action='lifecycle.event'")['c']);
}
