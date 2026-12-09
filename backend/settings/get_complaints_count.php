<?php
/* Notification badge feed, polled by dashboard.php: complaints awaiting action
   (scoped to the user's section) plus beehives past their lifecycle due date. */
session_start();
require_once("../include/dbinfo.inc.php");
require_once("../include/admin.func.php");

header('Content-Type: application/json');

$out = array("total" => 0, "complaints" => 0, "overdue" => 0);

if(@$_SESSION['tour_logged'] != 1){
	echo json_encode($out);
	exit;
}

$sectionid_str = "";
if(@$_SESSION["sectionid"] != ""){
	$sectionid_str = " and sectionid='" . string_sanitize($_SESSION["sectionid"]) . "'";
}

$out["complaints"] = (int)@fetchValue_query(
	"select count(1) from `complaints` where status in ('0','','2') $sectionid_str", "0");
$out["overdue"] = (int)@fetchValue_query("select count(1) from beehive where stage_due<curdate()", "0");
$out["total"] = $out["complaints"] + $out["overdue"];

echo json_encode($out);
