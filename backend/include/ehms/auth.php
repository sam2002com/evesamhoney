<?php
/* Bearer-token authentication. Tokens are random, opaque and stored only as SHA-256 hashes. */
const EHMS_TOKEN_DAYS = 7;
const EHMS_BAD_LOGIN = 'Incorrect email/mobile or password.';

function ehms_login($identifier, $password, $deviceLabel, $ip)
{
	$identifier = trim((string)$identifier); $password = (string)$password;
	if ($identifier === '' || $password === '') { throw new ApiError(401, 'invalid_credentials', EHMS_BAD_LOGIN); }

	$msg = rate_limit_hit('api_login', $identifier, 8, 15);
	if ($msg === '') { $msg = rate_limit_hit('api_login_ip', (string)$ip, 60, 15); }
	if ($msg !== '') { throw new ApiError(429, 'too_many_attempts', $msg); }

	$rows = hq("select id,names,email,mobile,password,status,ehms_role,farmer_id from client
		where (email=? or mobile=?) and ehms_role is not null and ehms_role<>''", array($identifier, $identifier));
	if (count($rows) !== 1) {
		password_verify($password, '$2y$10$usesomesillystringforsaltuQ3xH0nmAPxX8cB1a1Qk6p7JY4V9n2');  // equalise timing
		throw new ApiError(401, 'invalid_credentials', EHMS_BAD_LOGIN);
	}
	$c = $rows[0];
	if (!password_check($password, $c['password'], $c['id']) || $c['status'] !== '1') {
		throw new ApiError(401, 'invalid_credentials', EHMS_BAD_LOGIN);
	}

	$token = bin2hex(random_bytes(32));
	$expires = gmdate('Y-m-d H:i:s', time() + EHMS_TOKEN_DAYS * 86400);
	hq("insert into api_token (client_id,token_hash,device_label,created_at,expires_at) values (?,?,?,?,?)",
		array((int)$c['id'], hash('sha256', $token), $deviceLabel === null ? null : substr((string)$deviceLabel, 0, 100), ehms_utc_now(), $expires));
	$actor = array('id' => (int)$c['id'], 'role' => $c['ehms_role'], 'name' => $c['names'], 'farmer_id' => $c['farmer_id']);
	ehms_audit($actor, 'auth.login', 'client', null, array('device' => $deviceLabel), $ip);
	rate_limit_clear('api_login', $identifier);
	return array('token' => $token, 'expires_at' => $expires . 'Z', 'user' => ehms_user_view($actor));
}

function ehms_user_view($actor)
{
	return array('id' => $actor['id'], 'name' => $actor['name'], 'role' => $actor['role'], 'farmer_id' => $actor['farmer_id'] === null ? null : (int)$actor['farmer_id']);
}

function ehms_bearer($headers)
{
	$h = isset($headers['authorization']) ? $headers['authorization'] : '';
	return preg_match('/^Bearer\s+(\S+)$/i', $h, $m) ? $m[1] : '';
}

/* Resolve the caller or throw 401. Deactivated accounts and expired/revoked tokens fail here. */
function ehms_authenticate($headers)
{
	$tok = ehms_bearer($headers);
	if ($tok === '') { throw new ApiError(401, 'unauthenticated', 'Sign in to continue.'); }
	$h = hash('sha256', $tok);
	$row = hone("select t.id tid, c.id, c.names, c.ehms_role, c.farmer_id from api_token t join client c on c.id=t.client_id
		where t.token_hash=? and t.revoked_at is null and t.expires_at>UTC_TIMESTAMP() and c.status='1' and c.ehms_role is not null and c.ehms_role<>''", array($h));
	if (!$row) { throw new ApiError(401, 'unauthenticated', 'Your session has expired. Sign in again.'); }
	hq("update api_token set last_used_at=UTC_TIMESTAMP() where id=?", array((int)$row['tid']));
	return array('id' => (int)$row['id'], 'role' => $row['ehms_role'], 'name' => $row['names'], 'farmer_id' => $row['farmer_id'], 'token_id' => (int)$row['tid']);
}

function ehms_logout($actor, $ip)
{
	hq("update api_token set revoked_at=UTC_TIMESTAMP() where id=?", array((int)$actor['token_id']));
	ehms_audit($actor, 'auth.logout', 'client', null, null, $ip);
}
