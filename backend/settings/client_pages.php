<?php
/* App Users: list and details page shared by Field officers, Directors and Staff.
   The including page sets $clientList to the route name. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$lists = array(
	'view-client-tourist' => array('title' => 'Field officers', 'one' => 'field officer', 'where' => "ehms_role='field_officer'", 'add' => null),
	'view-client-director' => array('title' => 'Directors', 'one' => 'director', 'where' => "client_type='director'", 'add' => null),
	'view-client-staff' => array('title' => 'Staff', 'one' => 'staff member', 'where' => "client_type in ('staff','host')", 'add' => array('add-client&t=s', 'Add staff')),
);
$L = $lists[$clientList];
$list = "home.php?" . encryptGET("act=$clientList");
$rid = (int)@$_REQUEST['id'];
$roleName = function ($r) { return $r ? ucfirst(str_replace('_', ' ', $r)) : 'No app role'; };

if ((string)@$_REQUEST['do'] !== 'view') {
	$params = array();
	$where = $L['where'];
	$q = trim((string)@$search_str);
	if ($q !== '') { $where .= " and (names like ? or mobile like ?)"; $params = array("%$q%", "%$q%"); }
	$rows = hq("select id,names,mobile,email,ehms_role,status from client where $where order by names", $params);
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head"><?php echo hh($L['title']); ?></h2>
	<div class="gallery-grids"><div>
<?php if ($L['add']) { ?>
	<button class="btn btn-primary" type="button" onclick="document.location='home.php?act=<?php echo $L['add'][0]; ?>'"><?php echo $L['add'][1]; ?></button>
<?php } ?>
	<table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
		<thead><tr><th>#</th><th>Names</th><th>Mobile</th><th>Email</th><th>App role</th><th>Status</th><th>Action</th></tr></thead>
		<tbody>
<?php foreach ($rows as $i => $r) { $open = "home.php?" . encryptGET("act=$clientList&do=view&id=" . (int)$r['id']); ?>
			<tr class="um-open" data-href="<?php echo $open; ?>">
				<td><?php echo $i + 1; ?></td>
				<td><a href="<?php echo $open; ?>"><b><?php echo hh($r['names']); ?></b></a></td>
				<td><?php echo hh($r['mobile']); ?></td>
				<td><?php echo hh($r['email']); ?></td>
				<td><?php echo hh($roleName($r['ehms_role'])); ?></td>
				<td><span class="um-chip<?php echo $r['status'] === '1' ? '' : ' um-bad'; ?>"><?php echo $r['status'] === '1' ? 'Enabled' : 'Disabled'; ?></span></td>
				<td><a href="<?php echo $open; ?>"><i class="fa fa-eye"></i> View</a></td>
			</tr>
<?php } ?>
		</tbody>
	</table>
	</div></div>
</div>
</section>
<?php
	return;
}

/* ---------------------------------------------------------------- details */
$rec = hone("select * from client where id=? and {$L['where']}", array($rid));
if (!$rec) {
	echo '<section class="fp"><div class="fp-card fp-empty">Account not found. <a href="' . $list . '">Back</a></div></section>';
	return;
}
$self = "home.php?" . encryptGET("act=$clientList&do=view&id=$rid");
if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }

