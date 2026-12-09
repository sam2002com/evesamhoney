<?php
/* Phase 7C: SKUs, packaging material, packaging runs, finished stock, QR serials and public verification (FR-16).
   A run consumes a released bulk honey lot and packaging material, reconciles weight against the approved tolerance and creates released finished stock. */

const EHMS_MAX_PACKS_PER_RUN = 5000;
const EHMS_SCAN_FLAG_AT = 5;

function ehms_sku_view($r)
{
	return array('uuid' => $r['uuid'], 'code' => $r['code'], 'name' => $r['name'], 'pack_size_g' => (int)$r['pack_size_g'], 'list_price' => $r['list_price'] === null ? null : (float)$r['list_price'], 'label_text' => $r['label_text'], 'shelf_life_days' => $r['shelf_life_days'] === null ? null : (int)$r['shelf_life_days'], 'status' => $r['status']);
}

function ehms_sku_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone("select * from sku where uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'SKU not found.'); }
	return $r;
}

function ehms_sku_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['status'])) { $w .= " and status=?"; $p[] = (string)$q['status']; }
	$total = (int)hone("select count(*) c from sku" . $w, $p)['c'];
	$rows = hq("select * from sku" . $w . " order by code limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_sku_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_sku_save($actor, $in, $ip, $existing = null)
{
	$err = array();
	$code = ehms_fw_text($in, 'code', 20, $err, $existing === null);
	if ($code !== null && !preg_match('/^[A-Za-z0-9._-]+$/', $code)) { $err['code'] = 'Use letters, digits, dot, dash or underscore.'; }
	$name = ehms_fw_text($in, 'name', 120, $err, $existing === null);
	$size = isset($in['pack_size_g']) ? $in['pack_size_g'] : ($existing ? $existing['pack_size_g'] : null);
	if (!is_numeric($size) || (int)$size != $size || $size < 1 || $size > 50000) { $err['pack_size_g'] = 'Pack size is a whole number of grams from 1 to 50000.'; }
	if ($existing && isset($in['pack_size_g']) && (int)$size !== (int)$existing['pack_size_g'] && hone("select id from packaging_run where sku_id=? limit 1", array((int)$existing['id']))) { $err['pack_size_g'] = 'The pack size cannot change once the SKU has been packed.'; }
	$label = ehms_fw_text($in, 'label_text', 255, $err);
	$price = array_key_exists('list_price', $in) ? $in['list_price'] : ($existing ? $existing['list_price'] : null);
	if ($price !== null && $price !== '' && (!is_numeric($price) || $price <= 0 || $price > 10000000)) { $err['list_price'] = 'List price must be a positive amount.'; }
	$price = ($price === null || $price === '') ? null : round((float)$price, 2);
	$shelf = array_key_exists('shelf_life_days', $in) ? $in['shelf_life_days'] : ($existing ? $existing['shelf_life_days'] : null);
	if ($shelf !== null && $shelf !== '' && (!is_numeric($shelf) || (int)$shelf != $shelf || $shelf < 1 || $shelf > 3650)) { $err['shelf_life_days'] = 'Whole days from 1 to 3650.'; }
	$shelf = ($shelf === null || $shelf === '') ? null : (int)$shelf;
	$status = $existing ? $existing['status'] : 'active';
	if (isset($in['status'])) { if (!in_array($in['status'], array('active', 'inactive'), true)) { $err['status'] = 'Use active or inactive.'; } else { $status = $in['status']; } }
	if ($code !== null && hone("select id from sku where code=?" . ($existing ? " and id<>" . (int)$existing['id'] : ""), array($code))) { $err['code'] = 'This SKU code is already used.'; }
	ehms_fw_err($err);
	if ($existing === null) {
		$uuid = ehms_new_uuid();
		hq("insert into sku (uuid,code,name,pack_size_g,list_price,label_text,shelf_life_days,status,created_at) values (?,?,?,?,?,?,?,?,?)", array($uuid, $code, $name, (int)$size, $price, $label, $shelf, $status, ehms_utc_now()));
		ehms_audit($actor, 'sku.create', 'sku', $uuid, array('code' => $code), $ip);
		return ehms_sku_view(ehms_sku_get($uuid));
	}
	hq("update sku set code=?,name=?,pack_size_g=?,list_price=?,label_text=?,shelf_life_days=?,status=? where id=?", array($code !== null ? $code : $existing['code'], $name !== null ? $name : $existing['name'], (int)$size, $price, array_key_exists('label_text', $in) ? $label : $existing['label_text'], $shelf, $status, (int)$existing['id']));
	ehms_audit($actor, 'sku.update', 'sku', $existing['uuid'], array(), $ip);
	return ehms_sku_view(ehms_sku_get($existing['uuid']));
}

/* Packaging material is counted in units and is usable straight away (no laboratory approval applies). */
function ehms_packaging_receive($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$name = ehms_fw_text($in, 'name', 40, $err, true);
	$qty = isset($in['qty_units']) ? $in['qty_units'] : null;
	if (!is_numeric($qty) || (int)$qty != $qty || $qty < 1 || $qty > 10000000) { $err['qty_units'] = 'Whole units, at least 1.'; }
	ehms_fw_err($err);
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select id from stock_lot where source_type='packaging_receipt' and source_uuid=?", array($uuid));
		if ($dup) {
			$led = hone("select qty_kg from stock_ledger where lot_id=? and kind='receipt'", array((int)$dup['id']));
			$lot = hone("select * from stock_lot where id=?", array((int)$dup['id']));
			if ($lot['batch_no'] !== $name || (int)$led['qty_kg'] !== (int)$qty) { throw new ApiError(409, 'uuid_conflict', 'A receipt with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_lot_view($lot), true);
		}
		$id = ehms_stock_lot_create_in_tx('packaging', 'packaging_receipt', $uuid, $name, 'released', null, 'unit');
		ehms_stock_post_in_tx($actor, $id, ehms_stock_loc('MAIN'), 'receipt', (int)$qty, 'packaging_receipt', $uuid);
		ehms_audit($actor, 'packaging.receive', 'lot', $uuid, array('name' => $name, 'qty_units' => (int)$qty), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_lot_view(hone("select * from stock_lot where id=?", array($id))), false);
}

const EHMS_RUN_SELECT = "select r.*,s.uuid sku_uuid,s.code sku_code,s.name sku_name,s.pack_size_g,b.uuid bulk_uuid,b.lot_no bulk_lot_no,m.uuid mat_uuid,m.lot_no mat_lot_no,m.batch_no mat_name,f.uuid fin_uuid,f.lot_no fin_lot_no,f.status fin_status from packaging_run r join sku s on s.id=r.sku_id join stock_lot b on b.id=r.bulk_lot_id join stock_lot m on m.id=r.material_lot_id join stock_lot f on f.id=r.finished_lot_id";

function ehms_run_view($r)
{
	return array('uuid' => $r['uuid'], 'number' => $r['no'], 'sku' => array('uuid' => $r['sku_uuid'], 'code' => $r['sku_code'], 'name' => $r['sku_name'], 'pack_size_g' => (int)$r['pack_size_g']),
		'packed_on' => $r['packed_on'], 'expiry_on' => $r['expiry_on'], 'packs' => (int)$r['packs'],
		'bulk_lot' => array('uuid' => $r['bulk_uuid'], 'lot_no' => $r['bulk_lot_no']), 'material_lot' => array('uuid' => $r['mat_uuid'], 'lot_no' => $r['mat_lot_no'], 'name' => $r['mat_name']),
		'finished_lot' => array('uuid' => $r['fin_uuid'], 'lot_no' => $r['fin_lot_no'], 'status' => $r['fin_status']),
		'reconciliation' => array('bulk_kg' => (float)$r['bulk_kg'], 'packed_kg' => round((int)$r['packs'] * (int)$r['pack_size_g'] / 1000, 2), 'waste_kg' => (float)$r['waste_kg'], 'difference_kg' => (float)$r['difference_kg'],
			'material_units_used' => (int)$r['material_units'], 'material_waste_units' => (int)$r['material_units'] - (int)$r['packs']));
}

function ehms_run_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone(EHMS_RUN_SELECT . " where r.uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Packaging run not found.'); }
	return $r;
}

function ehms_run_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['sku_uuid'])) { $w .= " and s.uuid=?"; $p[] = (string)$q['sku_uuid']; }
	$total = (int)hone("select count(*) c from packaging_run r join sku s on s.id=r.sku_id" . $w, $p)['c'];
	$rows = hq(EHMS_RUN_SELECT . $w . " order by r.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_run_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_run_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['packed_on']) && $in['packed_on'] !== '' ? $in['packed_on'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['packed_on'] = 'Enter a valid date that is not in the future.'; }
	$bulk = ehms_lc_decimal(isset($in['bulk_kg']) ? $in['bulk_kg'] : null);
	if ($bulk === null || $bulk <= 0) { $err['bulk_kg'] = 'Bulk honey used must be a positive number.'; }
	$packs = isset($in['packs']) ? $in['packs'] : null;
	if (!is_numeric($packs) || (int)$packs != $packs || $packs < 1 || $packs > EHMS_MAX_PACKS_PER_RUN) { $err['packs'] = 'Whole number of packs from 1 to ' . EHMS_MAX_PACKS_PER_RUN . '.'; }
	$mat = isset($in['material_units']) ? $in['material_units'] : (is_numeric($packs) ? $packs : null);
	if (!is_numeric($mat) || (int)$mat != $mat || (is_numeric($packs) && $mat < $packs)) { $err['material_units'] = 'Whole units, at least one per pack.'; }
	$waste = ehms_lc_decimal(isset($in['waste_kg']) ? $in['waste_kg'] : 0);
	if ($waste === null) { $err['waste_kg'] = 'Waste must be a non-negative number.'; }
	$expIn = isset($in['expiry_on']) && $in['expiry_on'] !== '' ? $in['expiry_on'] : null;
	if ($expIn !== null && (!ehms_lc_valid_date($expIn) || $expIn <= $on)) { $err['expiry_on'] = 'Best-before must be a valid date after the packing date.'; }
	$sku = null; $blot = null; $mlot = null;
	try { $sku = ehms_sku_get(isset($in['sku_uuid']) ? $in['sku_uuid'] : ''); if ($sku['status'] !== 'active') { $err['sku_uuid'] = 'The SKU is inactive.'; } } catch (ApiError $e) { $err['sku_uuid'] = 'SKU not found.'; }
	$blot = ehms_is_uuid((string)@$in['bulk_lot_uuid']) ? hone("select * from stock_lot where uuid=?", array(strtolower((string)$in['bulk_lot_uuid']))) : null;
	if (!$blot || $blot['item'] !== 'bulk_honey') { $err['bulk_lot_uuid'] = 'Select a bulk honey lot.'; } elseif ($blot['status'] !== 'released') { $err['bulk_lot_uuid'] = 'Lot ' . $blot['lot_no'] . ' is ' . $blot['status'] . '; only released bulk honey can be packaged.'; }
	$mlot = ehms_is_uuid((string)@$in['material_lot_uuid']) ? hone("select * from stock_lot where uuid=?", array(strtolower((string)$in['material_lot_uuid']))) : null;
	if (!$mlot || $mlot['item'] !== 'packaging') { $err['material_lot_uuid'] = 'Select a packaging material lot.'; } elseif ($mlot['status'] !== 'released') { $err['material_lot_uuid'] = 'The packaging lot is ' . $mlot['status'] . '.'; }
	ehms_fw_err($err);
	$bloc = ehms_stock_loc(isset($in['bulk_location']) ? (string)$in['bulk_location'] : 'PROD');
	$mloc = ehms_stock_loc(isset($in['material_location']) ? (string)$in['material_location'] : 'MAIN');
	$expiry = $expIn !== null ? $expIn : ($sku['shelf_life_days'] !== null ? gmdate('Y-m-d', strtotime($on . ' +' . (int)$sku['shelf_life_days'] . ' days')) : null);
	$hash = ehms_fw_hash('run', array($sku['uuid'], $blot['uuid'], $mlot['uuid'], $bulk, (int)$packs, (int)$mat, $waste, $on, $expiry));
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select id,request_hash from packaging_run where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'A packaging run with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_run_view(hone(EHMS_RUN_SELECT . " where r.id=?", array((int)$dup['id']))), true);
		}
		$packedKg = round((int)$packs * (int)$sku['pack_size_g'] / 1000, 2);
		$diff = round($bulk - $packedKg - $waste, 2);
		$tol = (float)hone("select value v from processing_setting where name='mass_balance_tolerance_pct'")['v'];
		$allowed = round($bulk * $tol / 100, 2);
		if (abs($diff) > $allowed + 0.004) {
			throw new ApiError(422, 'weight_reconciliation_failed', 'Bulk honey used does not equal packed weight plus waste within the approved tolerance.', array('bulk_kg' => $bulk, 'packed_kg' => $packedKg, 'waste_kg' => $waste, 'difference_kg' => $diff, 'tolerance_kg' => $allowed, 'tolerance_pct' => $tol));
		}
		$fin = ehms_stock_lot_create_in_tx('finished', 'packaging', $uuid, null, 'released', $expiry, 'pack');
		$r = hq("insert into packaging_run (uuid,sku_id,bulk_lot_id,bulk_location_id,bulk_kg,material_lot_id,material_units,packs,waste_kg,difference_kg,finished_lot_id,packed_on,expiry_on,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$sku['id'], (int)$blot['id'], $bloc, $bulk, (int)$mlot['id'], (int)$mat, (int)$packs, $waste, $diff, $fin, $on, $expiry, $hash, (int)$actor['id'], ehms_utc_now()));
		$id = (int)$r[1]; $no = sprintf('PK%06d', $id);
		hq("update packaging_run set no=? where id=?", array($no, $id));
		hq("update stock_lot set batch_no=? where id=?", array($no, $fin));
		/* issue under lock: a shortage or a lot that changed status rolls the whole run back */
		$cur = hone("select status from stock_lot where id=? for update", array((int)$blot['id']));
		if ($cur['status'] !== 'released') { throw new ApiError(422, 'lot_not_released', 'The bulk lot is no longer released.'); }
		ehms_stock_post_in_tx($actor, (int)$blot['id'], $bloc, 'issue', -$bulk, 'packrun', $uuid);
		ehms_stock_post_in_tx($actor, (int)$mlot['id'], $mloc, 'issue', -(int)$mat, 'packrun', $uuid);
		ehms_stock_post_in_tx($actor, $fin, ehms_stock_loc('MAIN'), 'production', (int)$packs, 'packrun', $uuid);
		$rows = array(); $args = array();
		for ($i = 1; $i <= (int)$packs; $i++) { $rows[] = '(?,?,?,?)'; array_push($args, $id, $fin, sprintf('EV-%s-%04d', $no, $i), bin2hex(random_bytes(12))); }
		hq("insert into pack_serial (run_id,finished_lot_id,serial,qr_token) values " . implode(',', $rows), $args);
		ehms_audit($actor, 'packaging.run', 'packaging_run', $uuid, array('packs' => (int)$packs, 'bulk_kg' => $bulk, 'difference_kg' => $diff), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_run_view(hone(EHMS_RUN_SELECT . " where r.id=?", array($id))), false);
}

function ehms_run_serials($uuid, $page, $perPage)
{
	$r = ehms_run_get($uuid);
	$total = (int)$r['packs'];
	$rows = hq("select serial,qr_token,scans,flagged from pack_serial where run_id=? order by id limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), array((int)$r['id']));
	return array(array_map(function ($x) { return array('serial' => $x['serial'], 'qr_token' => $x['qr_token'], 'scans' => (int)$x['scans'], 'flagged' => (bool)$x['flagged']); }, $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* Counties and purchased share that a lot can be traced back to, following processing and packaging genealogy. No farmer or private GPS data is returned. */
function ehms_lot_origin($lotId, &$counties, &$purchased, $depth = 0)
{
	if ($depth > 12) { return; }
	$lot = hone("select * from stock_lot where id=?", array((int)$lotId));
	if (!$lot) { return; }
	if ($lot['source_type'] === 'harvest') {
		$c = hone("select fm.county from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid where x.uuid=?", array($lot['source_uuid']));
		if ($c && $c['county'] !== '') { $counties[$c['county']] = true; }
	} elseif ($lot['source_type'] === 'procurement') {
		$purchased = true;
	} elseif ($lot['source_type'] === 'processing') {
		foreach (hq("select i.lot_id from work_order_input i join work_order w on w.id=i.work_order_id where w.uuid=?", array($lot['source_uuid'])) as $i) { ehms_lot_origin($i['lot_id'], $counties, $purchased, $depth + 1); }
	} elseif ($lot['source_type'] === 'packaging') {
		foreach (hq("select bulk_lot_id from packaging_run where uuid=?", array($lot['source_uuid'])) as $i) { ehms_lot_origin($i['bulk_lot_id'], $counties, $purchased, $depth + 1); }
	}
}

/* Public lookup by QR token. Rate limited per client; every scan is counted and repeated scans are flagged for review. It does not prove physical authenticity. */
function ehms_public_verify($token, $ip)
{
	$msg = rate_limit_hit('public_verify', (string)$ip, 60, 15);
	if ($msg !== '') { throw new ApiError(429, 'rate_limited', 'Too many lookups. Try again later.'); }
	$s = preg_match('/^[a-f0-9]{24}$/', (string)$token) ? hone("select * from pack_serial where qr_token=?", array((string)$token)) : null;
	if (!$s) { throw new ApiError(404, 'not_found', 'This code was not recognised.'); }
	$now = ehms_utc_now();
	hq("update pack_serial set scans=scans+1, first_scan_at=coalesce(first_scan_at,?), last_scan_at=?, flagged=if(scans+1>=?,1,flagged) where id=?", array($now, $now, EHMS_SCAN_FLAG_AT, (int)$s['id']));
	$s = hone("select * from pack_serial where id=?", array((int)$s['id']));
	$run = hone(EHMS_RUN_SELECT . " where r.id=?", array((int)$s['run_id']));
	$counties = array(); $purchased = false;
	ehms_lot_origin($run['bulk_lot_id'], $counties, $purchased);
	$ok = $run['fin_status'] === 'released';
	return array('serial' => $s['serial'], 'product' => $run['sku_name'], 'pack_size_g' => (int)$run['pack_size_g'], 'batch' => $run['no'], 'packed_on' => $run['packed_on'], 'best_before' => $run['expiry_on'],
		'status' => $ok ? 'approved' : ($run['fin_status'] === 'recalled' ? 'recalled' : 'not_approved'),
		'origin' => array('counties' => array_keys($counties), 'includes_purchased_honey' => $purchased),
		'times_scanned' => (int)$s['scans'], 'flagged_for_review' => (bool)$s['flagged'],
		'notice' => 'This confirms the code matches a recorded Evesam Honey batch. It does not prove the physical pack is genuine.');
}
