<?php
/* Evesam Honey mobile API. Same protocol as the rest of appi/: POST rid=<json>
   with act, do and the device id (imei), which must belong to a client row.
   The rules live in include/honey.php, shared with the web admin. */
session_start();
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");
require_once("../include/honey.php");

function honey_out($status, $data = array(), $msg = "", $code = "200")
{
	echo json_encode(array("res" => "get_honey", "status" => $status, "statusCode" => $code,
		"data" => $data, "statusMessage" => $msg));
	exit;
}

$req = json_decode((string)@$_POST['rid'], true);
if (!is_array($req)) { $req = array(); }
$imei = trim((string)@$req['imei']);
$do = (string)@$req['do'];
if ($imei === "") { honey_out("Error", array(), "This device is not linked to an account. Please sign in.", "401"); }

try {
	$client = hone("select id, client_type from client where deviceid=?", array($imei));
	if (!$client) { honey_out("Error", array(), "This device is not linked to an account. Please sign in.", "401"); }
	$is_admin = ($client['client_type'] === 'director');
	$ents = honey_entities();
	$entity = (string)@$req['entity'];

	switch ($do) {
		case 'lookup':
			if (!isset($ents[$entity]) || !$ents[$entity]['label']) { honey_out("Error", array(), "Unknown list"); }
			honey_out("Ok", hq($ents[$entity]['label']));

		case 'list':
			if (!isset($ents[$entity])) { honey_out("Error", array(), "Unknown entity"); }
			honey_out("Ok", hq($ents[$entity]['list']));

		case 'save':
			$vals = is_array(@$req['values']) ? $req['values'] : array();
			$img = null;
			if (!empty($vals['image_b64'])) {
				$img = base64_decode((string)$vals['image_b64'], true);
				if ($img === false || strlen($img) > 4 * 1024 * 1024) { honey_out("Error", array(), "The photo is not a valid JPEG or PNG"); }
			}
			honey_out("Ok", array("id" => honey_save($entity, @$req['id'], $vals, $img)));

		case 'delete':
			honey_delete($entity, @$req['id']);
			honey_out("Ok", array());

		case 'lifecycle_list':
			honey_out("Ok", honey_monitor());

		case 'lifecycle_history':
			honey_out("Ok", honey_history(@$req['beehiveid']));

		case 'advance':
			honey_out("Ok", array("stage_no" => honey_advance(@$req['beehiveid'], isset($req['comb_intact']) ? $req['comb_intact'] : null)));

		case 'stages':
			honey_out("Ok", hq("select * from lifecycle_stage order by stage_no"));

		case 'stage_save':
			if (!$is_admin) { honey_out("Error", array(), "Only an administrator can change lifecycle settings", "403"); }
			honey_stage_save(@$req['stage_no'], @$req['duration_days'], @$req['duration_days_alt']);
			honey_out("Ok", array());

		case 'report':
			honey_out("Ok", honey_report((string)@$req['from'], (string)@$req['to']));

		default:
			honey_out("Error", array(), "Unknown action");
	}
} catch (Throwable $ex) {
	honey_out("Error", array(), $ex instanceof mysqli_sql_exception ? "Database error" : $ex->getMessage());
}
