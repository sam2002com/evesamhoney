<?php
/* Evesam Honey core: entities, lifecycle and reports. Used by appi/get_honey.php
   (mobile) and settings/honey_*.php (web admin). Every function throws
   Exception with a user-readable message on a business-rule failure. */
mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);

function honey_db()
{
	static $db = null;
	if ($db === null) { $db = connect_DB(); $db->set_charset("utf8mb4"); }
	return $db;
}

/* Prepared statement. SELECT returns rows; anything else returns [affected, insert_id]. */
function hq($sql, $params = array())
{
	$db = honey_db();
	$st = $db->prepare($sql);
	if ($params) {
		$types = "";
		foreach ($params as $p) { $types .= is_int($p) ? "i" : "s"; }
		$st->bind_param($types, ...$params);
	}
	$st->execute();
	$res = $st->get_result();
	if ($res !== false) { $rows = $res->fetch_all(MYSQLI_ASSOC); $st->close(); return $rows; }
	$out = array($st->affected_rows, $st->insert_id);
	$st->close();
	return $out;
}
function hone($sql, $params = array()) { $r = hq($sql, $params); return $r ? $r[0] : null; }

/* type: text number email phone date select gps image toggle (mirrors the app) */
function honey_entities()
{
	return array(
		'farmer' => array('table' => 'farmer', 'title' => 'Farmers', 'singular' => 'Farmer', 'act' => 'view-farmer',
			'fields' => array(
				array('name', 'Name', 'text', true),
				array('email', 'Email', 'email', false),
				array('mobile', 'Mobile', 'phone', true)),
			'columns' => array('name' => 'Name', 'mobile' => 'Mobile', 'email' => 'Email'),
			'list' => "select id,name,email,mobile from farmer order by name",
			'label' => "select id, name label from farmer order by name"),
		'farm' => array('table' => 'farm', 'title' => 'Farms', 'singular' => 'Farm', 'act' => 'view-farm',
			'fields' => array(
				array('farmerid', 'Farmer', 'select', true, 'farmer'),
				array('county', 'County', 'text', true),
				array('subcounty', 'Subcounty', 'text', false),
				array('ward', 'Ward', 'text', false),
				array('area', 'Area (acres)', 'number', false),
				array('gps_lat', 'GPS', 'gps', false, 'gps_lng')),
			'columns' => array('label' => 'Farm', 'subcounty' => 'Subcounty', 'ward' => 'Ward', 'area' => 'Area (acres)', 'gps_lat' => 'Lat', 'gps_lng' => 'Lng'),
			'list' => "select f.*, concat(fr.name,' - ',f.county) label from farm f join farmer fr on fr.id=f.farmerid order by fr.name,f.county",
			'label' => "select f.id, concat(fr.name,' - ',f.county) label from farm f join farmer fr on fr.id=f.farmerid order by fr.name"),
		'apiary' => array('table' => 'apiary', 'title' => 'Apiaries', 'singular' => 'Apiary', 'act' => 'view-apiary',
			'fields' => array(
				array('farmid', 'Farm', 'select', true, 'farm'),
				array('name', 'Name', 'text', true),
				array('no', 'Apiary No', 'text', true),
				array('gps_lat', 'GPS', 'gps', false, 'gps_lng'),
				array('geofence_m', 'Geofence radius (m)', 'number', false),
				array('image', 'Photo', 'image', false)),
			'columns' => array('name' => 'Apiary', 'no' => 'No', 'farm_label' => 'Farm', 'geofence_m' => 'Geofence (m)'),
			'list' => "select a.*, f.county, concat(fr.name,' - ',f.county) farm_label from apiary a join farm f on f.id=a.farmid join farmer fr on fr.id=f.farmerid order by a.name",
			'label' => "select a.id, concat(a.name,' (',a.no,')') label from apiary a order by a.name"),
		'beehive' => array('table' => 'beehive', 'title' => 'Beehives', 'singular' => 'Beehive', 'act' => 'view-beehive',
			'fields' => array(
				array('apiaryid', 'Apiary', 'select', true, 'apiary'),
				array('no', 'Hive No', 'text', true),
				array('date_installed', 'Date installed', 'date', true),
				array('date_bees_settled', 'Date bees settled', 'date', false)),
			'columns' => array('label' => 'Hive', 'date_installed' => 'Installed', 'date_bees_settled' => 'Bees settled', 'stage_name' => 'Stage', 'stage_due' => 'Due'),
			'list' => "select h.*, concat(a.name,' / Hive ',h.no) label, s.name stage_name from beehive h join apiary a on a.id=h.apiaryid join lifecycle_stage s on s.stage_no=h.stage_no order by a.name,h.no",
			'label' => "select h.id, concat(a.name,' / Hive ',h.no) label from beehive h join apiary a on a.id=h.apiaryid order by a.name,h.no"),
		'honey_harvest' => array('table' => 'honey_harvest', 'title' => 'Harvests', 'singular' => 'Harvest', 'act' => 'view-harvest',
			'fields' => array(
				array('beehiveid', 'Beehive', 'select', true, 'beehive'),
				array('harvestdate', 'Harvest date', 'date', true),
				array('honey_kg', 'Honey (kg)', 'number', true),
				array('wax_kg', 'Wax (kg)', 'number', false),
				array('comb_intact', 'Comb left intact', 'toggle', false)),
			'columns' => array('hive_label' => 'Hive', 'harvestdate' => 'Date', 'honey_kg' => 'Honey (kg)', 'wax_kg' => 'Wax (kg)', 'comb_text' => 'Comb'),
			'list' => "select r.*, concat(a.name,' / Hive ',h.no) hive_label, concat(a.name,' / Hive ',h.no,' - ',r.honey_kg,' kg') label, if(r.comb_intact=1,'Intact','Harvested') comb_text from honey_harvest r join beehive h on h.id=r.beehiveid join apiary a on a.id=h.apiaryid order by r.harvestdate desc,r.id desc",
			'label' => null),
	);
}

