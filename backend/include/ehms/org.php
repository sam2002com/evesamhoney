<?php
/* Company and branch access. A user linked to a branch works in that branch, one linked only to a
   company in all its branches, one linked to neither in all of them. Farmers carry the managing
   branch; farms, apiaries and hives follow their farmer. */

const EHMS_BRANCH_SELECT = "select b.id, b.name branch, c.id company_id, c.name company from branch b join company c on c.id=b.companyid";

/* null = unrestricted, otherwise the branch ids the actor may work with. */
function ehms_org_branches($actor)
{
	$u = hone("select companyid, branchid from client where id=?", array((int)$actor['id']));
	$ids = null;
	if ($u && (int)$u['branchid'] > 0) { $ids = array((int)$u['branchid']); }
	elseif ($u && (int)$u['companyid'] > 0) {
		$ids = array();
		foreach (hq("select id from branch where companyid=?", array((string)(int)$u['companyid'])) as $r) { $ids[] = (int)$r['id']; }
	}
	/* A report filter narrows access, never widens it. */
	if (isset($actor['org_filter'])) { $ids = $ids === null ? $actor['org_filter'] : array_values(array_intersect($ids, $actor['org_filter'])); }
	return $ids;
}

/* [sql starting with " and ", params] limiting a farmer-branch column to the actor's branches. */
function ehms_org_sql($actor, $column)
{
	$ids = ehms_org_branches($actor);
	if ($ids === null) { return array('', array()); }
	if (!$ids) { return array(" and 1=0", array()); }
	return array(" and $column in (" . implode(',', array_fill(0, count($ids), '?')) . ")", $ids);
}

/* Branches the actor may pick from, labelled for lists. */
function ehms_branch_choices($actor)
{
	list($s, $p) = ehms_org_sql($actor, 'b.id');
	return array_map(function ($r) {
		return array('id' => (int)$r['id'], 'branch' => $r['branch'], 'company_id' => (int)$r['company_id'], 'company' => $r['company']);
	}, hq(EHMS_BRANCH_SELECT . " where 1=1 $s order by c.name, b.name", $p));
}

/* The branch a new record belongs to: the requested one if allowed, or the only choice. */
function ehms_pick_branch($actor, $requested)
{
	$ids = array_column(ehms_branch_choices($actor), 'id');
	if ($requested !== null && $requested !== '') {
		if (!is_numeric($requested) || !in_array((int)$requested, $ids, true)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('branch_id' => 'Choose one of your branches.')); }
		return (int)$requested;
	}
	if (count($ids) === 1) { return $ids[0]; }
	if (!$ids && ehms_org_branches($actor) === null) { return null; }     // no branches set up yet
	throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('branch_id' => 'Choose the managing branch.'));
}

/* Applies a company_id / branch_id report filter to the actor. */
function ehms_org_filtered($actor, $q)
{
	$b = isset($q['branch_id']) ? (int)$q['branch_id'] : 0;
	$c = isset($q['company_id']) ? (int)$q['company_id'] : 0;
	if ($b > 0) { $actor['org_filter'] = array($b); }
	elseif ($c > 0) {
		$actor['org_filter'] = array_map('intval', array_column(hq("select id from branch where companyid=?", array((string)$c)), 'id'));
	}
	return $actor;
}

/* Moves farmers, and with them their farms, apiaries and hives, to another branch.
   $from is array('farmer' => uuid), array('branch_id' => n) or array('company_id' => n). Returns the number moved. */
