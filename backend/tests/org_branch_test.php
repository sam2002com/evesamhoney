<?php
/* Company/branch access and farmer transfer. */
function org_setup()
{
	reset_honey();
	$db = honey_db();
	$db->query("DELETE FROM branch WHERE name LIKE 'ZZ %'"); $db->query("DELETE FROM company WHERE name LIKE 'ZZ %'");
	$co = (int)hq("insert into company (name,clientid,status,iconindex) values ('ZZ Co','1','1','')")[1];
	$b = array();
	foreach (array('ZZ North', 'ZZ South') as $n) {
		$b[] = (int)hq("insert into branch (companyid,county,area,latlng,name,theme_color,status,clientid,iconindex,starttime,endtime) values (?,'','','',?,'','1','1','','','')", array((string)$co, $n))[1];
	}
	return array($co, $b);
}
function org_actor($email, $companyid, $branchid)
{
	$id = (int)hq("insert into client (names,email,mobile,password,status,companyid,branchid,ehms_role) values ('T',?,?,'x','1',?,?,'administrator')",
		array($email, '07' . random_int(10000000, 99999999), (string)$companyid, (string)$branchid))[1];
	return array('id' => $id, 'role' => 'administrator', 'name' => 'T', 'farmer_id' => null);
}
function org_farmer($actor, $mobile, $branch = null)
{
	return ehms_farmer_create($actor, array('name' => 'Farmer ' . $mobile, 'mobile' => $mobile, 'branch_id' => $branch), null);
}

function test_org_branch_user_defaults_and_is_limited()
{
	list($co, $b) = org_setup();
	$north = org_actor('n@test.ehms', $co, $b[0]); $south = org_actor('s@test.ehms', $co, $b[1]);
	$f = org_farmer($north, '0711000001');
	assert_eq($b[0], (int)$f['branch_id'], 'the only branch is picked');
	assert_throws(function () use ($north, $b) { org_farmer($north, '0711000002', $b[1]); }, 'invalid');
	list($rows) = ehms_farmer_list($south, 1, 50);
	assert_eq(0, count($rows), 'other branch sees nothing');
}

function test_org_wide_user_must_choose_then_transfer_moves_access()
{
	list($co, $b) = org_setup();
	$all = org_actor('a@test.ehms', $co, 0); $south = org_actor('s@test.ehms', $co, $b[1]);
	assert_throws(function () use ($all) { org_farmer($all, '0711000003'); }, 'invalid');
	$f = org_farmer($all, '0711000003', $b[0]);
	ehms_transfer_farmers($all, array('branch_id' => $b[0]), $b[1], null);
	assert_eq($f['uuid'], ehms_farmer_get($south, $f['uuid'])['uuid']);
	list($rows) = ehms_farmer_list(ehms_org_filtered($all, array('branch_id' => $b[0])), 1, 50);
	assert_eq(0, count($rows), 'filtered to the old branch');
	list($rows) = ehms_farmer_list(ehms_org_filtered($south, array('branch_id' => $b[0])), 1, 50);
	assert_eq(0, count($rows), 'a filter never widens access');
}
