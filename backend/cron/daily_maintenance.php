<?php
/* Daily housekeeping. Run from cron, never from the web.
 *
 * Three jobs the system had code for but nothing calling:
 *   - expire abandoned reservations (expire_stale_reservations existed, unused)
 *   - archive proc_log rows older than a year, so the table stops growing
 *     without bound
 *   - report what it did, so a silent failure is visible
 *
 * Deliberately conservative: it ages rows into an expired state and moves log
 * rows to an archive table. Nothing here deletes anything a person could still
 * need.
 */

if(php_sapi_name()!=="cli"){
	header("HTTP/1.1 404 Not Found");
	exit;
}

chdir(dirname(__DIR__));
require_once("include/dbinfo.inc.php");
require_once("include/admin.func.php");

$started = date("Y-m-d H:i:s");
$log = array();

/* ---- 1. abandoned reservations ---------------------------------------- */
$expired = expire_stale_reservations();
$log[] = "expired reservations: ".(int)$expired;

/* ---- 2. proc_log archive ---------------------------------------------- */
fetchValue_query("CREATE TABLE IF NOT EXISTS `proc_log_archive` LIKE `proc_log`","");

/* Moved in one statement each way so a crash between them cannot lose rows:
   the copy is idempotent on the primary key, and the delete only removes what
   the archive already holds. */
$cut = date("Y-m-d H:i:s", strtotime("-12 months"));
$before = (int)fetchValue_query("select count(1) from `proc_log` where dated < '$cut'","0");
if($before > 0){
	fetchValue_query("INSERT IGNORE INTO `proc_log_archive` SELECT * FROM `proc_log` WHERE dated < '$cut'","");
	fetchValue_query("DELETE FROM `proc_log` WHERE dated < '$cut'
		AND id IN (SELECT id FROM `proc_log_archive`)","");
}
$log[] = "proc_log archived: ".$before;

/* ---- 3. say so --------------------------------------------------------- */
$line = $started." | ".implode(" | ", $log);
echo $line."\n";

/* Outside the web root. A logs directory under the document root was
   served as plain text - .htaccess is not honoured on this host, so
   placement is the only protection that actually holds. */
$dir = "/var/log/laquete";
if(!is_dir($dir)){ @mkdir($dir,0750,true); }
if(is_dir($dir) && is_writable($dir)){
	@file_put_contents($dir."/maintenance.log", $line.PHP_EOL, FILE_APPEND);
}