function honey_uuid()
{
	$d = random_bytes(16); $d[6] = chr(ord($d[6]) & 0x0f | 0x40); $d[8] = chr(ord($d[8]) & 0x3f | 0x80);
	return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($d), 4));
}

function honey_valid_date($d) { return (bool)preg_match('/^\d{4}-\d{2}-\d{2}$/', $d) && strtotime($d) !== false; }

function honey_stage_duration($stage, $comb_intact = 1)
{
	$s = hone("select duration_days, duration_days_alt from lifecycle_stage where stage_no=?", array((int)$stage));
	if (!$s) { return 0; }
	if ((int)$stage === 7 && (int)$comb_intact === 0 && $s['duration_days_alt'] !== null) { return (int)$s['duration_days_alt']; }
	return (int)$s['duration_days'];
}

/* Close the hive's open stage and open the next one. */
function honey_move_hive($hive, $new_stage, $on_date, $comb_intact = null)
{
	$comb = $comb_intact === null ? ($hive['comb_intact'] === null ? 1 : (int)$hive['comb_intact']) : (int)$comb_intact;
	$due = date('Y-m-d', strtotime($on_date . ' +' . honey_stage_duration($new_stage, $comb) . ' days'));
	hq("update beehive_stage_log set ended=? where beehiveid=? and ended is null", array($on_date, (int)$hive['id']));
	hq("insert into beehive_stage_log (beehiveid,stage_no,started) values (?,?,?)", array((int)$hive['id'], (int)$new_stage, $on_date));
	hq("update beehive set stage_no=?, stage_started=?, stage_due=?, comb_intact=? where id=?",
		array((int)$new_stage, $on_date, $due, $comb_intact === null ? $hive['comb_intact'] : (string)(int)$comb_intact, (int)$hive['id']));
	if ((int)$new_stage === 3) {
		hq("update beehive set date_bees_settled=? where id=? and date_bees_settled is null", array($on_date, (int)$hive['id']));
	}
}

/* Photo of an apiary or hive as a data URI ('' when none), so private files are only seen through an authorised page.
   Reads both app uploads (storage:) and older web uploads. $width > 0 gives a cached thumbnail. */
