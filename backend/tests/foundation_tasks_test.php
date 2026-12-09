<?php
/* Phase 4B: tasks, notifications and the daily scheduler (FR-10, AC-06). Clocks are injected (EHMS_TODAY, EHMS_NOW). */

function open_tasks($hiveUuid)
{
	return hq("select t.code,t.due_on,t.status,t.closed_reason from hive_task t join beehive h on h.id=t.hive_id where h.uuid=? order by t.id", array($hiveUuid));
}
function task_codes($hiveUuid, $status = 'open')
{
	$c = array_values(array_map(function ($t) { return $t['code']; }, array_filter(open_tasks($hiveUuid), function ($t) use ($status) { return $t['status'] === $status; })));
	sort($c);
	return $c;
}
function notes($kind = null, $channel = 'in_app')
{
	return hq("select n.kind,n.client_id,n.status,n.attempts,n.title from ehms_notification n where n.channel=?" . ($kind ? " and n.kind=?" : "") . " order by n.id", $kind ? array($channel, $kind) : array($channel));
}
/* An officer who owns the farmer (auto-assigned on creation) and a hive installed on $installed. */
function officer_hive($installed = '2027-05-01')
{
	$o = mk_client('field_officer'); $ot = login_token($o);
	$fu = create_farmer($ot)['body']['data']['uuid'];
	$fm = create_farm($ot, farm_body($fu))['body']['data']['uuid'];
	$au = create_apiary($ot, apiary_body($fm))['body']['data']['uuid'];
	$h = create_hive($ot, hive_body($au, array('installed_on' => $installed, 'first_arrival_on' => null, 'settled_on' => null, 'latitude' => null, 'longitude' => null)));
	assert_eq(201, $h['status'], 'hive created');
	return array($o, $ot, $h['body']['data']['uuid']);
}

function test_task_reconciliation_follows_the_projection_without_duplicates()
{
	lc_clock('2027-05-10');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2027-05-01');
	assert_eq(array('ARRIVAL_ASSESSMENT', 'INSPECTION'), task_codes($h));
	$t = open_tasks($h);
	assert_eq('2027-05-31', $t[0]['due_on']);
	assert_eq('2027-05-15', $t[1]['due_on'], 'inspection interval 14 days from installation');
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2027-05-05'));
	assert_eq(array('INSPECTION', 'SETTLEMENT_ASSESSMENT'), task_codes($h), 'the fulfilled task closes, the next one opens');
	assert_eq(array('ARRIVAL_ASSESSMENT'), task_codes($h, 'done'));
	lc_ok(lc_post($a, $h, 'ASSESS', '2027-05-08', array('outcome' => 'deferred', 'reason' => 'Few bees yet', 'next_assessment_on' => '2027-05-30', 'colony_condition' => 'weak')));
	$s = array_values(array_filter(open_tasks($h), function ($x) { return $x['code'] === 'SETTLEMENT_ASSESSMENT'; }));
	assert_eq(1, count($s), 'a deferral moves the same task, it does not add another');
	assert_eq('2027-05-30', $s[0]['due_on']);
	$insp = array_values(array_filter(open_tasks($h), function ($x) { return $x['code'] === 'INSPECTION' && $x['status'] === 'open'; }));
	assert_eq('2027-05-22', $insp[0]['due_on'], 'recording an assessment restarts the inspection interval');
	assert_eq(1, count(array_filter(open_tasks($h), function ($x) { return $x['code'] === 'INSPECTION' && $x['status'] === 'done'; })));
}

function test_abandonment_and_retirement_close_their_tasks_and_a_correction_reopens_them()
{
	lc_clock('2027-08-01');
	$a = login_token(mk_client('administrator'));
	$h = lc_hive($a, '2027-05-01');
	lc_ok(lc_post($a, $h, 'ARRIVAL', '2027-05-05'));
	lc_ok(lc_post($a, $h, 'ABANDON', '2027-06-01'));
	assert_eq(array(), task_codes($h), 'no open tasks once abandoned');
	assert_eq(2, count(array_filter(open_tasks($h), function ($x) { return $x['status'] === 'cancelled'; })));
	$ab = hone("select uuid from hive_event where type='ABANDON'")['uuid'];
	$r = api('POST', "/v1/hives/$h/events/$ab/correct", $a, array('void' => true, 'reason' => 'Colony was only moved'), array('Idempotency-Key' => new_uuid()));
	assert_eq(201, $r['status']);
	assert_eq(array('INSPECTION', 'SETTLEMENT_ASSESSMENT'), task_codes($h), 'voiding the abandonment reopens the tasks');
	lc_ok(lc_post($a, $h, 'RETIRE', '2027-06-02'));
	assert_eq(array(), task_codes($h));
}