function ehms_transfer_farmers($actor, $from, $toBranch, $ip)
{
	$to = ehms_pick_branch($actor, $toBranch);
	if ($to === null || $toBranch === null || $toBranch === '') { throw new ApiError(422, 'validation_failed', 'Choose the branch to transfer to.'); }
	list($s, $p) = ehms_org_sql($actor, 'f.branch_id');
	if (!empty($from['farmer'])) { $s .= " and f.uuid=?"; $p[] = strtolower((string)$from['farmer']); }
	elseif (!empty($from['branch_id'])) { $s .= " and f.branch_id=?"; $p[] = (int)$from['branch_id']; }
	elseif (!empty($from['company_id'])) { $s .= " and f.branch_id in (select id from branch where companyid=?)"; $p[] = (string)(int)$from['company_id']; }
	elseif (!empty($from['unassigned'])) { $s .= " and f.branch_id is null"; }
	else { throw new ApiError(422, 'validation_failed', 'Choose what to transfer.'); }
	$rows = hq("select f.id, f.uuid, f.branch_id from farmer f where 1=1 $s", $p);
	foreach ($rows as $r) {
		if ((int)$r['branch_id'] === $to) { continue; }
		hq("update farmer set branch_id=? where id=?", array($to, (int)$r['id']));
		ehms_audit($actor, 'farmer.transfer', 'farmer', $r['uuid'], array('from' => $r['branch_id'], 'to' => $to), $ip);
	}
	return count($rows);
}

/* ---------------------------------------------------------------- web admin helpers */

/* The signed-in web user as an actor for the rules above. */
function ehms_web_actor()
{
	return array('id' => (int)@$_SESSION['myid'], 'role' => 'administrator', 'farmer_id' => 0, 'name' => (string)@$_SESSION['names']);
}

/* Row ids of farmer, farm, apiary, beehive or honey_harvest the actor may see; null = all of them. */
function ehms_org_ids($actor, $entity)
{
	list($s, $p) = ehms_org_sql($actor, 'o.branch_id');
	if ($s === '') { return null; }
	$from = array('farmer' => "select o.id from farmer o",
		'farm' => "select x.id from farm x join farmer o on o.id=x.farmerid",
		'apiary' => "select x.id from apiary x join farm fm on fm.id=x.farmid join farmer o on o.id=fm.farmerid",
		'beehive' => "select x.id from beehive x join apiary a on a.id=x.apiaryid join farm fm on fm.id=a.farmid join farmer o on o.id=fm.farmerid",
		'honey_harvest' => "select x.id from honey_harvest x join beehive h on h.id=x.beehiveid join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer o on o.id=fm.farmerid");
	if (!isset($from[$entity])) { return null; }
	return array_map('intval', array_column(hq($from[$entity] . " where 1=1 $s", $p), 'id'));
}

/* "b:5" or "c:84" as report/user filters; anything else means everything. */
function ehms_org_choice($value)
{
	return preg_match('/^([bc]):(\d+)$/', (string)$value, $m) ? array($m[1] === 'b' ? 'branch_id' : 'company_id', (int)$m[2]) : null;
}

/* Options for a "company or branch" list, limited to what the actor may see. */
function ehms_org_options($actor, $all = 'All companies and branches')
{
	$out = array('' => $all);
	foreach (ehms_branch_choices($actor) as $b) {
		$out['c:' . $b['company_id']] = $b['company'] . ' (all branches)';
		$out['b:' . $b['id']] = $b['company'] . ' - ' . $b['branch'];
	}
	return $out;
}

/* Farmers, farms, apiaries and hives per branch, with unassigned farmers last. */
function ehms_org_summary($actor)
{
	$count = "(select count(*) from farmer f where f.branch_id<=>b.id) farmers,
		(select count(*) from farm x join farmer f on f.id=x.farmerid where f.branch_id<=>b.id) farms,
		(select count(*) from apiary a join farm x on x.id=a.farmid join farmer f on f.id=x.farmerid where f.branch_id<=>b.id) apiaries,
		(select count(*) from beehive h join apiary a on a.id=h.apiaryid join farm x on x.id=a.farmid join farmer f on f.id=x.farmerid where f.branch_id<=>b.id) hives";
	list($s, $p) = ehms_org_sql($actor, 'b.id');
	$rows = hq("select c.name company, b.name branch, $count from branch b join company c on c.id=b.companyid where 1=1 $s order by c.name, b.name", $p);
	if ($s === '') {
		$none = hone("select $count from (select null id) b");
		if ($none['farmers']) { $rows[] = array_merge(array('company' => 'Not assigned', 'branch' => '-'), $none); }
	}
	return $rows;
}
