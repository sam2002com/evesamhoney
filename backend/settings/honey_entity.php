<?php
/* Generic list / add / edit / delete page for one honey entity.
   dashboard.php sets $honey_entity before including this. */
require_once(dirname(__DIR__) . "/include/honey.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$ents = honey_entities();
$E = $ents[$honey_entity];
$act = $E['act'];
$err = "";
$do = (string)@$_REQUEST['do'];
$rid = (int)@$_REQUEST['id'];
$self = "home.php?" . encryptGET("act=$act");

if ($honey_entity === 'farmer' && $do === 'view') { include(__DIR__ . '/farmer_profile.php'); return; }

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	try {
		if (isset($_POST['delete_id'])) {
			honey_delete($honey_entity, (int)$_POST['delete_id']);
			echo "<script>alert('Deleted'); document.location='$self';</script>";
			return;
		}
		$img = null;
		if (!empty($_FILES['image']['tmp_name']) && is_uploaded_file($_FILES['image']['tmp_name'])) {
			$img = file_get_contents($_FILES['image']['tmp_name']);
		}
		honey_save($honey_entity, (int)@$_POST['row_id'], $_POST, $img);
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
		foreach (hq($E['list']) as $r) { if ((int)$r['id'] === $rid) { $row = $r; break; } }
	}
	if ($_SERVER['REQUEST_METHOD'] === 'POST') { $row = array_merge($row, $_POST); }
?>
	<button class="btn btn-primary" type="button" onclick="document.location='<?php echo $self; ?>'">Back</button>
	<h4><?php echo $do === 'edit' ? 'Edit' : 'New'; ?> <?php echo hh($E['singular']); ?></h4>
	<form class="cmxform form-horizontal" method="post" action="" enctype="multipart/form-data">
		<input type="hidden" name="row_id" value="<?php echo (int)$rid; ?>">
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
		$opts = $ents[$f[4]]['label'] ? hq($ents[$f[4]]['label']) : array();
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
	$rows = hq($E['list']);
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
<?php $open = $honey_entity === 'farmer' ? "home.php?" . encryptGET("act=$act&do=view&id=" . (int)$r['id']) : ''; ?>
			<tr<?php if ($open) { echo ' class="um-open" data-href="' . $open . '"'; } ?>>
				<td><?php echo $i + 1; ?></td>
<?php foreach ($E['columns'] as $c => $label) { $cell = hh(isset($r[$c]) ? $r[$c] : ''); echo "<td>" . ($open && $c === 'name' ? "<a href='$open'><b>$cell</b></a>" : $cell) . "</td>"; } ?>
				<td>
<?php if ($open) { ?>
					<a href="<?php echo $open; ?>"><i class="fa fa-eye"></i> View</a> |
<?php } ?>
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
<?php if ($honey_entity === 'farmer') { ?>
	<script>
	document.addEventListener('click', function (e) {
		var row = e.target.closest('tr.um-open');
		if (row && !e.target.closest('a, button, form, input')) { document.location = row.getAttribute('data-href'); }
	});
	</script>
<?php } ?>
<?php } ?>
	</div></div>
</div>
</section>

