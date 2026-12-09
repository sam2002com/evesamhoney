<?php
/* Tasks, notifications and the daily scheduler (FR-10).
   Tasks mirror the lifecycle projection (reconciled whenever it changes). The scheduler only reads the clock and
   writes notifications: it never records lifecycle events, so time passing changes task status, not biological state. */

const EHMS_ESCALATE_AFTER_DAYS = 3;
const EHMS_NOTIFY_MAX_ATTEMPTS = 5;
const EHMS_TASK_LABELS = array('ARRIVAL_ASSESSMENT' => 'Arrival assessment', 'SETTLEMENT_ASSESSMENT' => 'Settlement assessment', 'CHAMBER_ASSESSMENT' => 'Honey chamber assessment',
	'HARVEST_ASSESSMENT' => 'Harvest assessment', 'HARVEST' => 'Harvest (confirmed ready)', 'INSPECTION' => 'Routine inspection');

/* ---- reconciliation (called from ehms_lc_save_projection, inside the lifecycle transaction) ---- */

function ehms_task_desired($p, $rules)
{
	$out = array();
	$lead = $p['rule_id'] !== null && isset($rules[$p['rule_id']]) ? (int)$rules[$p['rule_id']]['d_alert_lead'] : 7;
	if ($p['next_task']) {
		$t = $p['next_task'];
		$out[] = array('code' => $t['code'], 'anchor_key' => substr($t['code'] . ':' . $t['anchor_event'], 0, 80), 'due_on' => $t['due_on'], 'lead' => $lead);
	}
	if ($p['forecast_active'] && $p['rule_id'] !== null && isset($rules[$p['rule_id']])) {
		$base = $p['last_inspection_on'] !== null ? $p['last_inspection_on'] : $p['dates']['installed_on'];
		if ($base !== null) {
			$out[] = array('code' => 'INSPECTION', 'anchor_key' => 'INSPECTION:after:' . $base, 'due_on' => ehms_lc_add_days($base, (int)$rules[$p['rule_id']]['d_inspection']), 'lead' => $lead);
		}
	}
	return $out;
}

function ehms_task_reconcile($hiveId, $p, $rules)
{
	$now = ehms_utc_now();
	$desired = ehms_task_desired($p, $rules);
	$keep = array();
	foreach ($desired as $d) {
		$keep[$d['code'] . '|' . $d['anchor_key']] = true;
		$row = hone("select id,due_on,alert_lead_days,status from hive_task where hive_id=? and code=? and anchor_key=?", array((int)$hiveId, $d['code'], $d['anchor_key']));
		if (!$row) {
			hq("insert into hive_task (uuid,hive_id,code,anchor_key,due_on,alert_lead_days,status,created_at,updated_at) values (?,?,?,?,?,?,'open',?,?)",
				array(ehms_new_uuid(), (int)$hiveId, $d['code'], $d['anchor_key'], $d['due_on'], $d['lead'], $now, $now));
		} elseif ($row['status'] !== 'open' || $row['due_on'] !== $d['due_on'] || (int)$row['alert_lead_days'] !== $d['lead']) {
			hq("update hive_task set status='open', due_on=?, alert_lead_days=?, closed_on=null, closed_reason=null, updated_at=? where id=?", array($d['due_on'], $d['lead'], $now, (int)$row['id']));
		}
	}
	$reason = in_array($p['state'], array('abandoned', 'retired'), true) ? 'cancelled' : 'done';
	foreach (hq("select id,code,anchor_key from hive_task where hive_id=? and status='open'", array((int)$hiveId)) as $r) {
		if (!isset($keep[$r['code'] . '|' . $r['anchor_key']])) {
			hq("update hive_task set status=?, closed_on=?, closed_reason=?, updated_at=? where id=?", array($reason, $p['last_on'], $reason === 'cancelled' ? $p['state'] : 'event_recorded', $now, (int)$r['id']));
		}
	}
}

/* ---- queries ---- */

function ehms_task_status_sql($today)
{
	$t = "'" . $today . "'";
	return "case when t.due_on < $t then 'overdue' when t.due_on = $t then 'due' when t.due_on <= date_add($t, interval t.alert_lead_days day) then 'upcoming' else 'scheduled' end";
}

const EHMS_TASK_FROM = " from hive_task t join beehive h on h.id=t.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid
	left join hive_lifecycle l on l.hive_id=h.id";

