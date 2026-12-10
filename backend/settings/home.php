<?php
/* Dashboard home: the honey operation at a glance. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$business = ehms_dashboard_cards(ehms_dashboard_role(@$_SESSION['myid'], @$_SESSION['roleid']));
$R = honey_report();
$t = $R['totals'];
$monitor = honey_monitor();
$overdue = array_values(array_filter($monitor, function ($r) { return $r['overdue']; }));
$soon = array_values(array_filter($monitor, function ($r) { return !$r['overdue'] && $r['days_left'] !== null && $r['days_left'] <= 7; }));
$attention = array_slice(array_merge($overdue, $soon), 0, 6);
$onTrack = $t['hives'] > 0 ? (int)round(100 * ($t['hives'] - count($overdue)) / $t['hives']) : 100;

// Last 12 calendar months, oldest first; months without a harvest stay at zero.
$found = array_column($R['by_month'], null, 'month');
$months = array();
for ($i = 11; $i >= 0; $i--) {
	$ts = strtotime(date('Y-m-01') . " -$i months");
	$row = isset($found[date('Y-m', $ts)]) ? $found[date('Y-m', $ts)] : array('honey_kg' => 0, 'wax_kg' => 0);
	$months[] = array('short' => date('M', $ts), 'long' => date('F Y', $ts), 'honey' => (float)$row['honey_kg'], 'wax' => (float)$row['wax_kg']);
}
$peak = max(array_column($months, 'honey'));
$yearKg = array_sum(array_column($months, 'honey'));
$step = $peak > 0 ? pow(10, floor(log10($peak))) : 1;
$axis = $peak > 0 ? ceil($peak / $step) * $step : 1;

$kg = function ($v) { return number_format((float)$v, (float)$v == floor((float)$v) ? 0 : 1); };
$url = function ($q) { return "home.php?" . encryptGET($q); };
$hour = (int)date('G');
$greeting = $hour < 12 ? 'Good morning' : ($hour < 17 ? 'Good afternoon' : 'Good evening');
$stageMax = max(1, max(array_map('intval', array_column($R['by_stage'], 'hives')) ?: array(0)));

$tiles = array(
	array('Farmers', number_format($t['farmers']), 'fa-users', 'view-farmer'),
	array('Farms', number_format($t['farms']), 'fa-leaf', 'view-farm'),
	array('Apiaries', number_format($t['apiaries']), 'fa-map-marker', 'view-apiary'),
	array('Beehives', number_format($t['hives']), 'fa-cubes', 'view-beehive'),
	array('Wax harvested', $kg($t['wax_kg']) . ' <small>kg</small>', 'fa-tint', 'view-harvest'),
);
?>
<style>
.eh{--ink:#1f1a12;--muted:#6f675a;--line:#eee8dc;--honey:#b26a00;--tint:#fdf3df;--bad:#b3261e;--warn:#8a5a00;color:var(--ink);padding-bottom:30px}
.eh a{text-decoration:none}
.eh-hero{display:flex;flex-wrap:wrap;gap:24px;justify-content:space-between;align-items:center;padding:28px 32px;border-radius:20px;color:#fff;
	background:radial-gradient(circle at 88% 0,rgba(255,196,77,.45),transparent 45%),linear-gradient(120deg,#2b1d0a,#6b4308 60%,#99600a);box-shadow:0 14px 30px rgba(107,67,8,.22)}
.eh-hero h2{margin:0 0 4px;font-size:26px;font-weight:600;color:#fff}
.eh-hero p{margin:0;color:#f6e3bd}
.eh-hero .eh-big{font-size:44px;font-weight:700;line-height:1.1}
.eh-hero .eh-big small{font-size:18px;color:#f6e3bd}
.eh-actions{margin-top:16px;display:flex;flex-wrap:wrap;gap:10px}
.eh-actions a{padding:8px 16px;border-radius:30px;background:rgba(255,255,255,.14);color:#fff;border:1px solid rgba(255,255,255,.25)}
.eh-actions a:hover,.eh-actions a:focus{background:#fff;color:#6b4308}
.eh-grid{display:grid;gap:18px;margin-top:18px}
.eh-tiles{grid-template-columns:repeat(auto-fit,minmax(170px,1fr))}
.eh-two{grid-template-columns:minmax(0,2fr) minmax(0,1fr)}
.eh-half{grid-template-columns:repeat(2,minmax(0,1fr))}
.eh-card{background:#fff;border:1px solid var(--line);border-radius:16px;padding:20px 22px;box-shadow:0 4px 14px rgba(60,40,10,.05)}
.eh-card h4{margin:0 0 2px;font-size:16px;font-weight:600}
.eh-sub{color:var(--muted);font-size:12px;margin:0 0 16px}
.eh-tile{display:flex;align-items:center;gap:14px;color:var(--ink);transition:transform .15s,box-shadow .15s}
a.eh-tile:hover,a.eh-tile:focus{transform:translateY(-3px);box-shadow:0 10px 22px rgba(60,40,10,.12);color:var(--ink)}
.eh-tile span.eh-alert{color:var(--bad);font-weight:600}
.eh-icon{width:46px;height:46px;border-radius:13px;background:var(--tint);color:var(--honey);display:flex;align-items:center;justify-content:center;font-size:20px;flex:none}
.eh-tile b{display:block;font-size:24px;line-height:1.2}
.eh-tile b small{font-size:13px;color:var(--muted)}
.eh-tile span{display:block;color:var(--muted);font-size:12px;line-height:1.35}
.eh-chart{display:flex;gap:10px}
.eh-axis{display:flex;flex-direction:column;justify-content:space-between;height:200px;font-size:11px;color:var(--muted);text-align:right}
.eh-plot{flex:1;position:relative}
.eh-lines{position:absolute;left:0;right:0;top:0;height:200px;border-top:1px solid var(--line);border-bottom:1px solid #d8cfbd}
.eh-lines:after{content:"";position:absolute;left:0;right:0;top:50%;border-top:1px solid var(--line)}
.eh-cols{display:flex;position:relative}
.eh-col{flex:1;position:relative;text-align:center;outline:none}
.eh-slot{height:200px;display:flex;align-items:flex-end;justify-content:center}
.eh-bar{width:60%;max-width:28px;background:var(--honey);border-radius:4px 4px 0 0}
.eh-col:hover .eh-slot,.eh-col:focus .eh-slot{background:rgba(178,106,0,.08)}
.eh-col>span{display:block;font-size:11px;color:var(--muted);padding-top:6px}
.eh-tip{display:none;position:absolute;bottom:62%;left:50%;transform:translateX(-50%);z-index:5;white-space:nowrap;background:#1f1a12;color:#fff;border-radius:8px;padding:8px 12px;font-size:12px;text-align:left}
.eh-col:first-child .eh-tip{left:0;transform:none}
.eh-col:last-child .eh-tip{left:auto;right:0;transform:none}
.eh-col:hover .eh-tip,.eh-col:focus .eh-tip{display:block}
.eh-ring{width:150px;height:150px;border-radius:50%;margin:4px auto 14px;display:flex;align-items:center;justify-content:center}
.eh-ring div{width:118px;height:118px;border-radius:50%;background:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center}
.eh-ring b{font-size:30px}
.eh-ring span{font-size:11px;color:var(--muted)}
.eh-row{display:grid;grid-template-columns:minmax(90px,35%) 1fr auto;gap:12px;align-items:center;padding:7px 0;font-size:13px}
.eh-track{height:10px;border-radius:4px;background:#f4efe4;overflow:hidden}
.eh-track i{display:block;height:100%;background:var(--honey);border-radius:0 4px 4px 0}
.eh-item{display:flex;justify-content:space-between;align-items:center;gap:12px;padding:11px 0;border-top:1px solid var(--line);color:var(--ink)}
.eh-item:first-of-type{border-top:0}
a.eh-item:hover{color:var(--honey)}
.eh-chip{font-size:12px;font-weight:600;padding:4px 10px;border-radius:20px;white-space:nowrap;background:#fff4d6;color:var(--warn)}
.eh-chip.ok{background:#e7f4e8;color:#1b6b2a}
.eh-chip.bad{background:#fdeceb;color:var(--bad)}
.eh-empty{color:var(--muted);text-align:center;padding:26px 0}
.eh details{margin-top:12px;font-size:12px}
.eh summary{cursor:pointer;color:var(--honey)}
@media(max-width:1100px){.eh-two,.eh-half{grid-template-columns:minmax(0,1fr)}}
@media(max-width:600px){.eh-col>span{font-size:9px}.eh-hero{padding:22px}}
</style>

<section class="wrapper">
<div class="eh">
	<div class="eh-hero">
		<div>
			<h2><?php echo $greeting; ?></h2>
			<p><?php echo date('l, j F Y'); ?> &middot; Evesam Honey operations</p>
			<div class="eh-actions">
				<a href="<?php echo $url('act=honey-monitor'); ?>"><i class="fa fa-heartbeat"></i> Hive monitor</a>
				<a href="<?php echo $url('act=view-harvest'); ?>"><i class="fa fa-balance-scale"></i> Harvests</a>
				<a href="<?php echo $url('act=honey-reports'); ?>"><i class="fa fa-bar-chart"></i> Reports</a>
			</div>
		</div>
		<div>
			<p>Total honey harvested</p>
			<div class="eh-big"><?php echo $kg($t['honey_kg']); ?> <small>kg</small></div>
			<p><?php echo $kg($yearKg); ?> kg in the last 12 months</p>
		</div>
	</div>

	<div class="eh-grid eh-tiles">
<?php foreach ($tiles as $tile) { ?>
		<a class="eh-card eh-tile" href="<?php echo $url('act=' . $tile[3]); ?>">
			<div class="eh-icon"><i class="fa <?php echo $tile[2]; ?>"></i></div>
			<div><b><?php echo $tile[1]; ?></b><span><?php echo $tile[0]; ?></span></div>
		</a>
<?php } ?>
	</div>

<?php if ($business) { ?>
	<div class="eh-grid eh-tiles">
<?php foreach ($business as $c) { ?>
		<div class="eh-card eh-tile">
			<div class="eh-icon"><i class="fa <?php echo $c['icon']; ?>"></i></div>
			<div><span><?php echo $c['label']; ?></span><b><?php echo $c['value']; ?> <small><?php echo $c['unit']; ?></small></b>
				<span<?php if (!empty($c['alert'])) { echo ' class="eh-alert"'; } ?>><?php if (!empty($c['alert'])) { echo '<i class="fa fa-exclamation-circle"></i> '; } echo hh($c['note']); ?></span></div>
		</div>
<?php } ?>
	</div>
<?php } ?>

	<div class="eh-grid eh-two">
		<div class="eh-card">
			<h4>Honey harvest by month</h4>
			<p class="eh-sub">Kilograms, last 12 months</p>
<?php if ($peak > 0) { ?>
			<div class="eh-chart">
				<div class="eh-axis"><span><?php echo $kg($axis); ?></span><span><?php echo $kg($axis / 2); ?></span><span>0</span></div>
				<div class="eh-plot">
					<div class="eh-lines"></div>
					<div class="eh-cols">
<?php foreach ($months as $m) { ?>
						<div class="eh-col" tabindex="0">
							<div class="eh-slot"><div class="eh-bar" style="height:<?php echo round(100 * $m['honey'] / $axis, 2); ?>%"></div></div>
							<span><?php echo $m['short']; ?></span>
							<div class="eh-tip"><strong><?php echo $m['long']; ?></strong><br>Honey: <?php echo $kg($m['honey']); ?> kg<br>Wax: <?php echo $kg($m['wax']); ?> kg</div>
						</div>
<?php } ?>
					</div>
				</div>
			</div>
			<details><summary>Show as table</summary>
				<table class="table table-condensed"><thead><tr><th>Month</th><th>Honey (kg)</th><th>Wax (kg)</th></tr></thead><tbody>
<?php foreach ($months as $m) { echo "<tr><td>" . $m['long'] . "</td><td>" . $kg($m['honey']) . "</td><td>" . $kg($m['wax']) . "</td></tr>"; } ?>
				</tbody></table>
			</details>
<?php } else { ?>
			<div class="eh-empty">No harvest recorded in the last 12 months.</div>
<?php } ?>
		</div>

		<div class="eh-card">
			<h4>Hive health</h4>
			<p class="eh-sub">Hives within their lifecycle dates</p>
			<div class="eh-ring" style="background:conic-gradient(#b26a00 <?php echo $onTrack; ?>%,#f4efe4 0)">
				<div><b><?php echo $t['hives'] ? $onTrack . '%' : '&ndash;'; ?></b><span>on schedule</span></div>
			</div>
			<div class="eh-item"><span>Overdue</span><span class="eh-chip<?php echo $overdue ? ' bad' : ' ok'; ?>"><i class="fa <?php echo $overdue ? 'fa-exclamation-circle' : 'fa-check-circle'; ?>"></i> <?php echo count($overdue); ?></span></div>
			<div class="eh-item"><span>Due within 7 days</span><span class="eh-chip"><i class="fa fa-clock-o"></i> <?php echo count($soon); ?></span></div>
		</div>
	</div>

	<div class="eh-grid eh-half">
		<div class="eh-card">
			<h4>Hives by lifecycle stage</h4>
			<p class="eh-sub">Where each hive is today</p>
<?php foreach ($R['by_stage'] as $s) { ?>
			<div class="eh-row">
				<span><?php echo hh($s['stage_name']); ?></span>
				<div class="eh-track"><i style="width:<?php echo round(100 * $s['hives'] / $stageMax, 2); ?>%"></i></div>
				<strong><?php echo (int)$s['hives']; ?></strong>
			</div>
<?php } ?>
		</div>

		<div class="eh-card">
			<h4>Needs attention</h4>
			<p class="eh-sub">Overdue first, then due within 7 days</p>
<?php foreach ($attention as $o) {
	$label = $o['overdue']
		? (int)$o['days_overdue'] . ' day' . ($o['days_overdue'] == 1 ? '' : 's') . ' overdue'
		: ($o['days_left'] == 0 ? 'Due today' : 'Due in ' . (int)$o['days_left'] . ' day' . ($o['days_left'] == 1 ? '' : 's')); ?>
			<a class="eh-item" href="<?php echo $url('act=honey-monitor&history=' . (int)$o['id']); ?>">
				<span><strong><?php echo hh($o['label']); ?></strong><br><span class="eh-sub"><?php echo hh($o['stage_name']); ?></span></span>
				<span class="eh-chip<?php echo $o['overdue'] ? ' bad' : ''; ?>"><i class="fa <?php echo $o['overdue'] ? 'fa-exclamation-circle' : 'fa-clock-o'; ?>"></i> <?php echo $label; ?></span>
			</a>
<?php }
if (!$attention) { ?>
			<div class="eh-empty"><i class="fa fa-check-circle"></i> Nothing needs attention.</div>
<?php } elseif (count($overdue) + count($soon) > count($attention)) { ?>
			<p><a href="<?php echo $url('act=honey-monitor'); ?>">See all <?php echo count($overdue) + count($soon); ?> in the hive monitor</a></p>
<?php } ?>
		</div>
	</div>

	<div class="eh-grid eh-half">
<?php foreach (array(array('Top apiaries', $R['by_apiary']), array('Top farmers', $R['by_farmer'])) as $board) {
	$rows = array_slice($board[1], 0, 5);
	$max = $rows ? max(1, (float)$rows[0]['honey_kg']) : 1; ?>
		<div class="eh-card">
			<h4><?php echo $board[0]; ?></h4>
			<p class="eh-sub">Honey harvested, all time (kg)</p>
<?php foreach ($rows as $r) { ?>
			<div class="eh-row">
				<span><?php echo hh($r['label']); ?></span>
				<div class="eh-track"><i style="width:<?php echo round(100 * $r['honey_kg'] / $max, 2); ?>%"></i></div>
				<strong><?php echo $kg($r['honey_kg']); ?></strong>
			</div>
<?php }
if (!$rows) { echo '<div class="eh-empty">No harvests yet.</div>'; } ?>
		</div>
<?php } ?>
	</div>
<?php $orgRows = ehms_org_summary(ehms_web_actor()); if ($orgRows) { ?>
	<div class="eh-card">
		<h4>Company and branch summary</h4>
		<div class="fp-scroll"><table class="table">
			<thead><tr><th>Company</th><th>Branch</th><th>Farmers</th><th>Farms</th><th>Apiaries</th><th>Hives</th></tr></thead>
			<tbody>
<?php foreach ($orgRows as $o) { echo '<tr><td>' . hh($o['company']) . '</td><td>' . hh($o['branch']) . '</td><td>' . (int)$o['farmers'] . '</td><td>' . (int)$o['farms'] . '</td><td>' . (int)$o['apiaries'] . '</td><td>' . (int)$o['hives'] . '</td></tr>'; } ?>
			</tbody>
		</table></div>
	</div>
<?php } ?>
</div>
</section>
