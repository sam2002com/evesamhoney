<?php
/* Lifecycle engine (FR-08, FR-09). PURE: no database, no clock. Callers pass events, rules and today's date,
   so the same inputs always give the same projection and every transition can be unit tested.

   Event: array(uuid, type, occurred_on, payload[], rule_id|null)   (effective events, oldest first)
   Rules: array(rule_id => array(d_* durations in days))
   Time passing never changes state; only recorded events do. A due date alone never marks a hive ready. */

const EHMS_LC_ACTIVE_STATES = array('awaiting_colonisation', 'colonisation_initiated', 'colony_developing', 'producing');
const EHMS_LC_GOOD_CONDITIONS = array('strong', 'good');
const EHMS_LC_CONDITIONS = array('strong', 'good', 'weak', 'queenless', 'diseased', 'pests', 'absconded');
const EHMS_LC_COMB = array('intact' => 'd_comb_intact', 'partial' => 'd_comb_partial', 'removed' => 'd_comb_removed');
const EHMS_LC_USER_EVENTS = array('INSTALL', 'ARRIVAL', 'SETTLED', 'CHAMBER_INSTALLED', 'ASSESS', 'HARVEST', 'ABANDON', 'REOCCUPY', 'RETIRE');

function ehms_lc_fail($code, $msg, $field = null)
{
	throw new ApiError(422, $code, $msg, $field === null ? null : array($field => $msg));
}

function ehms_lc_add_days($date, $days)
{
	$d = new DateTimeImmutable($date, new DateTimeZone('UTC'));
	return $d->modify(($days >= 0 ? '+' : '') . (int)$days . ' days')->format('Y-m-d');
}

function ehms_lc_valid_date($s)
{
	if (!is_string($s) || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $s)) { return false; }
	$d = DateTime::createFromFormat('Y-m-d', $s);
	return $d && $d->format('Y-m-d') === $s;
}

function ehms_lc_initial()
{
	return array('state' => 'new', 'colony_cycle_no' => 0, 'production_cycle_no' => 0, 'rule_id' => null, 'maturity_confirmed' => false,
		'next_task' => null, 'forecast_active' => false, 'last_event_uuid' => null, 'last_on' => null,
		'dates' => array('installed_on' => null, 'first_arrival_on' => null, 'arrival_on' => null, 'settled_on' => null, 'queen_excluder_on' => null, 'honey_chamber_on' => null),
		'harvest_count' => 0, 'inspection_count' => 0, 'last_inspection_on' => null, 'last_comb_condition' => null, 'chamber_present' => false);
}

function ehms_lc_rule($p, $rules)
{
	if ($p['rule_id'] === null || !isset($rules[$p['rule_id']])) { ehms_lc_fail('rule_missing', 'No lifecycle rule is pinned for this hive.'); }
	return $rules[$p['rule_id']];
}

function ehms_lc_task($code, $anchor_on, $days, $anchor_uuid, $deferred = false)
{
	return array('code' => $code, 'due_on' => ehms_lc_add_days($anchor_on, $days), 'anchor_event' => $anchor_uuid, 'anchor_on' => $anchor_on, 'deferred' => $deferred);
}

function ehms_lc_decimal($v)
{
	return is_numeric($v) && $v >= 0 && $v <= 100000 ? round((float)$v, 2) : null;
}

