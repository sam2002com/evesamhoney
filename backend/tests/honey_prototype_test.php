<?php
/* Baseline tests of the Release-1 prototype (include/honey.php). These pin current behaviour and are
   superseded by the SRS event-ledger tests in Phase 4. */

function make_hive($installed = '2026-01-01')
{
	$farmer = honey_save('farmer', 0, array('name' => 'T Farmer', 'mobile' => '0700000000'));
	$farm = honey_save('farm', 0, array('farmerid' => $farmer, 'county' => 'Kitui'));
	$apiary = honey_save('apiary', 0, array('farmid' => $farm, 'name' => 'A', 'no' => 'A1'));
	return honey_save('beehive', 0, array('apiaryid' => $apiary, 'no' => 'H1', 'date_installed' => $installed));
}
function hive_row($id) { return hone("select * from beehive where id=?", array((int)$id)); }

function test_new_hive_starts_at_stage_1_with_due_date()
{
	$h = hive_row(make_hive('2026-01-01'));
	assert_eq(1, $h['stage_no']);
	assert_eq('2026-01-15', $h['stage_due'], 'stage 1 is 14 days');
	assert_eq(1, count(honey_history($h['id'])));
}

function test_required_fields_and_validation()
{
	assert_throws(function () { honey_save('farmer', 0, array('name' => '', 'mobile' => '07')); }, 'required');
	assert_throws(function () { honey_save('farmer', 0, array('name' => 'X', 'mobile' => '07', 'email' => 'nope')); }, 'email');
	assert_throws(function () { honey_save('farm', 0, array('farmerid' => '1', 'county' => 'K', 'area' => 'abc')); }, 'number');
}

function test_harvest_rejected_before_stage_5()
{
	$id = make_hive();
	assert_throws(function () use ($id) {
		honey_save('honey_harvest', 0, array('beehiveid' => $id, 'harvestdate' => date('Y-m-d'), 'honey_kg' => '5'));
	}, 'not producing');
}

function test_advance_to_harvest_and_comb_branch()
{
	$id = make_hive();
	for ($i = 0; $i < 4; $i++) { honey_advance($id); }
	assert_eq(5, hive_row($id)['stage_no']);
	$today = date('Y-m-d');
	honey_save('honey_harvest', 0, array('beehiveid' => $id, 'harvestdate' => $today, 'honey_kg' => '5.5', 'wax_kg' => '1', 'comb_intact' => '0'));
	$h = hive_row($id);
	assert_eq(7, $h['stage_no']);
	assert_eq(date('Y-m-d', strtotime("$today +90 days")), $h['stage_due'], 'comb removed uses the 90-day duration');
	assert_eq(6, honey_advance($id), 'stage 7 -> 6');
	assert_throws(function () use ($id) { honey_advance($id); }, 'comb');
	honey_advance($id, '1');
	assert_eq(date('Y-m-d', strtotime("$today +60 days")), hive_row($id)['stage_due'], 'comb intact uses 60 days');
}

function test_harvest_before_stage_start_rejected()
{
	$id = make_hive();
	for ($i = 0; $i < 4; $i++) { honey_advance($id); }
	assert_throws(function () use ($id) {
		honey_save('honey_harvest', 0, array('beehiveid' => $id, 'harvestdate' => '2020-01-01', 'honey_kg' => '1'));
	}, 'before the hive entered');
}

function test_delete_blocked_when_referenced()
{
	make_hive();
	assert_throws(function () { honey_delete('farmer', 1); }, 'in use');
}

function test_report_totals()
{
	$id = make_hive();
	for ($i = 0; $i < 4; $i++) { honey_advance($id); }
	hq("insert into harvest (uuid,hive_id,colony_cycle_no,production_cycle_no,harvested_on,honey_net_kg,wax_kg,cycle_completed,request_hash,created_at) values (uuid(),?,1,1,curdate(),5.5,1,1,'t',now())", array($id));
	$r = honey_report();
	assert_eq(1, $r['totals']['hives']);
	assert_eq('5.50', $r['totals']['honey_kg']);
	assert_eq(1, count($r['by_month']));
}

function test_every_created_row_gets_a_unique_uuid_and_farmers_get_numbers()
{
	$a = honey_save('farmer', 0, array('name' => 'One', 'mobile' => '0700000001'));
	$b = honey_save('farmer', 0, array('name' => 'Two', 'mobile' => '0700000002'));
	$ra = hone("select uuid,farmer_no,status,registered_on from farmer where id=?", array($a));
	$rb = hone("select uuid,farmer_no from farmer where id=?", array($b));
	assert_true(ehms_is_uuid($ra['uuid']) && ehms_is_uuid($rb['uuid']) && $ra['uuid'] !== $rb['uuid'], 'distinct uuids');
	assert_true($ra['farmer_no'] !== $rb['farmer_no'] && preg_match('/^F\d{6}$/', $ra['farmer_no']) === 1, 'farmer numbers');
	assert_eq('active', $ra['status']);
	assert_true($ra['registered_on'] !== null, 'registered date set');
	$farm = honey_save('farm', 0, array('farmerid' => $a, 'county' => 'Kitui'));
	$apiary = honey_save('apiary', 0, array('farmid' => $farm, 'name' => 'A', 'no' => 'A1'));
	$hive = honey_save('beehive', 0, array('apiaryid' => $apiary, 'no' => 'H1', 'date_installed' => '2026-01-01'));
	foreach (array('farm' => $farm, 'apiary' => $apiary, 'beehive' => $hive) as $t => $id) {
		assert_true(ehms_is_uuid(hone("select uuid from `$t` where id=?", array($id))['uuid']), "$t uuid");
	}
}