/* Scope + filters shared by the task list and the dashboard. Returns [where, params]. */
function ehms_task_filters($actor, $q, $today)
{
	list($scope, $p) = ehms_hive_scope($actor);
	$w = " where t.status='open'" . $scope;
	$map = array('farmer_uuid' => 'f.uuid', 'farm_uuid' => 'fm.uuid', 'apiary_uuid' => 'a.uuid', 'hive_uuid' => 'h.uuid');
	foreach ($map as $k => $col) {
		if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = strtolower((string)$q[$k]); }
	}
	if (!empty($q['state'])) { $w .= " and l.state=?"; $p[] = (string)$q['state']; }
	if (!empty($q['code'])) { $w .= " and t.code=?"; $p[] = (string)$q['code']; }
	if (!empty($q['from']) && ehms_lc_valid_date($q['from'])) { $w .= " and t.due_on>=?"; $p[] = $q['from']; }
	if (!empty($q['to']) && ehms_lc_valid_date($q['to'])) { $w .= " and t.due_on<=?"; $p[] = $q['to']; }
	if (!empty($q['status']) && in_array($q['status'], array('scheduled', 'upcoming', 'due', 'overdue'), true)) { $w .= " and (" . ehms_task_status_sql($today) . ")='" . $q['status'] . "'"; }
	return array($w, $p);
}

function ehms_task_view($r)
{
	return array('uuid' => $r['uuid'], 'code' => $r['code'], 'label' => isset(EHMS_TASK_LABELS[$r['code']]) ? EHMS_TASK_LABELS[$r['code']] : $r['code'],
		'due_on' => $r['due_on'], 'status' => $r['cstatus'], 'days_overdue' => (int)$r['days_overdue'], 'state' => $r['state'],
		'hive' => array('uuid' => $r['hive_uuid'], 'number' => $r['hive_no']), 'apiary' => array('uuid' => $r['apiary_uuid'], 'name' => $r['apiary_name']),
		'farm' => array('uuid' => $r['farm_uuid'], 'name' => $r['farm_name']), 'farmer' => array('uuid' => $r['farmer_uuid'], 'name' => $r['farmer_name']));
}

function ehms_task_list($actor, $q, $page, $perPage)
{
	$today = ehms_today_nairobi();
	list($w, $p) = ehms_task_filters($actor, $q, $today);
	$total = (int)hone("select count(*) c" . EHMS_TASK_FROM . $w, $p)['c'];
	$rows = hq("select t.uuid,t.code,t.due_on," . ehms_task_status_sql($today) . " cstatus, greatest(datediff('$today', t.due_on),0) days_overdue, l.state,
		h.uuid hive_uuid,h.no hive_no,a.uuid apiary_uuid,a.name apiary_name,fm.uuid farm_uuid,fm.name farm_name,f.uuid farmer_uuid,f.name farmer_name"
		. EHMS_TASK_FROM . $w . " order by t.due_on, t.id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_task_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total, 'as_of' => $today));
}

/* Drill-down dashboard: counts of open tasks by computed status, grouped by one level; pass the returned key as the filter to go deeper. */
function ehms_task_dashboard($actor, $q)
{
	$today = ehms_today_nairobi();
	$by = isset($q['group_by']) ? $q['group_by'] : 'farmer';
	$groups = array('farmer' => array('f.uuid', 'f.name'), 'farm' => array('fm.uuid', 'fm.name'), 'apiary' => array('a.uuid', 'a.name'),
		'hive' => array('h.uuid', 'h.no'), 'stage' => array('l.state', 'l.state'), 'date' => array('t.due_on', 't.due_on'));
	if (!isset($groups[$by])) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('group_by' => 'Use farmer, farm, apiary, hive, stage or date.')); }
	list($k, $lbl) = $groups[$by];
	list($w, $p) = ehms_task_filters($actor, $q, $today);
	$st = ehms_task_status_sql($today);
	$rows = hq("select $k gkey, $lbl glabel, sum(($st)='scheduled') scheduled, sum(($st)='upcoming') upcoming, sum(($st)='due') due, sum(($st)='overdue') overdue, count(*) total,
		count(distinct h.id) hives" . EHMS_TASK_FROM . $w . " group by $k, $lbl order by overdue desc, due desc, glabel limit 500", $p);
	$out = array();
	foreach ($rows as $r) {
		$out[] = array('key' => $r['gkey'], 'label' => $r['glabel'], 'scheduled' => (int)$r['scheduled'], 'upcoming' => (int)$r['upcoming'], 'due' => (int)$r['due'],
			'overdue' => (int)$r['overdue'], 'total' => (int)$r['total'], 'hives' => (int)$r['hives']);
	}
	return array('group_by' => $by, 'as_of' => $today, 'rows' => $out);
}

/* ---- recipients and delivery ---- */

