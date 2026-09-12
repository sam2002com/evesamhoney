<?php
// Temporary harness: render dashboard.php for a given act, as home.php does.
// Delete after use.
define("PORTAL", "C:/xampp/htdocs/laquete_tours");
ob_start();
session_start();
$_SESSION['myid'] = '1';
$_SESSION['username'] = 'probe';
$_SESSION['names'] = 'Probe';
$_SESSION['mobile'] = '0700000000';
$_SESSION['roleid'] = 'director';
$_SESSION['usertype'] = 'director';
$_SESSION['ownerid'] = '51';
$_SESSION['companyid'] = '';
$_SESSION['company_name'] = '';
$_SESSION['branchid'] = '';
$_SESSION['branch_name'] = '';
$_SESSION['rights'] = '';
$_SESSION['tour_logged'] = 1;
$_SESSION['CREATED'] = time();

require_once(PORTAL . "/include/dbinfo.inc.php");
require_once(PORTAL . "/include/admin.func.php");

$contained = true;
$_GET['act'] = $argv[1];
$_REQUEST['act'] = $argv[1];

try {
    include(PORTAL . "/dashboard.php");
    $html = ob_get_clean();
    printf("%-24s OK  %6d bytes\n", $argv[1], strlen($html));
} catch (Throwable $e) {
    ob_end_clean();
    printf("%-24s FATAL  %s: %s (%s:%d)\n", $argv[1], get_class($e), $e->getMessage(),
        basename($e->getFile()), $e->getLine());
}