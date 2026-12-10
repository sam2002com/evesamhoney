<?php
/* Minimal test runner. Usage: php backend/tests/run.php [name-filter]
   Runs every tests/*_test.php; each function test_* is one test. Always uses the TEST database
   (EHMS_TEST_DB, default evesamhoney_test) and refuses to run against any other. */
if (php_sapi_name() !== 'cli') { exit; }
putenv('EHMS_DB_NAME=' . (getenv('EHMS_TEST_DB') ?: 'evesamhoney_test'));
chdir(dirname(__DIR__));
require_once 'include/dbinfo.inc.php';
require_once 'include/ehms/bootstrap.php';

$dbname = honey_db()->query("select database()")->fetch_row()[0];
if (!preg_match('/_test$/', (string)$dbname)) { fwrite(STDERR, "Refusing to run against '$dbname': not a _test database\n"); exit(2); }

class TestFailure extends Exception {}
function assert_true($c, $msg = 'expected true') { if (!$c) { throw new TestFailure($msg); } }
function assert_eq($exp, $act, $msg = '')
{
	if ($exp != $act || (is_null($exp) !== is_null($act))) {
		throw new TestFailure(($msg ? "$msg: " : '') . 'expected ' . var_export($exp, true) . ', got ' . var_export($act, true));
	}
}
function assert_throws($fn, $contains = '')
{
	try { $fn(); } catch (Throwable $e) {
		if ($contains !== '' && stripos($e->getMessage(), $contains) === false) { throw new TestFailure("exception '" . $e->getMessage() . "' does not contain '$contains'"); }
		return;
	}
	throw new TestFailure('expected an exception' . ($contains !== '' ? " containing '$contains'" : ''));
}

/* Empty the honey tables between tests (test database only). */
function reset_honey()
{
	$db = honey_db();
	$db->query("SET FOREIGN_KEY_CHECKS=0");
	foreach (array('honey_harvest', 'beehive_stage_log', 'hive_relocation', 'hive_event', 'hive_lifecycle', 'hive_task', 'hive_forecast', 'hive_harvest_fact', 'stock_movement', 'recall_action', 'recall_lot', 'recall', 'expense', 'sales_return_line', 'sales_return', 'invoice_payment', 'invoice', 'sales_reservation', 'sales_order_line', 'sales_order', 'customer', 'pack_serial', 'packaging_run', 'sku', 'work_order_step', 'work_order_output', 'work_order_input', 'work_order', 'payable_payment', 'payable', 'procurement_delivery', 'supplier', 'lot_decision', 'quality_sample', 'stock_ledger', 'stock_lot', 'harvest', 'inspection', 'record_image', 'sync_op', 'ehms_notification', 'scheduler_run', 'beehive', 'apiary', 'farm', 'farmer', 'assignment', 'api_token', 'api_idempotency', 'audit_log', 'rate_limit') as $t) { $db->query("TRUNCATE TABLE `$t`"); }
	$db->query("DELETE FROM loc_ward"); $db->query("DELETE FROM loc_subcounty");
	$db->query("UPDATE forecast_setting SET provisional=1, value=CASE name WHEN 'fallback_honey_kg' THEN 8 WHEN 'fallback_wax_kg' THEN 1 WHEN 'min_samples_hive' THEN 2 WHEN 'min_samples_group' THEN 3 ELSE 1 END");
	$db->query("DELETE FROM lifecycle_rule WHERE author_client_id IS NOT NULL OR reason='forced overlap'");
	$db->query("UPDATE lifecycle_rule SET provisional=1, approved_by=NULL, approved_at=NULL WHERE scope='global' AND version=1");
	$db->query("UPDATE sales_setting SET value=IF(name='vat_rate_pct',0.00,10.00), provisional=1, reason=NULL, updated_by=NULL, updated_at=NULL");
	$db->query("UPDATE processing_setting SET value=2.00, provisional=1, reason=NULL, updated_by=NULL, updated_at=NULL WHERE name='mass_balance_tolerance_pct'");
	$db->query("UPDATE quality_limit SET value=20.00, provisional=1, reason=NULL, updated_by=NULL, updated_at=NULL WHERE name='moisture_max_pct'");
	unset($GLOBALS['EHMS_TODAY'], $GLOBALS['EHMS_NOW'], $GLOBALS['EHMS_SENDERS'], $GLOBALS['EHMS_NOTIFY_CHANNELS']);
	$db->query("DELETE FROM branch WHERE name LIKE 'ZZ %'"); $db->query("DELETE FROM company WHERE name LIKE 'ZZ %'");
	$db->query("DELETE FROM client WHERE email LIKE '%@test.ehms'");
	$db->query("SET FOREIGN_KEY_CHECKS=1");
}

$filter = isset($argv[1]) ? $argv[1] : '';
$pass = 0; $fail = 0; $failures = array();
$groups = array();
foreach (glob(__DIR__ . '/*_test.php') as $file) {
	$before = get_defined_functions()['user'];
	require_once $file;
	$groups[] = array_diff(get_defined_functions()['user'], $before);
}
foreach ($groups as $new) {
	foreach ($new as $fn) {
		if (strpos($fn, 'test_') !== 0 || ($filter !== '' && stripos($fn, $filter) === false)) { continue; }
		reset_honey();
		try { $fn(); $pass++; echo "  ok   $fn\n"; }
		catch (Throwable $e) { $fail++; $failures[] = "$fn: " . $e->getMessage(); echo "  FAIL $fn\n"; }
	}
}
echo "\n$pass passed, $fail failed (database: $dbname)\n";
foreach ($failures as $f) { echo " - $f\n"; }
exit($fail ? 1 : 0);
