<?php
/* Settings: details pages for a company, a contact and a lifecycle stage, plus the company and contact lists.
   The including page sets $settingList to the route name. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$url = function ($q) { return "home.php?" . encryptGET($q); };
$list = $url("act=$settingList");
$owner = (int)@$_SESSION['ownerid'];
$isDirector = @$_SESSION['roleid'] === 'director';
$rid = (int)@$_REQUEST['id'];
$functions = json_decode((string)@hone("select value from settings where settings='contact_function'")['value'], true) ?: array('contact_us');
$label = function ($s) { return ucfirst(str_replace('_', ' ', (string)$s)); };

/* ---------------------------------------------------------------- lists */
if ((string)@$_REQUEST['do'] !== 'view') {
	$q = trim((string)@$search_str);
	if ($settingList === 'view-company') {
		$title = 'Company';
		$add = array($url('act=add-company'), 'Add Company');
		$heads = array('Company', 'Branches');
		$params = array($owner);
		$where = "c.clientid=?";
		if ($q !== '') { $where .= " and c.name like ?"; $params[] = "%$q%"; }
		$rows = array();
		foreach (hq("select c.id, c.name, (select count(*) from branch b where b.companyid=c.id) n from company c where $where order by c.name", $params) as $r) {
			$rows[] = array($r['id'], array($r['name'], $r['n']));
		}
	} else {
		$title = 'Contacts';
		$add = array($url('act=add-contacts'), 'Add Contacts');
		$heads = array('Name', 'Contact', 'Shown for');
		$params = array();
		$where = "1=1";
		if ($q !== '') { $where = "(name like ? or contacts like ?)"; $params = array("%$q%", "%$q%"); }
		$rows = array();
		foreach (hq("select * from contact_us where $where order by name", $params) as $r) { $rows[] = array($r['id'], array($r['name'], $r['contacts'], $label($r['function']))); }
	}
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head"><?php echo $title; ?></h2>
	<div class="gallery-grids"><div>
	<button class="btn btn-primary" type="button" onclick="document.location='<?php echo $add[0]; ?>'"><?php echo $add[1]; ?></button>
	<table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
		<thead><tr><th>#</th><?php foreach ($heads as $h) { echo "<th>$h</th>"; } ?><th>Action</th></tr></thead>
		<tbody>
<?php foreach ($rows as $i => $r) { $open = $url("act=$settingList&do=view&id=" . (int)$r[0]); ?>
			<tr class="um-open" data-href="<?php echo $open; ?>">
				<td><?php echo $i + 1; ?></td>
<?php foreach ($r[1] as $c => $v) { echo '<td>' . ($c === 0 ? '<a href="' . $open . '"><b>' . hh($v) . '</b></a>' : hh($v)) . '</td>'; } ?>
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
if ($settingList === 'view-company') {
	$rec = hone("select * from company where id=? and clientid=?", array($rid, $owner));
} elseif ($settingList === 'view-contacts') {
	$rec = hone("select * from contact_us where id=?", array($rid));
} else {
	$rec = hone("select * from lifecycle_stage where stage_no=?", array($rid));
}
if (!$rec) {
	echo '<section class="fp"><div class="fp-card fp-empty">Record not found. <a href="' . $list . '">Back</a></div></section>';
	return;
}
$self = $url("act=$settingList&do=view&id=$rid");
if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }
$canEdit = $settingList !== 'view-contacts' || $isDirector || (int)$rec['clientid'] === $owner;
$branches = $settingList === 'view-company' ? hq("select * from branch where companyid=? order by name", array($rid)) : array();
$canDelete = $settingList === 'view-contacts' ? $canEdit : ($settingList === 'view-company' && !$branches);
$err = "";
$op = "";

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	$op = (string)@$_POST['op'];
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		$go = $self;
		if ($op === 'edit' && $canEdit) {
			if ($settingList === 'view-company') {
				$name = trim((string)@$_POST['name']);
				if ($name === '') { throw new Exception("Name is required"); }
				hq("update company set name=? where id=?", array($name, $rid));
			} elseif ($settingList === 'view-contacts') {
				$name = trim((string)@$_POST['name']);
				$value = str_replace(' ', '', (string)@$_POST['contacts']);
				$function = (string)@$_POST['function'];
				if ($name === '' || $value === '') { throw new Exception("Name and contact are required"); }
				if (!in_array($function, $functions, true)) { throw new Exception("Choose what the contact is shown for"); }
				$company = '';
				$branch = (int)@$_POST['branchid'];
				if ($branch) {
					$b = hone("select companyid from branch where id=? and clientid=?", array($branch, $owner));
					if (!$b) { throw new Exception("Choose a branch from the list"); }
					$company = $b['companyid'];
				} elseif ((int)@$_POST['companyid']) {
					if (!hone("select id from company where id=? and clientid=?", array((int)$_POST['companyid'], $owner))) { throw new Exception("Choose a company from the list"); }
					$company = (string)(int)$_POST['companyid'];
				}
				hq("update contact_us set name=?, contacts=?, function=?, companyid=?, branchid=? where id=?", array($name, $value, $function, $company, $branch ? (string)$branch : '', $rid));
			} else {
				honey_stage_save($rid, @$_POST['d1'], $rid === 7 ? @$_POST['d2'] : $rec['duration_days_alt']);
			}
			$done = "Changes saved";
		} elseif ($settingList === 'view-company' && ($op === 'branch-add' || $op === 'branch-edit')) {
			$bid = (int)@$_POST['bid'];
			$bname = trim((string)@$_POST['bname']);
			$county = trim((string)@$_POST['county']);
			$area = trim((string)@$_POST['area']);
			if ($bname === '') { throw new Exception("Branch name is required"); }
			if (hone("select id from branch where companyid=? and name=? and id<>?", array((string)$rid, $bname, $op === 'branch-edit' ? $bid : 0))) {
				throw new Exception("This company already has a branch with that name");
			}
			if ($op === 'branch-add') {
				hq("insert into branch (companyid,county,area,latlng,name,theme_color,status,clientid,iconindex,starttime,endtime) values (?,?,?,'',?,'','1',?,'','','')",
					array((string)$rid, $county, $area, $bname, (string)$owner));
				$done = "Branch added";
			} else {
				if (!hone("select id from branch where id=? and companyid=?", array($bid, (string)$rid))) { throw new Exception("Branch not found"); }
				hq("update branch set name=?, county=?, area=? where id=? and companyid=?", array($bname, $county, $area, $bid, (string)$rid));
				$done = "Branch saved";
			}
		} elseif ($settingList === 'view-company' && $op === 'branch-delete') {
			$bid = (int)@$_POST['bid'];
			if (!hone("select id from branch where id=? and companyid=?", array($bid, (string)$rid))) { throw new Exception("Branch not found"); }
			if (hone("select id from contact_us where branchid=? limit 1", array((string)$bid))) { throw new Exception("This branch still has contacts. Move or delete them first."); }
			if (hone("select id from farmer where branch_id=? limit 1", array($bid))) { throw new Exception("This branch still manages farmers. Transfer them first."); }
			if (hone("select id from client where branchid=? limit 1", array((string)$bid))) { throw new Exception("Users are still assigned to this branch. Reassign them first."); }
			hq("delete from branch where id=? and companyid=?", array($bid, (string)$rid));
			$done = "Branch deleted";
		} elseif ($settingList === 'view-company' && $op === 'transfer') {
			$source = (string)@$_POST['source'];
			if ($source === 'unassigned') { $from = array('unassigned' => 1); }
			elseif (hone("select id from branch where id=? and companyid=?", array((int)$source, (string)$rid))) { $from = array('branch_id' => (int)$source); }
			else { throw new Exception("Choose whose farmers to move"); }
			$n = ehms_transfer_farmers(ehms_web_actor(), $from, @$_POST['to'], @$_SERVER['REMOTE_ADDR']);
			$done = "$n farmer(s) transferred, with their farms, apiaries and hives";
		} elseif ($op === 'delete' && $canDelete) {
			hq($settingList === 'view-company' ? "delete from company where id=?" : "delete from contact_us where id=?", array($rid));
			$done = "Deleted";
			$go = $list;
		} else {
			throw new Exception("That action is not available");
		}
		$_SESSION['fp_flash'] = $done;
		echo "<script>document.location.replace(" . json_encode($go) . ");</script>";
		return;
	} catch (Exception $ex) {
		$err = $ex->getMessage();
	}
}
$flash = (string)@$_SESSION['fp_flash'];
unset($_SESSION['fp_flash']);

