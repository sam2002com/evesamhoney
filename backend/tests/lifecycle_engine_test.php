<?php
/* Phase 4A: pure lifecycle engine (FR-07..FR-10, AC-02, AC-03). No database; the clock is passed in. */

function lc_rules()
{
	return array(1 => array('d_arrival_assessment' => 30, 'd_arrival_to_settlement' => 14, 'd_settlement_to_chamber' => 30, 'd_first_harvest' => 90,
		'd_comb_intact' => 60, 'd_comb_partial' => 75, 'd_comb_removed' => 90, 'd_inspection' => 14, 'd_alert_lead' => 7),
		2 => array('d_arrival_assessment' => 10, 'd_arrival_to_settlement' => 5, 'd_settlement_to_chamber' => 10, 'd_first_harvest' => 20,
		'd_comb_intact' => 20, 'd_comb_partial' => 25, 'd_comb_removed' => 30, 'd_inspection' => 7, 'd_alert_lead' => 3));
}
function ev($type, $on, $payload = array(), $rule = null)
{
	static $n = 0; $n++;
	$defaults = array(
		'ARRIVAL' => array('bees_observed' => true),
		'HARVEST' => array('honey_kg' => 12.5, 'wax_kg' => 1, 'method' => 'smoke', 'comb_condition' => 'intact'),
		'ABANDON' => array('reason' => 'Colony absconded'), 'RETIRE' => array('reason' => 'Broken hive'),
		'ASSESS' => array('outcome' => 'observed'));
	$p = array_merge(isset($defaults[$type]) ? $defaults[$type] : array(), $payload);
	return array('uuid' => "00000000-0000-4000-8000-" . sprintf('%012d', $n), 'type' => $type, 'occurred_on' => $on,
		'payload' => ehms_lc_validate_payload($type, $p, $on, '2030-01-01'), 'rule_id' => $rule);
}
function ready($on) { return ev('ASSESS', $on, array('outcome' => 'ready', 'maturity_verified' => true, 'colony_condition' => 'good')); }
const LC_TODAY = '2030-01-01';
function through_settled() { return array(ev('INSTALL', '2026-12-01', array(), 1), ev('ARRIVAL', '2026-12-20'), ev('SETTLED', '2027-01-01')); }

function test_lc_ac02_projected_chamber_and_harvest_assessment_dates()
{
	$p = ehms_lc_replay(through_settled(), lc_rules(), LC_TODAY);
	assert_eq('colony_developing', $p['state']);
	assert_eq('CHAMBER_ASSESSMENT', $p['next_task']['code']);
	assert_eq('2027-01-31', $p['next_task']['due_on'], 'settlement 1 Jan + 30 days');
	$ms = ehms_lc_milestones($p, lc_rules());
	assert_eq('2027-05-01', $ms[1]['expected_on'], 'harvest assessment if chamber installed as projected');
	assert_eq('2027-05-01', ehms_lc_expected_harvest($p, lc_rules()));
}

