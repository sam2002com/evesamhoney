<?php
/* Web Harvests screen on the app's harvest table: list, record, details and reversal.
   Writes go through the same service as the app, so lifecycle, batch and stock stay consistent.
   A harvest is never edited or deleted; a wrong one is reversed. */
require_once(dirname(__DIR__) . "/include/ehms/bootstrap.php");
if (!function_exists("hh")) { function hh($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); } }

$url = function ($q) { return "home.php?" . encryptGET($q); };
$list = $url("act=view-harvest");
$text = function ($k) { return is_string(@$_REQUEST[$k]) ? trim($_REQUEST[$k]) : ''; };
$do = $text('do');
$rid = (int)$text('id');
$ip = @$_SERVER['REMOTE_ADDR'];

$me = hone("select farmer_id from client where id=?", array((int)@$_SESSION['myid']));
$actor = array('id' => (int)@$_SESSION['myid'], 'role' => ehms_dashboard_role(@$_SESSION['myid'], @$_SESSION['roleid']), 'farmer_id' => $me ? (int)$me['farmer_id'] : 0);
$canCreate = ehms_can_role($actor['role'], 'harvest', 'create');
$canReverse = ehms_can_role($actor['role'], 'harvest', 'reverse');
/* Staff with the web right but no app role may look, never write. */
$reader = ehms_can_role($actor['role'], 'harvest', 'read') ? $actor : array('id' => $actor['id'], 'role' => 'management', 'farmer_id' => 0);
list($scope, $sp) = ehms_hive_scope($reader);

if (empty($_SESSION['fp_token'])) { $_SESSION['fp_token'] = bin2hex(random_bytes(16)); }
$token = '<input type="hidden" name="token" value="' . hh($_SESSION['fp_token']) . '">';
$err = array();

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
	try {
		if (!hash_equals($_SESSION['fp_token'], (string)@$_POST['token'])) { throw new Exception("Your session expired, please try again"); }
		if (@$_POST['op'] === 'create') {
			ehms_require($actor, 'harvest', 'create', $ip);
			$in = array_intersect_key($_POST, array_flip(array('uuid', 'harvested_on', 'honey_kg', 'wax_kg', 'gross_comb_kg', 'method', 'comb_condition', 'moisture_pct', 'notes', 'maturity_exception_reason')));
			$in['cycle_completed'] = @$_POST['cycle_completed'] === '1';
			list($view, ) = ehms_harvest_create($actor, (string)@$_POST['hive_uuid'], $in, $ip);
			$new = hone("select id from harvest where uuid=?", array($view['uuid']));
			$_SESSION['fp_flash'] = "Harvest recorded as batch " . $view['batch_no'];
			$go = $url("act=view-harvest&do=view&id=" . (int)$new['id']);
		} elseif (@$_POST['op'] === 'reverse') {
			ehms_require($actor, 'harvest', 'reverse', $ip);
			$h = hone("select uuid from harvest where id=?", array($rid));
			ehms_harvest_reverse($actor, $h ? $h['uuid'] : '', array('reason' => (string)@$_POST['reason']), $ip);
			$_SESSION['fp_flash'] = "Harvest reversed";
			$go = $url("act=view-harvest&do=view&id=" . $rid);
		} else {
			throw new Exception("That action is not available");
		}
		echo "<script>document.location.replace(" . json_encode($go) . ");</script>";
		return;
	} catch (ApiError $e) {
		$err = $e->details ? array_values((array)$e->details) : array($e->getMessage());
		$err = array_filter($err, 'is_string') ?: array($e->getMessage());
	} catch (Exception $e) {
		$err = array($e instanceof mysqli_sql_exception ? "Database error" : $e->getMessage());
	}
}
$flash = (string)@$_SESSION['fp_flash'];
unset($_SESSION['fp_flash']);
$notes = ($flash !== '' ? '<div class="fp-note"><i class="fa fa-check-circle"></i> ' . hh($flash) . '</div>' : '')
	. ($err ? '<div class="fp-note fp-bad"><i class="fa fa-exclamation-circle"></i> ' . hh(implode(' ', $err)) . '</div>' : '');