$token = '<input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '">';
$val = function ($k) use ($op, $rec) { return hh($op === 'edit' && isset($_POST[$k]) ? $_POST[$k] : $rec[$k]); };
$input = function ($text, $name, $value, $type = 'text') {
	return '<label>' . $text . ' *<input class="form-control" type="' . $type . '"' . ($type === 'number' ? ' min="1"' : '') . ' name="' . $name . '" required value="' . $value . '"></label>';
};
$select = function ($text, $name, $options, $current) {
	$h = '<label>' . $text . '<select class="form-control" name="' . $name . '">';
	foreach ($options as $k => $v) { $h .= '<option value="' . hh($k) . '"' . ((string)$k === (string)$current ? ' selected' : '') . '>' . hh($v) . '</option>'; }
	return $h . '</select></label>';
};
$name = function ($act, $id, $text) use ($url) {
	$t = '<b>' . hh($text) . '</b>';
	return is_allowed($act) ? '<a class="fp-link" href="' . $url("act=$act&do=view&id=" . (int)$id) . '">' . $t . '</a>' : $t;
};

$info = array();
$links = array();
$stats = array();
$tabs = array();
$fields = '';
if ($settingList === 'view-company') {
	$back = 'All companies';
	$icon = 'fa-building';
	$heading = $rec['name'];
	$sub = 'Company';
	$noun = 'company';
	$branchForm = function ($op, $button, $b) use ($token) {
		$h = '<form method="post" action="">' . $token . '<input type="hidden" name="op" value="' . $op . '"><input type="hidden" name="bid" value="' . (int)@$b['id'] . '">';
		foreach (array('bname' => array('Branch name', 'name'), 'county' => array('County', 'county'), 'area' => array('Area', 'area')) as $field => $f) {
			$h .= '<input class="form-control" name="' . $field . '" placeholder="' . $f[0] . '" aria-label="' . $f[0] . '"' . ($field === 'bname' ? ' required' : '') . ' value="' . hh(@$b[$f[1]]) . '" style="margin-bottom:6px">';
		}
		return $h . '<button class="btn btn-primary btn-sm" type="submit">' . $button . '</button></form>';
	};
	$rows = array();
	foreach ($branches as $b) {
		$rows[] = array('<b>' . hh($b['name']) . '</b>', hh($b['county'] ?: '-'), hh($b['area'] ?: '-'),
			'<details><summary class="fp-link"><i class="fa fa-pencil"></i> Edit</summary>' . $branchForm('branch-edit', 'Save', $b) . '</details>'
			. '<form method="post" action="" onsubmit="return confirm(\'Delete this branch?\')">' . $token . '<input type="hidden" name="op" value="branch-delete"><input type="hidden" name="bid" value="' . (int)$b['id'] . '">'
			. '<button class="btn btn-default btn-sm fp-danger" type="submit"><i class="fa fa-trash"></i> Delete</button></form>');
	}
	$addBranch = '<details style="margin-bottom:12px"><summary class="btn btn-primary btn-sm"><i class="fa fa-plus"></i> Add branch</summary><div style="max-width:420px;margin-top:10px">' . $branchForm('branch-add', 'Add branch', array()) . '</div></details>';
	$contacts = array();
	foreach (hq("select * from contact_us where companyid=? order by name", array((string)$rid)) as $c) {
		$contacts[] = array($name('view-contacts', $c['id'], $c['name']), hh($c['contacts']), hh($label($c['function'])));
	}
	$sources = array();
	foreach ($branches as $b) { $sources[$b['id']] = $b['name']; }
	$sources['unassigned'] = 'Farmers with no branch yet';
	$move = '<form method="post" action="" onsubmit="return confirm(\'Transfer these farmers and everything under them?\')" style="margin-bottom:12px">' . $token . '<input type="hidden" name="op" value="transfer">'
		. 'Transfer farmers from <select class="form-control" name="source" style="display:inline-block;width:auto">';
	foreach ($sources as $k => $v) { $move .= '<option value="' . hh($k) . '">' . hh($v) . '</option>'; }
	$move .= '</select> to <select class="form-control" name="to" required style="display:inline-block;width:auto"><option value="">-- select --</option>';
	foreach (ehms_branch_choices(ehms_web_actor()) as $b) { $move .= '<option value="' . $b['id'] . '">' . hh($b['company'] . ' - ' . $b['branch']) . '</option>'; }
	$addBranch .= $move . '</select> <button class="btn btn-default btn-sm" type="submit">Transfer</button></form>';
	$tabs = array('branches' => array('Branches', array('Branch', 'County', 'Area', 'Actions'), $rows, 'No branches yet.', $addBranch),
		'contacts' => array('Contacts', array('Name', 'Contact', 'Shown for'), $contacts, 'No contacts for this company.'));
	$stats = array(array('fa-code-fork', count($rows), 'Branches'), array('fa-phone', count($contacts), 'Contacts'));
	$fields = $input('Name', 'name', $val('name'));
} elseif ($settingList === 'view-contacts') {
	$back = 'All contacts';
	$icon = 'fa-phone';
	$heading = $rec['name'];
	$sub = 'Shown for: ' . hh($label($rec['function']));
	$noun = 'contact';
	$value = (string)$rec['contacts'];
	if (filter_var($value, FILTER_VALIDATE_EMAIL)) { $links[] = array('mailto:' . $value, 'fa-envelope', 'Email'); }
	elseif (preg_match('/^\+?[0-9]{7,15}$/', $value)) { $links[] = array('tel:' . $value, 'fa-phone', 'Call'); $links[] = array('sms:' . $value, 'fa-comment', 'SMS'); }
	$companies = array(0 => 'All companies');
	foreach (hq("select id,name from company where clientid=? order by name", array($owner)) as $c) { $companies[$c['id']] = $c['name']; }
	$branchList = array(0 => 'All branches');
	foreach (hq("select b.id, concat(c.name,' - ',b.name) label from branch b join company c on c.id=b.companyid where b.clientid=? order by label", array($owner)) as $b) { $branchList[$b['id']] = $b['label']; }
	$info = array('<span><i class="fa fa-address-card"></i> ' . hh($value) . '</span>',
		'<span><i class="fa fa-building"></i> ' . hh(isset($companies[(int)$rec['companyid']]) ? $companies[(int)$rec['companyid']] : 'All companies') . '</span>',
		'<span><i class="fa fa-code-fork"></i> ' . hh(isset($branchList[(int)$rec['branchid']]) ? $branchList[(int)$rec['branchid']] : 'All branches') . '</span>');
	$fields = $input('Name', 'name', $val('name')) . $input('Contact', 'contacts', $val('contacts'))
		. $select('Shown for', 'function', array_combine($functions, array_map($label, $functions)), $val('function'))
		. $select('Company', 'companyid', $companies, (int)$val('companyid')) . $select('Branch (sets the company)', 'branchid', $branchList, (int)$val('branchid'));
} else {
	$back = 'All stages';
	$icon = 'fa-refresh';
	$heading = $rid . '. ' . $rec['name'];
	$sub = 'Lifecycle stage';
	$noun = 'stage';
	$info = array('<span><i class="fa fa-info-circle"></i> ' . hh($rec['description']) . '</span>');
	$rows = array();
	$late = 0;
	foreach (hq("select h.id, h.no, h.stage_started, datediff(h.stage_due,curdate()) days_left, a.name apiary from beehive h join apiary a on a.id=h.apiaryid where h.stage_no=? order by h.stage_due", array($rid)) as $h) {
		$d = $h['days_left'];
		if ($d !== null && (int)$d < 0) { $late++; }
		$rows[] = array($name('view-beehive', $h['id'], 'Hive ' . $h['no']), hh($h['apiary']), $h['stage_started'] ? date('j M Y', strtotime($h['stage_started'])) : '-',
			$d === null ? '-' : ((int)$d < 0 ? '<span class="fp-badge fp-off">' . abs((int)$d) . ' d overdue</span>' : '<span class="fp-badge">' . (int)$d . ' d left</span>'));
	}
	$tabs = array('hives' => array('Hives at this stage', array('Hive', 'Apiary', 'Since', 'Next step'), $rows, 'No hives are at this stage.'));
	$stats = array(array('fa-clock-o', (int)$rec['duration_days'], 'Days until next step'));
	if ($rid === 7) { $stats[] = array('fa-clock-o', (int)$rec['duration_days_alt'], 'Days if comb not intact'); }
	$stats[] = array('fa-cubes', count($rows), 'Hives at this stage');
	$stats[] = array('fa-exclamation-triangle', $late, 'Overdue');
	$fields = $input('Days until next step', 'd1', $val('duration_days'), 'number');
	if ($rid === 7) { $fields .= $input('Days if comb not intact', 'd2', hh($op === 'edit' ? @$_POST['d2'] : $rec['duration_days_alt']), 'number'); }
}
?>
<section class="fp">
	<a class="fp-back" href="<?php echo $list; ?>"><i class="fa fa-arrow-left"></i> <?php echo $back; ?></a>
