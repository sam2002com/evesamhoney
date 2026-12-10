<?php
/* Details page for one farmer, farm, apiary, beehive or harvest: summary, actions and linked records.
   Included by honey_entity.php for do=view, which sets $honey_entity, $E, $ents, $act and $rid. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");

$one = strtolower($E['singular']);
$list = "home.php?" . encryptGET("act=$act");
$profile = function ($a, $id) { return "home.php?" . encryptGET("act=$a&do=view&id=" . (int)$id); };
$queries = array(
	'farmer' => "select * from farmer where id=?",
	'farm' => "select f.*, fr.name farmer from farm f join farmer fr on fr.id=f.farmerid where f.id=?",
	'apiary' => "select a.*, f.county, f.farmerid, fr.name farmer from apiary a join farm f on f.id=a.farmid join farmer fr on fr.id=f.farmerid where a.id=?",
	'beehive' => "select h.*, a.name apiary, a.farmid, a.capacity, s.name stage_name, datediff(h.stage_due,curdate()) days_left from beehive h
		join apiary a on a.id=h.apiaryid join lifecycle_stage s on s.stage_no=h.stage_no where h.id=?",
	'honey_harvest' => "select r.*, h.no, a.name apiary, h.apiaryid from honey_harvest r join beehive h on h.id=r.beehiveid join apiary a on a.id=h.apiaryid where r.id=?",
);
$rec = hone($queries[$honey_entity], array($rid));
if (!$rec) {
	echo '<section class="fp"><div class="fp-card fp-empty">' . hh($E['singular']) . ' not found. <a href="' . $list . '">Back</a></div></section>';
	return;
}
$self = $profile($act, $rid);
if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }
$err = "";
$op = "";

/* The record each page can add underneath itself: entity, and the field that points back here. */
$childOf = array('farmer' => array('farm', 'farmerid'), 'farm' => array('apiary', 'farmid'), 'apiary' => array('beehive', 'apiaryid'),
	'beehive' => array('honey_harvest', 'beehiveid'));
$child = isset($childOf[$honey_entity]) ? $childOf[$honey_entity] : null;
$canChild = $child && is_allowed($ents[$child[0]]['act']);
if ($honey_entity === 'beehive' && (int)$rec['stage_no'] < 5) { $canChild = false; }
$isHive = $honey_entity === 'beehive';
$canAdvance = $isHive && $rec['status'] === 'active' && is_allowed('honey-monitor');
$hasStatus = isset($rec['status']) && ($rec['status'] === 'active' || $rec['status'] === 'inactive');

