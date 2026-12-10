<?php
/* Users Management details pages: user, right, role, section, FAQ entry.
   The including page sets $accessKind. Editing stays on each list page's own screens, which keep
   their permission rules; this page summarises the record and links or posts to them. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
require_once(__DIR__ . "/right_phantom.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$kinds = array(
	'user' => array('act' => 'view-user', 'back' => 'All users', 'icon' => 'fa-user', 'sql' => "select * from client where id=?"),
	'right' => array('act' => 'view-rights', 'back' => 'All rights', 'icon' => 'fa-key', 'sql' => "select * from users_rights where id=?"),
	'role' => array('act' => 'view-roles', 'back' => 'All roles', 'icon' => 'fa-briefcase', 'sql' => "select * from users_roles where id=?"),
	'section' => array('act' => 'view-section', 'back' => 'All sections', 'icon' => 'fa-sitemap', 'sql' => "select * from users_sections where id=?"),
	'faq' => array('act' => 'view-faq', 'back' => 'All questions', 'icon' => 'fa-question-circle', 'sql' => "select * from faq where id=?"),
);
$K = $kinds[$accessKind];
if ($accessKind === 'right' && !rights_admin_ok("Rights settings")) { return; }
if ($accessKind === 'role' && !rights_admin_ok("Roles settings")) { return; }

$url = function ($q) { return "home.php?" . encryptGET($q); };
$act = $K['act'];
$list = $url("act=$act");
$rid = (int)@$_REQUEST['id'];
$isDirector = @$_SESSION['roleid'] === 'director';
$rec = hone($K['sql'], array($rid));
/* Staff limited to a section see only that section's users, as on the list. */
if ($rec && $accessKind === 'user' && (string)@$_SESSION['sectionid'] !== '' && (string)$rec['sectionid'] !== (string)$_SESSION['sectionid']) { $rec = null; }
if (!$rec) {
	echo '<section class="fp"><div class="fp-card fp-empty">Record not found. <a href="' . $list . '">Back</a></div></section>';
	return;
}
$self = $url("act=$act&do=view&id=$rid");
if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }
$err = "";

/* Sections and FAQ entries are changed here; their old links changed data on a plain GET. */
$sectionUse = $accessKind === 'section' ? (int)hone("select (select count(*) from client where sectionid=?)+(select count(*) from users_roles where sectionid=?) c", array((string)$rid, (string)$rid))['c'] : 0;
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['op'])) {
	$op = (string)$_POST['op'];
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		$go = $self;
		if ($accessKind === 'section' && $op === 'delete' && !$sectionUse) {
			hq("delete from users_sections where id=?", array($rid));
			rights_audit("users_sections", $rid, "Deleted section " . $rec['section']);
			$go = $list;
		} elseif ($accessKind === 'user' && $op === 'org' && $isDirector) {
			$choice = ehms_org_choice(@$_POST['works_in']);
			$company = ''; $branch = '';
			if ($choice && $choice[0] === 'branch_id') {
				$b = hone("select id,companyid from branch where id=?", array($choice[1]));
				if (!$b) { throw new Exception("Choose a branch from the list"); }
				$company = (string)$b['companyid']; $branch = (string)$b['id'];
			} elseif ($choice) {
				if (!hone("select id from company where id=?", array($choice[1]))) { throw new Exception("Choose a company from the list"); }
				$company = (string)$choice[1];
			}
			hq("update client set companyid=?, branchid=? where id=?", array($company, $branch, $rid));
			rights_audit("client", $rid, "Set company/branch access for " . $rec['names']);
		} elseif ($accessKind === 'faq' && $op === 'toggle') {
			hq("update faq set status=if(status='1','0','1') where id=?", array($rid));
			proc_log("faq", $rid, "Toggled FAQ entry visibility", "FAQ");
		} elseif ($accessKind === 'faq' && $op === 'delete') {
			hq("delete from faq where id=?", array($rid));
			proc_log("faq", $rid, "Removed FAQ entry", "FAQ");
			$go = $list;
		} else {
			throw new Exception("That action is not available");
		}
		echo "<script>document.location.replace(" . json_encode($go) . ");</script>";
		return;
	} catch (Exception $ex) {
		$err = $ex->getMessage();
	}
}

