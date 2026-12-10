<?php
/* LEGACY prototype API (POST rid=<json> with act/do), kept only until each resource moves to the scoped
   /appi/v1 API in Phase 3. It has no ownership scoping, so it is restricted to administrators and
   authenticates with the v1 bearer token (not a device id). The rules live in include/honey.php. */
header('Content-Type: text/json');

require_once("../include/ehms/bootstrap.php");

function honey_out($status, $data = array(), $msg = "", $code = "200")
{
	echo json_encode(array("res" => "get_honey", "status" => $status, "statusCode" => $code,
		"data" => $data, "statusMessage" => $msg));
	exit;
}

$req = json_decode((string)@$_POST['rid'], true);
if (!is_array($req)) { $req = array(); }
$do = (string)@$req['do'];

$hdr = array();
foreach ($_SERVER as $k => $v) { if (strpos($k, 'HTTP_') === 0) { $hdr[strtolower(str_replace('_', '-', substr($k, 5)))] = $v; } }
if (function_exists('getallheaders')) { foreach (getallheaders() as $k => $v) { $hdr[strtolower($k)] = $v; } }

try {
	try { $actor = ehms_authenticate($hdr); }
	catch (ApiError $e) { honey_out("Error", array(), $e->getMessage(), "401"); }
	if ($actor['role'] !== 'administrator') { honey_out("Error", array(), "Only administrators can use this endpoint.", "403"); }
	$is_admin = true;
	$ents = honey_entities();
	$entity = (string)@$req['entity'];
	/* Harvests moved to /v1/harvests (harvest table). Older app builds must not write the old table. */
	if ($entity === 'honey_harvest') { honey_out("Error", array(), "Please update the app to see and record harvests."); }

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

		default:
			honey_out("Error", array(), "Unknown action");
	}
} catch (Throwable $ex) {
	honey_out("Error", array(), $ex instanceof mysqli_sql_exception ? "Database error" : $ex->getMessage());
}