function ehms_task_recipients($hiveId)
{
	$h = hone("select h.apiaryid, fm.farmerid from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid where h.id=?", array((int)$hiveId));
	$ids = array();
	foreach (hq("select c.id from assignment x join client c on c.id=x.client_id where x.entity_type='apiary' and x.entity_id=? and c.ehms_role='beekeeper' and c.status='1'", array((int)$h['apiaryid'])) as $r) { $ids[(int)$r['id']] = true; }
	foreach (hq("select c.id from assignment x join client c on c.id=x.client_id where x.entity_type='farmer' and x.entity_id=? and c.ehms_role='field_officer' and c.status='1'", array((int)$h['farmerid'])) as $r) { $ids[(int)$r['id']] = true; }
	return $ids ? array_keys($ids) : ehms_supervisor_ids();
}

/* Supervisors receive escalations (assumption: administrator accounts). */
function ehms_supervisor_ids()
{
	return array_map(function ($r) { return (int)$r['id']; }, hq("select id from client where ehms_role='administrator' and status='1' order by id"));
}

/* Channels beyond in-app are opt-in. Email uses the template mailer; SMS and push stay off until a provider is chosen (SRS open item). */
function ehms_notify_channels()
{
	if (isset($GLOBALS['EHMS_NOTIFY_CHANNELS'])) { return $GLOBALS['EHMS_NOTIFY_CHANNELS']; }
	$c = array('in_app');
	if (getenv('EHMS_NOTIFY_EMAIL') === '1') { $c[] = 'email'; }
	return $c;
}

function ehms_notify_sender($channel)
{
	if (isset($GLOBALS['EHMS_SENDERS'][$channel])) { return $GLOBALS['EHMS_SENDERS'][$channel]; }
	if ($channel === 'email') {
		return function ($n) {
			$to = hone("select email from client where id=?", array((int)$n['client_id']))['email'];
			return $to !== null && $to !== '' && send_notification_email($to, $n['title'], $n['title'], $n['body']);
		};
	}
	return null;
}

function ehms_notify_create($clientId, $kind, $task, $title, $body, $channel)
{
	$key = substr(implode('|', array($kind, $task['uuid'], $task['due_on'], $clientId, $channel)), 0, 190);
	$now = ehms_utc_now();
	try {
		hq("insert into ehms_notification (uuid,client_id,channel,kind,task_id,dedupe_key,title,body,status,next_attempt_at,created_at,sent_at)
			values (?,?,?,?,?,?,?,?,?,?,?,?)",
			array(ehms_new_uuid(), (int)$clientId, $channel, $kind, (int)$task['id'], $key, mb_substr($title, 0, 200), mb_substr($body, 0, 500), $channel === 'in_app' ? 'sent' : 'pending',
				$channel === 'in_app' ? null : $now, $now, $channel === 'in_app' ? $now : null));
		return true;
	} catch (mysqli_sql_exception $e) {
		if ((int)$e->getCode() === 1062) { return false; }    // already notified for this task/kind/due date: deduplicated
		throw $e;
	}
}

/* Deliver (or retry) non-in-app notifications that are due. Failures back off 15, 30, 60, 120 minutes and stop after 5 attempts. */
function ehms_notify_deliver($nowUtc)
{
	$sent = 0; $failed = 0; $retry = 0;
	$rows = hq("select * from ehms_notification where channel<>'in_app' and status in ('pending','retry') and next_attempt_at<=? order by id limit 500", array($nowUtc));
	foreach ($rows as $n) {
		$sender = ehms_notify_sender($n['channel']);
		$ok = false; $err = 'No provider configured for ' . $n['channel'];
		if ($sender) {
			try { $ok = (bool)$sender($n); $err = $ok ? null : 'Provider reported failure'; }
			catch (Throwable $e) { $ok = false; $err = mb_substr($e->getMessage(), 0, 250); }
		}
		$attempts = (int)$n['attempts'] + 1;
		if ($ok) {
			hq("update ehms_notification set status='sent', attempts=?, sent_at=?, last_error=null, next_attempt_at=null where id=?", array($attempts, $nowUtc, (int)$n['id']));
			$sent++;
		} elseif ($attempts >= EHMS_NOTIFY_MAX_ATTEMPTS) {
			hq("update ehms_notification set status='failed', attempts=?, last_error=?, next_attempt_at=null where id=?", array($attempts, $err, (int)$n['id']));
			$failed++;
		} else {
			$next = gmdate('Y-m-d H:i:s', strtotime($nowUtc . ' UTC') + 900 * (1 << ($attempts - 1)));
			hq("update ehms_notification set status='retry', attempts=?, last_error=?, next_attempt_at=? where id=?", array($attempts, $err, $next, (int)$n['id']));
			$retry++;
		}
	}
	return array('sent' => $sent, 'failed' => $failed, 'retry_scheduled' => $retry);
}

/* ---- the daily job ---- */