function honey_photo_uri($sub, $ref, $width = 0)
{
	if (empty($ref)) { return ''; }
	require_once(__DIR__ . '/ehms/bootstrap.php');
	$path = strpos($ref, 'storage:') === 0 ? ehms_storage_dir($sub) . '/' . basename(substr($ref, 8))
		: dirname(__DIR__) . '/appi/uploads/apiary/' . basename($ref);
	if (!is_file($path)) { return ''; }
	if ($width > 0) {
		$thumb = ehms_storage_dir('thumbs') . '/' . pathinfo($path, PATHINFO_FILENAME) . '_' . (int)$width . '.jpg';
		if (!is_file($thumb)) {
			$src = @imagecreatefromstring(file_get_contents($path));
			if (!$src) { return ''; }
			imagejpeg(imagescale($src, (int)$width), $thumb, 80);
		}
		$path = $thumb;
	}
	$info = @getimagesize($path);
	return $info ? 'data:' . $info['mime'] . ';base64,' . base64_encode(file_get_contents($path)) : '';
}

/* Flag of a county from media/county ('' when there is none). Names are matched on letters only, so
   "Murang'a" finds muranga.gif and "Taita-Taveta" finds "taita taveta.gif". */
function county_flag($county, $style = 'width:30px;height:18px;margin-right:8px')
{
	static $files = null;
	$key = function ($s) { return preg_replace('/[^a-z]/', '', strtolower((string)$s)); };
	if ($files === null) {
		$files = array();
		foreach ((array)glob(dirname(__DIR__) . '/media/county/*.gif') as $f) { $files[$key(pathinfo($f, PATHINFO_FILENAME))] = basename($f); }
	}
	$k = $key($county);
	if ($k === '' || !isset($files[$k])) { return ''; }
	return '<img src="media/county/' . rawurlencode($files[$k]) . '" alt="" title="' . htmlspecialchars($county . ' County', ENT_QUOTES, 'UTF-8') . '" loading="lazy" style="object-fit:cover;border-radius:3px;box-shadow:0 0 0 1px rgba(0,0,0,.08);vertical-align:middle;' . $style . '">';
}

/* Small list picture for an apiary or beehive row. */
function honey_thumb($entity, $row)
{
	$uri = honey_photo_uri($entity === 'beehive' ? 'hive' : 'apiary', isset($row['image']) ? $row['image'] : '', 96);
	return $uri === '' ? '' : '<img src="' . $uri . '" alt="" loading="lazy" style="width:40px;height:40px;object-fit:cover;border-radius:6px;margin-right:8px;vertical-align:middle">';
}

function honey_store_image_bytes($bin)
{
	$info = @getimagesizefromstring($bin);
	$ext = array(IMAGETYPE_JPEG => 'jpg', IMAGETYPE_PNG => 'png');
	if (!$info || !isset($ext[$info[2]])) { return null; }
	$dir = dirname(__DIR__) . "/appi/uploads/apiary";
	if (!is_dir($dir)) { mkdir($dir, 0755, true); }
	$name = "apiary_" . bin2hex(random_bytes(8)) . "." . $ext[$info[2]];
	file_put_contents("$dir/$name", $bin);
	return "uploads/apiary/$name";
}

