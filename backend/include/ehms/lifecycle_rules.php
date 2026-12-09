<?php
/* Lifecycle rule settings (FR-07): versioned durations by hive override > type/region/season match > global default.
   Rows are append-only: a change is a new version of the same key. */

const EHMS_RULE_DURATIONS = array('d_arrival_assessment', 'd_arrival_to_settlement', 'd_settlement_to_chamber', 'd_first_harvest',
	'd_comb_intact', 'd_comb_partial', 'd_comb_removed', 'd_inspection', 'd_alert_lead');

function ehms_rule_key($r)
{
	return implode('|', array($r['scope'], (string)$r['hive_type_id'], (string)$r['county_id'], (string)$r['season_from'], (string)$r['season_to'], (string)$r['hive_id']));
}

function ehms_rule_view($r)
{
	$v = array('id' => (int)$r['id'], 'scope' => $r['scope'], 'version' => (int)$r['version'], 'effective_from' => $r['effective_from'],
		'hive_type_id' => $r['hive_type_id'] === null ? null : (int)$r['hive_type_id'], 'county_id' => $r['county_id'] === null ? null : (int)$r['county_id'],
		'season_from' => $r['season_from'] === null ? null : (int)$r['season_from'], 'season_to' => $r['season_to'] === null ? null : (int)$r['season_to'],
		'hive_id' => $r['hive_id'] === null ? null : (int)$r['hive_id'], 'reason' => $r['reason'], 'created_at' => $r['created_at'],
		'provisional' => (bool)$r['provisional'], 'approved_at' => $r['approved_at']);
	foreach (EHMS_RULE_DURATIONS as $k) { $v[$k] = (int)$r[$k]; }
	return $v;
}

function ehms_rules_map()
{
	$m = array();
	foreach (hq("select * from lifecycle_rule") as $r) { $m[(int)$r['id']] = $r; }
	return $m;
}

/* Latest version of each key that is in force on $date. */
function ehms_rules_in_force($date)
{
	$best = array();
	foreach (hq("select * from lifecycle_rule where effective_from<=? order by effective_from, version, id", array($date)) as $r) { $best[ehms_rule_key($r)] = $r; }
	return array_values($best);
}

function ehms_season_has_month($from, $to, $m)
{
	if ($from === null) { return true; }
	return (int)$from <= (int)$to ? ($m >= (int)$from && $m <= (int)$to) : ($m >= (int)$from || $m <= (int)$to);
}

function ehms_season_months($from, $to)
{
	$o = array();
	for ($m = 1; $m <= 12; $m++) { if (ehms_season_has_month($from, $to, $m)) { $o[] = $m; } }
	return $o;
}

function ehms_hive_rule_context($hiveId)
{
	$r = hone("select h.id,h.type_id,fm.county_id from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid where h.id=?", array((int)$hiveId));
	return array('hive_id' => (int)$r['id'], 'type_id' => $r['type_id'] === null ? null : (int)$r['type_id'], 'county_id' => $r['county_id'] === null ? null : (int)$r['county_id']);
}

/* Throws 422 when nothing applies or when several equally specific rules match (ambiguity is never guessed). */
function ehms_rule_resolve($ctx, $date)
{
	$force = ehms_rules_in_force($date);
	foreach ($force as $r) { if ($r['scope'] === 'hive' && (int)$r['hive_id'] === (int)$ctx['hive_id']) { return $r; } }
	$month = (int)substr($date, 5, 2);
	$cands = array();
	foreach ($force as $r) {
		if ($r['scope'] !== 'match') { continue; }
		if ($r['hive_type_id'] !== null && (int)$r['hive_type_id'] !== $ctx['type_id']) { continue; }
		if ($r['county_id'] !== null && (int)$r['county_id'] !== $ctx['county_id']) { continue; }
		if (!ehms_season_has_month($r['season_from'], $r['season_to'], $month)) { continue; }
		$spec = ($r['hive_type_id'] !== null ? 1 : 0) + ($r['county_id'] !== null ? 1 : 0) + ($r['season_from'] !== null ? 1 : 0);
		$cands[] = array($spec, $r);
	}
	if ($cands) {
		$top = max(array_map(function ($c) { return $c[0]; }, $cands));
		$best = array_values(array_filter($cands, function ($c) use ($top) { return $c[0] === $top; }));
		if (count($best) > 1) { throw new ApiError(422, 'ambiguous_rule', 'More than one lifecycle rule matches this hive equally well. Ask an administrator to fix the rule settings.'); }
		return $best[0][1];
	}
	foreach ($force as $r) { if ($r['scope'] === 'global') { return $r; } }
	throw new ApiError(422, 'no_rule', 'No lifecycle rule applies on ' . $date . '.');
}

