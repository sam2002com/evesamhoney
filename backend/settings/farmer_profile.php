<?php
/* One farmer: summary, actions and linked records. Included by honey_entity.php for view-farmer&do=view. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");

$list = "home.php?" . encryptGET("act=view-farmer");
$farmer = hone("select * from farmer where id=?", array($rid));
if (!$farmer) {
	echo '<section class="fp"><div class="fp-card fp-empty">Farmer not found. <a href="' . $list . '">Back to farmers</a></div></section>';
	return;
}
$self = "home.php?" . encryptGET("act=view-farmer&do=view&id=$rid");
if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }
$canFarm = is_allowed("view-farm");
$err = "";
$op = "";

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	$op = (string)@$_POST['op'];
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		$go = $self;
		if ($op === 'edit') {
			honey_save('farmer', $rid, $_POST);
			$done = "Farmer details saved";
		} elseif ($op === 'status') {
			$status = $farmer['status'] === 'active' ? 'inactive' : 'active';
			hq("update farmer set status=? where id=?", array($status, $rid));
			ehms_audit(array('id' => (int)@$_SESSION['myid'], 'role' => (string)@$_SESSION['roleid']),
				$status === 'inactive' ? 'farmer.deactivate' : 'farmer.reactivate', 'farmer', $farmer['uuid'], array(), @$_SERVER['REMOTE_ADDR']);
			$done = $status === 'active' ? "Farmer reactivated" : "Farmer deactivated";
		} elseif ($op === 'farm' && $canFarm) {
			honey_save('farm', 0, array_merge($_POST, array('farmerid' => $rid)));
			$done = "Farm added";
		} elseif ($op === 'delete') {
			honey_delete('farmer', $rid);
			$done = "Farmer deleted";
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

$farms = hq("select * from farm where farmerid=? order by county,id", array($rid));
$apiaries = hq("select a.*, f.county from apiary a join farm f on f.id=a.farmid where f.farmerid=? order by a.name", array($rid));
$hives = hq("select h.*, a.name apiary, s.name stage, datediff(h.stage_due,curdate()) days_left from beehive h join apiary a on a.id=h.apiaryid
	join farm f on f.id=a.farmid join lifecycle_stage s on s.stage_no=h.stage_no where f.farmerid=? order by a.name,h.no", array($rid));
$harvests = hq("select r.*, concat(a.name,' / Hive ',h.no) hive from honey_harvest r join beehive h on h.id=r.beehiveid join apiary a on a.id=h.apiaryid
	join farm f on f.id=a.farmid where f.farmerid=? order by r.harvestdate desc,r.id desc", array($rid));
$kg = array_sum(array_column($harvests, 'honey_kg'));

$active = $farmer['status'] === 'active';
$parts = preg_split('/\s+/', trim($farmer['name']));
$initials = mb_strtoupper(mb_substr($parts[0], 0, 1) . (count($parts) > 1 ? mb_substr($parts[1], 0, 1) : ''));
$date = function ($d) { return $d ? date('j M Y', strtotime($d)) : '-'; };
$val = function ($k) use ($op, $farmer) { return hh($op === 'edit' ? @$_POST[$k] : $farmer[$k]); };
$old = function ($k) use ($op) { return $op === 'farm' ? hh(@$_POST[$k]) : ''; };
$edit = function ($act, $id) {
	return is_allowed($act) ? '<a class="fp-link" href="home.php?' . encryptGET("act=$act&do=edit&id=" . (int)$id) . '"><i class="fa fa-edit"></i> Edit</a>' : '';
};
$table = function ($heads, $rows, $empty) {
	if (!$rows) { echo '<div class="fp-empty">' . hh($empty) . '</div>'; return; }
	echo '<div class="fp-scroll"><table class="fp-table"><thead><tr>';
	foreach ($heads as $h) { echo '<th>' . hh($h) . '</th>'; }
	echo '</tr></thead><tbody>';
	foreach ($rows as $r) { echo '<tr><td>' . implode('</td><td>', $r) . '</td></tr>'; }
	echo '</tbody></table></div>';
};
$token = '<input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '">';
?>
<section class="fp">
	<a class="fp-back" href="<?php echo $list; ?>"><i class="fa fa-arrow-left"></i> All farmers</a>
<?php if ($flash !== "") { ?><div class="fp-note"><i class="fa fa-check-circle"></i> <?php echo hh($flash); ?></div><?php } ?>
<?php if ($err !== "") { ?><div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> <?php echo hh($err); ?></div><?php } ?>

	<div class="fp-card fp-hero">
		<div class="fp-cover"></div>
		<div class="fp-id">
			<span class="fp-avatar"><?php echo hh($initials); ?></span>
			<div class="fp-name">
				<h1><?php echo hh($farmer['name']); ?> <span class="fp-badge<?php echo $active ? '' : ' fp-off'; ?>"><?php echo $active ? 'Active' : 'Inactive'; ?></span></h1>
				<p><?php echo hh($farmer['farmer_no'] ?: 'No farmer number'); ?> &middot; Registered <?php echo $date($farmer['registered_on'] ?: $farmer['created']); ?></p>
			</div>
			<div class="fp-actions">
<?php if ($farmer['mobile']) { ?>
				<a class="btn btn-default" href="tel:<?php echo hh($farmer['mobile']); ?>"><i class="fa fa-phone"></i> Call</a>
				<a class="btn btn-default" href="sms:<?php echo hh($farmer['mobile']); ?>"><i class="fa fa-comment"></i> SMS</a>
<?php } if ($farmer['email']) { ?>
				<a class="btn btn-default" href="mailto:<?php echo hh($farmer['email']); ?>"><i class="fa fa-envelope"></i> Email</a>
<?php } ?>
				<button type="button" class="btn btn-primary" data-fp-open="fp-edit"><i class="fa fa-edit"></i> Edit details</button>
			</div>
		</div>
		<div class="fp-contact">
			<span><i class="fa fa-phone"></i> <?php echo hh($farmer['mobile'] ?: 'No mobile number'); ?></span>
			<span><i class="fa fa-envelope"></i> <?php echo hh($farmer['email'] ?: 'No email address'); ?></span>
		</div>
	</div>

	<form method="post" action="" class="fp-card fp-panel" id="fp-edit"<?php echo $op === 'edit' && $err !== "" ? '' : ' hidden'; ?>>
		<?php echo $token; ?><input type="hidden" name="op" value="edit">
		<h3>Edit details</h3>
		<div class="fp-fields">
			<label>Name<input class="form-control" name="name" required value="<?php echo $val('name'); ?>"></label>
			<label>Mobile<input class="form-control" name="mobile" required value="<?php echo $val('mobile'); ?>"></label>
			<label>Email<input class="form-control" type="email" name="email" value="<?php echo $val('email'); ?>"></label>
		</div>
		<button class="btn btn-primary" type="submit">Save changes</button>
		<button class="btn btn-default" type="button" data-fp-close>Cancel</button>
	</form>

<?php if ($canFarm) { ?>
	<form method="post" action="" class="fp-card fp-panel" id="fp-farm"<?php echo $op === 'farm' && $err !== "" ? '' : ' hidden'; ?>>
		<?php echo $token; ?><input type="hidden" name="op" value="farm">
		<h3>Add a farm</h3>
		<div class="fp-fields">
			<label>County *<input class="form-control" name="county" required value="<?php echo $old('county'); ?>"></label>
			<label>Subcounty<input class="form-control" name="subcounty" value="<?php echo $old('subcounty'); ?>"></label>
			<label>Ward<input class="form-control" name="ward" value="<?php echo $old('ward'); ?>"></label>
			<label>Area (acres)<input class="form-control" type="number" step="any" min="0" name="area" value="<?php echo $old('area'); ?>"></label>
			<label>Latitude<input class="form-control" type="number" step="any" name="gps_lat" value="<?php echo $old('gps_lat'); ?>"></label>
			<label>Longitude<input class="form-control" type="number" step="any" name="gps_lng" value="<?php echo $old('gps_lng'); ?>"></label>
		</div>
		<button class="btn btn-primary" type="submit">Save farm</button>
		<button class="btn btn-default" type="button" data-fp-close>Cancel</button>
	</form>
<?php } ?>

	<div class="fp-stats">
		<div class="fp-card"><i class="fa fa-leaf"></i><b><?php echo count($farms); ?></b><span>Farms</span></div>
		<div class="fp-card"><i class="fa fa-map-marker"></i><b><?php echo count($apiaries); ?></b><span>Apiaries</span></div>
		<div class="fp-card"><i class="fa fa-cubes"></i><b><?php echo count($hives); ?></b><span>Beehives</span></div>
		<div class="fp-card"><i class="fa fa-balance-scale"></i><b><?php echo number_format($kg, 1); ?> kg</b><span>Honey harvested</span></div>
	</div>

	<div class="fp-card">
		<div class="fp-tabs" role="tablist">
<?php foreach (array('farms' => array('Farms', count($farms)), 'apiaries' => array('Apiaries', count($apiaries)), 'hives' => array('Beehives', count($hives)), 'harvests' => array('Harvests', count($harvests))) as $k => $t) { ?>
			<button type="button" role="tab" data-fp-tab="<?php echo $k; ?>"<?php echo $k === 'farms' ? ' class="on"' : ''; ?>><?php echo $t[0]; ?> <em><?php echo $t[1]; ?></em></button>
<?php } ?>
<?php if ($canFarm) { ?>
			<button type="button" class="fp-add" data-fp-open="fp-farm"><i class="fa fa-plus"></i> Add farm</button>
<?php } ?>
		</div>
		<div class="fp-tab" id="fp-tab-farms">
<?php
$rows = array();
foreach ($farms as $r) {
	$map = $r['gps_lat'] !== null && $r['gps_lng'] !== null
		? '<a class="fp-link" target="_blank" rel="noopener" href="https://www.openstreetmap.org/?mlat=' . (float)$r['gps_lat'] . '&amp;mlon=' . (float)$r['gps_lng'] . '"><i class="fa fa-map"></i> Map</a>' : '-';
	$rows[] = array('<b>' . hh($r['county']) . '</b>', hh($r['subcounty'] ?: '-'), hh($r['ward'] ?: '-'), hh($r['area'] ?: '-'), $map, $edit('view-farm', $r['id']));
}
$table(array('County', 'Subcounty', 'Ward', 'Acres', 'Location', ''), $rows, 'No farms yet. Use "Add farm" to record the first one.');
?>
		</div>
		<div class="fp-tab" id="fp-tab-apiaries" hidden>
<?php
$rows = array();
foreach ($apiaries as $r) { $rows[] = array('<b>' . hh($r['name']) . '</b>', hh($r['no']), hh($r['county']), $edit('view-apiary', $r['id'])); }
$table(array('Apiary', 'Number', 'Farm', ''), $rows, 'No apiaries on these farms yet.');
?>
		</div>
		<div class="fp-tab" id="fp-tab-hives" hidden>
<?php
$rows = array();
foreach ($hives as $r) {
	$due = $r['days_left'] === null ? '-' : ((int)$r['days_left'] < 0 ? '<span class="fp-badge fp-off">' . abs((int)$r['days_left']) . ' d overdue</span>' : '<span class="fp-badge">' . (int)$r['days_left'] . ' d left</span>');
	$rows[] = array('<b>Hive ' . hh($r['no']) . '</b>', hh($r['apiary']), hh($r['stage']), $due, $edit('view-beehive', $r['id']));
}
$table(array('Hive', 'Apiary', 'Stage', 'Next step', ''), $rows, 'No beehives yet.');
?>
		</div>
		<div class="fp-tab" id="fp-tab-harvests" hidden>
<?php
$rows = array();
foreach ($harvests as $r) { $rows[] = array($date($r['harvestdate']), hh($r['hive']), hh($r['honey_kg']), hh($r['wax_kg']), $edit('view-harvest', $r['id'])); }
$table(array('Date', 'Hive', 'Honey (kg)', 'Wax (kg)', ''), $rows, 'No harvests recorded yet.');
?>
		</div>
	</div>

	<div class="fp-card fp-manage">
		<div>
			<h3><?php echo $active ? 'Deactivate farmer' : 'Reactivate farmer'; ?></h3>
			<p><?php echo $active ? 'Keeps all farms and history, and marks the farmer inactive.' : 'Marks the farmer active again.'; ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm(<?php echo hh(json_encode(($active ? 'Deactivate ' : 'Reactivate ') . $farmer['name'] . '?')); ?>)">
			<?php echo $token; ?><input type="hidden" name="op" value="status">
			<button class="btn btn-default" type="submit"><?php echo $active ? 'Deactivate' : 'Reactivate'; ?></button>
		</form>
		<div>
			<h3>Delete farmer</h3>
			<p><?php echo $farms ? 'Not possible while the farmer has farms. Deactivate instead.' : 'Permanently removes this record.'; ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm(<?php echo hh(json_encode('Permanently delete ' . $farmer['name'] . '?')); ?>)">
			<?php echo $token; ?><input type="hidden" name="op" value="delete">
			<button class="btn btn-default fp-danger" type="submit"<?php echo $farms ? ' disabled' : ''; ?>>Delete</button>
		</form>
	</div>
</section>
<script>
(function () {
	var root = document.querySelector('.fp');
	root.addEventListener('click', function (e) {
		var el = e.target.closest('button');
		if (!el) { return; }
		if (el.hasAttribute('data-fp-open')) {
			root.querySelectorAll('.fp-panel').forEach(function (p) { p.hidden = p.id !== el.getAttribute('data-fp-open'); });
			var panel = document.getElementById(el.getAttribute('data-fp-open'));
			panel.querySelector('input.form-control').focus();
			panel.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
		} else if (el.hasAttribute('data-fp-close')) {
			el.closest('.fp-panel').hidden = true;
		} else if (el.hasAttribute('data-fp-tab')) {
			root.querySelectorAll('[data-fp-tab]').forEach(function (b) { b.classList.toggle('on', b === el); });
			root.querySelectorAll('.fp-tab').forEach(function (t) { t.hidden = t.id !== 'fp-tab-' + el.getAttribute('data-fp-tab'); });
		}
	});
})();
</script>