$from = " from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid";
$date = function ($d) { return $d ? date('j M Y', strtotime($d)) : '-'; };
$badge = function ($s) { return '<span class="fp-badge' . ($s === 'posted' ? '' : ' fp-off') . '">' . hh(ucfirst($s)) . '</span>'; };

/* ---- Details ---- */
if ($do === 'view') {
	$r = hone("select x.*,h.no hive_no,a.name apiary,f.name farmer,o.names officer$from left join client o on o.id=x.officer_id where x.id=? $scope", array_merge(array($rid), $sp));
	if (!$r) { echo '<section class="fp"><div class="fp-card fp-empty">Harvest not found. <a href="' . hh($list) . '">Back</a></div></section>'; return; }
	$fact = function ($label, $v) { return '<div><span>' . hh($label) . '</span><b>' . ($v === null || $v === '' ? '-' : hh($v)) . '</b></div>'; };
	$link = function ($act, $id, $label) use ($url) { return is_allowed($act) ? '<a class="fp-link" href="' . hh($url("act=$act&do=view&id=" . (int)$id)) . '">' . hh($label) . '</a>' : hh($label); };
	$ids = hone("select h.id hive_id,a.id apiary_id from beehive h join apiary a on a.id=h.apiaryid where h.id=?", array((int)$r['hive_id']));
	$moves = hq("select item,kind,qty_kg,created_at,reason from stock_ledger where ref_type='harvest' and ref_uuid=? order by id", array($r['uuid']));

	echo '<section class="fp rp"><a class="fp-back" href="' . hh($list) . '"><i class="fa fa-arrow-left"></i> All harvests</a>' . $notes;
	echo '<div class="fp-card rp-head"><span class="rp-icon"><i class="fa fa-balance-scale"></i></span><div class="fp-name"><h1>Batch ' . hh($r['batch_no']) . ' ' . $badge($r['status']) . '</h1><p>' . $date($r['harvested_on'])
		. ' · ' . $link('view-beehive', $ids['hive_id'], 'Hive ' . $r['hive_no']) . ' · ' . $link('view-apiary', $ids['apiary_id'], $r['apiary']) . ' · ' . hh($r['farmer']) . '</p></div>'
		. '<div class="fp-actions"><button type="button" class="btn btn-default" onclick="window.print()"><i class="fa fa-print"></i> Print</button></div></div>';
	echo '<div class="fp-stats"><div class="fp-card"><i class="fa fa-balance-scale"></i><b>' . hh($r['honey_net_kg']) . ' kg</b><span>Honey net</span></div>'
		. '<div class="fp-card"><i class="fa fa-cube"></i><b>' . hh($r['wax_kg']) . ' kg</b><span>Wax</span></div></div>';
	echo '<div class="fp-card fp-panel"><h3>Details</h3><div class="rp-facts">' . $fact('Method', $r['method']) . $fact('Comb condition', $r['comb_condition']) . $fact('Cycle completed', $r['cycle_completed'] ? 'Yes' : 'No')
		. $fact('Cycle', $r['colony_cycle_no'] . '.' . $r['production_cycle_no']) . $fact('Gross comb kg', $r['gross_comb_kg']) . $fact('Moisture %', $r['moisture_pct']) . $fact('Recorded by', $r['officer'])
		. $fact('Recorded', $r['created_at'] . ' UTC') . $fact('Notes', $r['notes']) . ($r['status'] === 'reversed' ? $fact('Reversed', $r['reversed_at'] . ' UTC') . $fact('Reason', $r['reversal_reason']) : '') . '</div></div>';
	echo '<div class="fp-card rp-block"><h3>Stock movements</h3>';
	if (!$moves) { echo '<div class="fp-empty">No stock movements.</div>'; }
	else {
		echo '<div class="fp-scroll"><table class="fp-table"><thead><tr><th>When</th><th>Item</th><th>Kind</th><th>Quantity kg</th><th>Reason</th></tr></thead><tbody>';
		foreach ($moves as $m) { echo '<tr><td>' . hh($m['created_at']) . '</td><td>' . hh($m['item']) . '</td><td>' . hh($m['kind']) . '</td><td>' . hh($m['qty_kg']) . '</td><td>' . hh($m['reason']) . '</td></tr>'; }
		echo '</tbody></table></div>';
	}
	echo '</div>';
	if ($canReverse && $r['status'] === 'posted') {
		echo '<form method="post" action="" class="fp-card fp-panel" onsubmit="return confirm(\'Reverse this harvest?\')">' . $token . '<input type="hidden" name="op" value="reverse"><h3>Reverse harvest</h3>'
			. '<p>Takes the honey and wax back out of stock and returns the hive to its earlier lifecycle state. The record is kept.</p>'
			. '<div class="fp-fields"><label>Reason *<input class="form-control" name="reason" minlength="5" maxlength="255" required></label></div><button class="btn btn-default fp-danger" type="submit">Reverse</button></form>';
	}
	echo '</section>';
	return;
}

