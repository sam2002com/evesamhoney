<?php
/* Lifecycle monitor: where every beehive is in its lifecycle and what is overdue. */
require_once(dirname(__DIR__) . "/include/honey.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$self = "home.php?" . encryptGET("act=honey-monitor");
$msg = "";
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['advance_id'])) {
	try {
		$n = honey_advance((int)$_POST['advance_id'], isset($_POST['comb_intact']) ? $_POST['comb_intact'] : null);
		$msg = "<center><font color=green>Hive moved to stage $n</font></center>";
	} catch (Exception $ex) {
		$msg = "<center><font color=red>" . hh($ex->getMessage()) . "</font></center>";
	}
}
$hist = (int)@$_REQUEST['history'];
$only = !empty($_REQUEST['overdue']);
$rows = honey_monitor();
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head">Lifecycle monitor</h2>
	<div class="gallery-grids"><div>
<?php echo $msg; ?>
<?php if ($hist > 0) { ?>
	<button class="btn btn-primary" type="button" onclick="document.location='<?php echo $self; ?>'">Back</button>
	<h4>Stage history</h4>
	<table class="table"><thead><tr><th>Stage</th><th>Started</th><th>Ended</th></tr></thead><tbody>
<?php foreach (honey_history($hist) as $h) {
	echo "<tr><td>" . (int)$h['stage_no'] . ". " . hh($h['stage_name']) . "</td><td>" . hh($h['started']) . "</td><td>" . hh($h['ended'] ?: 'in progress') . "</td></tr>";
} ?>
	</tbody></table>
<?php } else { ?>
	<a class="btn btn-default" href="home.php?<?php echo encryptGET("act=honey-monitor" . ($only ? "" : "&overdue=1")); ?>"><?php echo $only ? "Show all" : "Overdue only"; ?></a>
	<table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
		<thead><tr><th>Hive</th><th>Stage</th><th>Started</th><th>Due</th><th>Status</th><th>Action</th></tr></thead>
		<tbody>
<?php foreach ($rows as $r) {
	if ($only && !$r['overdue']) { continue; }
	$status = $r['overdue'] ? "<span style='color:#c00'>Overdue " . (int)$r['days_overdue'] . " d</span>" : ($r['days_left'] !== null ? (int)$r['days_left'] . " d left" : "-");
?>
			<tr>
				<td><a href="home.php?<?php echo encryptGET(is_allowed("view-beehive") ? "act=view-beehive&do=view&id=" . (int)$r['id'] : "act=honey-monitor&history=" . (int)$r['id']); ?>"><?php echo hh($r['label']); ?></a></td>
				<td><?php echo (int)$r['stage_no'] . ". " . hh($r['stage_name']); ?></td>
				<td><?php echo hh($r['stage_started']); ?></td>
				<td><?php echo hh($r['stage_due']); ?></td>
				<td><?php echo $status; ?></td>
				<td>
					<form method="post" action="" style="display:inline" onsubmit="return confirm('Move this hive to its next stage?')">
						<input type="hidden" name="advance_id" value="<?php echo (int)$r['id']; ?>">
<?php if ((int)$r['stage_no'] === 6) { ?>
						<select name="comb_intact"><option value="1">Comb intact</option><option value="0">Comb harvested</option></select>
<?php } ?>
						<button class="btn btn-xs btn-primary" type="submit">Next stage</button>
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