function ehms_rule_validate($in)
{
	$err = array(); $o = array();
	$scope = isset($in['scope']) ? $in['scope'] : '';
	if (!in_array($scope, array('global', 'match', 'hive'), true)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('scope' => 'Scope must be global, match or hive.')); }
	$o['scope'] = $scope; $o['hive_type_id'] = $o['county_id'] = $o['season_from'] = $o['season_to'] = $o['hive_id'] = null;
	$present = function ($k) use ($in) { return isset($in[$k]) && $in[$k] !== '' && $in[$k] !== null; };
	if ($scope === 'global') {
		foreach (array('hive_type_id', 'county_id', 'season_from', 'season_to', 'hive_uuid') as $k) { if ($present($k)) { $err[$k] = 'A global default has no criteria.'; } }
	} elseif ($scope === 'match') {
		if ($present('hive_uuid')) { $err['hive_uuid'] = 'Use scope hive for a single hive.'; }
		if ($present('hive_type_id')) {
			if (!is_numeric($in['hive_type_id']) || !hone("select id from hive_type where id=?", array((int)$in['hive_type_id']))) { $err['hive_type_id'] = 'Unknown hive type.'; } else { $o['hive_type_id'] = (int)$in['hive_type_id']; }
		}
		if ($present('county_id')) {
			if (!is_numeric($in['county_id']) || !hone("select id from loc_county where id=?", array((int)$in['county_id']))) { $err['county_id'] = 'Unknown county.'; } else { $o['county_id'] = (int)$in['county_id']; }
		}
		if ($present('season_from') !== $present('season_to')) { $err['season_from'] = 'Give both season months or neither.'; }
		elseif ($present('season_from')) {
			foreach (array('season_from', 'season_to') as $k) { if (!is_numeric($in[$k]) || $in[$k] < 1 || $in[$k] > 12 || (int)$in[$k] != $in[$k]) { $err[$k] = 'Month must be 1-12.'; } else { $o[$k] = (int)$in[$k]; } }
		}
		if (!$err && $o['hive_type_id'] === null && $o['county_id'] === null && $o['season_from'] === null) { $err['scope'] = 'A match rule needs at least one of hive type, county or season.'; }
	} else {
		foreach (array('hive_type_id', 'county_id', 'season_from', 'season_to') as $k) { if ($present($k)) { $err[$k] = 'A hive override has no other criteria.'; } }
		$hu = isset($in['hive_uuid']) ? $in['hive_uuid'] : '';
		$h = ehms_is_uuid($hu) ? hone("select id from beehive where uuid=?", array(strtolower($hu))) : null;
		if (!$h) { $err['hive_uuid'] = 'Select a hive.'; } else { $o['hive_id'] = (int)$h['id']; }
	}
	foreach (EHMS_RULE_DURATIONS as $k) {
		$v = isset($in[$k]) ? $in[$k] : null;
		if (!is_numeric($v) || (int)$v != $v || $v < 0 || $v > 3650) { $err[$k] = 'Whole number of days, 0 to 3650.'; } else { $o[$k] = (int)$v; }
	}
	$ef = isset($in['effective_from']) ? $in['effective_from'] : '';
	if (!ehms_lc_valid_date($ef)) { $err['effective_from'] = 'Enter a valid date (YYYY-MM-DD).'; }
	elseif ($ef < ehms_today_nairobi()) { $err['effective_from'] = 'A new version cannot take effect in the past; existing cycles keep the rule they started with.'; }
	else { $o['effective_from'] = $ef; }
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters).'; } else { $o['reason'] = $reason; }
	if ($err) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', $err); }
	return $o;
}