function ehms_scheduler_run($actor = null)
{
	$today = ehms_today_nairobi();
	$got = hone("select get_lock('ehms_scheduler', 0) l")['l'];
	if ((int)$got !== 1) { return array('status' => 'skipped_locked', 'run_date' => $today); }
	$runId = (int)hq("insert into scheduler_run (run_date,started_at,status) values (?,?,'running')", array($today, ehms_utc_now()))[1];
	try {
		$channels = ehms_notify_channels();
		$created = 0; $dups = 0; $scanned = 0; $escalated = 0;
		$tasks = hq("select t.id,t.uuid,t.hive_id,t.code,t.due_on,t.alert_lead_days," . ehms_task_status_sql($today) . " cstatus, greatest(datediff('$today', t.due_on),0) days_overdue,
			h.no hive_no from hive_task t join beehive h on h.id=t.hive_id where t.status='open' and t.due_on<=date_add('$today', interval t.alert_lead_days day) order by t.due_on, t.id");
		$kinds = array('upcoming' => 'task_upcoming', 'due' => 'task_due', 'overdue' => 'task_overdue');
		foreach ($tasks as $t) {
			$scanned++;
			$label = isset(EHMS_TASK_LABELS[$t['code']]) ? EHMS_TASK_LABELS[$t['code']] : $t['code'];
			$what = "Hive {$t['hive_no']}: $label";
			$when = array('upcoming' => "due on {$t['due_on']}", 'due' => 'due today', 'overdue' => "overdue by {$t['days_overdue']} day(s) (was due {$t['due_on']})");
			$plan = array(array($kinds[$t['cstatus']], ehms_task_recipients($t['hive_id']), $what . ' ' . $when[$t['cstatus']]));
			if ($t['cstatus'] === 'overdue' && (int)$t['days_overdue'] >= EHMS_ESCALATE_AFTER_DAYS) {
				$plan[] = array('task_escalated', ehms_supervisor_ids(), "ESCALATION - $what overdue by {$t['days_overdue']} day(s)");
			}
			foreach ($plan as $pl) {
				foreach ($pl[1] as $cid) {
					foreach ($channels as $ch) {
						if (ehms_notify_create($cid, $pl[0], $t, $pl[2], $pl[2], $ch)) { $created++; if ($pl[0] === 'task_escalated') { $escalated++; } } else { $dups++; }
					}
				}
			}
		}
		$delivery = ehms_notify_deliver(ehms_utc_now());
		$summary = array('run_date' => $today, 'tasks_scanned' => $scanned, 'notifications_created' => $created, 'duplicates_skipped' => $dups, 'escalations' => $escalated, 'delivery' => $delivery);
		hq("update scheduler_run set finished_at=?, status='ok', summary=? where id=?", array(ehms_utc_now(), json_encode($summary), $runId));
		if ($actor) { ehms_audit($actor, 'scheduler.run', 'scheduler', null, $summary, null); }
		return array_merge(array('status' => 'ok', 'run_id' => $runId), $summary);
	} catch (Throwable $e) {
		hq("update scheduler_run set finished_at=?, status='error', summary=? where id=?", array(ehms_utc_now(), json_encode(array('error' => mb_substr($e->getMessage(), 0, 250))), $runId));
		throw $e;
	} finally {
		hone("select release_lock('ehms_scheduler') l");
	}
}

/* ---- a user's own notifications ---- */

function ehms_notification_list($actor, $page, $perPage, $unreadOnly)
{
	$w = " where client_id=? and channel='in_app'" . ($unreadOnly ? " and read_at is null" : "");
	$p = array((int)$actor['id']);
	$total = (int)hone("select count(*) c from ehms_notification" . $w, $p)['c'];
	$unread = (int)hone("select count(*) c from ehms_notification where client_id=? and channel='in_app' and read_at is null", array((int)$actor['id']))['c'];
	$rows = hq("select n.uuid,n.kind,n.title,n.body,n.created_at,n.read_at,t.uuid task_uuid,h.uuid hive_uuid from ehms_notification n left join hive_task t on t.id=n.task_id left join beehive h on h.id=t.hive_id"
		. str_replace(array('client_id', 'channel', 'read_at'), array('n.client_id', 'n.channel', 'n.read_at'), $w) . " order by n.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array($rows, array('page' => $page, 'per_page' => $perPage, 'total' => $total, 'unread' => $unread));
}

function ehms_notification_read($actor, $uuid)
{
	if (!ehms_is_uuid($uuid)) { throw new ApiError(404, 'not_found', 'Notification not found.'); }
	$n = hone("select id from ehms_notification where uuid=? and client_id=? and channel='in_app'", array(strtolower($uuid), (int)$actor['id']));
	if (!$n) { throw new ApiError(404, 'not_found', 'Notification not found.'); }
	hq("update ehms_notification set read_at=coalesce(read_at,?) where id=?", array(ehms_utc_now(), (int)$n['id']));
	return array('ok' => true);
}
