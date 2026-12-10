<?php
/* Roles, permissions and record ownership. The server is the only authority; the app merely reads /v1/me.
   Matrix: role => resource => actions. Later phases add resources (farm, apiary, hive, harvest, ...). */
function ehms_permission_matrix()
{
	return array(
		/* farm..report are legacy get_honey.php resources until they move to v1 in Phase 3 */
		'administrator' => array('farmer' => array('read', 'create', 'update', 'deactivate', 'transfer'), 'reports' => array('read', 'export'), 'location' => array('read'),
			'farm' => array('read', 'create', 'update', 'deactivate', 'delete'), 'apiary' => array('read', 'create', 'update', 'deactivate', 'override_geofence', 'delete'),
			'hive' => array('read', 'create', 'update', 'deactivate', 'relocate', 'override_geofence', 'regenerate_qr'),
			'forecast' => array('read', 'configure'), 'inspection' => array('read', 'create'), 'harvest' => array('read', 'create', 'reverse'), 'stock' => array('read', 'transfer', 'adjust'), 'quality' => array('read', 'test', 'decide', 'configure'), 'supplier' => array('read', 'manage'), 'procurement' => array('read', 'receive', 'decide'), 'payable' => array('read', 'pay'), 'processing' => array('read', 'manage', 'complete', 'configure'), 'packaging' => array('read', 'manage', 'receive', 'run'), 'customer' => array('read', 'manage'), 'sales' => array('read', 'create', 'confirm', 'dispatch', 'cancel', 'return', 'pay', 'refund', 'approve_discount', 'configure'), 'finance' => array('read', 'expense'), 'trace' => array('read'), 'recall' => array('read', 'manage'), 'creports' => array('read', 'export'), 'sync' => array('use'),
			'beehive' => array('read', 'create', 'update', 'delete'),
			'lifecycle' => array('read', 'record', 'correct', 'recalculate', 'manage_rules', 'override_hive', 'maturity_exception', 'run_scheduler'), 'report' => array('read')),
		'management' => array('farmer' => array('read'), 'farm' => array('read'), 'apiary' => array('read'), 'hive' => array('read'), 'lifecycle' => array('read'), 'forecast' => array('read'), 'inspection' => array('read'), 'harvest' => array('read'), 'stock' => array('read'), 'quality' => array('read'), 'supplier' => array('read'), 'procurement' => array('read'), 'payable' => array('read'), 'processing' => array('read'), 'packaging' => array('read'), 'customer' => array('read'), 'sales' => array('read'), 'finance' => array('read'), 'trace' => array('read'), 'recall' => array('read'), 'creports' => array('read', 'export'), 'reports' => array('read', 'export'), 'location' => array('read')),
		'field_officer' => array('farmer' => array('read', 'create', 'update'), 'farm' => array('read', 'create', 'update'), 'apiary' => array('read', 'create', 'update'), 'hive' => array('read', 'create', 'update', 'relocate'), 'lifecycle' => array('read', 'record'), 'forecast' => array('read'), 'inspection' => array('read', 'create'), 'harvest' => array('read', 'create'), 'sync' => array('use'), 'reports' => array('read', 'export'), 'location' => array('read')),
		'beekeeper' => array('farmer' => array('read'), 'farm' => array('read'), 'apiary' => array('read'), 'hive' => array('read'), 'lifecycle' => array('read', 'record'), 'forecast' => array('read'), 'inspection' => array('read', 'create'), 'harvest' => array('read', 'create'), 'sync' => array('use'), 'reports' => array('read'), 'location' => array('read')),
		'farmer' => array('farmer' => array('read'), 'farm' => array('read'), 'apiary' => array('read'), 'hive' => array('read'), 'lifecycle' => array('read'), 'forecast' => array('read'), 'inspection' => array('read'), 'harvest' => array('read'), 'reports' => array('read'), 'location' => array('read')),
		'quality_officer' => array('trace' => array('read'), 'recall' => array('read', 'manage'), 'creports' => array('read'), 'processing' => array('read'), 'packaging' => array('read'), 'location' => array('read'), 'stock' => array('read'), 'quality' => array('read', 'test', 'decide', 'configure'), 'procurement' => array('read', 'decide'), 'harvest' => array('read')),
		'production_officer' => array('trace' => array('read'), 'creports' => array('read', 'export'), 'location' => array('read'), 'stock' => array('read', 'transfer'), 'quality' => array('read'), 'processing' => array('read', 'manage', 'complete'), 'packaging' => array('read', 'manage', 'receive', 'run')),
		'storekeeper' => array('creports' => array('read'), 'recall' => array('read'), 'processing' => array('read'), 'packaging' => array('read', 'receive'), 'sales' => array('read', 'dispatch'), 'location' => array('read'), 'stock' => array('read', 'transfer', 'adjust'), 'harvest' => array('read'), 'supplier' => array('read', 'manage'), 'procurement' => array('read', 'receive'), 'quality' => array('read')),
		'sales_officer' => array('recall' => array('read'), 'creports' => array('read', 'export'), 'location' => array('read'), 'customer' => array('read', 'manage'), 'sales' => array('read', 'create', 'confirm', 'cancel', 'return', 'pay'), 'packaging' => array('read'), 'stock' => array('read')),
		'accountant' => array('creports' => array('read', 'export'), 'customer' => array('read'), 'sales' => array('read', 'pay', 'refund'), 'finance' => array('read', 'expense'), 'location' => array('read'), 'supplier' => array('read'), 'procurement' => array('read'), 'payable' => array('read', 'pay'), 'stock' => array('read')),
		'customer' => array(),
	);
}

function ehms_roles() { return array_keys(ehms_permission_matrix()); }

function ehms_permissions_for($role)
{
	$m = ehms_permission_matrix();
	$p = isset($m[$role]) ? $m[$role] : array();
	if (isset($m[$role]) && $role !== 'customer') { $p['notification'] = array('read'); }     // everyone but customers reads their own notifications
	return $p;
}

function ehms_can_role($role, $resource, $action)
{
	$p = ehms_permissions_for($role);
	return isset($p[$resource]) && in_array($action, $p[$resource], true);
}

/* Throws 403 (and audits the denial) unless the actor's role allows resource/action. */
function ehms_require($actor, $resource, $action, $ip = null)
{
	if (ehms_can_role($actor['role'], $resource, $action)) { return; }
	ehms_audit($actor, 'auth.denied', $resource, null, array('action' => $action), $ip);
	throw new ApiError(403, 'forbidden', 'You do not have permission to do that.');
}

/* Ownership scope for farmers: [sql fragment starting with " and ", params]. Alias of the farmer table is f. */
function ehms_farmer_scope($actor)
{
	list($s, $p) = ehms_farmer_role_scope($actor);
	list($os, $op) = ehms_org_sql($actor, 'f.branch_id');
	return array($s . $os, array_merge($p, $op));
}

function ehms_farmer_role_scope($actor)
{
	switch ($actor['role']) {
		case 'administrator':
		case 'management':
			return array('', array());
		case 'field_officer':
			return array(" and f.id in (select entity_id from assignment where client_id=? and entity_type='farmer')", array((int)$actor['id']));
		case 'beekeeper':
			return array(" and f.id in (select fm.farmerid from apiary a join farm fm on fm.id=a.farmid
				where a.id in (select entity_id from assignment where client_id=? and entity_type='apiary'))", array((int)$actor['id']));
		case 'farmer':
			return array(" and f.id=?", array((int)$actor['farmer_id']));
		default:
			return array(" and 1=0", array());
	}
}
