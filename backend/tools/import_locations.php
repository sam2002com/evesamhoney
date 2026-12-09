<?php
/* Load subcounties and wards from an official source file (FR-03).
   Usage: php backend/tools/import_locations.php locations.csv
   CSV header: county_code,subcounty,ward   (county_code = official 1..47; ward may be empty)
   Idempotent: existing rows are kept. All-or-nothing: one bad line aborts the whole import. */
if (php_sapi_name() !== 'cli') { exit; }
chdir(dirname(__DIR__));
require_once 'include/ehms/bootstrap.php';

if (empty($argv[1]) || !is_file($argv[1])) { fwrite(STDERR, "Usage: php backend/tools/import_locations.php file.csv\n"); exit(2); }
$fh = fopen($argv[1], 'r');
$head = fgetcsv($fh);
if ($head === false || array_map('strtolower', array_map('trim', $head)) !== array('county_code', 'subcounty', 'ward')) {
	fwrite(STDERR, "Header must be: county_code,subcounty,ward\n"); exit(2);
}
$db = honey_db();
$db->begin_transaction();
$n = 0; $line = 1;
try {
	while (($r = fgetcsv($fh)) !== false) {
		$line++;
		if (count($r) === 1 && trim($r[0]) === '') { continue; }
		list($code, $sub, $ward) = array((int)$r[0], trim((string)@$r[1]), trim((string)@$r[2]));
		if (!hone("select id from loc_county where id=?", array($code)) || $sub === '') { throw new Exception("line $line: unknown county code or empty subcounty"); }
		hq("insert ignore into loc_subcounty (county_id,name) values (?,?)", array($code, $sub));
		$sid = (int)hone("select id from loc_subcounty where county_id=? and name=?", array($code, $sub))['id'];
		if ($ward !== '') { hq("insert ignore into loc_ward (subcounty_id,name) values (?,?)", array($sid, $ward)); }
		$n++;
	}
	$db->commit();
	echo "Imported $n rows.\n";
} catch (Throwable $e) {
	$db->rollback();
	fwrite(STDERR, "Aborted, nothing imported: " . $e->getMessage() . "\n"); exit(1);
}
