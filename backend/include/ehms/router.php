<?php
/* v1 router. ehms_api_handle() takes a plain request array and returns [status, body, headers], so the HTTP
   entry point (appi/v1/index.php) and the tests exercise exactly the same code.
   Request: method, path (/v1/...), headers (lower-case keys), body (decoded JSON or null), query, ip. */

function ehms_resp($status, $body, $headers = array()) { return array('status' => $status, 'body' => $body, 'headers' => $headers); }

function ehms_api_handle($req)
{
	$method = strtoupper((string)$req['method']);
	$headers = isset($req['headers']) ? $req['headers'] : array();
	$query = isset($req['query']) ? $req['query'] : array();
	$ip = isset($req['ip']) ? $req['ip'] : null;
	$body = isset($req['body']) ? $req['body'] : null;
	try {
		$path = '/' . trim((string)$req['path'], '/');
		if (strpos($path . '/', '/v1/') !== 0) { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
		$parts = explode('/', trim(substr($path, 3), '/'));          // after "/v1"
		$res = $parts[0] === '' ? '' : $parts[0];

		if (in_array($method, array('POST', 'PUT', 'PATCH', 'DELETE'), true) && $body !== null && !is_array($body)) {
			throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.');
		}

		/* public */
		if ($method === 'POST' && $path === '/v1/auth/login') {
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			$d = ehms_login(@$body['identifier'], @$body['password'], @$body['device_label'], $ip);
			return ehms_resp(200, array('data' => $d));
		}

		if ($method === 'GET' && preg_match('#^/v1/public/verify/([A-Za-z0-9]+)$#', $path, $pm)) { return ehms_resp(200, array('data' => ehms_public_verify($pm[1], $ip))); }

		/* everything below needs a valid token */
		$actor = ehms_authenticate($headers);

		if ($path === '/v1/auth/logout') {
			if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
			ehms_logout($actor, $ip);
			return ehms_resp(200, array('data' => array('ok' => true)));
		}
		if ($path === '/v1/me') {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			$u = ehms_user_view($actor);
			$u['permissions'] = ehms_permissions_for($actor['role']);
			$u['branches'] = ehms_branch_choices($actor);
			return ehms_resp(200, array('data' => $u));
		}
		if ($path === '/v1/locations/counties') {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			ehms_require($actor, 'location', 'read', $ip);
			return ehms_resp(200, array('data' => hq("select id,name from loc_county order by name")));
		}
		if (preg_match('#^/v1/locations/counties/(\d+)/subcounties$#', $path, $m)) {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			ehms_require($actor, 'location', 'read', $ip);
			return ehms_resp(200, array('data' => hq("select id,name from loc_subcounty where county_id=? order by name", array((int)$m[1]))));
		}
		if (in_array($res, array('inspections', 'harvests', 'sync'), true) || ($res === 'hives' && count($parts) === 3 && in_array($parts[2], array('inspections', 'harvests'), true))) { return ehms_route_fieldwork($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if (in_array($res, array('stock', 'quality', 'suppliers', 'procurement', 'payables', 'processing', 'skus', 'packaging', 'customers', 'sales', 'finance', 'trace', 'recalls', 'commercial-reports'), true)) { return ehms_route_commercial($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'reports') { return ehms_route_reports($actor, $method, $parts, $query, $ip); }
		if ($res === 'forecast') { return ehms_route_forecast($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if (in_array($res, array('tasks', 'dashboard', 'notifications', 'scheduler'), true)) { return ehms_route_tasks($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'lifecycle') { return ehms_route_lifecycle_rules($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'hives' && count($parts) >= 3 && in_array($parts[2], array('lifecycle', 'events'), true)) { return ehms_route_hive_lifecycle($actor, $method, $parts, $headers, $body, $path, $ip); }
		if ($res === 'hives' || $path === '/v1/hive-types') { return ehms_route_hives($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'apiaries') { return ehms_route_apiaries($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'farms') { return ehms_route_farms($actor, $method, $parts, $headers, $query, $body, $path, $ip); }
		if ($res === 'farmers') { return ehms_route_farmers($actor, $method, $parts, $headers, $query, $body, $path, $ip); }

		throw new ApiError(404, 'not_found', 'Unknown endpoint.');
	} catch (ApiError $e) {
		$err = array('code' => $e->codeName, 'message' => $e->getMessage());
		if ($e->details !== null) { $err['details'] = $e->details; }
		return ehms_resp($e->status, array('error' => $err));
	} catch (Throwable $e) {
		error_log('EHMS API error: ' . $e->getMessage() . ' @ ' . basename($e->getFile()) . ':' . $e->getLine());
		return ehms_resp(500, array('error' => array('code' => 'server_error', 'message' => 'Something went wrong. Please try again.')));
	}
}

function ehms_route_farmers($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	if (count($parts) === 1) {                                          // /v1/farmers
		if ($method === 'GET') {
			ehms_require($actor, 'farmer', 'read', $ip);
			list($rows, $meta) = ehms_farmer_list($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']), @$query['q'], @$query['status']);
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		if ($method === 'POST') {
			ehms_require($actor, 'farmer', 'create', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
			list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, function () use ($actor, $body, $ip) {
				return array(201, array('data' => ehms_farmer_view(ehms_farmer_create($actor, $body, $ip))));
			});
			return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if (count($parts) === 2) {                                          // /v1/farmers/{uuid}
		if ($method === 'GET') {
			ehms_require($actor, 'farmer', 'read', $ip);
			return ehms_resp(200, array('data' => ehms_farmer_detail(ehms_farmer_get($actor, $parts[1]))));
		}
		if ($method === 'PATCH') {
			ehms_require($actor, 'farmer', 'update', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			return ehms_resp(200, array('data' => ehms_farmer_detail(ehms_farmer_update($actor, $parts[1], $body, $ip))));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PATCH.');
	}
	if (count($parts) === 3 && $parts[2] === 'transfer') {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'farmer', 'transfer', $ip);
		$f = ehms_farmer_get($actor, $parts[1]);
		ehms_transfer_farmers($actor, array('farmer' => $f['uuid']), is_array($body) && isset($body['branch_id']) ? $body['branch_id'] : null, $ip);
		return ehms_resp(200, array('data' => ehms_farmer_detail(ehms_farmer_get($actor, $parts[1]))));
	}
	if (count($parts) === 3 && ($parts[2] === 'deactivate' || $parts[2] === 'reactivate')) {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'farmer', 'deactivate', $ip);
		$f = ehms_farmer_set_status($actor, $parts[1], $parts[2] === 'deactivate' ? 'inactive' : 'active', $ip);
		return ehms_resp(200, array('data' => ehms_farmer_detail($f)));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_farms($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	if (count($parts) === 1) {                                          // /v1/farms
		if ($method === 'GET') {
			ehms_require($actor, 'farm', 'read', $ip);
			list($rows, $meta) = ehms_farm_list($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']), @$query['q'], @$query['status'], @$query['farmer_uuid']);
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		if ($method === 'POST') {
			ehms_require($actor, 'farm', 'create', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
			list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, function () use ($actor, $body, $ip) {
				return array(201, array('data' => ehms_farm_detail(ehms_farm_create($actor, $body, $ip))));
			});
			return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if (count($parts) === 2) {                                          // /v1/farms/{uuid}
		if ($method === 'GET') {
			ehms_require($actor, 'farm', 'read', $ip);
			return ehms_resp(200, array('data' => ehms_farm_detail(ehms_farm_get($actor, $parts[1]))));
		}
		if ($method === 'PATCH') {
			ehms_require($actor, 'farm', 'update', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			return ehms_resp(200, array('data' => ehms_farm_detail(ehms_farm_update($actor, $parts[1], $body, $ip))));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PATCH.');
	}
	if (count($parts) === 3 && ($parts[2] === 'deactivate' || $parts[2] === 'reactivate')) {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'farm', 'deactivate', $ip);
		return ehms_resp(200, array('data' => ehms_farm_detail(ehms_farm_set_status($actor, $parts[1], $parts[2] === 'deactivate' ? 'inactive' : 'active', $ip))));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_apiaries($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	$needBody = function () use ($body) { if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); } };
	if (count($parts) === 1) {                                          // /v1/apiaries
		if ($method === 'GET') {
			ehms_require($actor, 'apiary', 'read', $ip);
			list($rows, $meta) = ehms_apiary_list($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']), @$query['q'], @$query['status'], @$query['farm_uuid']);
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		if ($method === 'POST') {
			ehms_require($actor, 'apiary', 'create', $ip);
			$needBody();
			$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
			list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, function () use ($actor, $body, $ip) {
				return array(201, array('data' => ehms_apiary_detail(ehms_apiary_create($actor, $body, $ip))));
			});
			return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if (count($parts) === 2) {                                          // /v1/apiaries/{uuid}
		if ($method === 'GET') {
			ehms_require($actor, 'apiary', 'read', $ip);
			return ehms_resp(200, array('data' => ehms_apiary_detail(ehms_apiary_get($actor, $parts[1]))));
		}
		if ($method === 'PATCH') {
			ehms_require($actor, 'apiary', 'update', $ip);
			$needBody();
			return ehms_resp(200, array('data' => ehms_apiary_detail(ehms_apiary_update($actor, $parts[1], $body, $ip))));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PATCH.');
	}
	if (count($parts) === 3 && $parts[2] === 'image') {                 // /v1/apiaries/{uuid}/image
		if ($method === 'PUT') {
			ehms_require($actor, 'apiary', 'update', $ip);
			$needBody();
			return ehms_resp(200, array('data' => ehms_apiary_detail(ehms_apiary_set_image($actor, $parts[1], $body, $ip))));
		}
		if ($method === 'GET') {
			ehms_require($actor, 'apiary', 'read', $ip);
			list($bytes, $mime) = ehms_apiary_image($actor, $parts[1]);
			return array('status' => 200, 'body' => null, 'raw' => $bytes, 'headers' => array('Content-Type' => $mime, 'Cache-Control' => 'private, max-age=300'));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PUT.');
	}
	if (count($parts) === 3 && ($parts[2] === 'deactivate' || $parts[2] === 'reactivate')) {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'apiary', 'deactivate', $ip);
		return ehms_resp(200, array('data' => ehms_apiary_detail(ehms_apiary_set_status($actor, $parts[1], $parts[2] === 'deactivate' ? 'inactive' : 'active', $ip))));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_hives($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	$needBody = function () use ($body) { if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); } };
	$idem = function ($fn) use ($actor, $headers, $method, $path, $body) {
		$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
		list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, $fn);
		return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
	};
	if ($path === '/v1/hive-types') {
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, 'hive', 'read', $ip);
		return ehms_resp(200, array('data' => ehms_hive_types()));
	}
	if (count($parts) === 1) {                                          // /v1/hives
		if ($method === 'GET') {
			ehms_require($actor, 'hive', 'read', $ip);
			list($rows, $meta) = ehms_hive_list($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']), @$query['q'], @$query['status'], @$query['apiary_uuid'], @$query['type_id']);
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		if ($method === 'POST') {
			ehms_require($actor, 'hive', 'create', $ip);
			$needBody();
			return $idem(function () use ($actor, $body, $ip) { return array(201, array('data' => ehms_hive_detail(ehms_hive_create($actor, $body, $ip)))); });
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if (count($parts) === 3 && $parts[1] === 'by-qr') {                 // /v1/hives/by-qr/{token}
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, 'hive', 'read', $ip);
		return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_get_by_qr($actor, $parts[2]))));
	}
	if (count($parts) === 2) {                                          // /v1/hives/{uuid}
		if ($method === 'GET') {
			ehms_require($actor, 'hive', 'read', $ip);
			return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_get($actor, $parts[1]))));
		}
		if ($method === 'PATCH') {
			ehms_require($actor, 'hive', 'update', $ip);
			$needBody();
			return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_update($actor, $parts[1], $body, $ip))));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PATCH.');
	}
	if (count($parts) === 3) {
		$sub = $parts[2];
		if ($sub === 'history') {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			ehms_require($actor, 'hive', 'read', $ip);
			return ehms_resp(200, array('data' => ehms_hive_history($actor, $parts[1])));
		}
		if ($sub === 'image') {
			if ($method === 'PUT') { ehms_require($actor, 'hive', 'update', $ip); $needBody(); return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_set_image($actor, $parts[1], $body, $ip)))); }
			if ($method === 'GET') {
				ehms_require($actor, 'hive', 'read', $ip);
				list($bytes, $mime) = ehms_hive_image($actor, $parts[1]);
				return array('status' => 200, 'body' => null, 'raw' => $bytes, 'headers' => array('Content-Type' => $mime, 'Cache-Control' => 'private, max-age=300'));
			}
			throw new ApiError(405, 'method_not_allowed', 'Use GET or PUT.');
		}
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		if ($sub === 'relocate') {
			ehms_require($actor, 'hive', 'relocate', $ip);
			$needBody();
			return $idem(function () use ($actor, $parts, $body, $ip) { return array(201, array('data' => ehms_hive_detail(ehms_hive_relocate($actor, $parts[1], $body, $ip)))); });
		}
		if ($sub === 'deactivate' || $sub === 'reactivate') {
			ehms_require($actor, 'hive', 'deactivate', $ip);
			return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_set_status($actor, $parts[1], $sub === 'deactivate' ? 'inactive' : 'active', $ip))));
		}
		if ($sub === 'qr-regenerate') {
			ehms_require($actor, 'hive', 'regenerate_qr', $ip);
			return ehms_resp(200, array('data' => ehms_hive_detail(ehms_hive_regenerate_qr($actor, $parts[1], $ip))));
		}
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_hive_lifecycle($actor, $method, $parts, $headers, $body, $path, $ip)
{
	$needBody = function () use ($body) { if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); } };
	$idem = function ($fn) use ($actor, $headers, $method, $path, $body) {
		$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
		list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, $fn);
		return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
	};
	$sub = $parts[2];
	if ($sub === 'lifecycle' && count($parts) === 3) {                  // GET /v1/hives/{uuid}/lifecycle
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, 'lifecycle', 'read', $ip);
		return ehms_resp(200, array('data' => ehms_lc_timeline($actor, $parts[1])));
	}
	if ($sub === 'lifecycle' && count($parts) === 4 && $parts[3] === 'recalculate') {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'lifecycle', 'recalculate', $ip);
		$needBody();
		return $idem(function () use ($actor, $parts, $body, $ip) {
			list($row, ) = ehms_lc_record($actor, $parts[1], array('type' => 'RECALCULATE', 'reason' => @$body['reason'], 'uuid' => @$body['uuid']), $ip);
			return array(201, array('data' => ehms_lc_timeline($actor, $parts[1])));
		});
	}
	if ($sub === 'events' && count($parts) === 3) {                     // POST /v1/hives/{uuid}/events
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'lifecycle', 'record', $ip);
		$needBody();
		if (isset($body['type']) && $body['type'] === 'RECALCULATE') { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('type' => 'Use the recalculate endpoint.')); }
		return $idem(function () use ($actor, $parts, $body, $ip) {
			list($row, ) = ehms_lc_record($actor, $parts[1], $body, $ip);
			return array(201, array('data' => array('event_uuid' => $row['uuid'], 'timeline' => ehms_lc_timeline($actor, $parts[1]))));
		});
	}
	if ($sub === 'events' && count($parts) === 5 && $parts[4] === 'correct') {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'lifecycle', 'correct', $ip);
		$needBody();
		return $idem(function () use ($actor, $parts, $body, $ip) {
			list($row, ) = ehms_lc_correct($actor, $parts[1], $parts[3], $body, $ip);
			return array(201, array('data' => array('correction_uuid' => $row['uuid'], 'timeline' => ehms_lc_timeline($actor, $parts[1]))));
		});
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_lifecycle_rules($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	if (count($parts) === 2 && $parts[1] === 'rules') {                 // /v1/lifecycle/rules
		if ($method === 'GET') { ehms_require($actor, 'lifecycle', 'read', $ip); return ehms_resp(200, array('data' => ehms_rule_list())); }
		if ($method === 'POST') {
			ehms_require($actor, 'lifecycle', 'manage_rules', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
			list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, function () use ($actor, $body, $ip) {
				return array(201, array('data' => ehms_rule_create($actor, $body, $ip)));
			});
			return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if (count($parts) === 3 && $parts[1] === 'rules' && $parts[2] === 'resolve') {      // GET ?hive_uuid=&date=
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, 'lifecycle', 'read', $ip);
		$hive = ehms_hive_get($actor, (string)@$query['hive_uuid']);
		$date = isset($query['date']) && $query['date'] !== '' ? $query['date'] : ehms_today_nairobi();
		if (!ehms_lc_valid_date($date)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('date' => 'Enter a valid date (YYYY-MM-DD).')); }
		return ehms_resp(200, array('data' => ehms_rule_view(ehms_rule_resolve(ehms_hive_rule_context($hive['id']), $date))));
	}
	if (count($parts) === 4 && $parts[1] === 'rules' && $parts[3] === 'approve') {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'lifecycle', 'manage_rules', $ip);
		return ehms_resp(200, array('data' => ehms_rule_approve($actor, (int)$parts[2], $ip)));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_tasks($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	if ($method !== 'GET' && !($parts[0] === 'scheduler' || $parts[0] === 'notifications')) { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
	if ($parts[0] === 'tasks' && count($parts) === 1) {                 // GET /v1/tasks
		ehms_require($actor, 'lifecycle', 'read', $ip);
		list($rows, $meta) = ehms_task_list($actor, $query, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']));
		return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
	}
	if ($parts[0] === 'dashboard' && count($parts) === 2 && $parts[1] === 'lifecycle') {
		ehms_require($actor, 'lifecycle', 'read', $ip);
		return ehms_resp(200, array('data' => ehms_task_dashboard($actor, $query)));
	}
	if ($parts[0] === 'notifications') {
		ehms_require($actor, 'notification', 'read', $ip);
		if (count($parts) === 1) {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			list($rows, $meta) = ehms_notification_list($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']), !empty($query['unread']));
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		if (count($parts) === 3 && $parts[2] === 'read') {
			if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
			return ehms_resp(200, array('data' => ehms_notification_read($actor, $parts[1])));
		}
	}
	if ($parts[0] === 'scheduler') {
		if (count($parts) === 2 && $parts[1] === 'run' && $method === 'POST') {
			ehms_require($actor, 'lifecycle', 'run_scheduler', $ip);
			return ehms_resp(200, array('data' => ehms_scheduler_run($actor)));
		}
		if (count($parts) === 2 && $parts[1] === 'runs' && $method === 'GET') {
			ehms_require($actor, 'lifecycle', 'run_scheduler', $ip);
			return ehms_resp(200, array('data' => hq("select id,run_date,started_at,finished_at,status,summary from scheduler_run order by id desc limit 30")));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use POST /v1/scheduler/run or GET /v1/scheduler/runs.');
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_forecast($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	if (count($parts) !== 2) { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
	$sub = $parts[1];
	if ($sub === 'settings') {
		if ($method === 'GET') { ehms_require($actor, 'forecast', 'read', $ip); return ehms_resp(200, array('data' => ehms_forecast_settings())); }
		if ($method === 'PUT') {
			ehms_require($actor, 'forecast', 'configure', $ip);
			if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); }
			return ehms_resp(200, array('data' => ehms_forecast_settings_update($actor, $body, $ip)));
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or PUT.');
	}
	if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
	ehms_require($actor, 'forecast', 'read', $ip);
	if ($sub === 'summary') { return ehms_resp(200, array('data' => ehms_forecast_summary($actor, $query))); }
	if ($sub === 'accuracy') { return ehms_resp(200, array('data' => ehms_forecast_accuracy($actor, $query))); }
	if ($sub === 'hives') {
		list($rows, $meta) = ehms_forecast_list($actor, $query, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']));
		return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_fieldwork($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	$idem = function ($fn) use ($actor, $headers, $method, $path, $body) {
		$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
		list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, $fn);
		return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
	};
	$needBody = function () use ($body) { if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); } };
	$res = $parts[0]; $n = count($parts);
	if ($res === 'sync') {
		if ($n === 2 && $parts[1] === 'push') {
			if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
			ehms_require($actor, 'sync', 'use', $ip);
			return ehms_resp(200, array('data' => ehms_sync_push($actor, $body, $ip)));
		}
		if ($n === 2 && $parts[1] === 'bootstrap') {
			if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
			ehms_require($actor, 'sync', 'use', $ip);
			list($rows, $meta) = ehms_sync_bootstrap($actor, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']));
			return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
		}
		throw new ApiError(404, 'not_found', 'Unknown endpoint.');
	}
	if ($res === 'stock') {
		if ($n !== 2 || $parts[1] !== 'summary' || $method !== 'GET') { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
		ehms_require($actor, 'stock', 'read', $ip);
		return ehms_resp(200, array('data' => ehms_stock_summary($actor)));
	}
	$kind = ($res === 'inspections' || ($res === 'hives' && $parts[2] === 'inspections')) ? 'inspection' : 'harvest';
	if ($res === 'hives') {                                              // POST /v1/hives/{uuid}/inspections|harvests
		if ($n !== 3 || $method !== 'POST') { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
		ehms_require($actor, $kind, 'create', $ip);
		$needBody();
		return $idem(function () use ($actor, $parts, $body, $ip, $kind) {
			list($v, $rep) = $kind === 'inspection' ? ehms_inspection_create($actor, $parts[1], $body, $ip) : ehms_harvest_create($actor, $parts[1], $body, $ip);
			return array($rep ? 200 : 201, array('data' => $v));
		});
	}
	if ($n === 1) {
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, $kind, 'read', $ip);
		list($rows, $meta) = $kind === 'inspection' ? ehms_inspection_list($actor, $query, ehms_page(@$query['page']), ehms_per_page(@$query['per_page'])) : ehms_harvest_list($actor, $query, ehms_page(@$query['page']), ehms_per_page(@$query['per_page']));
		return ehms_resp(200, array('data' => $rows, 'meta' => $meta));
	}
	if ($n === 2) {
		if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
		ehms_require($actor, $kind, 'read', $ip);
		return ehms_resp(200, array('data' => $kind === 'inspection' ? ehms_inspection_view(ehms_inspection_get($actor, $parts[1])) : ehms_harvest_view(ehms_harvest_get($actor, $parts[1]))));
	}
	if ($kind === 'harvest' && $n === 3 && $parts[2] === 'reverse') {
		if ($method !== 'POST') { throw new ApiError(405, 'method_not_allowed', 'Use POST.'); }
		ehms_require($actor, 'harvest', 'reverse', $ip);
		$needBody();
		return $idem(function () use ($actor, $parts, $body, $ip) { return array(200, array('data' => ehms_harvest_reverse($actor, $parts[1], $body, $ip))); });
	}
	if ($n === 3 && $parts[2] === 'images') {
		if ($method === 'GET') { ehms_require($actor, $kind, 'read', $ip); return ehms_resp(200, array('data' => ehms_record_image_list($actor, $kind, $parts[1]))); }
		if ($method === 'POST') {
			ehms_require($actor, $kind, 'create', $ip);
			$needBody();
			return $idem(function () use ($actor, $parts, $body, $ip, $kind) { list($v, $rep) = ehms_record_image_add($actor, $kind, $parts[1], $body, $ip); return array($rep ? 200 : 201, array('data' => $v)); });
		}
		throw new ApiError(405, 'method_not_allowed', 'Use GET or POST.');
	}
	if ($n === 4 && $parts[2] === 'images' && $method === 'GET') {
		ehms_require($actor, $kind, 'read', $ip);
		list($bytes, $mime) = ehms_record_image_read($actor, $kind, $parts[1], $parts[3]);
		return array('status' => 200, 'body' => null, 'raw' => $bytes, 'headers' => array('Content-Type' => $mime, 'Cache-Control' => 'private, max-age=300'));
	}
	throw new ApiError(404, 'not_found', 'Unknown endpoint.');
}

function ehms_route_reports($actor, $method, $parts, $query, $ip)
{
	if ($method !== 'GET') { throw new ApiError(405, 'method_not_allowed', 'Use GET.'); }
	ehms_require($actor, 'reports', 'read', $ip);
	if (count($parts) === 1) {
		$out = array();
		foreach (ehms_report_catalogue() as $k => $v) { $out[] = array('name' => $k, 'title' => $v[0], 'description' => $v[1]); }
		return ehms_resp(200, array('data' => $out));
	}
	if (count($parts) !== 2) { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
	$rep = ehms_report_run($actor, $parts[1], $query);
	$fmt = isset($query['format']) ? strtolower((string)$query['format']) : 'json';
	if ($fmt === 'json') {
		$page = ehms_page(@$query['page']); $per = ehms_per_page(@$query['per_page']);
		$total = count($rep['rows']);
		$rep['rows'] = array_slice($rep['rows'], ($page - 1) * $per, $per);
		$meta = array('page' => $page, 'per_page' => $per, 'total' => $total);
		unset($rep['generated_at']);
		return ehms_resp(200, array('data' => $rep, 'meta' => $meta));
	}
	if (!in_array($fmt, array('csv', 'xlsx', 'pdf'), true)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('format' => 'Use json, csv, xlsx or pdf.')); }
	ehms_require($actor, 'reports', 'export', $ip);
	list($bytes, $mime, $ext) = call_user_func('ehms_export_' . $fmt, $rep);
	ehms_audit($actor, 'report.export', 'report', null, array('report' => $parts[1], 'format' => $fmt, 'rows' => count($rep['rows']), 'filters' => $rep['filters']), $ip);
	return array('status' => 200, 'body' => null, 'raw' => $bytes, 'headers' => array('Content-Type' => $mime, 'Content-Disposition' => 'attachment; filename="evesam_' . $parts[1] . '_' . ehms_today_nairobi() . '.' . $ext . '"', 'Cache-Control' => 'private, no-store'));
}

function ehms_route_commercial($actor, $method, $parts, $headers, $query, $body, $path, $ip)
{
	$idem = function ($fn) use ($actor, $headers, $method, $path, $body) {
		$key = isset($headers['idempotency-key']) ? trim($headers['idempotency-key']) : '';
		list($status, $resp, $replayed) = ehms_idempotent($actor, $key, $method, $path, $body, $fn);
		return ehms_resp($status, $resp, $replayed ? array('Idempotent-Replay' => 'true') : array());
	};
	$need = function () use ($body) { if (!is_array($body)) { throw new ApiError(400, 'invalid_body', 'The request body must be a JSON object.'); } };
	$nf = function () { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); };
	$bad = function () { throw new ApiError(405, 'method_not_allowed', 'Method not allowed.'); };
	$pg = function () use ($query) { return array(ehms_page(@$query['page']), ehms_per_page(@$query['per_page'])); };
	$list = function ($fn) use ($query, $pg) { list($p, $pp) = $pg(); list($rows, $meta) = $fn($query, $p, $pp); return ehms_resp(200, array('data' => $rows, 'meta' => $meta)); };
	$created = function ($fn) use ($idem) { return $idem(function () use ($fn) { list($v, $rep) = $fn(); return array($rep ? 200 : 201, array('data' => $v)); }); };
	$res = $parts[0]; $n = count($parts); $u = $n > 2 ? $parts[2] : null;

	if ($res === 'stock') {
		if ($n === 2 && $parts[1] === 'summary' && $method === 'GET') { ehms_require($actor, 'stock', 'read', $ip); return ehms_resp(200, array('data' => ehms_stock_summary($actor))); }
		if ($n === 2 && $parts[1] === 'lots' && $method === 'GET') { ehms_require($actor, 'stock', 'read', $ip); return $list('ehms_lot_list'); }
		if ($n === 2 && in_array($parts[1], array('transfers', 'adjustments'), true)) {
			if ($method !== 'POST') { $bad(); }
			ehms_require($actor, 'stock', $parts[1] === 'transfers' ? 'transfer' : 'adjust', $ip); $need();
			return $idem(function () use ($actor, $body, $ip, $parts) { $v = $parts[1] === 'transfers' ? ehms_stock_transfer($actor, $body, $ip) : ehms_stock_adjust($actor, $body, $ip); return array(201, array('data' => $v)); });
		}
		if ($n >= 3 && $parts[1] === 'lots') {
			if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'stock', 'read', $ip); return ehms_resp(200, array('data' => ehms_lot_view(ehms_lot_get($u)))); }
			if ($n === 4) {
				$a = $parts[3];
				if ($a === 'ledger' && $method === 'GET') { ehms_require($actor, 'stock', 'read', $ip); return ehms_resp(200, array('data' => ehms_lot_ledger($u))); }
				if ($a === 'samples' && $method === 'GET') { ehms_require($actor, 'quality', 'read', $ip); return ehms_resp(200, array('data' => ehms_quality_samples($u))); }
				if ($a === 'samples' && $method === 'POST') { ehms_require($actor, 'quality', 'test', $ip); $need(); return $created(function () use ($actor, $u, $body, $ip) { return ehms_quality_sample_create($actor, $u, $body, $ip); }); }
				if (in_array($a, array('release', 'reject', 'dispose'), true) && $method === 'POST') {
					ehms_require($actor, 'quality', 'decide', $ip); $need();
					$fn = 'ehms_quality_' . $a;
					return ehms_resp(200, array('data' => $fn($actor, $u, $body, $ip)));
				}
			}
		}
		$nf();
	}
	if ($res === 'quality') {
		if ($n !== 2 || $parts[1] !== 'limits') { $nf(); }
		if ($method === 'GET') { ehms_require($actor, 'quality', 'read', $ip); return ehms_resp(200, array('data' => ehms_quality_limits())); }
		if ($method === 'PUT') { ehms_require($actor, 'quality', 'configure', $ip); $need(); return ehms_resp(200, array('data' => ehms_quality_limits_update($actor, $body, $ip))); }
		$bad();
	}
	if ($res === 'suppliers') {
		if ($n === 1) {
			if ($method === 'GET') { ehms_require($actor, 'supplier', 'read', $ip); return $list('ehms_supplier_list'); }
			if ($method === 'POST') { ehms_require($actor, 'supplier', 'manage', $ip); $need(); return $idem(function () use ($actor, $body, $ip) { return array(201, array('data' => ehms_supplier_save($actor, $body, $ip))); }); }
			$bad();
		}
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'supplier', 'read', $ip); return ehms_resp(200, array('data' => ehms_supplier_view(ehms_supplier_get($parts[1])))); }
			if ($method === 'PATCH' || $method === 'PUT') { ehms_require($actor, 'supplier', 'manage', $ip); $need(); return ehms_resp(200, array('data' => ehms_supplier_save($actor, $body, $ip, ehms_supplier_get($parts[1])))); }
			$bad();
		}
		if ($n === 3 && $parts[2] === 'statement' && $method === 'GET') { ehms_require($actor, 'payable', 'read', $ip); return ehms_resp(200, array('data' => ehms_supplier_statement($parts[1]))); }
		$nf();
	}
	if ($res === 'procurement') {
		if ($n < 2 || $parts[1] !== 'deliveries') { $nf(); }
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'procurement', 'read', $ip); return $list('ehms_delivery_list'); }
			if ($method === 'POST') { ehms_require($actor, 'procurement', 'receive', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_delivery_create($actor, $body, $ip); }); }
			$bad();
		}
		if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'procurement', 'read', $ip); return ehms_resp(200, array('data' => ehms_delivery_view(ehms_delivery_get($u)))); }
		if ($n === 4 && $method === 'POST' && $parts[3] === 'accept') { ehms_require($actor, 'procurement', 'decide', $ip); list($v, $rep) = ehms_delivery_accept($actor, $u, $ip); return ehms_resp(200, array('data' => $v)); }
		if ($n === 4 && $method === 'POST' && $parts[3] === 'reject') { ehms_require($actor, 'procurement', 'decide', $ip); $need(); return ehms_resp(200, array('data' => ehms_delivery_reject($actor, $u, $body, $ip))); }
		$nf();
	}
	if ($res === 'processing') {
		if ($n === 2 && $parts[1] === 'settings') {
			if ($method === 'GET') { ehms_require($actor, 'processing', 'read', $ip); return ehms_resp(200, array('data' => ehms_processing_settings())); }
			if ($method === 'PUT') { ehms_require($actor, 'processing', 'configure', $ip); $need(); return ehms_resp(200, array('data' => ehms_processing_settings_update($actor, $body, $ip))); }
			$bad();
		}
		if ($n < 2 || $parts[1] !== 'orders') { $nf(); }
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'processing', 'read', $ip); return $list('ehms_wo_list'); }
			if ($method === 'POST') { ehms_require($actor, 'processing', 'manage', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_wo_create($actor, $body, $ip); }); }
			$bad();
		}
		if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'processing', 'read', $ip); return ehms_resp(200, array('data' => ehms_wo_view(ehms_wo_get($u)))); }
		if ($n === 4 && $method === 'POST') {
			$a = $parts[3];
			if ($a === 'start') { ehms_require($actor, 'processing', 'manage', $ip); return ehms_resp(200, array('data' => ehms_wo_start($actor, $u, $ip))); }
			if ($a === 'cancel') { ehms_require($actor, 'processing', 'manage', $ip); $need(); return ehms_resp(200, array('data' => ehms_wo_cancel($actor, $u, $body, $ip))); }
			if ($a === 'steps') { ehms_require($actor, 'processing', 'manage', $ip); $need(); return $created(function () use ($actor, $u, $body, $ip) { return ehms_wo_step($actor, $u, $body, $ip); }); }
			if ($a === 'complete') { ehms_require($actor, 'processing', 'complete', $ip); $need(); return $idem(function () use ($actor, $u, $body, $ip) { list($v, $rep) = ehms_wo_complete($actor, $u, $body, $ip); return array(200, array('data' => $v)); }); }
		}
		$nf();
	}
	if ($res === 'skus') {
		if ($n === 1) {
			if ($method === 'GET') { ehms_require($actor, 'packaging', 'read', $ip); return $list('ehms_sku_list'); }
			if ($method === 'POST') { ehms_require($actor, 'packaging', 'manage', $ip); $need(); return $idem(function () use ($actor, $body, $ip) { return array(201, array('data' => ehms_sku_save($actor, $body, $ip))); }); }
			$bad();
		}
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'packaging', 'read', $ip); return ehms_resp(200, array('data' => ehms_sku_view(ehms_sku_get($parts[1])))); }
			if ($method === 'PATCH' || $method === 'PUT') { ehms_require($actor, 'packaging', 'manage', $ip); $need(); return ehms_resp(200, array('data' => ehms_sku_save($actor, $body, $ip, ehms_sku_get($parts[1])))); }
			$bad();
		}
		$nf();
	}
	if ($res === 'packaging') {
		if ($n === 2 && $parts[1] === 'materials' && $method === 'POST') { ehms_require($actor, 'packaging', 'receive', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_packaging_receive($actor, $body, $ip); }); }
		if ($n < 2 || $parts[1] !== 'runs') { $nf(); }
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'packaging', 'read', $ip); return $list('ehms_run_list'); }
			if ($method === 'POST') { ehms_require($actor, 'packaging', 'run', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_run_create($actor, $body, $ip); }); }
			$bad();
		}
		if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'packaging', 'read', $ip); return ehms_resp(200, array('data' => ehms_run_view(ehms_run_get($u)))); }
		if ($n === 4 && $parts[3] === 'serials' && $method === 'GET') { ehms_require($actor, 'packaging', 'read', $ip); list($p, $pp) = $pg(); list($rows, $meta) = ehms_run_serials($u, $p, $pp); return ehms_resp(200, array('data' => $rows, 'meta' => $meta)); }
		$nf();
	}
	if ($res === 'customers') {
		if ($n === 1) {
			if ($method === 'GET') { ehms_require($actor, 'customer', 'read', $ip); return $list('ehms_customer_list'); }
			if ($method === 'POST') { ehms_require($actor, 'customer', 'manage', $ip); $need(); return $idem(function () use ($actor, $body, $ip) { return array(201, array('data' => ehms_customer_save($actor, $body, $ip))); }); }
			$bad();
		}
		if ($n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'customer', 'read', $ip); return ehms_resp(200, array('data' => ehms_customer_view(ehms_customer_get($parts[1])))); }
			if ($method === 'PATCH' || $method === 'PUT') { ehms_require($actor, 'customer', 'manage', $ip); $need(); return ehms_resp(200, array('data' => ehms_customer_save($actor, $body, $ip, ehms_customer_get($parts[1])))); }
			$bad();
		}
		$nf();
	}
	if ($res === 'sales') {
		$sub = $n > 1 ? $parts[1] : '';
		if ($sub === 'settings' && $n === 2) {
			if ($method === 'GET') { ehms_require($actor, 'sales', 'read', $ip); return ehms_resp(200, array('data' => ehms_sales_settings())); }
			if ($method === 'PUT') { ehms_require($actor, 'sales', 'configure', $ip); $need(); return ehms_resp(200, array('data' => ehms_sales_settings_update($actor, $body, $ip))); }
			$bad();
		}
		if ($sub === 'orders') {
			$u = $n > 2 ? $parts[2] : null;
			if ($n === 2) {
				if ($method === 'GET') { ehms_require($actor, 'sales', 'read', $ip); return $list('ehms_order_list'); }
				if ($method === 'POST') { ehms_require($actor, 'sales', 'create', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_order_create($actor, $body, $ip); }); }
				$bad();
			}
			if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'sales', 'read', $ip); return ehms_resp(200, array('data' => ehms_order_view(ehms_order_get($u)))); }
			if ($n === 4 && $method === 'POST') {
				$a = $parts[3];
				if ($a === 'confirm') { ehms_require($actor, 'sales', 'confirm', $ip); return ehms_resp(200, array('data' => ehms_order_confirm($actor, $u, $ip))); }
				if ($a === 'dispatch') { ehms_require($actor, 'sales', 'dispatch', $ip); return ehms_resp(200, array('data' => ehms_order_dispatch($actor, $u, $ip))); }
				if ($a === 'cancel') { ehms_require($actor, 'sales', 'cancel', $ip); $need(); return ehms_resp(200, array('data' => ehms_order_cancel($actor, $u, $body, $ip))); }
				if ($a === 'returns') { ehms_require($actor, 'sales', 'return', $ip); $need(); return $created(function () use ($actor, $u, $body, $ip) { return ehms_order_return($actor, $u, $body, $ip); }); }
			}
			$nf();
		}
		if ($sub === 'invoices') {
			$u = $n > 2 ? $parts[2] : null;
			if ($n === 2) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'sales', 'read', $ip); return $list('ehms_invoice_list'); }
			if ($n === 3) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'sales', 'read', $ip); return ehms_resp(200, array('data' => ehms_invoice_view(ehms_invoice_get($u)))); }
			if ($n === 4 && $method === 'POST' && in_array($parts[3], array('payments', 'refunds'), true)) {
				$kind = $parts[3] === 'payments' ? 'payment' : 'refund';
				ehms_require($actor, 'sales', $kind === 'payment' ? 'pay' : 'refund', $ip); $need();
				return $created(function () use ($actor, $u, $body, $ip, $kind) { return ehms_invoice_money($actor, $u, $body, $ip, $kind); });
			}
			$nf();
		}
		$nf();
	}
	if ($res === 'finance') {
		$sub = $n > 1 ? $parts[1] : '';
		if ($sub === 'expenses') {
			if ($n === 2 && $method === 'GET') { ehms_require($actor, 'finance', 'read', $ip); return $list('ehms_expense_list'); }
			if ($n === 2 && $method === 'POST') { ehms_require($actor, 'finance', 'expense', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_expense_create($actor, $body, $ip); }); }
			$bad();
		}
		if ($n === 2 && $method === 'GET' && $sub === 'summary') { ehms_require($actor, 'finance', 'read', $ip); return ehms_resp(200, array('data' => ehms_finance_summary($query))); }
		if ($n === 2 && $method === 'GET' && $sub === 'margins') { ehms_require($actor, 'finance', 'read', $ip); return ehms_resp(200, array('data' => ehms_finance_margins($query))); }
		$nf();
	}
	if ($res === 'trace') {
		if ($method !== 'GET') { $bad(); }
		ehms_require($actor, 'trace', 'read', $ip);
		if ($n === 3 && $parts[1] === 'serial') { return ehms_resp(200, array('data' => ehms_trace_serial($parts[2]))); }
		if ($n === 4 && $parts[1] === 'lots' && $parts[3] === 'up') { return ehms_resp(200, array('data' => ehms_trace_up_node(ehms_lot_get($parts[2])['id']))); }
		if ($n === 4 && $parts[3] === 'down') { return ehms_resp(200, array('data' => ehms_trace_down($parts[1], $parts[2]))); }
		$nf();
	}
	if ($res === 'recalls') {
		if ($n === 1) {
			if ($method === 'GET') { ehms_require($actor, 'recall', 'read', $ip); return $list('ehms_recall_list'); }
			if ($method === 'POST') { ehms_require($actor, 'recall', 'manage', $ip); $need(); return $created(function () use ($actor, $body, $ip) { return ehms_recall_create($actor, $body, $ip); }); }
			$bad();
		}
		if ($n === 2) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'recall', 'read', $ip); return ehms_resp(200, array('data' => ehms_recall_view(ehms_recall_get($parts[1])))); }
		if ($n === 3 && $method === 'POST' && $parts[2] === 'actions') { ehms_require($actor, 'recall', 'manage', $ip); $need(); return $created(function () use ($actor, $parts, $body, $ip) { return ehms_recall_action($actor, $parts[1], $body, $ip); }); }
		if ($n === 3 && $method === 'POST' && $parts[2] === 'close') { ehms_require($actor, 'recall', 'manage', $ip); $need(); return ehms_resp(200, array('data' => ehms_recall_close($actor, $parts[1], $body, $ip))); }
		$nf();
	}
	if ($res === 'commercial-reports') {
		if ($n !== 2 || $method !== 'GET') { $nf(); }
		ehms_require($actor, 'creports', 'read', $ip);
		$rep = ehms_commercial_report($parts[1], $query);
		$fmt = isset($query['format']) ? strtolower((string)$query['format']) : 'json';
		if ($fmt === 'json') {
			list($p, $pp) = $pg(); $total = count($rep['rows']);
			$rep['rows'] = array_slice($rep['rows'], ($p - 1) * $pp, $pp);
			return ehms_resp(200, array('data' => $rep, 'meta' => array('page' => $p, 'per_page' => $pp, 'total' => $total)));
		}
		if (!in_array($fmt, array('csv', 'xlsx', 'pdf'), true)) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('format' => 'Use json, csv, xlsx or pdf.')); }
		ehms_require($actor, 'creports', 'export', $ip);
		list($bytes, $mime, $ext) = call_user_func('ehms_export_' . $fmt, $rep);
		ehms_audit($actor, 'report.export', 'report', null, array('report' => $parts[1], 'format' => $fmt, 'rows' => count($rep['rows'])), $ip);
		return array('status' => 200, 'body' => null, 'raw' => $bytes, 'headers' => array('Content-Type' => $mime, 'Content-Disposition' => 'attachment; filename="evesam_' . $parts[1] . '_' . ehms_today_nairobi() . '.' . $ext . '"', 'Cache-Control' => 'private, no-store'));
	}
	if ($res === 'payables') {
		if ($n === 1) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'payable', 'read', $ip); return $list('ehms_payable_list'); }
		if ($n === 2) { if ($method !== 'GET') { $bad(); } ehms_require($actor, 'payable', 'read', $ip); return ehms_resp(200, array('data' => ehms_payable_view(ehms_payable_get($parts[1]), true))); }
		if ($n === 3 && $parts[2] === 'payments' && $method === 'POST') {
			ehms_require($actor, 'payable', 'pay', $ip); $need();
			return $idem(function () use ($actor, $parts, $body, $ip) { list($v, $rep) = ehms_payable_pay($actor, $parts[1], $body, $ip); return array($rep ? 200 : 201, array('data' => $v)); });
		}
		$nf();
	}
	$nf();
}