$item = function ($icon, $text) { return '<span><i class="fa ' . $icon . '"></i> ' . hh($text) . '</span>'; };
$link = function ($a, $id, $text) use ($url) {
	$t = '<b>' . hh($text) . '</b>';
	return is_allowed($a) ? '<a class="fp-link" href="' . $url("act=$a&do=view&id=" . (int)$id) . '">' . $t . '</a>' : $t;
};
/* A confirmed POST to one of this record's actions. $to is the list page's own handler, or this page. */
$button = function ($label, $fields, $confirm, $class = '', $disabled = false, $to = '') use ($self) {
	$h = '<form method="post" action="' . ($to !== '' ? $to : $self) . '" onsubmit="return confirm(' . hh(json_encode($confirm)) . ')">';
	foreach ($fields as $k => $v) { $h .= '<input type="hidden" name="' . $k . '" value="' . hh($v) . '">'; }
	return $h . '<button class="btn btn-default' . $class . '" type="submit"' . ($disabled ? ' disabled' : '') . '>' . $label . '</button></form>';
};
$mine = function ($op) { return array('op' => $op, 'token' => $_SESSION['fp_token']); };
/* Users or roles holding a right, and rights held by a user or role, use the same "#act#" markers. */
$rightRows = function ($held) {
	$rows = array();
	foreach (hq("select group_title,title,act from users_rights order by indexed,title") as $r) {
		if (strpos((string)$held, "#" . $r['act'] . "#") !== false) { $rows[] = array(hh($r['group_title']), hh($r['title']), hh($r['act'])); }
	}
	return $rows;
};