/* Records that keep this one from being deleted. */
$blockers = array(
	'farmer' => "select count(*) c from farm where farmerid=?",
	'farm' => "select count(*) c from apiary where farmid=?",
	'apiary' => "select count(*) c from beehive where apiaryid=?",
	'beehive' => "select (select count(*) from beehive_stage_log where beehiveid=b.id)+(select count(*) from honey_harvest where beehiveid=b.id) c from beehive b where b.id=?",
);
$blocked = isset($blockers[$honey_entity]) && (int)hone($blockers[$honey_entity], array($rid))['c'] > 0;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	$op = (string)@$_POST['op'];
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		$go = $self;
		$img = null;
		if (!empty($_FILES['image']['tmp_name']) && is_uploaded_file($_FILES['image']['tmp_name'])) { $img = file_get_contents($_FILES['image']['tmp_name']); }
		if ($op === 'edit') {
			honey_save($honey_entity, $rid, $_POST, $img);
			$done = $E['singular'] . " details saved";
		} elseif ($op === 'add' && $canChild) {
			honey_save($child[0], 0, array_merge($_POST, array($child[1] => $rid)), $img);
			$done = $ents[$child[0]]['singular'] . " added";
		} elseif ($op === 'status' && $hasStatus) {
			$status = $rec['status'] === 'active' ? 'inactive' : 'active';
			if ($isHive && $status === 'active' && !ehms_apiary_has_room($rec['apiaryid'], $rec['capacity'], $rid)) { throw new Exception("The apiary has reached its capacity"); }
			hq("update `{$E['table']}` set status=? where id=?", array($status, $rid));
			ehms_audit(array('id' => (int)@$_SESSION['myid'], 'role' => (string)@$_SESSION['roleid']),
				($isHive ? 'hive' : $honey_entity) . ($status === 'inactive' ? '.deactivate' : '.reactivate'), $isHive ? 'hive' : $honey_entity, $rec['uuid'], array(), @$_SERVER['REMOTE_ADDR']);
			$done = $E['singular'] . ($status === 'active' ? " reactivated" : " deactivated");
		} elseif ($op === 'advance' && $canAdvance) {
			$done = "Hive moved to stage " . honey_advance($rid, isset($_POST['comb_intact']) ? $_POST['comb_intact'] : null);
		} elseif ($op === 'delete' && !$blocked) {
			honey_delete($honey_entity, $rid);
			$done = $E['singular'] . " deleted";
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

$date = function ($d) { return $d ? date('j M Y', strtotime($d)) : '-'; };
$name = function ($a, $id, $text) use ($profile) {
	$t = '<b>' . hh($text) . '</b>';
	return is_allowed($a) ? '<a class="fp-link" href="' . $profile($a, $id) . '">' . $t . '</a>' : $t;
};
$item = function ($icon, $html) { return '<span><i class="fa ' . $icon . '"></i> ' . $html . '</span>'; };
$mapUrl = function ($r) {
	if (!isset($r['gps_lat'], $r['gps_lng'])) { return ''; }
	return 'https://www.openstreetmap.org/?mlat=' . (float)$r['gps_lat'] . '&amp;mlon=' . (float)$r['gps_lng'];
};
$due = function ($days) {
	if ($days === null) { return '-'; }
	return (int)$days < 0 ? '<span class="fp-badge fp-off">' . abs((int)$days) . ' d overdue</span>' : '<span class="fp-badge">' . (int)$days . ' d left</span>';
};

/* Tables of linked records, built from a where clause on this record. */
$farmTab = function ($where) use ($name) {
	$rows = array();
	foreach (hq("select * from farm f where $where order by county,id", array((int)$GLOBALS['rid'])) as $r) {
		$rows[] = array($name('view-farm', $r['id'], $r['county']), hh($r['subcounty'] ?: '-'), hh($r['ward'] ?: '-'), hh($r['area'] ?: '-'));
	}
	return array('Farms', array('County', 'Subcounty', 'Ward', 'Acres'), $rows, 'No farms yet.');
};
$apiaryTab = function ($where) use ($name, $rid) {
	$rows = array();
	foreach (hq("select a.*, f.county from apiary a join farm f on f.id=a.farmid where $where order by a.name", array($rid)) as $r) {
		$rows[] = array($name('view-apiary', $r['id'], $r['name']), hh($r['no']), hh($r['county']));
	}
	return array('Apiaries', array('Apiary', 'Number', 'Farm'), $rows, 'No apiaries yet.');
};
$hives = array();
$hiveTab = function ($where) use ($name, $due, $rid, &$hives) {
	$hives = hq("select h.*, a.name apiary, s.name stage_name, datediff(h.stage_due,curdate()) days_left from beehive h join apiary a on a.id=h.apiaryid
		join farm f on f.id=a.farmid join lifecycle_stage s on s.stage_no=h.stage_no where $where order by a.name,h.no", array($rid));
	$rows = array();
	foreach ($hives as $r) { $rows[] = array($name('view-beehive', $r['id'], 'Hive ' . $r['no']), hh($r['apiary']), hh($r['stage_name']), $due($r['days_left'])); }
	return array('Beehives', array('Hive', 'Apiary', 'Stage', 'Next step'), $rows, 'No beehives yet.');
};
$kg = 0.0;
$harvestTab = function ($where) use ($name, $date, $rid, &$kg) {
	$found = hq("select r.*, concat(a.name,' / Hive ',h.no) hive from honey_harvest r join beehive h on h.id=r.beehiveid join apiary a on a.id=h.apiaryid
		join farm f on f.id=a.farmid where $where order by r.harvestdate desc,r.id desc", array($rid));
	$kg = array_sum(array_column($found, 'honey_kg'));
	$rows = array();
	foreach ($found as $r) { $rows[] = array($name('view-harvest', $r['id'], $date($r['harvestdate'])), hh($r['hive']), hh($r['honey_kg']), hh($r['wax_kg'])); }
	return array('Harvests', array('Date', 'Hive', 'Honey (kg)', 'Wax (kg)'), $rows, 'No harvests recorded yet.');
};

$heading = '';
$sub = '';
$avatar = '';
$cover = '';
$info = array();
$links = array();
$stats = array();
$tabs = array();
switch ($honey_entity) {
case 'farmer':
	$heading = $rec['name'];
	$parts = preg_split('/\s+/', trim($rec['name']));
	$avatar = hh(mb_strtoupper(mb_substr($parts[0], 0, 1) . (count($parts) > 1 ? mb_substr($parts[1], 0, 1) : '')));
	$sub = hh($rec['farmer_no'] ?: 'No farmer number') . ' &middot; Registered ' . $date($rec['registered_on'] ?: $rec['created']);
	$info = array($item('fa-phone', hh($rec['mobile'] ?: 'No mobile number')), $item('fa-envelope', hh($rec['email'] ?: 'No email address')));
	if ($rec['mobile']) { $links[] = array('tel:' . $rec['mobile'], 'fa-phone', 'Call'); $links[] = array('sms:' . $rec['mobile'], 'fa-comment', 'SMS'); }
	if ($rec['email']) { $links[] = array('mailto:' . $rec['email'], 'fa-envelope', 'Email'); }
	$tabs = array('farm' => $farmTab('f.farmerid=?'), 'apiary' => $apiaryTab('f.farmerid=?'), 'beehive' => $hiveTab('f.farmerid=?'), 'honey_harvest' => $harvestTab('f.farmerid=?'));
	$stats = array(array('fa-leaf', count($tabs['farm'][2]), 'Farms'), array('fa-map-marker', count($tabs['apiary'][2]), 'Apiaries'));
	break;
case 'farm':
	$heading = $rec['name'] ?: $rec['county'] . ' farm';
	$avatar = '<i class="fa fa-leaf"></i>';
	$sub = 'Farm of ' . $name('view-farmer', $rec['farmerid'], $rec['farmer']);
	$info = array($item('fa-map-marker', hh(implode(', ', array_filter(array($rec['ward'], $rec['subcounty'], $rec['county']))))),
		$item('fa-arrows-alt', $rec['area'] === null ? 'Area not recorded' : hh($rec['area']) . ' acres'));
	$tabs = array('apiary' => $apiaryTab('a.farmid=?'), 'beehive' => $hiveTab('a.farmid=?'), 'honey_harvest' => $harvestTab('a.farmid=?'));
	$stats = array(array('fa-map-marker', count($tabs['apiary'][2]), 'Apiaries'));
	break;
case 'apiary':
	$heading = $rec['name'];
	$avatar = '<i class="fa fa-map-marker"></i>';
	$cover = (string)$rec['image'];
	$sub = hh($rec['no']) . ' &middot; ' . $name('view-farm', $rec['farmid'], $rec['county'] . ' farm') . ' &middot; ' . $name('view-farmer', $rec['farmerid'], $rec['farmer']);
	$info = array($item('fa-crosshairs', $rec['geofence_m'] ? 'Geofence ' . (int)$rec['geofence_m'] . ' m' : 'No geofence'),
		$item('fa-cubes', $rec['capacity'] ? 'Capacity ' . (int)$rec['capacity'] . ' hives' : 'No capacity limit'));
	$tabs = array('beehive' => $hiveTab('h.apiaryid=?'), 'honey_harvest' => $harvestTab('h.apiaryid=?'));
	$overdue = 0;
	foreach ($hives as $h) { if ($h['days_left'] !== null && (int)$h['days_left'] < 0) { $overdue++; } }
	$stats = array(array('fa-clock-o', $overdue, 'Hives overdue'));
	break;
case 'beehive':
	$heading = 'Hive ' . $rec['no'];
	$avatar = '<i class="fa fa-cubes"></i>';
	$sub = $name('view-apiary', $rec['apiaryid'], $rec['apiary']);
	$info = array($item('fa-calendar', 'Installed ' . $date($rec['date_installed'])), $item('fa-bug', 'Bees settled ' . $date($rec['date_bees_settled'])));
	$history = array();
	foreach (honey_history($rid) as $h) { $history[] = array((int)$h['stage_no'] . '. ' . hh($h['stage_name']), $date($h['started']), $h['ended'] ? $date($h['ended']) : '<span class="fp-badge">In progress</span>'); }
	$tabs = array('history' => array('Stage history', array('Stage', 'Started', 'Ended'), $history, 'No stage history.'), 'honey_harvest' => $harvestTab('r.beehiveid=?'));
	$stats = array(array('fa-refresh', (int)$rec['stage_no'] . '. ' . $rec['stage_name'], 'Current stage'),
		array('fa-clock-o', $rec['stage_due'] ? $date($rec['stage_due']) : '-', $rec['days_left'] === null ? 'Next step due' : ((int)$rec['days_left'] < 0 ? abs((int)$rec['days_left']) . ' days overdue' : 'Due in ' . (int)$rec['days_left'] . ' days')));
	break;
default:
	$heading = $rec['honey_kg'] . ' kg harvest';
	$avatar = '<i class="fa fa-balance-scale"></i>';
	$sub = $date($rec['harvestdate']) . ' &middot; ' . $name('view-beehive', $rec['beehiveid'], 'Hive ' . $rec['no']) . ' &middot; ' . $name('view-apiary', $rec['apiaryid'], $rec['apiary']);
	$info = array($item('fa-th', (int)$rec['comb_intact'] === 1 ? 'Comb left intact' : 'Comb harvested'));
	$stats = array(array('fa-balance-scale', $rec['honey_kg'] . ' kg', 'Honey'), array('fa-cube', $rec['wax_kg'] . ' kg', 'Wax'));
}
if (isset($tabs['beehive'])) { $stats[] = array('fa-cubes', count($tabs['beehive'][2]), 'Beehives'); }
if ($honey_entity !== 'honey_harvest') { $stats[] = array('fa-balance-scale', number_format($kg, 1) . ' kg', 'Honey harvested'); }
if (isset($rec['gps_lat']) && $mapUrl($rec) !== '') { $links[] = array($mapUrl($rec), 'fa-map', 'Map'); }

$token = '<input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '">';
/* Form inputs for one entity, using the same field list as the list page. */
$fields = function ($entity, $skip, $values) use ($ents) {
	echo '<div class="fp-fields">';
	foreach ($ents[$entity]['fields'] as $f) {
		list($key, $label, $type, $req) = $f;
		if ($key === $skip) { continue; }
		$val = isset($values[$key]) ? $values[$key] : '';
		$attr = ' class="form-control" name="' . hh($key) . '"' . ($req ? ' required' : '');
		if ($type === 'gps') {
			$lng = isset($values[$f[4]]) ? $values[$f[4]] : '';
			echo '<label>Latitude<input type="number" step="any"' . $attr . ' value="' . hh($val) . '"></label>';
			echo '<label>Longitude<input type="number" step="any" class="form-control" name="' . hh($f[4]) . '" value="' . hh($lng) . '"></label>';
			continue;
		}
		echo '<label>' . hh($label) . ($req ? ' *' : '');
		if ($type === 'select') {
			echo "<select$attr><option value=''>-- select --</option>";
			foreach (hq($ents[$f[4]]['label']) as $o) { echo '<option value="' . (int)$o['id'] . '"' . ((string)$o['id'] === (string)$val ? ' selected' : '') . '>' . hh($o['label']) . '</option>'; }
			echo '</select>';
		} elseif ($type === 'toggle') {
			$on = (string)$val !== '0';
			echo "<select$attr><option value='1'" . ($on ? ' selected' : '') . ">Yes</option><option value='0'" . ($on ? '' : ' selected') . '>No</option></select>';
		} elseif ($type === 'image') {
			echo '<input type="file" class="form-control" name="image" accept="image/jpeg,image/png">';
		} else {
			$t = $type === 'date' || $type === 'email' || $type === 'number' ? $type : 'text';
			echo '<input type="' . $t . '"' . ($t === 'number' ? ' step="any"' : '') . $attr . ' value="' . hh($val) . '">';
		}
		echo '</label>';
	}
	echo '</div>';
};
$panel = function ($id, $title, $formOp, $entity, $skip, $values, $button) use ($token, $fields, $op, $err) {
	echo '<form method="post" action="" enctype="multipart/form-data" class="fp-card fp-panel" id="' . $id . '"' . ($op === $formOp && $err !== '' ? '' : ' hidden') . '>';
	echo $token . '<input type="hidden" name="op" value="' . $formOp . '"><h3>' . hh($title) . '</h3>';
	$fields($entity, $skip, $op === $formOp ? array_merge($values, $_POST) : $values);
	echo '<button class="btn btn-primary" type="submit">' . hh($button) . '</button> <button class="btn btn-default" type="button" data-fp-close>Cancel</button></form>';
};
$active = !isset($rec['status']) || $rec['status'] === 'active';
?>
<section class="fp">
	<a class="fp-back" href="<?php echo $list; ?>"><i class="fa fa-arrow-left"></i> All <?php echo hh(strtolower($E['title'])); ?></a>
<?php if ($flash !== "") { ?><div class="fp-note"><i class="fa fa-check-circle"></i> <?php echo hh($flash); ?></div><?php } ?>
<?php if ($err !== "") { ?><div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> <?php echo hh($err); ?></div><?php } ?>

	<div class="fp-card fp-hero">
		<div class="fp-cover"<?php if ($cover !== '') { echo ' style="background-image:url(\'appi/' . hh($cover) . '\')"'; } ?>></div>
		<div class="fp-id">
			<span class="fp-avatar"><?php echo $avatar; ?></span>
			<div class="fp-name">
				<h1><?php echo hh($heading); ?><?php if (isset($rec['status'])) { ?> <span class="fp-badge<?php echo $active ? '' : ' fp-off'; ?>"><?php echo hh(ucfirst($rec['status'])); ?></span><?php } ?></h1>
				<p><?php echo $sub; ?></p>
			</div>
			<div class="fp-actions">
<?php foreach ($links as $l) { ?>
				<a class="btn btn-default" href="<?php echo $l[1] === 'fa-map' ? $l[0] : hh($l[0]); ?>"<?php if ($l[1] === 'fa-map') { echo ' target="_blank" rel="noopener"'; } ?>><i class="fa <?php echo $l[1]; ?>"></i> <?php echo $l[2]; ?></a>
<?php } ?>
				<button type="button" class="btn btn-primary" data-fp-open="fp-edit"><i class="fa fa-edit"></i> Edit details</button>
			</div>
		</div>
		<div class="fp-contact"><?php echo implode('', $info); ?></div>
	</div>

<?php
$panel('fp-edit', 'Edit details', 'edit', $honey_entity, '', $rec, 'Save changes');
if ($canChild) {
	$new = $ents[$child[0]]['singular'];
	$panel('fp-add', 'Add ' . strtolower($new), 'add', $child[0], $child[1], array(), 'Save ' . strtolower($new));
}
?>

	<div class="fp-stats">
<?php foreach ($stats as $s) { ?>
		<div class="fp-card"><i class="fa <?php echo $s[0]; ?>"></i><b><?php echo hh($s[1]); ?></b><span><?php echo hh($s[2]); ?></span></div>
<?php } ?>
	</div>

<?php if ($canAdvance) { $stage = (int)$rec['stage_no']; ?>
	<form method="post" action="" class="fp-card fp-step" onsubmit="return confirm('Move this hive to its next stage?')">
		<?php echo $token; ?><input type="hidden" name="op" value="advance">
		<div><h3>Next stage</h3><p>Closes "<?php echo hh($rec['stage_name']); ?>" as of today and starts the next one.</p></div>
<?php if ($stage === 6) { ?>
		<select name="comb_intact" class="form-control" required><option value="1">Comb left intact</option><option value="0">Comb harvested</option></select>
<?php } ?>
		<button class="btn btn-primary" type="submit"><i class="fa fa-step-forward"></i> Move to next stage</button>
	</form>
<?php } ?>

<?php if ($tabs) { ?>
	<div class="fp-card">
		<div class="fp-tabs" role="tablist">
<?php $first = true; foreach ($tabs as $k => $t) { ?>
			<button type="button" role="tab" data-fp-tab="<?php echo $k; ?>"<?php echo $first ? ' class="on"' : ''; ?>><?php echo $t[0]; ?> <em><?php echo count($t[2]); ?></em></button>
<?php $first = false; } ?>
<?php if ($canChild) { ?>
			<button type="button" class="fp-add" data-fp-open="fp-add"><i class="fa fa-plus"></i> Add <?php echo hh(strtolower($ents[$child[0]]['singular'])); ?></button>
<?php } ?>
		</div>
<?php $first = true; foreach ($tabs as $k => $t) { ?>
		<div class="fp-tab" id="fp-tab-<?php echo $k; ?>"<?php echo $first ? '' : ' hidden'; ?>>
<?php if (!$t[2]) { ?>
			<div class="fp-empty"><?php echo hh($t[3]); ?></div>
<?php } else { ?>
			<div class="fp-scroll"><table class="fp-table"><thead><tr><?php foreach ($t[1] as $h) { echo '<th>' . hh($h) . '</th>'; } ?></tr></thead><tbody>
<?php foreach ($t[2] as $r) { echo '<tr><td>' . implode('</td><td>', $r) . '</td></tr>'; } ?>
			</tbody></table></div>
<?php } ?>
		</div>
<?php $first = false; } ?>
	</div>
<?php } ?>

	<div class="fp-card fp-manage">
<?php if ($hasStatus) { $verb = $active ? 'Deactivate' : 'Reactivate'; ?>
		<div>
			<h3><?php echo $verb . ' ' . hh($one); ?></h3>
			<p><?php echo $active ? 'Keeps its records and history, and marks it inactive.' : 'Marks it active again.'; ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm(<?php echo hh(json_encode("$verb this $one?")); ?>)">
			<?php echo $token; ?><input type="hidden" name="op" value="status">
			<button class="btn btn-default" type="submit"><?php echo $verb; ?></button>
		</form>
<?php } ?>
		<div>
			<h3>Delete <?php echo hh($one); ?></h3>
			<p><?php echo $blocked ? 'Not possible while it has linked records or history.' : 'Permanently removes this record.'; ?></p>
		</div>
		<form method="post" action="" onsubmit="return confirm(<?php echo hh(json_encode("Permanently delete this $one?")); ?>)">
			<?php echo $token; ?><input type="hidden" name="op" value="delete">
			<button class="btn btn-default fp-danger" type="submit"<?php echo $blocked ? ' disabled' : ''; ?>>Delete</button>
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
			panel.querySelector('.form-control').focus();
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