function test_task_list_status_comes_from_the_clock_and_respects_scope()
{
	lc_clock('2027-05-20');
	list($o, $ot, $h) = officer_hive('2027-05-01');
	$other = login_token(mk_client('field_officer'));
	$l = api('GET', '/v1/tasks', $ot)['body'];
	assert_eq(2, count($l['data']));
	$by = array(); foreach ($l['data'] as $t) { $by[$t['code']] = $t; }
	assert_eq('overdue', $by['INSPECTION']['status'], 'due 15 May, today 20 May');
	assert_eq(5, $by['INSPECTION']['days_overdue']);
	assert_eq('scheduled', $by['ARRIVAL_ASSESSMENT']['status'], 'due 31 May, alert window opens 24 May');
	assert_eq('awaiting_colonisation', $by['INSPECTION']['state']);
	assert_eq(0, count(api('GET', '/v1/tasks', $other)['body']['data']), 'other officers see nothing');
	assert_eq(1, count(api('GET', '/v1/tasks', $ot, null, array(), array('status' => 'overdue'))['body']['data']));
	assert_eq(1, count(api('GET', '/v1/tasks', $ot, null, array(), array('code' => 'ARRIVAL_ASSESSMENT'))['body']['data']));
	assert_eq(1, count(api('GET', '/v1/tasks', $ot, null, array(), array('hive_uuid' => $h, 'to' => '2027-05-16'))['body']['data']));
	assert_eq(1, api('GET', '/v1/tasks', $ot, null, array(), array('per_page' => 1))['body']['meta']['per_page']);
	assert_eq(403, api('GET', '/v1/tasks', login_token(mk_client('customer')))['status']);
	assert_eq(401, api('GET', '/v1/tasks')['status']);
	lc_clock('2027-05-26');
	$s = api('GET', '/v1/tasks', $ot, null, array(), array('code' => 'ARRIVAL_ASSESSMENT'))['body']['data'][0];
	assert_eq('upcoming', $s['status'], 'inside the 7-day alert window');
}

function test_dashboard_drill_down_by_farmer_farm_apiary_hive_stage_and_date()
{
	lc_clock('2027-05-20');
	$a = login_token(mk_client('administrator'));
	$h1 = lc_hive($a, '2027-05-01');
	$h2 = lc_hive($a, '2027-05-18');
	$f = api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => 'farmer'))['body']['data'];
	assert_eq(2, count($f['rows']), 'two farmers');
	assert_eq(1, $f['rows'][0]['overdue'], 'the farmer with the overdue inspection ranks first');
	assert_eq('2027-05-20', $f['as_of']);
	foreach (array('farm', 'apiary', 'hive') as $g) { assert_eq(2, count(api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => $g))['body']['data']['rows']), $g); }
	$stage = api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => 'stage'))['body']['data']['rows'];
	assert_eq('awaiting_colonisation', $stage[0]['key']);
	assert_eq(4, $stage[0]['total'], 'two tasks on each of two hives');
	assert_eq(2, $stage[0]['hives']);
	$dates = api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => 'date'))['body']['data']['rows'];
	assert_true(count($dates) >= 3, 'one row per due date');
	$drill = api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => 'hive', 'farmer_uuid' => $f['rows'][0]['key']))['body']['data']['rows'];
	assert_eq(1, count($drill), 'drilling into a farmer lists only their hives');
	assert_eq(1, $drill[0]['overdue']);
	assert_eq(422, api('GET', '/v1/dashboard/lifecycle', $a, null, array(), array('group_by' => 'moon'))['status']);
	$o = login_token(mk_client('field_officer'));
	assert_eq(0, count(api('GET', '/v1/dashboard/lifecycle', $o, null, array(), array('group_by' => 'farmer'))['body']['data']['rows']), 'the dashboard honours scope');
}