$isDirector = @$_SESSION['roleid'] === 'director';
$isSelf = (int)@$_SESSION['myid'] === $rid;
/* Only a director may change a director's account. */
$canManage = $isDirector || $rec['client_type'] !== 'director';
$assignable = array(
	'farmer' => array('label' => 'farmer', 'on' => $rec['ehms_role'] === 'field_officer',
		'all' => "select id, name label from farmer", 'mine' => "select id, name label from farmer where id in (select entity_id from assignment where client_id=? and entity_type='farmer')", 'act' => 'view-farmer'),
	'apiary' => array('label' => 'apiary', 'on' => $rec['ehms_role'] === 'beekeeper',
		'all' => "select id, concat(name,' (',no,')') label from apiary", 'mine' => "select id, concat(name,' (',no,')') label from apiary where id in (select entity_id from assignment where client_id=? and entity_type='apiary')", 'act' => 'view-apiary'),
);
$used = (int)hone("select (select count(*) from assignment where client_id=?)+(select count(*) from audit_log where actor_client_id=?) c", array($rid, $rid))['c'];
$err = "";
$op = "";
$password = "";

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	$op = (string)@$_POST['op'];
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		if (!$canManage) { throw new Exception("Only a director can change this account"); }
		$actor = array('id' => (int)@$_SESSION['myid'], 'role' => (string)@$_SESSION['roleid']);
		$log = function ($action, $detail = array()) use ($actor, $rid) {
			ehms_audit($actor, $action, 'client', null, array('client_id' => $rid) + $detail, @$_SERVER['REMOTE_ADDR']);
		};
		$go = $self;
		if ($op === 'edit') {
			$names = trim((string)@$_POST['names']);
			$email = trim((string)@$_POST['email']);
			$mobile = trim((string)@$_POST['mobile']);
			if (mb_strlen($names) < 2) { throw new Exception("Name is required"); }
			if (!filter_var($email, FILTER_VALIDATE_EMAIL)) { throw new Exception("Enter a valid email address"); }
			if ($mobile === '') { throw new Exception("Mobile is required"); }
			if (hone("select id from client where (email=? or mobile=?) and id<>?", array($email, $mobile, $rid))) { throw new Exception("Another account already uses that email or mobile"); }
			hq("update client set names=?, email=?, mobile=? where id=?", array($names, $email, $mobile, $rid));
			$log('client.update');
			$done = "Account details saved";
		} elseif ($op === 'status' && !$isSelf) {
			$status = $rec['status'] === '1' ? '0' : '1';
			hq("update client set status=? where id=?", array($status, $rid));
			$log($status === '1' ? 'client.enable' : 'client.disable');
			$done = $status === '1' ? "Account enabled" : "Account disabled";
		} elseif ($op === 'device') {
			hq("update client set deviceid='' where id=?", array($rid));
			$log('client.disconnect_device');
			$done = "Device disconnected";
		} elseif ($op === 'password' && $isDirector) {
			$password = reset_client_password($rid);
			if ($password === "") { throw new Exception("The password could not be reset"); }
			$log('client.reset_password');
		} elseif (($op === 'assign' || $op === 'unassign') && $isDirector) {
			$type = (string)@$_POST['type'];
			$target = (int)@$_POST['target'];
			if (!isset($assignable[$type]) || !$assignable[$type]['on']) { throw new Exception("That action is not available"); }
			if ($op === 'assign') {
				if (!hone("select id from `$type` where id=?", array($target))) { throw new Exception("Choose a " . $assignable[$type]['label']); }
				if (!hone("select id from assignment where client_id=? and entity_type=? and entity_id=?", array($rid, $type, $target))) {
					hq("insert into assignment (client_id,entity_type,entity_id) values (?,?,?)", array($rid, $type, $target));
				}
			} else {
				hq("delete from assignment where client_id=? and entity_type=? and entity_id=?", array($rid, $type, $target));
			}
			$log("client.$op", array('type' => $type, 'target' => $target));
			$done = $op === 'assign' ? ucfirst($type) . " assigned" : ucfirst($type) . " removed";
		} elseif ($op === 'delete' && !$isSelf && !$used) {
			hq("delete from client where id=?", array($rid));
			$log('client.delete');
			$done = "Account deleted";
			$go = $list;
		} else {
			throw new Exception("That action is not available");
		}
		/* A new password is shown once, on this response only. */
		if ($password === "") {
			$_SESSION['fp_flash'] = $done;
			echo "<script>document.location.replace(" . json_encode($go) . ");</script>";
			return;
		}
	} catch (Exception $ex) {
		$err = $ex->getMessage();
	}
}
$flash = (string)@$_SESSION['fp_flash'];
unset($_SESSION['fp_flash']);

$active = $rec['status'] === '1';
$parts = preg_split('/\s+/', trim($rec['names']));
$initials = mb_strtoupper(mb_substr($parts[0], 0, 1) . (count($parts) > 1 ? mb_substr($parts[1], 0, 1) : ''));
$token = '<input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '">';
$val = function ($k) use ($op, $rec) { return hh($op === 'edit' ? @$_POST[$k] : $rec[$k]); };

$tabs = array();
foreach ($assignable as $type => $a) {
	if (!$a['on']) { continue; }
	$mine = hq($a['mine'], array($rid));
	$tabs[$type] = array('title' => $type === 'farmer' ? 'Assigned farmers' : 'Assigned apiaries', 'rows' => $mine,
		'free' => array_udiff(hq($a['all'] . " order by label"), $mine, function ($x, $y) { return $x['id'] <=> $y['id']; })) + $a;
}
$activity = hq("select occurred_at, action, entity_type from audit_log where actor_client_id=? order by id desc limit 20", array($rid));
$companies = hq("select name from company where clientid=? order by name", array($rid));
$farmer = $rec['farmer_id'] ? hone("select id,name from farmer where id=?", array((int)$rec['farmer_id'])) : null;