$badge = '';
$sub = '';
$avatar = '<i class="fa ' . $K['icon'] . '"></i>';
$info = array();
$links = array();
$stats = array();
$tabs = array();
$body = '';
$manage = array(); /* array(heading, text, button) */
switch ($accessKind) {
case 'user':
	$heading = $rec['names'];
	$parts = preg_split('/\s+/', trim($rec['names']));
	$avatar = hh(mb_strtoupper(mb_substr($parts[0], 0, 1) . (count($parts) > 1 ? mb_substr($parts[1], 0, 1) : '')));
	$isSelf = (string)$rid === (string)@$_SESSION['myid'];
	$state = (string)$rec['status'] === '1' ? 'Active' : ((string)$rec['status'] === '3' ? 'Deactivated' : 'Suspended');
	$badge = '<span class="fp-badge' . ($state === 'Active' ? '' : ' fp-off') . '">' . $state . '</span>';
	$role = hone("select id,role_name from users_roles where id=?", array((int)$rec['role']));
	$section = hone("select section from users_sections where id=?", array((int)$rec['sectionid']));
	$sub = ($role ? $link('view-roles', $role['id'], $role['role_name']) : 'No role assigned') . ' &middot; ' . hh(ucfirst($rec['client_type']));
	$info = array($item('fa-envelope', $rec['email'] ?: 'No email address'), $item('fa-phone', $rec['mobile'] ?: 'No mobile number'),
		$item('fa-sitemap', $section ? $section['section'] : 'All sections'));
	if ($rec['extension'] !== null && $rec['extension'] !== '') { $info[] = $item('fa-tty', 'Extension ' . $rec['extension']); }
	$worksIn = (int)$rec['branchid'] > 0 ? 'b:' . (int)$rec['branchid'] : ((int)$rec['companyid'] > 0 ? 'c:' . (int)$rec['companyid'] : '');
	/* The list is the whole organisation, not just what the person editing may see. */
	$options = array('' => 'All companies and branches');
	foreach (hq(EHMS_BRANCH_SELECT . " order by c.name, b.name") as $b) {
		$options['c:' . $b['company_id']] = $b['company'] . ' (all branches)';
		$options['b:' . $b['id']] = $b['company'] . ' - ' . $b['branch'];
	}
	$info[] = $item('fa-building', isset($options[$worksIn]) ? $options[$worksIn] : 'All companies and branches');
	if ($isDirector) {
		$form = '<form method="post" action="' . $self . '"><input type="hidden" name="op" value="org"><input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '"><select class="form-control" name="works_in">';
		foreach ($options as $k => $v) { $form .= '<option value="' . hh($k) . '"' . ($k === $worksIn ? ' selected' : '') . '>' . hh($v) . '</option>'; }
		$manage[] = array('Company and branch', 'Limits which farmers, farms, apiaries, hives and reports this user sees.', $form . '</select> <button class="btn btn-default" type="submit">Save</button></form>');
	}
	if ($rec['mobile']) { $links[] = array('tel:' . $rec['mobile'], 'fa-phone', 'Call', ''); }
	if ($rec['email']) { $links[] = array('mailto:' . $rec['email'], 'fa-envelope', 'Email', ''); }
	if (!$isSelf) {
		if ($isDirector) { $links[] = array($url("act=view-user&do=rights&id=$rid"), 'fa-key', 'Rights', ''); }
		$links[] = array($url("act=view-user&do=edit&id=$rid"), 'fa-edit', 'Edit user', ' btn-primary');
	}
	if ($isDirector) {
		$rows = $rightRows($rec['rights']);
		$tabs['rights'] = array('Rights', array('Group', 'Right', 'Action'), $rows, $rec['client_type'] === 'director' ? 'Directors can open everything without individual rights.' : 'No rights granted.');
		$stats[] = array('fa-key', count($rows), 'Rights granted');
	}
	$activity = hq("select dated,timed,action,log from proc_log where userid=? order by id desc limit 20", array((string)$rid));
	$rows = array();
	foreach ($activity as $a) { $rows[] = array(hh($a['dated'] . ' ' . $a['timed']), hh($a['action']), hh($a['log'])); }
	$tabs['activity'] = array('Recent activity', array('When', 'Type', 'What'), $rows, 'No recorded activity yet.');
	$stats[] = array('fa-history', $activity ? date('j M Y', strtotime($activity[0]['dated'])) : '-', 'Last recorded activity');
	if (!$isSelf) {
		$to = $url("act=view-user");
		$on = (string)$rec['status'] === '1';
		$manage[] = array(($on ? 'Suspend' : 'Activate') . ' user', $on ? 'Blocks sign-in until activated again.' : 'Allows this person to sign in again.',
			$button($on ? 'Suspend' : 'Activate', array('do' => $on ? 'unpub' : 'pub', 'id' => $rid), ($on ? 'Suspend ' : 'Activate ') . $rec['names'] . '?', '', false, $to));
		$manage[] = array('Deactivate user', 'Removes the person from the active list. Their history stays on file.',
			$button('Deactivate', array('do' => 'del', 'id' => $rid), 'Deactivate ' . $rec['names'] . '?', ' fp-danger', !$on, $to));
	}
	break;
case 'right':
	$heading = $rec['title'];
	$phantom = right_is_phantom($rec['act']);
	$badge = $phantom ? '<span class="fp-badge fp-off">Phantom</span>' : '<span class="fp-badge">In use</span>';
	$sub = hh($rec['group_title']);
	$info = array($item('fa-bolt', 'Action: ' . $rec['act']), $item('fa-code', 'Value: ' . $rec['value']), $item('fa-sort', 'Order: ' . $rec['indexed']));
	if ($phantom) { $info[] = $item('fa-exclamation-triangle', 'No menu or page leads to this action, so granting it changes nothing.'); }
	$links[] = array($url("act=view-rights&do=edit&id=$rid"), 'fa-edit', 'Edit right', ' btn-primary');
	$like = '%#' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), $rec['act']) . '#%';
	$roles = array();
	foreach (hq("select id,role_name from users_roles where rights like ? order by role_name", array($like)) as $r) { $roles[] = array($link('view-roles', $r['id'], $r['role_name'])); }
	$users = array();
	foreach (hq("select id,names,email from client where rights like ? order by names", array($like)) as $u) { $users[] = array($link('view-user', $u['id'], $u['names']), hh($u['email'])); }
	$tabs = array('roles' => array('Roles with this right', array('Role'), $roles, 'No role grants this right.'),
		'users' => array('Users with this right', array('Name', 'Email'), $users, 'No user holds this right.'));
	$stats = array(array('fa-briefcase', count($roles), 'Roles'), array('fa-users', count($users), 'Users'));
	$manage[] = array('Delete right', 'Removes it from the list of rights that can be granted.',
		$button('Delete', array('do' => 'del', 'id' => $rid), 'Delete the right "' . $rec['title'] . '"?', ' fp-danger', false, $url("act=view-rights")));
	break;