function test_scheduler_notifies_once_per_stage_escalates_and_never_changes_hive_state()
{
	lc_clock('2027-05-10');
	list($o, $ot, $h) = officer_hive('2027-05-01');
	$admin = mk_client('administrator');
	$events = (int)hone("select count(*) c from hive_event")['c'];
	$r = ehms_scheduler_run();
	assert_eq('ok', $r['status']);
	assert_eq(1, $r['notifications_created'], 'inspection due 15 May is inside the alert window');
	$n = notes('task_upcoming');
	assert_eq(1, count($n));
	assert_eq((int)$o['id'], (int)$n[0]['client_id'], 'the assigned officer is told, not everyone');
	$again = ehms_scheduler_run();
	assert_eq(0, $again['notifications_created'], 'a second run the same day creates nothing');
	assert_eq(1, $again['duplicates_skipped']);
	lc_clock('2027-05-15');
	assert_eq(1, ehms_scheduler_run()['notifications_created']);
	assert_eq(1, count(notes('task_due')));
	lc_clock('2027-05-16');
	ehms_scheduler_run();
	assert_eq(1, count(notes('task_overdue')));
	assert_eq(0, count(notes('task_escalated')), 'not yet escalated at 1 day overdue');
	lc_clock('2027-05-18');
	$r = ehms_scheduler_run();
	assert_eq(1, $r['escalations']);
	$esc = notes('task_escalated');
	assert_eq((int)$admin['id'], (int)$esc[0]['client_id'], 'overdue 3 days escalates to the supervisor');
	assert_eq(1, count(notes('task_overdue')), 'the overdue notice itself is not repeated');
	assert_eq($events, (int)hone("select count(*) c from hive_event")['c'], 'the scheduler records no lifecycle events');
	assert_eq('awaiting_colonisation', hone("select state from hive_lifecycle")['state'], 'time passing changed the task status, not the hive state');
	assert_eq(4, (int)hone("select count(*) c from scheduler_run where status='ok'")['c'] > 3 ? 4 : 0);
}

function test_unassigned_hives_fall_back_to_supervisors_and_deferral_renotifies()
{
	lc_clock('2027-05-14');
	$admin = mk_client('administrator'); $a = login_token($admin);
	$h = lc_hive($a, '2027-05-01');
	ehms_scheduler_run();
	$n = notes('task_upcoming');
	assert_eq(1, count($n));
	assert_eq((int)$admin['id'], (int)$n[0]['client_id'], 'no assignee: supervisors are told');
	lc_ok(lc_post($a, $h, 'ASSESS', '2027-05-14', array('outcome' => 'observed')));
	ehms_scheduler_run();
	assert_eq(1, count(notes('task_upcoming')), 'the restarted inspection is not due yet');
	lc_clock('2027-05-28');
	ehms_scheduler_run();
	assert_true(count(notes('task_upcoming')) >= 2, 'new due dates produce new notices');
}

function test_delivery_retries_with_backoff_and_succeeds_or_fails_permanently()
{
	lc_clock('2027-05-10');
	$GLOBALS['EHMS_NOTIFY_CHANNELS'] = array('in_app', 'email');
	$calls = 0;
	$GLOBALS['EHMS_SENDERS'] = array('email' => function ($n) use (&$calls) { $calls++; if ($calls < 3) { throw new Exception('SMTP down'); } return true; });
	list($o, $ot, $h) = officer_hive('2027-05-01');
	$GLOBALS['EHMS_NOW'] = '2027-05-10 06:00:00';
	$r = ehms_scheduler_run();
	assert_eq(1, $r['delivery']['retry_scheduled'], 'first attempt failed');
	$e = hone("select status,attempts,next_attempt_at,last_error from ehms_notification where channel='email'");
	assert_eq('retry', $e['status']);
	assert_eq('2027-05-10 06:15:00', $e['next_attempt_at'], 'first retry after 15 minutes');
	assert_eq('SMTP down', $e['last_error']);
	$GLOBALS['EHMS_NOW'] = '2027-05-10 06:05:00';
	assert_eq(0, ehms_scheduler_run()['delivery']['retry_scheduled'], 'not due yet');
	assert_eq(1, $calls);
	$GLOBALS['EHMS_NOW'] = '2027-05-10 06:20:00';
	ehms_scheduler_run();
	assert_eq('2027-05-10 06:50:00', hone("select next_attempt_at from ehms_notification where channel='email'")['next_attempt_at'], 'backoff doubles');
	$GLOBALS['EHMS_NOW'] = '2027-05-10 07:00:00';
	$r = ehms_scheduler_run();
	assert_eq(1, $r['delivery']['sent']);
	$e = hone("select status,attempts,sent_at from ehms_notification where channel='email'");
	assert_eq('sent', $e['status']); assert_eq(3, (int)$e['attempts']);
	$GLOBALS['EHMS_NOW'] = '2027-05-10 09:00:00';
	ehms_scheduler_run();
	assert_eq(3, $calls, 'a sent notice is never delivered again');
	assert_eq(1, (int)hone("select count(*) c from ehms_notification where channel='email'")['c'], 'no duplicate notices across runs');
}