/* [label, heading, text, button, op, disabled reason] */
$manage = array();
if ($canManage) {
	$manage[] = array($active ? 'Disable' : 'Enable', 'account', $active ? 'Blocks sign-in. History is kept.' : 'Allows this person to sign in again.', 'status', $isSelf ? 'You cannot disable your own account.' : '');
	if ($isDirector) { $manage[] = array('Reset', 'password', 'Creates a temporary password, shows it once and sends it to the user.', 'password', ''); }
	$manage[] = array('Disconnect', 'device', 'Unlinks the phone registered to this account.', 'device', (string)$rec['deviceid'] === '' ? 'No device is linked.' : '');
	$manage[] = array('Delete', 'account', 'Permanently removes this account.', 'delete', $isSelf ? 'You cannot delete your own account.' : ($used ? 'Not possible once it has assignments or activity. Disable it instead.' : ''));
}
?>
<section class="fp">
	<a class="fp-back" href="<?php echo $list; ?>"><i class="fa fa-arrow-left"></i> All <?php echo hh(strtolower($L['title'])); ?></a>
<?php if ($flash !== "") { ?><div class="fp-note"><i class="fa fa-check-circle"></i> <?php echo hh($flash); ?></div><?php } ?>
<?php if ($password !== "") { ?><div class="fp-note"><i class="fa fa-key"></i> Temporary password: <b><?php echo hh($password); ?></b> &middot; copy it now, it is not shown again.</div><?php } ?>
<?php if ($err !== "") { ?><div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> <?php echo hh($err); ?></div><?php } ?>

	<div class="fp-card fp-hero">
		<div class="fp-cover"></div>
		<div class="fp-id">
			<span class="fp-avatar"><?php echo hh($initials); ?></span>
			<div class="fp-name">
				<h1><?php echo hh($rec['names']); ?> <span class="fp-badge<?php echo $active ? '' : ' fp-off'; ?>"><?php echo $active ? 'Enabled' : 'Disabled'; ?></span></h1>
				<p><?php echo hh($roleName($rec['ehms_role'])); ?> &middot; Account type: <?php echo hh($rec['client_type']); ?><?php if ($rec['date_created']) { echo ' &middot; Created ' . hh($rec['date_created']); } ?></p>
			</div>
			<div class="fp-actions">
<?php if ($rec['mobile']) { ?>
				<a class="btn btn-default" href="tel:<?php echo hh($rec['mobile']); ?>"><i class="fa fa-phone"></i> Call</a>
				<a class="btn btn-default" href="sms:<?php echo hh($rec['mobile']); ?>"><i class="fa fa-comment"></i> SMS</a>
<?php } if ($rec['email']) { ?>
				<a class="btn btn-default" href="mailto:<?php echo hh($rec['email']); ?>"><i class="fa fa-envelope"></i> Email</a>
<?php } if ($canManage) { ?>
				<button type="button" class="btn btn-primary" data-fp-open="fp-edit"><i class="fa fa-edit"></i> Edit details</button>
<?php } ?>
			</div>
		</div>
		<div class="fp-contact">
			<span><i class="fa fa-phone"></i> <?php echo hh($rec['mobile'] ?: 'No mobile number'); ?></span>
			<span><i class="fa fa-envelope"></i> <?php echo hh($rec['email'] ?: 'No email address'); ?></span>
			<span><i class="fa fa-mobile"></i> <?php echo (string)$rec['deviceid'] === '' ? 'No device linked' : 'Device linked'; ?></span>
<?php if ($farmer) { ?><span><i class="fa fa-user"></i> Farmer record: <a href="home.php?<?php echo encryptGET("act=view-farmer&do=view&id=" . (int)$farmer['id']); ?>"><?php echo hh($farmer['name']); ?></a></span><?php } ?>
		</div>
	</div>

<?php if ($canManage) { ?>
	<form method="post" action="" class="fp-card fp-panel" id="fp-edit"<?php echo $op === 'edit' && $err !== "" ? '' : ' hidden'; ?>>
		<?php echo $token; ?><input type="hidden" name="op" value="edit">
		<h3>Edit details</h3>
		<div class="fp-fields">
			<label>Names *<input class="form-control" name="names" required value="<?php echo $val('names'); ?>"></label>
			<label>Mobile *<input class="form-control" name="mobile" required value="<?php echo $val('mobile'); ?>"></label>
			<label>Email *<input class="form-control" type="email" name="email" required value="<?php echo $val('email'); ?>"></label>
		</div>
		<button class="btn btn-primary" type="submit">Save changes</button>
		<button class="btn btn-default" type="button" data-fp-close>Cancel</button>
	</form>
<?php } ?>

	<div class="fp-stats">
<?php foreach ($tabs as $type => $t) { ?>
		<div class="fp-card"><i class="fa <?php echo $type === 'farmer' ? 'fa-users' : 'fa-map-marker'; ?>"></i><b><?php echo count($t['rows']); ?></b><span><?php echo $t['title']; ?></span></div>
<?php } ?>
		<div class="fp-card"><i class="fa fa-history"></i><b><?php echo $activity ? hh(date('j M Y', strtotime($activity[0]['occurred_at'] . ' UTC'))) : '-'; ?></b><span>Last recorded activity</span></div>