case 'role':
	$heading = $rec['role_name'];
	$section = hone("select section from users_sections where id=?", array((int)$rec['sectionid']));
	$sub = 'Role code: ' . hh($rec['role']);
	$info = array($item('fa-sitemap', $section ? $section['section'] : 'No section'));
	$locked = (string)$rec['role'] === '1';
	if (!$locked) { $links[] = array($url("act=view-roles&do=edit&id=$rid"), 'fa-edit', 'Edit role and rights', ' btn-primary'); }
	$rows = $rightRows($rec['rights']);
	$users = array();
	foreach (hq("select id,names,email from client where role=? order by names", array((string)$rid)) as $u) { $users[] = array($link('view-user', $u['id'], $u['names']), hh($u['email'])); }
	$tabs = array('rights' => array('Rights', array('Group', 'Right', 'Action'), $rows, 'This role grants nothing yet.'),
		'users' => array('Users', array('Name', 'Email'), $users, 'Nobody has this role.'));
	$stats = array(array('fa-key', count($rows), 'Rights'), array('fa-users', count($users), 'Users'));
	if (!$locked) {
		$manage[] = array('Delete role', $users ? 'Not possible while users have this role. Move them first.' : 'Permanently removes this role.',
			$button('Delete', array('do' => 'del', 'id' => $rid), 'Delete the role "' . $rec['role_name'] . '"?', ' fp-danger', (bool)$users, $url("act=view-roles")));
	}
	break;
case 'section':
	$heading = $rec['section'];
	$sub = 'Section';
	$info = array($item('fa-building', 'Department: ' . ($rec['department'] ?: '-')), $item('fa-sitemap', 'Directorate: ' . ($rec['directorate'] ?: '-')));
	$links[] = array($url("act=view-section&do=edit&id=$rid"), 'fa-edit', 'Edit section', ' btn-primary');
	$users = array();
	foreach (hq("select id,names,email from client where sectionid=? order by names", array((string)$rid)) as $u) { $users[] = array($link('view-user', $u['id'], $u['names']), hh($u['email'])); }
	$roles = array();
	foreach (hq("select id,role_name from users_roles where sectionid=? order by role_name", array((string)$rid)) as $r) { $roles[] = array($link('view-roles', $r['id'], $r['role_name'])); }
	$tabs = array('users' => array('Staff', array('Name', 'Email'), $users, 'Nobody is in this section.'), 'roles' => array('Roles', array('Role'), $roles, 'No roles belong to this section.'));
	$stats = array(array('fa-users', count($users), 'Staff'), array('fa-briefcase', count($roles), 'Roles'));
	$manage[] = array('Delete section', $sectionUse ? 'Not possible while staff or roles belong to it.' : 'Permanently removes this section.',
		$button('Delete', $mine('delete'), 'Delete this section?', ' fp-danger', (bool)$sectionUse));
	break;
