<?php
/* Honey reports: totals, hives by stage, harvest by month / apiary / farmer. CSV export per table. */
require_once(dirname(__DIR__) . "/include/honey.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$from = (string)@$_REQUEST['from'];
$to = (string)@$_REQUEST['to'];
$R = honey_report($from, $to);

$csv = (string)@$_REQUEST['csv'];
if (in_array($csv, array('by_stage', 'by_month', 'by_apiary', 'by_farmer'), true)) {
	while (ob_get_level()) { ob_end_clean(); }
	header('Content-Type: text/csv');
	header("Content-Disposition: attachment; filename=honey_$csv.csv");
	$out = fopen('php://output', 'w');
	$rows = $R[$csv];
	if ($rows) { fputcsv($out, array_keys($rows[0])); foreach ($rows as $r) { fputcsv($out, $r); } }
	exit;
}

function honey_table($title, $key, $rows, $cols, $qs)
{
	echo "<h4>" . hh($title) . " <a class='btn btn-xs btn-default' href='home.php?" . encryptGET("act=honey-reports&csv=$key$qs") . "'>CSV</a></h4>";
	echo "<table class='table'><thead><tr>";
	foreach ($cols as $c => $label) { echo "<th>" . hh($label) . "</th>"; }
	echo "</tr></thead><tbody>";
	foreach ($rows as $r) { echo "<tr>"; foreach ($cols as $c => $label) { echo "<td>" . hh($r[$c]) . "</td>"; } echo "</tr>"; }
	if (!$rows) { echo "<tr><td colspan='" . count($cols) . "'>No data</td></tr>"; }
	echo "</tbody></table>";
}
$qs = ($from !== '' ? "&from=" . urlencode($from) : "") . ($to !== '' ? "&to=" . urlencode($to) : "");
$t = $R['totals'];
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head">Honey reports</h2>
	<div class="gallery-grids"><div>
	<form method="get" action="home.php" class="form-inline">
		<input type="hidden" name="act" value="honey-reports">
		From <input class="form-control" type="date" name="from" value="<?php echo hh($from); ?>">
		To <input class="form-control" type="date" name="to" value="<?php echo hh($to); ?>">
		<button class="btn btn-primary" type="submit">Apply</button>
	</form>
	<br>
	<table class="table">
		<tr><th>Farmers</th><th>Farms</th><th>Apiaries</th><th>Hives</th><th>Overdue hives</th><th>Honey (kg)</th><th>Wax (kg)</th></tr>
		<tr><td><?php echo (int)$t['farmers']; ?></td><td><?php echo (int)$t['farms']; ?></td><td><?php echo (int)$t['apiaries']; ?></td><td><?php echo (int)$t['hives']; ?></td><td><?php echo (int)$t['overdue']; ?></td><td><?php echo hh($t['honey_kg']); ?></td><td><?php echo hh($t['wax_kg']); ?></td></tr>
	</table>
<?php
	honey_table("Hives by lifecycle stage", "by_stage", $R['by_stage'], array('stage_name' => 'Stage', 'hives' => 'Hives'), $qs);
	honey_table("Harvest by month", "by_month", $R['by_month'], array('month' => 'Month', 'honey_kg' => 'Honey (kg)', 'wax_kg' => 'Wax (kg)'), $qs);
	honey_table("Harvest by apiary", "by_apiary", $R['by_apiary'], array('label' => 'Apiary', 'hives' => 'Hives', 'honey_kg' => 'Honey (kg)', 'wax_kg' => 'Wax (kg)'), $qs);
	honey_table("Harvest by farmer", "by_farmer", $R['by_farmer'], array('label' => 'Farmer', 'honey_kg' => 'Honey (kg)', 'wax_kg' => 'Wax (kg)'), $qs);
?>
	</div></div>
</div>
</section>