/* ---- Record a harvest ---- */
if ($do === 'add' && $canCreate) {
	list($as, $ap) = ehms_hive_scope($actor);
	$hives = hq("select h.id,h.uuid,h.no,a.name apiary,f.name farmer from beehive h join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid join farmer f on f.id=fm.farmerid
		join hive_lifecycle l on l.hive_id=h.id where l.state='producing' and h.status='active' $as order by a.name,h.no", $ap);
	$v = function ($k, $d = '') { return hh(isset($_POST[$k]) ? $_POST[$k] : $d); };
	echo '<section class="fp rp"><a class="fp-back" href="' . hh($list) . '"><i class="fa fa-arrow-left"></i> All harvests</a>' . $notes;
	if (!$hives) { echo '<div class="fp-card fp-empty">No hive is ready to harvest. A hive appears here once its lifecycle reaches “producing” (honey chamber installed, recorded in the app).</div></section>'; return; }
	$pick = isset($_POST['hive_uuid']) ? $_POST['hive_uuid'] : '';
	echo '<form method="post" action="" class="fp-card fp-panel">' . $token . '<input type="hidden" name="op" value="create"><input type="hidden" name="uuid" value="' . $v('uuid', ehms_new_uuid()) . '"><h3>Record harvest</h3><div class="fp-fields">';
	echo '<label>Hive *<select class="form-control" name="hive_uuid" required><option value="">-- select --</option>';
	foreach ($hives as $h) { echo '<option value="' . hh($h['uuid']) . '"' . ($pick === $h['uuid'] || (!$pick && (int)$text('hive') === (int)$h['id']) ? ' selected' : '') . '>' . hh($h['apiary'] . ' / Hive ' . $h['no'] . ' - ' . $h['farmer']) . '</option>'; }
	echo '</select></label>';
	echo '<label>Harvest date *<input class="form-control" type="date" name="harvested_on" max="' . ehms_today_nairobi() . '" value="' . $v('harvested_on', ehms_today_nairobi()) . '" required></label>';
	foreach (array(array('honey_kg', 'Honey net (kg) *', true), array('wax_kg', 'Wax (kg)', false), array('gross_comb_kg', 'Gross comb (kg)', false), array('moisture_pct', 'Moisture (%)', false)) as $f) {
		echo '<label>' . $f[1] . '<input class="form-control" type="number" step="0.01" min="0" name="' . $f[0] . '" value="' . $v($f[0]) . '"' . ($f[2] ? ' required' : '') . '></label>';
	}
	echo '<label>Method *<input class="form-control" name="method" maxlength="60" value="' . $v('method') . '" required></label>';
	echo '<label>Comb condition<select class="form-control" name="comb_condition">';
	foreach (array('intact' => 'Intact', 'partial' => 'Partial', 'removed' => 'Removed', '' => 'Not stated (partial harvest only)') as $k => $label) { echo '<option value="' . $k . '"' . (isset($_POST['comb_condition']) && $_POST['comb_condition'] === $k ? ' selected' : '') . '>' . $label . '</option>'; }
	echo '</select></label><label>Completes the production cycle<select class="form-control" name="cycle_completed"><option value="1">Yes</option><option value="0"' . (@$_POST['cycle_completed'] === '0' ? ' selected' : '') . '>No, partial harvest</option></select></label>';
	echo '<label>Notes<input class="form-control" name="notes" maxlength="500" value="' . $v('notes') . '"></label>';
	if (ehms_can_role($actor['role'], 'lifecycle', 'maturity_exception')) { echo '<label>Maturity exception reason<input class="form-control" name="maturity_exception_reason" maxlength="255" value="' . $v('maturity_exception_reason') . '" placeholder="Only if maturity was not confirmed"></label>'; }
	echo '</div><button class="btn btn-primary" type="submit">Save harvest</button></form></section>';
	return;
}

/* ---- List ---- */
$total = hone("select count(*) c, coalesce(sum(case when x.status='posted' then x.honey_net_kg end),0) honey, coalesce(sum(case when x.status='posted' then x.wax_kg end),0) wax$from where 1=1 $scope", $sp);
$pages = max(1, (int)ceil($total['c'] / 50));
$p = min($pages, max(1, (int)$text('p')));
$rows = hq("select x.*,h.no hive_no,a.name apiary,f.name farmer$from where 1=1 $scope order by x.harvested_on desc, x.id desc limit 50 offset " . (($p - 1) * 50), $sp);

echo '<section class="fp rp">' . $notes;
echo '<div class="fp-card rp-head"><span class="rp-icon"><i class="fa fa-balance-scale"></i></span><div class="fp-name"><h1>Harvests</h1><p>' . (int)$total['c'] . ' records</p></div><div class="fp-actions">'
	. ($canCreate ? '<a class="btn btn-primary" href="' . hh($url("act=view-harvest&do=add")) . '"><i class="fa fa-plus"></i> Record harvest</a>' : '') . '</div></div>';
echo '<div class="fp-stats"><div class="fp-card"><i class="fa fa-balance-scale"></i><b>' . number_format((float)$total['honey'], 2) . '</b><span>Honey (kg), reversed excluded</span></div>'
	. '<div class="fp-card"><i class="fa fa-cube"></i><b>' . number_format((float)$total['wax'], 2) . '</b><span>Wax (kg)</span></div></div>';
echo '<div class="fp-card rp-block">';
if (!$rows) { echo '<div class="fp-empty">No harvests recorded yet.</div>'; }
else {
	echo '<div class="fp-scroll"><table class="fp-table rp-table"><thead><tr><th>Batch</th><th>Date</th><th>Hive</th><th>Farmer</th><th class="rp-n">Honey kg</th><th class="rp-n">Wax kg</th><th>Status</th></tr></thead><tbody>';
	foreach ($rows as $r) {
		$open = hh($url("act=view-harvest&do=view&id=" . (int)$r['id']));
		echo '<tr class="um-open" data-href="' . $open . '"><td><a class="fp-link" href="' . $open . '">' . hh($r['batch_no']) . '</a></td><td>' . $date($r['harvested_on']) . '</td><td>' . hh($r['apiary'] . ' / Hive ' . $r['hive_no']) . '</td><td>' . hh($r['farmer'])
			. '</td><td class="rp-n">' . hh($r['honey_net_kg']) . '</td><td class="rp-n">' . hh($r['wax_kg']) . '</td><td>' . $badge($r['status']) . '</td></tr>';
	}
	echo '</tbody></table></div>';
}
if ($pages > 1) {
	echo '<div class="rp-pager">' . ($p > 1 ? '<a href="' . hh($url("act=view-harvest&p=" . ($p - 1))) . '">&larr; Previous</a>' : '<span></span>') . '<span>Page ' . $p . ' of ' . $pages . '</span>' . ($p < $pages ? '<a href="' . hh($url("act=view-harvest&p=" . ($p + 1))) . '">Next &rarr;</a>' : '<span></span>') . '</div>';
}
echo '</div></section>';
