<?php
/* Honey lifecycle settings: how long each stage lasts before the next step is due. */
require_once(dirname(__DIR__) . "/include/honey.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

if ((string)@$_REQUEST['do'] === 'view') { $settingList = 'honey-lifecycle'; include(__DIR__ . '/setting_pages.php'); return; }

$msg = "";
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	try {
		foreach ((array)@$_POST['d1'] as $no => $d1) {
			honey_stage_save((int)$no, $d1, isset($_POST['d2'][$no]) ? $_POST['d2'][$no] : null);
		}
		$msg = "<center><font color=green>Lifecycle settings saved. They apply to stages entered from now on.</font></center>";
	} catch (Exception $ex) {
		$msg = "<center><font color=red>" . hh($ex->getMessage()) . "</font></center>";
	}
}
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head">Honey lifecycle settings</h2>
	<div class="gallery-grids"><div>
<?php echo $msg; ?>
	<form method="post" action="">
	<table class="table">
		<thead><tr><th>Stage</th><th>Description</th><th>Days until next step</th><th>Days if comb not intact (stage 7)</th></tr></thead>
		<tbody>
<?php foreach (hq("select * from lifecycle_stage order by stage_no") as $s) { $n = (int)$s['stage_no']; ?>
<?php $open = "home.php?" . encryptGET("act=honey-lifecycle&do=view&id=$n"); ?>
			<tr class="um-open" data-href="<?php echo $open; ?>">
				<td><a href="<?php echo $open; ?>"><b><?php echo $n . ". " . hh($s['name']); ?></b></a></td>
				<td><?php echo hh($s['description']); ?></td>
				<td><input class="form-control" type="number" min="1" name="d1[<?php echo $n; ?>]" value="<?php echo (int)$s['duration_days']; ?>"></td>
				<td><?php if ($n === 7) { ?><input class="form-control" type="number" min="1" name="d2[7]" value="<?php echo hh($s['duration_days_alt']); ?>"><?php } ?></td>
			</tr>
<?php } ?>
		</tbody>
	</table>
	<button class="btn btn-primary" type="submit">Save</button>
	</form>
	</div></div>
</div>
</section>