<?php if ($flash !== "") { ?><div class="fp-note"><i class="fa fa-check-circle"></i> <?php echo hh($flash); ?></div><?php } ?>
<?php if ($err !== "") { ?><div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> <?php echo hh($err); ?></div><?php } ?>

	<div class="fp-card fp-hero">
		<div class="fp-cover"></div>
		<div class="fp-id">
			<span class="fp-avatar"><i class="fa <?php echo $icon; ?>"></i></span>
			<div class="fp-name">
				<h1><?php echo hh($heading); ?></h1>
				<p><?php echo $sub; ?></p>
			</div>
			<div class="fp-actions">
<?php foreach ($links as $l) { ?>
				<a class="btn btn-default" href="<?php echo hh($l[0]); ?>"><i class="fa <?php echo $l[1]; ?>"></i> <?php echo $l[2]; ?></a>
<?php } if ($canEdit) { ?>
				<button type="button" class="btn btn-primary" data-fp-open="fp-edit"><i class="fa fa-edit"></i> Edit details</button>
<?php } ?>
			</div>
		</div>
		<div class="fp-contact"><?php echo implode('', $info); ?></div>
	</div>

<?php if ($canEdit) { ?>
	<form method="post" action="" class="fp-card fp-panel" id="fp-edit"<?php echo ($op === 'edit' && $err !== "") || (!$op && !empty($_REQUEST['edit'])) ? '' : ' hidden'; ?>>
		<?php echo $token; ?><input type="hidden" name="op" value="edit">
		<h3>Edit details</h3>
		<div class="fp-fields"><?php echo $fields; ?></div>
		<button class="btn btn-primary" type="submit">Save changes</button>
		<button class="btn btn-default" type="button" data-fp-close>Cancel</button>
	</form>
<?php } ?>

