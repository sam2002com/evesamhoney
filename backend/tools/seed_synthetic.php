<?php
/* Synthetic demo data for development/testing ONLY: one account per role plus two demo farmers.
   Usage: php backend/tools/seed_synthetic.php        (uses the configured DB; refuses production)
   Accounts use the @demo.ehms domain and one shared synthetic password. Safe to re-run. */
if (php_sapi_name() !== 'cli') { exit; }
chdir(dirname(__DIR__));
require_once 'include/ehms/bootstrap.php';

$db = honey_db()->query("select database()")->fetch_row()[0];
if (strtolower((string)getenv('EHMS_ENV')) === 'production' || preg_match('/prod|live/i', (string)$db)) {
	fwrite(STDERR, "Refusing to seed synthetic accounts into '$db'.\n"); exit(2);
}
const DEMO_PASSWORD = 'Demo#12345';

$ids = array();
$mobile = 700000100;
foreach (ehms_roles() as $role) {
	$email = "$role@demo.ehms";
	$row = hone("select id from client where email=?", array($email));
	if (!$row) {
		hq("insert into client (names,deviceid,mobile,date_created,email,password,client_type,status,ehms_role) values (?,?,?,?,?,?,?,?,?)",
			array('Demo ' . ucwords(str_replace('_', ' ', $role)), '', '0' . (++$mobile), date('Y-m-d'), $email, password_make(DEMO_PASSWORD),
				$role === 'administrator' ? 'director' : 'staff', '1', $role));
		$row = hone("select id from client where email=?", array($email));
	}
	$ids[$role] = (int)$row['id'];
}

$farmers = array();
foreach (array(array('Demo Farmer One', '0711000001'), array('Demo Farmer Two', '0711000002')) as $f) {
	$ex = hone("select id from farmer where mobile=? and name=?", array($f[1], $f[0]));
	$farmers[] = $ex ? (int)$ex['id'] : honey_save('farmer', 0, array('name' => $f[0], 'mobile' => $f[1]));
}
hq("insert ignore into assignment (client_id,entity_type,entity_id) values (?,'farmer',?)", array($ids['field_officer'], $farmers[0]));
hq("update client set farmer_id=? where id=?", array((string)$farmers[0], $ids['farmer']));

echo "Seeded into database '$db'. Password for all demo accounts: " . DEMO_PASSWORD . "\n";
foreach ($ids as $role => $id) { echo sprintf("  %-20s %s@demo.ehms\n", $role, $role); }