/* Create or update one row. $image_bytes: raw bytes of an uploaded apiary photo. Returns the id. */
function honey_save($entity, $id, $vals, $image_bytes = null)
{
	$ents = honey_entities();
	if (!isset($ents[$entity])) { throw new Exception("Unknown entity"); }
	$e = $ents[$entity];
	$id = (int)$id;
	$data = array();
	foreach ($e['fields'] as $f) {
		$cols = array($f[0]);
		if ($f[2] === 'gps') { $cols[] = $f[4]; }
		if ($f[2] === 'image') { continue; }
		foreach ($cols as $c) {
			$v = isset($vals[$c]) ? trim((string)$vals[$c]) : '';
			if ($v === '' && $f[3] && $c === $f[0]) { throw new Exception($f[1] . " is required"); }
			$data[$c] = $v === '' ? null : $v;
		}
	}
	foreach (array('date_installed', 'date_bees_settled', 'harvestdate') as $dc) {
		if (isset($data[$dc]) && !honey_valid_date($data[$dc])) { throw new Exception("Invalid date"); }
	}
	if ($entity === 'honey_harvest') { $data['comb_intact'] = (string)((isset($vals['comb_intact']) && (string)$vals['comb_intact'] === '0') ? 0 : 1); }
	foreach (array('area', 'honey_kg', 'wax_kg', 'gps_lat', 'gps_lng', 'geofence_m') as $nc) {
		if (isset($data[$nc]) && !is_numeric($data[$nc])) { throw new Exception("$nc must be a number"); }
	}
	if (isset($data['honey_kg']) && (float)$data['honey_kg'] < 0) { throw new Exception("Honey weight cannot be negative"); }
	if ($entity === 'honey_harvest' && !isset($data['wax_kg'])) { $data['wax_kg'] = '0'; }
	if ($entity === 'farmer' && $data['email'] !== null && !filter_var($data['email'], FILTER_VALIDATE_EMAIL)) { throw new Exception("Invalid email"); }

	$image = null;
	if ($entity === 'apiary' && $image_bytes !== null) {
		$image = honey_store_image_bytes($image_bytes);
		if ($image === null) { throw new Exception("The photo is not a valid JPEG or PNG"); }
	}

	$db = honey_db();
	$db->begin_transaction();
	try {
		$cols = array_keys($data);
		$params = array_values($data);
		if ($image !== null) { $cols[] = 'image'; $params[] = $image; }

		if ($id > 0) {
			$set = implode(",", array_map(function ($c) { return "`$c`=?"; }, $cols));
			$params[] = $id;
			hq("update `{$e['table']}` set $set where id=?", $params);
		} else {
			$cols[] = 'uuid'; $params[] = honey_uuid();
			if ($entity === 'farmer') { $cols[] = 'registered_on'; $params[] = gmdate('Y-m-d', time() + 3 * 3600); }
			$ph = implode(",", array_fill(0, count($cols), "?"));
			$cl = implode(",", array_map(function ($c) { return "`$c`"; }, $cols));
			$r = hq("insert into `{$e['table']}` ($cl) values ($ph)", $params);
			$id = (int)$r[1];
			if ($entity === 'farmer') { hq("update farmer set farmer_no=? where id=?", array(sprintf('F%06d', $id), $id)); }

			if ($entity === 'beehive') {
				hq("update beehive set stage_no=1, stage_started=?, stage_due=? where id=?",
					array($data['date_installed'], date('Y-m-d', strtotime($data['date_installed'] . ' +' . honey_stage_duration(1) . ' days')), $id));
				hq("insert into beehive_stage_log (beehiveid,stage_no,started) values (?,1,?)", array($id, $data['date_installed']));
			}
			if ($entity === 'honey_harvest') {
				$hive = hone("select * from beehive where id=? for update", array((int)$data['beehiveid']));
				if (!$hive) { throw new Exception("Beehive not found"); }
				if ((int)$hive['stage_no'] < 5) { throw new Exception("This hive is not producing honey yet (stage " . (int)$hive['stage_no'] . ")"); }
				$on = $data['harvestdate'];
				if ($on < $hive['stage_started']) { throw new Exception("Harvest date is before the hive entered its current stage (" . $hive['stage_started'] . ")"); }
				if ((int)$hive['stage_no'] !== 6) { honey_move_hive($hive, 6, $on); $hive = hone("select * from beehive where id=?", array($hive['id'])); }
				honey_move_hive($hive, 7, $on, (int)$data['comb_intact']);
			}
		}
		$db->commit();
	} catch (Throwable $ex) {
		$db->rollback();
		throw $ex instanceof mysqli_sql_exception ? new Exception("Database error") : $ex;
	}
	return $id;
}

function honey_delete($entity, $id)
{
	$ents = honey_entities();
	if (!isset($ents[$entity])) { throw new Exception("Unknown entity"); }
	try {
		hq("delete from `{$ents[$entity]['table']}` where id=?", array((int)$id));
	} catch (mysqli_sql_exception $ex) {
		throw new Exception("This record is in use by other records and cannot be deleted");
	}
}

