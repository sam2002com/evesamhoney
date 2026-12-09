<?php
/* Dashboard home: the honey operation at a glance. */
require_once(dirname(__DIR__) . "/include/honey.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$R = honey_report();
$t = $R['totals'];
$overdue = array_filter(honey_monitor(), function ($r) { return $r['overdue']; });
$tiles = array(
	array('Farmers', $t['farmers'], 'view-farmer'),
	array('Farms', $t['farms'], 'view-farm'),
	array('Apiaries', $t['apiaries'], 'view-apiary'),
	array('Beehives', $t['hives'], 'view-beehive'),
	array('Honey harvested (kg)', $t['honey_kg'], 'view-harvest'),
	array('Wax harvested (kg)', $t['wax_kg'], 'view-harvest'),
);
?>
<section class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head">Evesam Honey</h2>
	<div class="gallery-grids"><div>
	<div class="row">
<?php foreach ($tiles as $tile) { ?>
		<div class="col-md-2 col-sm-4 col-xs-6">
			<a href="home.php?<?php echo encryptGET("act=" . $tile[2]); ?>">
				<div class="panel panel-default"><div class="panel-body" style="text-align:center">
					<h3 style="margin:0"><?php echo hh($tile[1]); ?></h3>
					<small><?php echo hh($tile[0]); ?></small>
				</div></div>
			</a>
		</div>
<?php } ?>
	</div>

	<h4>Hives by lifecycle stage</h4>
	<table class="table"><thead><tr><th>Stage</th><th>Hives</th></tr></thead><tbody>
<?php foreach ($R['by_stage'] as $s) { echo "<tr><td>" . hh($s['stage_name']) . "</td><td>" . (int)$s['hives'] . "</td></tr>"; } ?>
	</tbody></table>

	<h4>Overdue hives (<?php echo count($overdue); ?>)</h4>
	<table class="table"><thead><tr><th>Hive</th><th>Stage</th><th>Due</th><th>Days overdue</th></tr></thead><tbody>
<?php foreach ($overdue as $o) {
	echo "<tr><td><a href='home.php?" . encryptGET("act=honey-monitor&history=" . (int)$o['id']) . "'>" . hh($o['label']) . "</a></td><td>" . hh($o['stage_name']) . "</td><td>" . hh($o['stage_due']) . "</td><td>" . (int)$o['days_overdue'] . "</td></tr>";
}
if (!$overdue) { echo "<tr><td colspan='4'>Nothing overdue</td></tr>"; } ?>
	</tbody></table>
	</div></div>
</div>
</section>
