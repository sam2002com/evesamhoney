<?php
/* Honey lifecycle settings: the hive process shown as a flow; each stage opens its own edit page. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

if ((string)@$_REQUEST['do'] === 'view') { $settingList = 'honey-lifecycle'; include(__DIR__ . '/setting_pages.php'); return; }

$stages = array();
foreach (hq("select * from lifecycle_stage order by stage_no") as $s) { $stages[(int)$s['stage_no']] = $s; }

/* Hive counts follow the signed-in user's company or branch. */
$mine = ehms_org_ids(ehms_web_actor(), 'beehive');
$count = array();
foreach (hq("select id, stage_no from beehive") as $h) {
	if ($mine === null || in_array((int)$h['id'], $mine, true)) { $count[(int)$h['stage_no']] = (isset($count[(int)$h['stage_no']]) ? $count[(int)$h['stage_no']] : 0) + 1; }
}
$days = function ($n) { return (int)$n . ((int)$n === 1 ? ' day' : ' days'); };
$toFirst = 0;
foreach ($stages as $n => $s) { if ($n <= 5) { $toFirst += (int)$s['duration_days']; } }

$phases = array(
	array('Setting up', 'From an empty hive to a fitted honey chamber', array(1, 2, 3, 4)),
	array('First production', 'The colony builds comb, fills it and is harvested', array(5, 6)),
	array('Repeat cycle', 'After each harvest the hive returns to production, then is harvested again', array(7)),
);
$step = function ($n) use ($stages, $count, $days) {
	if (!isset($stages[$n])) { return; }
	$s = $stages[$n];
	$hives = isset($count[$n]) ? $count[$n] : 0;
	echo '<li class="lc-step"><span class="lc-node">' . $n . '</span><div class="lc-box"><div class="lc-text"><h4>' . hh($s['name']) . '</h4><p>' . hh($s['description']) . '</p><div class="lc-chips">';
	if ($n === 7) {
		echo '<span class="lc-chip"><i class="fa fa-clock-o"></i> Comb left intact: ' . $days($s['duration_days']) . '</span>'
			. '<span class="lc-chip"><i class="fa fa-clock-o"></i> Comb removed: ' . $days($s['duration_days_alt'] === null ? $s['duration_days'] : $s['duration_days_alt']) . '</span>';
	} else {
		echo '<span class="lc-chip"><i class="fa fa-clock-o"></i> ' . $days($s['duration_days']) . '</span>';
	}
	echo '<span class="lc-chip' . ($hives ? ' lc-live' : '') . '"><i class="fa fa-cubes"></i> ' . $hives . ($hives === 1 ? ' hive here' : ' hives here') . '</span></div></div>'
		. '<a class="btn btn-default lc-edit" href="home.php?' . encryptGET("act=honey-lifecycle&do=view&id=$n&edit=1") . '"><i class="fa fa-pencil"></i> Edit</a></div></li>';
};
?>
<style>
.lc-phase{margin:0 0 22px}
.lc-phase>header{display:flex;align-items:baseline;gap:10px;flex-wrap:wrap;margin-bottom:10px}
.lc-phase>header h3{margin:0;font-size:13px;letter-spacing:.08em;text-transform:uppercase;color:#99600A;font-weight:700}
.lc-phase>header span{color:#7a7266;font-size:13px}
.lc-flow{list-style:none;margin:0;padding:0}
.lc-step{position:relative;display:flex;gap:16px;padding-bottom:14px}
.lc-step:not(:last-child):before{content:"";position:absolute;left:19px;top:40px;bottom:0;width:2px;background:#E0A42A}
.lc-node{flex:0 0 40px;height:40px;border-radius:50%;background:#075C05;color:#fff;font-weight:700;display:flex;align-items:center;justify-content:center;z-index:1}
.lc-box{flex:1;display:flex;align-items:center;gap:14px;flex-wrap:wrap;background:#fff;border:1px solid #EEE8DC;border-radius:12px;padding:14px 18px}
.lc-text{flex:1;min-width:220px}
.lc-text h4{margin:0 0 3px;font-weight:700;color:#2B1D0A}
.lc-text p{margin:0 0 8px;color:#6f675b}
.lc-chips{display:flex;gap:8px;flex-wrap:wrap}
.lc-chip{background:#FDF3DF;color:#6B4308;border-radius:20px;padding:3px 11px;font-size:12px}
.lc-chip.lc-live{background:#E3F2E1;color:#075C05;font-weight:700}
.lc-loop{margin:0 0 0 56px;color:#075C05;font-size:13px;font-weight:600}
</style>
<section class="fp">
	<div class="fp-card rp-head"><span class="rp-icon"><i class="fa fa-refresh"></i></span><div class="fp-name"><h1>Honey lifecycle</h1>
		<p><?php echo count($stages); ?> stages &middot; about <?php echo $toFirst; ?> days from setting a hive to the first harvest</p></div></div>
<?php foreach ($phases as $i => $p) { ?>
	<div class="lc-phase">
		<header><h3><?php echo ($i + 1) . '. ' . hh($p[0]); ?></h3><span><?php echo hh($p[1]); ?></span></header>
		<ol class="lc-flow"><?php foreach ($p[2] as $n) { $step($n); } ?></ol>
<?php if ($i === 2) { echo '<p class="lc-loop"><i class="fa fa-repeat"></i> Then back to step 6, Harvest.</p>'; } ?>
	</div>
<?php } ?>
	<p style="color:#7a7266">Changed durations apply to stages entered from now on.</p>
</section>