function test_lc_delayed_chamber_installation_shifts_the_harvest_assessment()
{
	$p = ehms_lc_replay(array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-02-10'))), lc_rules(), LC_TODAY);
	assert_eq('producing', $p['state']);
	assert_eq('HARVEST_ASSESSMENT', $p['next_task']['code']);
	assert_eq('2027-05-11', $p['next_task']['due_on'], 'actual chamber date + 90');
}

function test_lc_chamber_records_queen_excluder_date()
{
	$p = ehms_lc_replay(array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-02-01', array('queen_excluder_on' => '2027-02-01')))), lc_rules(), LC_TODAY);
	assert_eq('2027-02-01', $p['dates']['queen_excluder_on']);
	assert_eq('2027-02-01', $p['dates']['honey_chamber_on']);
	assert_eq('2026-12-20', $p['dates']['first_arrival_on']);
}

function test_lc_due_date_alone_never_marks_ready_and_harvest_needs_maturity()
{
	$base = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31')));
	$p = ehms_lc_replay($base, lc_rules(), LC_TODAY);
	assert_eq(false, $p['maturity_confirmed'], 'time passing does not confirm maturity');
	assert_throws(function () use ($base) { ehms_lc_replay(array_merge($base, array(ev('HARVEST', '2027-05-01'))), lc_rules(), LC_TODAY); });
	$ok = ehms_lc_replay(array_merge($base, array(ev('HARVEST', '2027-05-01', array('maturity_exception_reason' => 'Verified by supervisor visit')))), lc_rules(), LC_TODAY);
	assert_eq(1, $ok['harvest_count'], 'authorised exception with a reason allows the harvest');
}

function test_lc_ready_assessment_requires_verified_maturity_and_good_condition()
{
	assert_throws(function () { ev('ASSESS', '2027-05-01', array('outcome' => 'ready', 'maturity_verified' => false, 'colony_condition' => 'good')); });
	assert_throws(function () { ev('ASSESS', '2027-05-01', array('outcome' => 'ready', 'maturity_verified' => true, 'colony_condition' => 'weak')); });
	assert_throws(function () { ev('ASSESS', '2027-05-01', array('outcome' => 'deferred')); });
	$base = through_settled();
	assert_throws(function () use ($base) { ehms_lc_replay(array_merge($base, array(ready('2027-01-10'))), lc_rules(), LC_TODAY); });
}

function test_lc_ac03_comb_condition_sets_next_cycle_duration()
{
	$exp = array('intact' => '2027-06-30', 'partial' => '2027-07-15', 'removed' => '2027-07-30');
	foreach ($exp as $comb => $due) {
		$evs = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31'), ready('2027-05-01'), ev('HARVEST', '2027-05-01', array('comb_condition' => $comb), 1)));
		$p = ehms_lc_replay($evs, lc_rules(), LC_TODAY);
		assert_eq($due, $p['next_task']['due_on'], "$comb comb");
		assert_eq(2, $p['production_cycle_no'], 'harvest closes cycle 1 and starts cycle 2');
		assert_eq(false, $p['maturity_confirmed'], 'maturity must be re-confirmed each cycle');
	}
}

function test_lc_partial_harvest_does_not_close_the_cycle()
{
	$evs = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31'), ready('2027-05-01'),
		ev('HARVEST', '2027-05-01', array('cycle_completed' => false, 'comb_condition' => null))));
	$p = ehms_lc_replay($evs, lc_rules(), LC_TODAY);
	assert_eq(1, $p['production_cycle_no'], 'cycle stays open');
	assert_eq(1, $p['harvest_count']);
	assert_eq('HARVEST', $p['next_task']['code'], 'still ready to harvest the rest');
	assert_eq(true, $p['maturity_confirmed']);
	assert_throws(function () { ev('HARVEST', '2027-05-01', array('comb_condition' => null)); });
}

function test_lc_assessment_deferral_moves_the_due_date_with_a_reason()
{
	$evs = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31'),
		ev('ASSESS', '2027-05-01', array('outcome' => 'deferred', 'reason' => 'Honey not capped yet', 'next_assessment_on' => '2027-05-15', 'colony_condition' => 'good'))));
	$p = ehms_lc_replay($evs, lc_rules(), LC_TODAY);
	assert_eq('2027-05-15', $p['next_task']['due_on']);
	assert_true($p['next_task']['deferred']);
	assert_eq(1, $p['inspection_count']);
}

function test_lc_abandonment_cancels_forecast_and_reoccupation_starts_a_new_colony_cycle()
{
	$base = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31')));
	$ab = ehms_lc_replay(array_merge($base, array(ev('ABANDON', '2027-03-01'))), lc_rules(), LC_TODAY);
	assert_eq('abandoned', $ab['state']);
	assert_eq(false, $ab['forecast_active'], 'abandonment removes the forecast');
	assert_eq(null, $ab['next_task']);
	assert_eq(null, ehms_lc_expected_harvest($ab, lc_rules()));
	$re = ehms_lc_replay(array_merge($base, array(ev('ABANDON', '2027-03-01'), ev('REOCCUPY', '2027-04-01', array('chamber_present' => true)))), lc_rules(), LC_TODAY);
	assert_eq('colonisation_initiated', $re['state']);
	assert_eq(2, $re['colony_cycle_no']);
	assert_eq(0, $re['production_cycle_no']);
	assert_eq('SETTLEMENT_ASSESSMENT', $re['next_task']['code']);
	assert_eq('2027-04-15', $re['next_task']['due_on']);
	assert_eq('2026-12-20', $re['dates']['first_arrival_on'], 'first arrival is kept across colony cycles');
	assert_eq(null, $re['dates']['settled_on'], 'new cycle has not settled yet');
	assert_eq('2027-01-31', $re['dates']['honey_chamber_on'], 'existing chamber retained when present');
	$no = ehms_lc_replay(array_merge($base, array(ev('ABANDON', '2027-03-01'), ev('REOCCUPY', '2027-04-01', array('chamber_present' => false)))), lc_rules(), LC_TODAY);
	assert_eq(null, $no['dates']['honey_chamber_on']);
}

