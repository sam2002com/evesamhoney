<?php
/* Generic list / add / edit / delete page for one honey entity.
   dashboard.php sets $honey_entity before including this. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$ents = honey_entities();
$E = $ents[$honey_entity];
$act = $E['act'];
$err = "";
$do = (string)@$_REQUEST['do'];
$rid = (int)@$_REQUEST['id'];
$self = "home.php?" . encryptGET("act=$act");

/* A user tied to a company or branch only works with its farmers and what belongs to them. */
$org = ehms_web_actor();
$may = function ($entity, $id) use ($org) { $ids = ehms_org_ids($org, $entity); return $ids === null || in_array((int)$id, $ids, true); };
$only = function ($rows, $entity) use ($org) {
	$ids = ehms_org_ids($org, $entity);
	return $ids === null ? $rows : array_values(array_filter($rows, function ($r) use ($ids) { return in_array((int)$r['id'], $ids, true); }));
};
if ($honey_entity === 'farmer') {
	$E['list'] = "select f.id,f.name,f.email,f.mobile,(select concat(c.name,' - ',b.name) from branch b join company c on c.id=b.companyid where b.id=f.branch_id) branch from farmer f order by f.name";
	$E['columns']['branch'] = 'Managing branch';
}

if ($do === 'view') {
	if (!$may($honey_entity, $rid)) { echo '<section class="fp"><div class="fp-card fp-empty">Record not found. <a href="' . $self . '">Back</a></div></section>'; return; }
	$moved = '';
	if ($honey_entity === 'farmer' && isset($_POST['transfer_branch'])) {
		try {
			$f = hone("select uuid from farmer where id=?", array($rid));
			if (!$f) { throw new Exception("Farmer not found"); }
			ehms_transfer_farmers($org, array('farmer' => $f['uuid']), $_POST['transfer_branch'], @$_SERVER['REMOTE_ADDR']);
			$moved = 'Farmer transferred, together with their farms, apiaries and hives.';
		} catch (Exception $ex) { $moved = $ex->getMessage(); }
	}
	if ($honey_entity === 'farmer') {
		if (!$may('farmer', $rid)) { echo '<section class="fp"><div class="fp-card">' . hh($moved) . ' <a href="' . $self . '">Back to farmers</a></div></section>'; return; }
		$now = hone("select f.branch_id, (select concat(c.name,' - ',b.name) from branch b join company c on c.id=b.companyid where b.id=f.branch_id) branch,
			(select names from client where id=f.created_by) added_by from farmer f where f.id=?", array($rid));
		if ($now) {
			echo '<section class="fp"><div class="fp-card fp-manage"><div><h3>Managed by ' . hh($now['branch'] ?: 'no branch yet') . '</h3><p>'
				. ($moved !== '' ? hh($moved) : 'Added by ' . hh($now['added_by'] ?: 'not recorded') . '. Transferring moves their farms, apiaries and hives too.') . '</p></div>'
				. '<form method="post" action="" onsubmit="return confirm(\'Transfer this farmer to the chosen branch?\')"><select class="form-control" name="transfer_branch" required><option value="">Transfer to...</option>';
			foreach (ehms_branch_choices($org) as $b) {
				if ($b['id'] !== (int)$now['branch_id']) { echo '<option value="' . $b['id'] . '">' . hh($b['company'] . ' - ' . $b['branch']) . '</option>'; }
			}
			echo '</select> <button class="btn btn-default" type="submit">Transfer</button></form></div></section>';
		}
	}
	include(__DIR__ . '/honey_profile.php');
	return;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	try {
		if (isset($_POST['delete_id'])) {
			if (!$may($honey_entity, $_POST['delete_id'])) { throw new Exception("That record belongs to another branch"); }
			honey_delete($honey_entity, (int)$_POST['delete_id']);
			echo "<script>alert('Deleted'); document.location='$self';</script>";
			return;
		}
		$img = null;
		if (!empty($_FILES['image']['tmp_name']) && is_uploaded_file($_FILES['image']['tmp_name'])) {
			$img = file_get_contents($_FILES['image']['tmp_name']);
		}
		$row_id = (int)@$_POST['row_id'];
		if ($row_id > 0 && !$may($honey_entity, $row_id)) { throw new Exception("That record belongs to another branch"); }
		foreach ($E['fields'] as $f) {
			if ($f[2] === 'select' && isset($f[4], $ents[$f[4]]) && !$may($f[4], @$_POST[$f[0]])) { throw new Exception("Choose a " . strtolower($f[1]) . " from your branch"); }
		}
		$branch = $honey_entity === 'farmer' && !$row_id ? ehms_pick_branch($org, @$_POST['branch_id']) : null;
		$saved = honey_save($honey_entity, $row_id, $_POST, $img);
		if (!$row_id && $honey_entity !== 'honey_harvest') {
			hq("update `{$E['table']}` set created_by=? where id=?", array((int)$org['id'], $saved));
			if ($honey_entity === 'farmer') { hq("update farmer set branch_id=? where id=?", array($branch, $saved)); }
		}
		echo "<script>alert('Saved'); document.location='$self';</script>";
		return;
	} catch (Exception $ex) {
		$err = $ex->getMessage();
		$do = (int)@$_POST['row_id'] > 0 ? 'edit' : 'add';
		$rid = (int)@$_POST['row_id'];
	}
}
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head"><?php echo hh($E['title']); ?></h2>
	<div class="gallery-grids"><div>
<?php if ($err !== "") { echo "<center><font color=red>" . hh($err) . "</font></center>"; } ?>

<?php if ($do === 'add' || $do === 'edit') {
	$row = array();
	if ($do === 'edit' && $rid > 0) {
		foreach ($only(hq($E['list']), $honey_entity) as $r) { if ((int)$r['id'] === $rid) { $row = $r; break; } }
	}
	if ($_SERVER['REQUEST_METHOD'] === 'POST') { $row = array_merge($row, $_POST); }
?>
	<button class="btn btn-primary" type="button" onclick="document.location='<?php echo $self; ?>'">Back</button>
	<h4><?php echo $do === 'edit' ? 'Edit' : 'New'; ?> <?php echo hh($E['singular']); ?></h4>
	<form class="cmxform form-horizontal" method="post" action="" enctype="multipart/form-data">
		<input type="hidden" name="row_id" value="<?php echo (int)$rid; ?>">
<?php if ($honey_entity === 'farmer' && $do === 'add') {
	$choices = ehms_branch_choices($org);
	if (count($choices) === 1) { echo '<input type="hidden" name="branch_id" value="' . $choices[0]['id'] . '"><p>Managing branch: <b>' . hh($choices[0]['company'] . ' - ' . $choices[0]['branch']) . '</b></p>'; }
	elseif ($choices) {
		echo '<div class="form-group"><label>Managing branch *</label><select class="form-control" name="branch_id" required><option value="">-- select --</option>';
		foreach ($choices as $b) { echo '<option value="' . $b['id'] . '"' . ((int)@$row['branch_id'] === $b['id'] ? ' selected' : '') . '>' . hh($b['company'] . ' - ' . $b['branch']) . '</option>'; }
		echo '</select></div>';
	}
} ?>
<?php foreach ($E['fields'] as $f) {
	list($key, $label, $type, $req) = $f;
	$val = isset($row[$key]) ? $row[$key] : '';
	$star = $req ? ' <span style="color:red">*</span>' : '';
?>
		<div class="form-group">
			<label class="control-label col-lg-3"><?php echo hh($label) . $star; ?></label>
			<div class="col-lg-6">
<?php
	if ($type === 'select') {
		$opts = $ents[$f[4]]['label'] ? $only(hq($ents[$f[4]]['label']), $f[4]) : array();
		echo "<select class='form-control' name='" . hh($key) . "'" . ($req ? " required" : "") . "><option value=''>-- select --</option>";
		foreach ($opts as $o) {
			echo "<option value='" . (int)$o['id'] . "'" . ((string)$o['id'] === (string)$val ? " selected" : "") . ">" . hh($o['label']) . "</option>";
		}
		echo "</select>";
	} elseif ($type === 'toggle') {
		$on = !isset($row[$key]) || (string)$row[$key] !== '0';
		echo "<select class='form-control' name='" . hh($key) . "'><option value='1'" . ($on ? " selected" : "") . ">Yes</option><option value='0'" . ($on ? "" : " selected") . ">No</option></select>";
	} elseif ($type === 'gps') {
		$v2 = isset($row[$f[4]]) ? $row[$f[4]] : '';
		echo "<div class='row'><div class='col-xs-6'><input class='form-control' name='" . hh($key) . "' value='" . hh($val) . "' placeholder='Latitude'></div>"
			. "<div class='col-xs-6'><input class='form-control' name='" . hh($f[4]) . "' value='" . hh($v2) . "' placeholder='Longitude'></div></div>";
	} elseif ($type === 'image') {
		if ($val !== '') { echo "<img src='appi/" . hh($val) . "' style='height:80px;margin-bottom:6px'><br>"; }
		echo "<input type='file' name='image' accept='image/jpeg,image/png'>";
	} else {
		$t = $type === 'date' ? 'date' : ($type === 'email' ? 'email' : ($type === 'number' ? 'number' : 'text'));
		echo "<input class='form-control' type='$t'" . ($t === 'number' ? " step='any'" : "") . " name='" . hh($key) . "' value='" . hh($val) . "'" . ($req ? " required" : "") . ">";
	}
?>
			</div>
		</div>
<?php } ?>
		<div class="form-group"><div class="col-lg-offset-3 col-lg-6">
			<button class="btn btn-primary" type="submit">Save</button>
		</div></div>
	</form>

<?php } else {
	$rows = $only(hq($E['list']), $honey_entity);
?>
	<button class="btn btn-primary" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=$act&do=add"); ?>'">Add <?php echo hh($E['singular']); ?></button>
	<h4><?php echo hh($E['title']) . " (" . count($rows) . ")"; ?></h4>
	<table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
		<thead><tr>
			<th>#</th>
<?php foreach ($E['columns'] as $c => $label) { echo "<th>" . hh($label) . "</th>"; } ?>
			<th>Action</th>
		</tr></thead>
		<tbody>
<?php foreach ($rows as $i => $r) { ?>
<?php $open = "home.php?" . encryptGET("act=$act&do=view&id=" . (int)$r['id']); ?>
			<tr class="um-open" data-href="<?php echo $open; ?>">
				<td><?php echo $i + 1; ?></td>
<?php foreach ($E['columns'] as $c => $label) { $cell = hh(isset($r[$c]) ? $r[$c] : ''); if (($honey_entity === 'farm' && $c === 'label') || ($honey_entity === 'apiary' && $c === 'farm_label')) { $cell = county_flag(isset($r['county']) ? $r['county'] : '') . $cell; } echo "<td>" . ($c === array_key_first($E['columns']) ? "<a href='$open'>" . (in_array($honey_entity, array('apiary', 'beehive'), true) ? honey_thumb($honey_entity, $r) : '') . "<b>$cell</b></a>" : $cell) . "</td>"; } ?>
				<td>
					<a href="<?php echo $open; ?>"><i class="fa fa-eye"></i> View</a> |
					<a href="home.php?<?php echo encryptGET("act=$act&do=edit&id=" . (int)$r['id']); ?>"><i class="fa fa-edit"></i> Edit</a> |
					<form method="post" action="" style="display:inline" onsubmit="return confirm('Delete this record?')">
						<input type="hidden" name="delete_id" value="<?php echo (int)$r['id']; ?>">
						<button type="submit" class="btn btn-link" style="color:#f00;padding:0"><i class="fa fa-remove"></i> Delete</button>
					</form>
				</td>
			</tr>
<?php } ?>
		</tbody>
	</table>
<?php } ?>
	</div></div>
</div>
</section>

