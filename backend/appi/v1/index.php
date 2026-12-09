<?php
/* EHMS API v1 HTTP entry point. All logic is in include/ehms/router.php; this only adapts PHP's request globals.
   Works as /appi/v1/index.php/<path> and, with mod_rewrite, as /appi/v1/<path>. */
require_once dirname(__DIR__, 2) . '/include/ehms/bootstrap.php';

header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
header('Cache-Control: no-store');

$headers = array();
foreach ($_SERVER as $k => $v) {
	if (strpos($k, 'HTTP_') === 0) { $headers[strtolower(str_replace('_', '-', substr($k, 5)))] = $v; }
}
if (function_exists('getallheaders')) { foreach (getallheaders() as $k => $v) { $headers[strtolower($k)] = $v; } }

$raw = file_get_contents('php://input');
$body = null;
if ($raw !== '' && $raw !== false) {
	$body = json_decode($raw, true);
	if (json_last_error() !== JSON_ERROR_NONE) { $body = '__invalid__'; }
}

$uri = (string)parse_url((string)@$_SERVER['REQUEST_URI'], PHP_URL_PATH);
$pos = strpos($uri, '/v1');
$path = $pos === false ? '/' : substr($uri, $pos);
$path = preg_replace('#^/v1/index\.php#', '', $path);          // /v1/index.php/<x>  ->  /<x>
if (strpos($path, '/v1/') !== 0 && $path !== '/v1') { $path = '/v1' . $path; }   // accepts both .../index.php/auth/login and .../index.php/v1/auth/login

$res = ehms_api_handle(array(
	'method' => $_SERVER['REQUEST_METHOD'], 'path' => $path, 'headers' => $headers, 'body' => $body,
	'query' => $_GET, 'ip' => @$_SERVER['REMOTE_ADDR'],
));
http_response_code($res['status']);
foreach ($res['headers'] as $k => $v) { header("$k: $v"); }
if (isset($res['raw'])) { echo $res['raw']; } else { echo json_encode($res['body']); }