/* Returns the cleaned payload or throws 422. $occurred is the event date (for date-valued payload fields). */
function ehms_lc_validate_payload($type, $in, $occurred, $today)
{
	$in = is_array($in) ? $in : array();
	$out = array();
	$reason = function ($k, $min = 3) use ($in) {
		$r = trim((string)(isset($in[$k]) ? $in[$k] : ''));
		if (mb_strlen($r) < $min || mb_strlen($r) > 255) { ehms_lc_fail('validation_failed', "Give a $k of at least $min characters.", $k); }
		return $r;
	};
	switch ($type) {
		case 'INSTALL': case 'SETTLED':
			break;
		case 'ARRIVAL':
			if (empty($in['bees_observed'])) { ehms_lc_fail('validation_failed', 'Confirm that bees were observed.', 'bees_observed'); }
			$out['bees_observed'] = true;
			break;
		case 'CHAMBER_INSTALLED':
			$out['queen_excluder'] = !empty($in['queen_excluder']);
			if (!empty($in['queen_excluder_on'])) {
				if (!ehms_lc_valid_date($in['queen_excluder_on']) || $in['queen_excluder_on'] > $today) { ehms_lc_fail('validation_failed', 'Enter a valid date that is not in the future.', 'queen_excluder_on'); }
				$out['queen_excluder'] = true; $out['queen_excluder_on'] = $in['queen_excluder_on'];
			}
			break;
		case 'ASSESS':
			$o = isset($in['outcome']) ? $in['outcome'] : '';
			if (!in_array($o, array('observed', 'ready', 'deferred'), true)) { ehms_lc_fail('validation_failed', 'Outcome must be observed, ready or deferred.', 'outcome'); }
			$out['outcome'] = $o;
			$c = isset($in['colony_condition']) ? $in['colony_condition'] : null;
			if ($c !== null && !in_array($c, EHMS_LC_CONDITIONS, true)) { ehms_lc_fail('validation_failed', 'Unknown colony condition.', 'colony_condition'); }
			$out['colony_condition'] = $c;
			$out['maturity_verified'] = !empty($in['maturity_verified']);
			if ($o === 'ready') {
				if (!$out['maturity_verified']) { ehms_lc_fail('maturity_not_verified', 'Ready needs the beekeeper to verify honey maturity.', 'maturity_verified'); }
				if (!in_array($c, EHMS_LC_GOOD_CONDITIONS, true)) { ehms_lc_fail('colony_condition_not_acceptable', 'Ready needs a strong or good colony condition.', 'colony_condition'); }
			}
			if ($o === 'deferred') {
				$out['reason'] = $reason('reason');
				$n = isset($in['next_assessment_on']) ? $in['next_assessment_on'] : null;
				if (!ehms_lc_valid_date($n) || $n <= $occurred) { ehms_lc_fail('validation_failed', 'Next assessment must be a valid date after this assessment.', 'next_assessment_on'); }
				$out['next_assessment_on'] = $n;
			}
			if (!empty($in['notes'])) { $out['notes'] = mb_substr(trim((string)$in['notes']), 0, 255); }
			break;
		case 'HARVEST':
			$h = ehms_lc_decimal(isset($in['honey_kg']) ? $in['honey_kg'] : 0); $w = ehms_lc_decimal(isset($in['wax_kg']) ? $in['wax_kg'] : 0);
			if ($h === null) { ehms_lc_fail('validation_failed', 'Honey weight must be a non-negative number.', 'honey_kg'); }
			if ($w === null) { ehms_lc_fail('validation_failed', 'Wax weight must be a non-negative number.', 'wax_kg'); }
			if ($h <= 0 && $w <= 0) { ehms_lc_fail('validation_failed', 'Record a positive honey or wax weight.', 'honey_kg'); }
			$out['honey_kg'] = $h; $out['wax_kg'] = $w;
			$m = trim((string)(isset($in['method']) ? $in['method'] : ''));
			if ($m === '' || mb_strlen($m) > 60) { ehms_lc_fail('validation_failed', 'Give the harvest method.', 'method'); }
			$out['method'] = $m;
			$out['cycle_completed'] = !isset($in['cycle_completed']) || (bool)$in['cycle_completed'];
			$cc = isset($in['comb_condition']) ? $in['comb_condition'] : null;
			if ($out['cycle_completed'] && !isset(EHMS_LC_COMB[$cc])) { ehms_lc_fail('validation_failed', 'Comb condition must be intact, partial or removed.', 'comb_condition'); }
			if ($cc !== null && !isset(EHMS_LC_COMB[$cc])) { ehms_lc_fail('validation_failed', 'Comb condition must be intact, partial or removed.', 'comb_condition'); }
			$out['comb_condition'] = $cc;
			if (!empty($in['maturity_exception_reason'])) { $out['maturity_exception_reason'] = $reason('maturity_exception_reason', 5); }
			break;
		case 'ABANDON': case 'RETIRE':
			$out['reason'] = $reason('reason');
			break;
		case 'REOCCUPY':
			$out['chamber_present'] = !empty($in['chamber_present']);
			$out['comb_present'] = !empty($in['comb_present']);
			if (!empty($in['inspection_note'])) { $out['inspection_note'] = mb_substr(trim((string)$in['inspection_note']), 0, 255); }
			break;
		case 'RECALCULATE':
			break;
		default:
			ehms_lc_fail('validation_failed', 'Unknown event type.', 'type');
	}
	return $out;
}