function test_delivery_gives_up_after_five_attempts_and_unconfigured_channels_never_send()
{
	lc_clock('2027-05-10');
	$GLOBALS['EHMS_NOTIFY_CHANNELS'] = array('in_app', 'sms');
	list($o, $ot, $h) = officer_hive('2027-05-01');
	foreach (array('06:00', '06:15', '06:45', '07:45', '09:45') as $t) { $GLOBALS['EHMS_NOW'] = "2027-05-10 $t:00"; $r = ehms_scheduler_run(); }
	$e = hone("select status,attempts,last_error from ehms_notification where channel='sms'");
	assert_eq('failed', $e['status']);
	assert_eq(5, (int)$e['attempts']);
	assert_true(strpos($e['last_error'], 'No provider configured') !== false);
	assert_eq(1, $r['delivery']['failed']);
	$GLOBALS['EHMS_NOW'] = '2027-05-11 09:45:00';
	assert_eq(0, ehms_scheduler_run()['delivery']['failed'], 'permanently failed notices are not retried');
	assert_eq(1, count(notes('task_upcoming')), 'the in-app notice was unaffected');
}

function test_a_second_scheduler_cannot_run_at_the_same_time()
{
	lc_clock('2027-05-10');
	$c = ehms_config();
	$other = new mysqli($c['host'], $c['user'], $c['pass'], $c['db']);
	$other->query("select get_lock('ehms_scheduler', 0)");
	$r = ehms_scheduler_run();
	assert_eq('skipped_locked', $r['status']);
	$other->query("select release_lock('ehms_scheduler')");
	$other->close();
	assert_eq('ok', ehms_scheduler_run()['status']);
}

function test_notification_api_lists_own_marks_read_and_is_private()
{
	lc_clock('2027-05-10');
	list($o, $ot, $h) = officer_hive('2027-05-01');
	ehms_scheduler_run();
	$l = api('GET', '/v1/notifications', $ot)['body'];
	assert_eq(1, count($l['data']));
	assert_eq(1, $l['meta']['unread']);
	assert_eq($h, $l['data'][0]['hive_uuid']);
	$stranger = login_token(mk_client('field_officer'));
	assert_eq(0, count(api('GET', '/v1/notifications', $stranger)['body']['data']));
	$id = $l['data'][0]['uuid'];
	assert_eq(404, api('POST', "/v1/notifications/$id/read", $stranger)['status'], "cannot read someone else's notice");
	assert_eq(200, api('POST', "/v1/notifications/$id/read", $ot)['status']);
	assert_eq(0, api('GET', '/v1/notifications', $ot)['body']['meta']['unread']);
	assert_eq(0, count(api('GET', '/v1/notifications', $ot, null, array(), array('unread' => 1))['body']['data']));
	assert_eq(403, api('GET', '/v1/notifications', login_token(mk_client('customer')))['status']);
}

function test_scheduler_endpoint_is_administrator_only_and_runs_are_recorded()
{
	lc_clock('2027-05-10');
	list($o, $ot, $h) = officer_hive('2027-05-01');
	assert_eq(403, api('POST', '/v1/scheduler/run', $ot)['status']);
	assert_eq(403, api('GET', '/v1/scheduler/runs', $ot)['status']);
	$a = login_token(mk_client('administrator'));
	$r = api('POST', '/v1/scheduler/run', $a);
	assert_eq(200, $r['status']);
	assert_eq('ok', $r['body']['data']['status']);
	assert_eq(1, $r['body']['data']['notifications_created']);
	$runs = api('GET', '/v1/scheduler/runs', $a)['body']['data'];
	assert_eq(1, count($runs));
	assert_eq('ok', $runs[0]['status']);
	assert_eq(1, (int)hone("select count(*) c from audit_log where action='scheduler.run'")['c']);
}