function test_lc_invalid_transitions_and_chronology_are_rejected()
{
	$r = lc_rules();
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('ARRIVAL', '2027-01-01')), $r, LC_TODAY); });
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('INSTALL', '2027-01-01', array(), 1), ev('INSTALL', '2027-01-02', array(), 1)), $r, LC_TODAY); });
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('INSTALL', '2027-01-10', array(), 1), ev('ARRIVAL', '2027-01-05')), $r, LC_TODAY); });
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('INSTALL', '2031-01-10', array(), 1)), $r, LC_TODAY); });
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('INSTALL', '2027-01-10', array(), 1), ev('ABANDON', '2027-01-11')), $r, LC_TODAY); });
	assert_throws(function () use ($r) { ehms_lc_replay(array(ev('INSTALL', '2027-01-10', array(), 1), ev('RETIRE', '2027-01-11'), ev('ARRIVAL', '2027-01-12')), $r, LC_TODAY); });
	assert_throws(function () { ev('ARRIVAL', '2027-01-10', array('bees_observed' => false)); });
	assert_throws(function () { ev('HARVEST', '2027-05-01', array('honey_kg' => 0, 'wax_kg' => 0)); });
	assert_throws(function () { ev('HARVEST', '2027-05-01', array('honey_kg' => -1)); });
	$ex = null; try { ehms_lc_replay(array(ev('ARRIVAL', '2027-01-01')), $r, LC_TODAY); } catch (ApiError $e) { $ex = $e; }
	assert_eq('invalid_transition', $ex->codeName);
}

function test_lc_retirement_closes_tasks_and_excludes_from_forecast()
{
	$p = ehms_lc_replay(array_merge(through_settled(), array(ev('RETIRE', '2027-02-01'))), lc_rules(), LC_TODAY);
	assert_eq('retired', $p['state']);
	assert_eq(null, $p['next_task']);
	assert_eq(false, $p['forecast_active']);
}

function test_lc_actual_versus_projected_dates_are_kept_apart()
{
	$p = ehms_lc_replay(array(ev('INSTALL', '2027-01-01', array(), 1)), lc_rules(), LC_TODAY);
	list($p2, $info) = ehms_lc_apply($p, ev('ARRIVAL', '2027-02-10'), lc_rules(), LC_TODAY);
	assert_eq('2027-01-31', $info['projected_on'], 'projected (install + 30) is reported separately');
	assert_eq('2027-02-10', $p2['dates']['arrival_on'], 'actual date is what the projection uses');
	assert_eq('2027-02-24', $p2['next_task']['due_on'], 'next due is anchored on the actual date');
}

function test_lc_rule_pinned_at_cycle_start_is_not_changed_by_later_events_and_recalculation_applies_new_rule()
{
	$r = lc_rules();
	$evs = array(ev('INSTALL', '2027-01-01', array(), 1), ev('ARRIVAL', '2027-01-20'));
	$p = ehms_lc_replay($evs, $r, LC_TODAY);
	assert_eq('2027-02-03', $p['next_task']['due_on'], 'rule 1 still governs the running cycle');
	$re = ev('RECALCULATE', '2027-01-25', array(), 2);
	list($p2, ) = ehms_lc_apply($p, $re, $r, LC_TODAY);
	assert_eq(2, $p2['rule_id']);
	assert_eq('2027-01-25', $p2['next_task']['due_on'], 'explicit recalculation: arrival 20 Jan + 5 days under rule 2');
}

function test_lc_task_status_follows_the_clock_and_never_the_state()
{
	$t = array('code' => 'HARVEST_ASSESSMENT', 'due_on' => '2027-05-01');
	$rule = lc_rules()[1];
	assert_eq('scheduled', ehms_lc_task_status($t, $rule, '2027-04-01'));
	assert_eq('upcoming', ehms_lc_task_status($t, $rule, '2027-04-24'), 'alert lead is 7 days');
	assert_eq('due', ehms_lc_task_status($t, $rule, '2027-05-01'));
	assert_eq('overdue', ehms_lc_task_status($t, $rule, '2027-05-02'));
	assert_eq(null, ehms_lc_task_status(null, $rule, '2027-05-02'));
}

function test_lc_replay_is_deterministic()
{
	$evs = array_merge(through_settled(), array(ev('CHAMBER_INSTALLED', '2027-01-31'), ready('2027-05-01'), ev('HARVEST', '2027-05-01', array(), 1)));
	assert_eq(json_encode(ehms_lc_replay($evs, lc_rules(), LC_TODAY)), json_encode(ehms_lc_replay($evs, lc_rules(), LC_TODAY)));
}