<?php if ($stats) { ?>
	<div class="fp-stats">
<?php foreach ($stats as $s) { ?>
		<div class="fp-card"><i class="fa <?php echo $s[0]; ?>"></i><b><?php echo hh($s[1]); ?></b><span><?php echo $s[2]; ?></span></div>
<?php } ?>
	</div>
<?php } ?>

<?php if ($tabs) { ?>
	<div class="fp-card">
		<div class="fp-tabs" role="tablist">
<?php $first = true; foreach ($tabs as $k => $t) { ?>
			<button type="button" role="tab" data-fp-tab="<?php echo $k; ?>"<?php echo $first ? ' class="on"' : ''; ?>><?php echo $t[0]; ?> <em><?php echo count($t[2]); ?></em></button>
<?php $first = false; } ?>
		</div>
<?php $first = true; foreach ($tabs as $k => $t) { ?>
		<div class="fp-tab" id="fp-tab-<?php echo $k; ?>"<?php echo $first ? '' : ' hidden'; ?>>
<?php if (!empty($t[4])) { echo $t[4]; } ?>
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

<?php if ($settingList !== 'honey-lifecycle') { ?>
	<div class="fp-card fp-manage">
		<div>
			<h3>Delete <?php echo $noun; ?></h3>
			<p><?php echo $canDelete ? 'Permanently removes this record.' : ($settingList === 'view-company' ? 'Not possible while it has branches. Remove them first.' : 'Only a director or the owner can delete this.'); ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm('Permanently delete this <?php echo $noun; ?>?')">
			<?php echo $token; ?><input type="hidden" name="op" value="delete">
			<button class="btn btn-default fp-danger" type="submit"<?php echo $canDelete ? '' : ' disabled'; ?>>Delete</button>
		</form>
	</div>
<?php } ?>
</section>