<?php if ($companies) { ?>
		<div class="fp-card"><i class="fa fa-building"></i><b><?php echo count($companies); ?></b><span><?php echo hh(implode(', ', array_column($companies, 'name'))); ?></span></div>
<?php } ?>
	</div>

	<div class="fp-card">
		<div class="fp-tabs" role="tablist">
<?php $first = true; foreach ($tabs as $type => $t) { ?>
			<button type="button" role="tab" data-fp-tab="<?php echo $type; ?>"<?php echo $first ? ' class="on"' : ''; ?>><?php echo $t['title']; ?> <em><?php echo count($t['rows']); ?></em></button>
<?php $first = false; } ?>
			<button type="button" role="tab" data-fp-tab="activity"<?php echo $first ? ' class="on"' : ''; ?>>Recent activity <em><?php echo count($activity); ?></em></button>
		</div>
<?php $first = true; foreach ($tabs as $type => $t) { ?>
		<div class="fp-tab" id="fp-tab-<?php echo $type; ?>"<?php echo $first ? '' : ' hidden'; ?>>
<?php if ($isDirector && $t['free']) { ?>
			<form method="post" action="" class="fp-assign">
				<?php echo $token; ?><input type="hidden" name="op" value="assign"><input type="hidden" name="type" value="<?php echo $type; ?>">
				<select name="target" class="form-control" required aria-label="Choose a <?php echo $t['label']; ?>"><option value="">Choose a <?php echo $t['label']; ?></option>
<?php foreach ($t['free'] as $o) { echo '<option value="' . (int)$o['id'] . '">' . hh($o['label']) . '</option>'; } ?>
				</select>
				<button class="btn btn-primary" type="submit"><i class="fa fa-plus"></i> Assign</button>
			</form>
<?php } if (!$t['rows']) { ?>
			<div class="fp-empty">Nothing assigned yet.</div>
<?php } else { ?>
			<div class="fp-scroll"><table class="fp-table"><tbody>
<?php foreach ($t['rows'] as $r) { ?>
				<tr>
					<td><?php if (is_allowed($t['act'])) { ?><a class="fp-link" href="home.php?<?php echo encryptGET("act={$t['act']}&do=view&id=" . (int)$r['id']); ?>"><?php echo hh($r['label']); ?></a><?php } else { echo hh($r['label']); } ?></td>
					<td class="fp-end"><?php if ($isDirector) { ?>
						<form method="post" action="" onsubmit="return confirm('Remove this assignment?')">
							<?php echo $token; ?><input type="hidden" name="op" value="unassign"><input type="hidden" name="type" value="<?php echo $type; ?>"><input type="hidden" name="target" value="<?php echo (int)$r['id']; ?>">
							<button class="btn btn-default fp-danger" type="submit">Remove</button>
						</form>
					<?php } ?></td>
				</tr>
<?php } ?>
			</tbody></table></div>
<?php } ?>
		</div>
<?php $first = false; } ?>
		<div class="fp-tab" id="fp-tab-activity"<?php echo $first ? '' : ' hidden'; ?>>
<?php if (!$activity) { ?>
			<div class="fp-empty">No recorded activity yet.</div>
<?php } else { ?>
			<div class="fp-scroll"><table class="fp-table"><thead><tr><th>When</th><th>Action</th><th>Record</th></tr></thead><tbody>
<?php foreach ($activity as $a) { ?>
				<tr><td><?php echo hh(date('j M Y H:i', strtotime($a['occurred_at'] . ' UTC'))); ?></td><td><?php echo hh($a['action']); ?></td><td><?php echo hh($a['entity_type'] ?: '-'); ?></td></tr>
<?php } ?>
			</tbody></table></div>
<?php } ?>
		</div>
	</div>

<?php if ($manage) { ?>
	<div class="fp-card fp-manage">
<?php foreach ($manage as $m) { list($verb, $thing, $text, $action, $why) = $m; ?>
		<div>
			<h3><?php echo "$verb $thing"; ?></h3>
			<p><?php echo hh($why !== '' ? $why : $text); ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm(<?php echo hh(json_encode("$verb $thing for {$rec['names']}?")); ?>)">
			<?php echo $token; ?><input type="hidden" name="op" value="<?php echo $action; ?>">
			<button class="btn btn-default<?php echo $action === 'delete' ? ' fp-danger' : ''; ?>" type="submit"<?php echo $why !== '' ? ' disabled' : ''; ?>><?php echo $verb; ?></button>
		</form>
<?php } ?>
	</div>
<?php } ?>
</section>