default:
	$heading = $rec['question'];
	$live = (string)$rec['status'] === '1';
	$badge = '<span class="fp-badge' . ($live ? '' : ' fp-off') . '">' . ($live ? 'Shown' : 'Hidden') . '</span>';
	$sub = hh(($rec['audience'] === 'staff' ? 'Staff' : 'Farmers') . ' · ' . $rec['category']);
	$info = array($item('fa-sort', 'Order: ' . (int)$rec['sort_order']), $item('fa-calendar', 'Added ' . $rec['dated']));
	$links[] = array($url("act=view-faq&do=edit&id=$rid"), 'fa-edit', 'Edit', ' btn-primary');
	$body = '<div class="fp-card fp-panel"><h3>Answer</h3><p class="fp-text">' . nl2br(hh($rec['answer'])) . '</p></div>';
	$manage[] = array(($live ? 'Hide' : 'Show') . ' question', $live ? 'Takes it out of the app without deleting it.' : 'Makes it visible in the app again.',
		$button($live ? 'Hide' : 'Show', $mine('toggle'), ($live ? 'Hide' : 'Show') . ' this question?'));
	$manage[] = array('Delete question', 'Permanently removes it.', $button('Delete', $mine('delete'), 'Delete this question?', ' fp-danger'));
}
?>
<section class="fp">
	<a class="fp-back" href="<?php echo $list; ?>"><i class="fa fa-arrow-left"></i> <?php echo $K['back']; ?></a>
<?php if ($err !== "") { ?><div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> <?php echo hh($err); ?></div><?php } ?>

	<div class="fp-card fp-hero">
		<div class="fp-cover"></div>
		<div class="fp-id">
			<span class="fp-avatar"><?php echo $avatar; ?></span>
			<div class="fp-name">
				<h1><?php echo hh($heading) . ' ' . $badge; ?></h1>
				<p><?php echo $sub; ?></p>
			</div>
			<div class="fp-actions">
<?php foreach ($links as $l) { ?>
				<a class="btn<?php echo $l[3] ?: ' btn-default'; ?>" href="<?php echo hh($l[0]); ?>"><i class="fa <?php echo $l[1]; ?>"></i> <?php echo $l[2]; ?></a>
<?php } ?>
			</div>
		</div>
		<div class="fp-contact"><?php echo implode('', $info); ?></div>
	</div>

<?php if ($stats) { ?>
	<div class="fp-stats">
<?php foreach ($stats as $s) { ?>
		<div class="fp-card"><i class="fa <?php echo $s[0]; ?>"></i><b><?php echo hh($s[1]); ?></b><span><?php echo $s[2]; ?></span></div>
<?php } ?>
	</div>
<?php } ?>

	<?php echo $body; ?>

<?php if ($tabs) { ?>
	<div class="fp-card">
		<div class="fp-tabs" role="tablist">
<?php $first = true; foreach ($tabs as $k => $t) { ?>
			<button type="button" role="tab" data-fp-tab="<?php echo $k; ?>"<?php echo $first ? ' class="on"' : ''; ?>><?php echo $t[0]; ?> <em><?php echo count($t[2]); ?></em></button>
<?php $first = false; } ?>
		</div>
<?php $first = true; foreach ($tabs as $k => $t) { ?>
		<div class="fp-tab" id="fp-tab-<?php echo $k; ?>"<?php echo $first ? '' : ' hidden'; ?>>
<?php if (!$t[2]) { ?>
			<div class="fp-empty"><?php echo $t[3]; ?></div>
<?php } else { ?>
			<div class="fp-scroll"><table class="fp-table"><thead><tr><?php foreach ($t[1] as $h) { echo "<th>$h</th>"; } ?></tr></thead><tbody>
<?php foreach ($t[2] as $r) { echo '<tr><td>' . implode('</td><td>', $r) . '</td></tr>'; } ?>
			</tbody></table></div>
<?php } ?>
		</div>
<?php $first = false; } ?>
	</div>
<?php } ?>

<?php if ($manage) { ?>
	<div class="fp-card fp-manage">
<?php foreach ($manage as $m) { ?>
		<div><h3><?php echo $m[0]; ?></h3><p><?php echo $m[1]; ?></p></div>
		<?php echo $m[2]; ?>
<?php } ?>
	</div>
<?php } ?>
</section>