/* Two match keys can describe the same hive when every criterion is compatible. Same specificity + overlap + different key = ambiguous. */
function ehms_rule_keys_overlap($a, $b)
{
	if ($a['hive_type_id'] !== null && $b['hive_type_id'] !== null && (int)$a['hive_type_id'] !== (int)$b['hive_type_id']) { return false; }
	if ($a['county_id'] !== null && $b['county_id'] !== null && (int)$a['county_id'] !== (int)$b['county_id']) { return false; }
	if ($a['season_from'] !== null && $b['season_from'] !== null) {
		if (!array_intersect(ehms_season_months($a['season_from'], $a['season_to']), ehms_season_months($b['season_from'], $b['season_to']))) { return false; }
	}
	return true;
}

function ehms_rule_specificity($r) { return ($r['hive_type_id'] !== null ? 1 : 0) + ($r['county_id'] !== null ? 1 : 0) + ($r['season_from'] !== null ? 1 : 0); }

function ehms_rule_create($actor, $in, $ip)
{
	$o = ehms_rule_validate($in);
	if ($o['scope'] === 'hive' && !ehms_can_role($actor['role'], 'lifecycle', 'override_hive')) { throw new ApiError(403, 'forbidden', 'You are not allowed to override a hive.'); }
	$db = honey_db();
	$db->begin_transaction();
	try {
		hone("select get_lock('ehms_lifecycle_rules', 5) l");
		$all = hq("select * from lifecycle_rule");
		$key = ehms_rule_key($o + array('hive_type_id' => null));
		$ver = 1;
		foreach ($all as $r) { if (ehms_rule_key($r) === $key && (int)$r['version'] >= $ver) { $ver = (int)$r['version'] + 1; } }
		if ($o['scope'] === 'match') {
			foreach ($all as $r) {
				if ($r['scope'] === 'match' && ehms_rule_key($r) !== $key && ehms_rule_specificity($r) === ehms_rule_specificity($o) && ehms_rule_keys_overlap($r, $o)) {
					throw new ApiError(422, 'ambiguous_rule', 'This rule overlaps an existing rule of the same specificity, so a hive could match both.');
				}
			}
		}
		$cols = array_merge(array('scope', 'hive_type_id', 'county_id', 'season_from', 'season_to', 'hive_id', 'effective_from', 'reason'), EHMS_RULE_DURATIONS);
		$vals = array();
		foreach ($cols as $c) { $vals[] = $o[$c]; }
		$r = hq("insert into lifecycle_rule (" . implode(',', $cols) . ",version,author_client_id,created_at) values (" . implode(',', array_fill(0, count($cols), '?')) . ",?,?,?)",
			array_merge($vals, array($ver, (int)$actor['id'], ehms_utc_now())));
		$id = (int)$r[1];
		ehms_audit($actor, 'lifecycle.rule_create', 'lifecycle_rule', null, array('id' => $id, 'scope' => $o['scope'], 'version' => $ver, 'reason' => $o['reason']), $ip);
		hone("select release_lock('ehms_lifecycle_rules') l");
		$db->commit();
	} catch (Throwable $e) {
		$db->rollback();
		hone("select release_lock('ehms_lifecycle_rules') l");
		throw $e;
	}
	return ehms_rule_view(hone("select * from lifecycle_rule where id=?", array($id)));
}

function ehms_rule_approve($actor, $id, $ip)
{
	$r = hone("select * from lifecycle_rule where id=?", array((int)$id));
	if (!$r) { throw new ApiError(404, 'not_found', 'Rule not found.'); }
	if ($r['approved_at'] === null) {
		hq("update lifecycle_rule set provisional=0, approved_by=?, approved_at=? where id=?", array((int)$actor['id'], ehms_utc_now(), (int)$id));
		ehms_audit($actor, 'lifecycle.rule_approve', 'lifecycle_rule', null, array('id' => (int)$id), $ip);
	}
	return ehms_rule_view(hone("select * from lifecycle_rule where id=?", array((int)$id)));
}

function ehms_rule_list()
{
	return array_map('ehms_rule_view', hq("select * from lifecycle_rule order by scope, effective_from desc, version desc, id desc"));
}