/* Apply one effective event. Returns array(new projection, info) where info['projected_on'] is the due date of the
   task this event fulfils (for actual-versus-projected reporting). Throws 422 on an invalid transition or chronology. */
function ehms_lc_apply($p, $e, $rules, $today)
{
	$type = $e['type']; $on = $e['occurred_on']; $uuid = $e['uuid'];
	$pl = isset($e['payload']) && is_array($e['payload']) ? $e['payload'] : array();
	if (!ehms_lc_valid_date($on)) { ehms_lc_fail('validation_failed', 'Enter a valid date (YYYY-MM-DD).', 'occurred_on'); }
	if ($on > $today) { ehms_lc_fail('invalid_chronology', 'The event date cannot be in the future.', 'occurred_on'); }
	if ($p['last_on'] !== null && $on < $p['last_on']) { ehms_lc_fail('invalid_chronology', 'The event is dated before the previous event (' . $p['last_on'] . ').', 'occurred_on'); }
	$state = $p['state'];
	$allowed = array(
		'INSTALL' => array('new'),
		'ARRIVAL' => array('awaiting_colonisation'),
		'SETTLED' => array('colonisation_initiated'),
		'CHAMBER_INSTALLED' => array('colony_developing'),
		'HARVEST' => array('producing'),
		'ABANDON' => array('colonisation_initiated', 'colony_developing', 'producing'),
		'REOCCUPY' => array('abandoned'),
		'RETIRE' => array('awaiting_colonisation', 'colonisation_initiated', 'colony_developing', 'producing', 'abandoned'),
		'ASSESS' => EHMS_LC_ACTIVE_STATES,
		'RECALCULATE' => EHMS_LC_ACTIVE_STATES,
	);
	if (!isset($allowed[$type]) || !in_array($state, $allowed[$type], true)) {
		ehms_lc_fail('invalid_transition', "$type is not allowed while the hive is $state.", 'type');
	}
	if (!empty($e['rule_id'])) { $p['rule_id'] = (int)$e['rule_id']; }
	$info = array('projected_on' => null);
	$due = $p['next_task'];
	$d = &$p['dates'];

	switch ($type) {
		case 'INSTALL':
			$p['state'] = 'awaiting_colonisation'; $p['colony_cycle_no'] = 1; $d['installed_on'] = $on;
			$p['next_task'] = ehms_lc_task('ARRIVAL_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)['d_arrival_assessment'], $uuid);
			break;
		case 'ARRIVAL':
			$info['projected_on'] = $due ? $due['due_on'] : null;
			$p['state'] = 'colonisation_initiated'; $d['arrival_on'] = $on; if ($d['first_arrival_on'] === null) { $d['first_arrival_on'] = $on; }
			$p['next_task'] = ehms_lc_task('SETTLEMENT_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)['d_arrival_to_settlement'], $uuid);
			break;
		case 'SETTLED':
			$info['projected_on'] = $due ? $due['due_on'] : null;
			$p['state'] = 'colony_developing'; $d['settled_on'] = $on;
			$p['next_task'] = ehms_lc_task('CHAMBER_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)['d_settlement_to_chamber'], $uuid);
			break;
		case 'CHAMBER_INSTALLED':
			$info['projected_on'] = $due ? $due['due_on'] : null;
			if (!empty($pl['queen_excluder_on']) && $pl['queen_excluder_on'] < ($d['installed_on'] ?: '0000-00-00')) { ehms_lc_fail('invalid_chronology', 'The queen excluder date is before installation.', 'queen_excluder_on'); }
			$p['state'] = 'producing'; $p['production_cycle_no']++; $p['maturity_confirmed'] = false; $p['chamber_present'] = true;
			$d['honey_chamber_on'] = $on; $d['queen_excluder_on'] = !empty($pl['queen_excluder_on']) ? $pl['queen_excluder_on'] : (!empty($pl['queen_excluder']) ? $on : $d['queen_excluder_on']);
			$p['next_task'] = ehms_lc_task('HARVEST_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)['d_first_harvest'], $uuid);
			break;
		case 'ASSESS':
			$p['inspection_count']++; $p['last_inspection_on'] = $on;
			$o = $pl['outcome'];
			if ($o === 'ready') {
				if ($state !== 'producing') { ehms_lc_fail('invalid_transition', 'Only a producing hive can be confirmed ready for harvest.', 'outcome'); }
				$info['projected_on'] = $due ? $due['due_on'] : null;
				$p['maturity_confirmed'] = true;
				$p['next_task'] = ehms_lc_task('HARVEST', $on, 0, $uuid);
			} elseif ($o === 'deferred') {
				$p['maturity_confirmed'] = false;
				if ($due) { $p['next_task'] = array_merge($due, array('due_on' => $pl['next_assessment_on'], 'deferred' => true)); }
			}
			break;
		case 'HARVEST':
			$info['projected_on'] = $due ? $due['due_on'] : null;
			if (!$p['maturity_confirmed'] && empty($pl['maturity_exception_reason'])) {
				ehms_lc_fail('maturity_not_confirmed', 'Harvest needs a ready assessment or an authorised maturity exception with a reason.', 'maturity_exception_reason');
			}
			$p['harvest_count']++;
			if (!isset($pl['cycle_completed']) || $pl['cycle_completed']) {
				$cc = $pl['comb_condition'];
				$p['production_cycle_no']++; $p['maturity_confirmed'] = false; $p['last_comb_condition'] = $cc;
				$p['next_task'] = ehms_lc_task('HARVEST_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)[EHMS_LC_COMB[$cc]], $uuid);
			}
			break;
		case 'ABANDON':
			$p['state'] = 'abandoned'; $p['next_task'] = null; $p['maturity_confirmed'] = false;
			break;
		case 'REOCCUPY':
			$p['state'] = 'colonisation_initiated'; $p['colony_cycle_no']++; $p['production_cycle_no'] = 0; $p['maturity_confirmed'] = false;
			$d['arrival_on'] = $on; $d['settled_on'] = null;
			if (empty($pl['chamber_present'])) { $d['honey_chamber_on'] = null; $d['queen_excluder_on'] = null; }
			$p['chamber_present'] = !empty($pl['chamber_present']);
			$p['next_task'] = ehms_lc_task('SETTLEMENT_ASSESSMENT', $on, (int)ehms_lc_rule($p, $rules)['d_arrival_to_settlement'], $uuid);
			break;
		case 'RETIRE':
			$p['state'] = 'retired'; $p['next_task'] = null; $p['maturity_confirmed'] = false;
			break;
		case 'RECALCULATE':
			/* Recompute the pending task from its recorded anchor under the newly pinned rule. A deferred date is kept. */
			if ($due && empty($due['deferred'])) {
				$r = ehms_lc_rule($p, $rules);
				$days = array('ARRIVAL_ASSESSMENT' => 'd_arrival_assessment', 'SETTLEMENT_ASSESSMENT' => 'd_arrival_to_settlement', 'CHAMBER_ASSESSMENT' => 'd_settlement_to_chamber');
				if (isset($days[$due['code']])) { $p['next_task']['due_on'] = ehms_lc_add_days($due['anchor_on'], (int)$r[$days[$due['code']]]); }
				elseif ($due['code'] === 'HARVEST_ASSESSMENT') {
					$key = $p['last_comb_condition'] !== null && $p['harvest_count'] > 0 ? EHMS_LC_COMB[$p['last_comb_condition']] : 'd_first_harvest';
					$p['next_task']['due_on'] = ehms_lc_add_days($due['anchor_on'], (int)$r[$key]);
				}
			}
			break;
	}
	unset($d);
	$p['last_on'] = $on; $p['last_event_uuid'] = $uuid;
	$p['forecast_active'] = in_array($p['state'], EHMS_LC_ACTIVE_STATES, true);
	return array($p, $info);
}

/* Replay effective events (oldest first). Returns the projection; throws on the first invalid event. */
function ehms_lc_replay($events, $rules, $today)
{
	$p = ehms_lc_initial();
	foreach ($events as $e) { list($p, ) = ehms_lc_apply($p, $e, $rules, $today); }
	return $p;
}

/* Expected dates of the remaining milestones if every step lands on time (never a promise; labelled as projection). */
function ehms_lc_milestones($p, $rules)
{
	if (!$p['forecast_active'] || !$p['next_task'] || $p['rule_id'] === null || !isset($rules[$p['rule_id']])) { return array(); }
	$r = $rules[$p['rule_id']];
	$t = $p['next_task']; $m = array(); $cur = $t['due_on'];
	$chain = array('ARRIVAL_ASSESSMENT' => array('SETTLEMENT_ASSESSMENT', 'CHAMBER_ASSESSMENT', 'HARVEST_ASSESSMENT'),
		'SETTLEMENT_ASSESSMENT' => array('CHAMBER_ASSESSMENT', 'HARVEST_ASSESSMENT'),
		'CHAMBER_ASSESSMENT' => array('HARVEST_ASSESSMENT'), 'HARVEST_ASSESSMENT' => array(), 'HARVEST' => array());
	$m[] = array('code' => $t['code'], 'expected_on' => $cur);
	$days = array('SETTLEMENT_ASSESSMENT' => 'd_arrival_to_settlement', 'CHAMBER_ASSESSMENT' => 'd_settlement_to_chamber', 'HARVEST_ASSESSMENT' => 'd_first_harvest');
	foreach (isset($chain[$t['code']]) ? $chain[$t['code']] : array() as $code) {
		$cur = ehms_lc_add_days($cur, (int)$r[$days[$code]]);
		$m[] = array('code' => $code, 'expected_on' => $cur);
	}
	return $m;
}

function ehms_lc_expected_harvest($p, $rules)
{
	foreach (array_reverse(ehms_lc_milestones($p, $rules)) as $m) {
		if ($m['code'] === 'HARVEST_ASSESSMENT' || $m['code'] === 'HARVEST') { return $m['expected_on']; }
	}
	return null;
}

/* Task status from the clock: time passing changes task status only, never the biological state. */
function ehms_lc_task_status($task, $rule, $today)
{
	if (!$task) { return null; }
	if ($today > $task['due_on']) { return 'overdue'; }
	if ($today === $task['due_on']) { return 'due'; }
	$lead = $rule ? (int)$rule['d_alert_lead'] : 7;
	return $today >= ehms_lc_add_days($task['due_on'], -$lead) ? 'upcoming' : 'scheduled';
}