/* Next step of a hive's lifecycle. From stage 6 the caller must say whether the comb was left intact. */
function honey_advance($hiveid, $comb_intact = null)
{
	$db = honey_db();
	$db->begin_transaction();
	try {
		$hive = hone("select * from beehive where id=? for update", array((int)$hiveid));
		if (!$hive) { throw new Exception("Beehive not found"); }
		$cur = (int)$hive['stage_no'];
		$comb = null;
		if ($cur === 6) {
			if ($comb_intact === null || $comb_intact === '') { throw new Exception("Say whether the comb was left intact"); }
			$comb = (int)$comb_intact === 1 ? 1 : 0;
			$next = 7;
		} elseif ($cur === 7) { $next = 6; }
		else { $next = $cur + 1; }
		honey_move_hive($hive, $next, date('Y-m-d'), $comb);
		$db->commit();
		return $next;
	} catch (Throwable $ex) {
		$db->rollback();
		throw $ex instanceof mysqli_sql_exception ? new Exception("Database error") : $ex;
	}
}

function honey_monitor()
{
	return hq("select h.id, concat(a.name,' / Hive ',h.no) label, h.stage_no, s.name stage_name, h.stage_started, h.stage_due,
			if(h.stage_due is null,null,datediff(h.stage_due,curdate())) days_left,
			if(h.stage_due is not null and h.stage_due<curdate(),1,0) overdue,
			if(h.stage_due is not null and h.stage_due<curdate(),datediff(curdate(),h.stage_due),0) days_overdue
		from beehive h join apiary a on a.id=h.apiaryid join lifecycle_stage s on s.stage_no=h.stage_no
		order by overdue desc, h.stage_due is null, h.stage_due");
}

function honey_history($hiveid)
{
	return hq("select l.stage_no, s.name stage_name, l.started, l.ended from beehive_stage_log l
		join lifecycle_stage s on s.stage_no=l.stage_no where l.beehiveid=? order by l.id", array((int)$hiveid));
}

function honey_stage_save($stage_no, $d1, $d2)
{
	$d1 = (int)$d1;
	if ($d1 < 1) { throw new Exception("Duration must be at least 1 day"); }
	$d2 = ($d2 === null || $d2 === '') ? null : (string)(int)$d2;
	hq("update lifecycle_stage set duration_days=?, duration_days_alt=? where stage_no=?", array($d1, $d2, (int)$stage_no));
}

function honey_report($from = '', $to = '')
{
	$w = " where r.status='posted'"; $p = array();
	if ($from !== '' && honey_valid_date($from)) { $w .= " and r.harvested_on>=?"; $p[] = $from; }
	if ($to !== '' && honey_valid_date($to)) { $w .= " and r.harvested_on<=?"; $p[] = $to; }
	$t = array(
		'farmers' => hone("select count(*) c from farmer")['c'],
		'farms' => hone("select count(*) c from farm")['c'],
		'apiaries' => hone("select count(*) c from apiary")['c'],
		'hives' => hone("select count(*) c from beehive")['c'],
		'overdue' => hone("select count(*) c from beehive where stage_due<curdate()")['c'],
	);
	$s = hone("select coalesce(sum(honey_net_kg),0) h, coalesce(sum(wax_kg),0) x from harvest r $w", $p);
	$t['honey_kg'] = $s['h']; $t['wax_kg'] = $s['x'];
	return array(
		'totals' => $t,
		'by_stage' => hq("select s.name stage_name, count(h.id) hives from lifecycle_stage s left join beehive h on h.stage_no=s.stage_no group by s.stage_no order by s.stage_no"),
		'by_month' => hq("select date_format(r.harvested_on,'%Y-%m') month, sum(r.honey_net_kg) honey_kg, sum(r.wax_kg) wax_kg from harvest r $w group by month order by month desc", $p),
		'by_apiary' => hq("select concat(a.name,' (',a.no,')') label, count(distinct h.id) hives, sum(r.honey_net_kg) honey_kg, sum(r.wax_kg) wax_kg
			from harvest r join beehive h on h.id=r.hive_id join apiary a on a.id=h.apiaryid $w group by a.id order by honey_kg desc", $p),
		'by_farmer' => hq("select fr.name label, sum(r.honey_net_kg) honey_kg, sum(r.wax_kg) wax_kg
			from harvest r join beehive h on h.id=r.hive_id join apiary a on a.id=h.apiaryid join farm f on f.id=a.farmid join farmer fr on fr.id=f.farmerid
			$w group by fr.id order by honey_kg desc", $p),
	);
}

