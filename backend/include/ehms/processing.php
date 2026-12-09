<?php
/* Phase 7B: processing work orders (FR-15). Inputs must be released lots; stock is issued when the order starts; outputs become quarantined bulk lots.
   Mass balance: input = output + declared loss within the approved tolerance, otherwise completion is refused. */

const EHMS_WO_STEPS = array('extraction', 'filtering', 'settling', 'blending', 'other');
const EHMS_WO_FAMILY_ITEMS = array('honey' => array('raw_honey', 'bulk_honey'), 'wax' => array('raw_wax'));

function ehms_processing_settings()
{
	$o = array();
	foreach (hq("select name,value,provisional,reason,updated_at from processing_setting order by name") as $r) { $o[$r['name']] = array('value' => (float)$r['value'], 'provisional' => (bool)$r['provisional'], 'reason' => $r['reason'], 'updated_at' => $r['updated_at']); }
	return $o;
}

function ehms_processing_settings_update($actor, $in, $ip)
{
	$cur = ehms_processing_settings();
	$vals = isset($in['settings']) && is_array($in['settings']) ? $in['settings'] : array();
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	$err = array();
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters), for example who approved the tolerance.'; }
	if (!$vals) { $err['settings'] = 'Send the settings to confirm or change.'; }
	foreach ($vals as $k => $v) {
		if (!isset($cur[$k])) { $err[$k] = 'Unknown setting.'; continue; }
		if (!is_numeric($v) || $v < 0 || $v > 20) { $err[$k] = 'Must be a percentage from 0 to 20.'; }
	}
	ehms_fw_err($err);
	foreach ($vals as $k => $v) { hq("update processing_setting set value=?, provisional=0, reason=?, updated_by=?, updated_at=? where name=?", array(round((float)$v, 2), $reason, (int)$actor['id'], ehms_utc_now(), $k)); }
	ehms_audit($actor, 'processing.settings', 'processing', null, array('settings' => $vals, 'reason' => $reason), $ip);
	return ehms_processing_settings();
}

function ehms_wo_get($uuid)
{
	$r = ehms_is_uuid($uuid) ? hone("select * from work_order where uuid=?", array(strtolower($uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Work order not found.'); }
	return $r;
}

function ehms_wo_view($r, $detail = true)
{
	$v = array('uuid' => $r['uuid'], 'number' => $r['no'], 'status' => $r['status'], 'family' => $r['family'], 'planned_on' => $r['planned_on'], 'operator' => $r['operator'], 'notes' => $r['notes'],
		'input_kg' => (float)$r['input_kg'], 'output_kg' => $r['output_kg'] === null ? null : (float)$r['output_kg'], 'loss_kg' => $r['loss_kg'] === null ? null : (float)$r['loss_kg'],
		'yield_pct' => $r['yield_pct'] === null ? null : (float)$r['yield_pct'], 'tolerance_pct' => $r['tolerance_pct'] === null ? null : (float)$r['tolerance_pct'],
		'started_at' => $r['started_at'], 'completed_at' => $r['completed_at'], 'cancel_reason' => $r['cancel_reason']);
	if ($detail) {
		$v['inputs'] = array_map(function ($i) { return array('lot_uuid' => $i['uuid'], 'lot_no' => $i['lot_no'], 'batch_no' => $i['batch_no'], 'item' => $i['item'], 'location' => $i['code'], 'qty_kg' => (float)$i['qty_kg']); },
			hq("select l.uuid,l.lot_no,l.batch_no,l.item,s.code,i.qty_kg from work_order_input i join stock_lot l on l.id=i.lot_id join stock_location s on s.id=i.location_id where i.work_order_id=? order by i.id", array((int)$r['id'])));
		$v['outputs'] = array_map(function ($i) { return array('lot_uuid' => $i['uuid'], 'lot_no' => $i['lot_no'], 'item' => $i['item'], 'qty_kg' => (float)$i['qty_kg']); },
			hq("select l.uuid,l.lot_no,l.item,o.qty_kg from work_order_output o join stock_lot l on l.id=o.lot_id where o.work_order_id=? order by o.id", array((int)$r['id'])));
		$v['steps'] = hq("select uuid,kind,performed_on,operator,notes from work_order_step where work_order_id=? order by id", array((int)$r['id']));
	}
	return $v;
}

function ehms_wo_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['status'])) { $w .= " and status=?"; $p[] = (string)$q['status']; }
	$total = (int)hone("select count(*) c from work_order" . $w, $p)['c'];
	$rows = hq("select * from work_order" . $w . " order by id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map(function ($r) { return ehms_wo_view($r, false); }, $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* Validates the input lots: released, one family, enough stock where they sit. */
function ehms_wo_check_inputs($inputs, &$family)
{
	if (!is_array($inputs) || !$inputs) { ehms_fw_err(array('inputs' => 'Select at least one released input lot.')); }
	$err = array(); $rows = array(); $seen = array(); $family = null;
	foreach ($inputs as $i => $in) {
		$k = "inputs.$i";
		$lot = is_array($in) && isset($in['lot_uuid']) && ehms_is_uuid((string)$in['lot_uuid']) ? hone("select * from stock_lot where uuid=?", array(strtolower((string)$in['lot_uuid']))) : null;
		if (!$lot) { $err[$k] = 'Lot not found.'; continue; }
		if (isset($seen[$lot['id']])) { $err[$k] = 'The same lot is listed twice.'; continue; }
		$seen[$lot['id']] = true;
		$qty = ehms_lc_decimal(isset($in['qty_kg']) ? $in['qty_kg'] : null);
		if ($qty === null || $qty <= 0) { $err[$k] = 'Quantity must be a positive number.'; continue; }
		$fam = null;
		foreach (EHMS_WO_FAMILY_ITEMS as $f => $items) { if (in_array($lot['item'], $items, true)) { $fam = $f; } }
		if ($fam === null) { $err[$k] = 'Only raw/bulk honey and raw wax can be processed.'; continue; }
		if ($family !== null && $family !== $fam) { $err[$k] = 'Honey and wax cannot be mixed in one work order.'; continue; }
		$family = $fam;
		if ($lot['status'] !== 'released') { $err[$k] = 'Lot ' . $lot['lot_no'] . ' is ' . $lot['status'] . '; only released lots can be processed.'; continue; }
		$locId = ehms_stock_loc(isset($in['location']) ? (string)$in['location'] : 'MAIN');
		$avail = ehms_stock_balance($lot['id'], $locId);
		if ($qty > $avail + 0.004) { $err[$k] = 'Only ' . number_format($avail, 2, '.', '') . ' kg of ' . $lot['lot_no'] . ' is available at that location.'; continue; }
		$rows[] = array('lot' => $lot, 'location_id' => $locId, 'qty' => $qty);
	}
	ehms_fw_err($err);
	return $rows;
}

function ehms_wo_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['planned_on']) && $in['planned_on'] !== '' ? $in['planned_on'] : $today;
	if (!ehms_lc_valid_date($on)) { $err['planned_on'] = 'Enter a valid date.'; }
	$operator = ehms_fw_text($in, 'operator', 80, $err); $notes = ehms_fw_text($in, 'notes', 500, $err);
	ehms_fw_err($err);
	$inputs = isset($in['inputs']) ? $in['inputs'] : null;
	$hash = ehms_fw_hash('wo', array($on, $operator, $notes, $inputs));
	$dup = hone("select * from work_order where uuid=?", array($uuid));
	if ($dup) {
		if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'A work order with this UUID already exists with different content.'); }
		return array(ehms_wo_view($dup), true);
	}
	$rows = ehms_wo_check_inputs($inputs, $family);
	$total = 0; foreach ($rows as $r) { $total += $r['qty']; }
	$db = honey_db(); $db->begin_transaction();
	try {
		$r = hq("insert into work_order (uuid,family,planned_on,operator,notes,input_kg,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?)", array($uuid, $family, $on, $operator, $notes, round($total, 2), $hash, (int)$actor['id'], ehms_utc_now()));
		$id = (int)$r[1];
		hq("update work_order set no=? where id=?", array(sprintf('WO%06d', $id), $id));
		foreach ($rows as $x) { hq("insert into work_order_input (work_order_id,lot_id,location_id,qty_kg) values (?,?,?,?)", array($id, (int)$x['lot']['id'], $x['location_id'], $x['qty'])); }
		ehms_audit($actor, 'processing.create', 'work_order', $uuid, array('input_kg' => round($total, 2)), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_wo_view(ehms_wo_get($uuid)), false);
}

/* Starting issues the inputs from stock. Everything is re-checked under lock; any shortage rolls the whole start back. */
function ehms_wo_start($actor, $uuid, $ip)
{
	$wo = ehms_wo_get($uuid);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from work_order where id=? for update", array((int)$wo['id']));
		if ($cur['status'] === 'in_progress') { $db->commit(); return ehms_wo_view(ehms_wo_get($uuid)); }
		if ($cur['status'] !== 'draft') { throw new ApiError(422, 'invalid_work_order_status', 'This work order is ' . $cur['status'] . '.'); }
		foreach (hq("select i.*,l.status lot_status,l.lot_no from work_order_input i join stock_lot l on l.id=i.lot_id where i.work_order_id=? order by i.id", array((int)$wo['id'])) as $i) {
			if ($i['lot_status'] !== 'released') { throw new ApiError(422, 'lot_not_released', 'Lot ' . $i['lot_no'] . ' is no longer released.'); }
			ehms_stock_post_in_tx($actor, (int)$i['lot_id'], (int)$i['location_id'], 'issue', -(float)$i['qty_kg'], 'workorder', $wo['uuid']);
		}
		hq("update work_order set status='in_progress', started_at=? where id=?", array(ehms_utc_now(), (int)$wo['id']));
		ehms_audit($actor, 'processing.start', 'work_order', $wo['uuid'], array(), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_wo_view(ehms_wo_get($uuid));
}

function ehms_wo_step($actor, $uuid, $in, $ip)
{
	$wo = ehms_wo_get($uuid);
	$err = array();
	$su = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($su)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$kind = isset($in['kind']) ? $in['kind'] : '';
	if (!in_array($kind, EHMS_WO_STEPS, true)) { $err['kind'] = 'Use extraction, filtering, settling, blending or other.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['performed_on']) && $in['performed_on'] !== '' ? $in['performed_on'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['performed_on'] = 'Enter a valid date that is not in the future.'; }
	$operator = ehms_fw_text($in, 'operator', 80, $err); $notes = ehms_fw_text($in, 'notes', 500, $err);
	ehms_fw_err($err);
	$hash = ehms_fw_hash('wos', array($wo['uuid'], $kind, $on, $operator, $notes));
	$dup = hone("select * from work_order_step where uuid=?", array($su));
	if ($dup) {
		if ($dup['request_hash'] !== $hash || (int)$dup['work_order_id'] !== (int)$wo['id']) { throw new ApiError(409, 'uuid_conflict', 'A step with this UUID already exists with different content.'); }
		return array(ehms_wo_view(ehms_wo_get($uuid)), true);
	}
	if ($wo['status'] !== 'in_progress') { throw new ApiError(422, 'invalid_work_order_status', 'Steps can only be recorded while the work order is in progress.'); }
	hq("insert into work_order_step (uuid,work_order_id,kind,performed_on,operator,notes,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?)", array($su, (int)$wo['id'], $kind, $on, $operator, $notes, $hash, (int)$actor['id'], ehms_utc_now()));
	ehms_audit($actor, 'processing.step', 'work_order', $wo['uuid'], array('kind' => $kind), $ip);
	return array(ehms_wo_view(ehms_wo_get($uuid)), false);
}

function ehms_wo_complete($actor, $uuid, $in, $ip)
{
	$wo = ehms_wo_get($uuid);
	$err = array();
	$outs = isset($in['outputs']) && is_array($in['outputs']) ? $in['outputs'] : array();
	if (!$outs) { $err['outputs'] = 'Record at least one output quantity.'; }
	$sum = 0; $clean = array();
	foreach ($outs as $i => $o) {
		$q = ehms_lc_decimal(is_array($o) && isset($o['qty_kg']) ? $o['qty_kg'] : null);
		if ($q === null || $q <= 0) { $err["outputs.$i"] = 'Quantity must be a positive number.'; continue; }
		$clean[] = $q; $sum += $q;
	}
	$loss = ehms_lc_decimal(isset($in['loss_kg']) ? $in['loss_kg'] : 0);
	if ($loss === null) { $err['loss_kg'] = 'Loss must be a non-negative number.'; }
	ehms_fw_err($err);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from work_order where id=? for update", array((int)$wo['id']));
		if ($cur['status'] === 'completed') { $db->commit(); return array(ehms_wo_view(ehms_wo_get($uuid)), true); }
		if ($cur['status'] !== 'in_progress') { throw new ApiError(422, 'invalid_work_order_status', 'Only a work order in progress can be completed (this one is ' . $cur['status'] . ').'); }
		$tol = (float)hone("select value v from processing_setting where name='mass_balance_tolerance_pct'")['v'];
		$input = (float)$cur['input_kg'];
		$diff = round($input - $sum - $loss, 2);
		$allowed = round($input * $tol / 100, 2);
		if (abs($diff) > $allowed + 0.004) {
			throw new ApiError(422, 'mass_balance_failed', 'Input does not equal output plus loss within the approved tolerance.', array('input_kg' => $input, 'output_kg' => round($sum, 2), 'loss_kg' => $loss, 'difference_kg' => $diff, 'tolerance_kg' => $allowed, 'tolerance_pct' => $tol));
		}
		$item = $cur['family'] === 'honey' ? 'bulk_honey' : 'bulk_wax';
		$prod = ehms_stock_loc('PROD');
		foreach ($clean as $q) {
			$lot = ehms_stock_lot_create_in_tx($item, 'processing', $cur['uuid'], $cur['no']);
			ehms_stock_post_in_tx($actor, $lot, $prod, 'production', $q, 'workorder', $cur['uuid']);
			hq("insert into work_order_output (work_order_id,lot_id,qty_kg) values (?,?,?)", array((int)$cur['id'], $lot, $q));
		}
		hq("update work_order set status='completed', output_kg=?, loss_kg=?, yield_pct=?, tolerance_pct=?, completed_at=? where id=?", array(round($sum, 2), $loss, $input > 0 ? round($sum / $input * 100, 2) : null, $tol, ehms_utc_now(), (int)$cur['id']));
		ehms_audit($actor, 'processing.complete', 'work_order', $cur['uuid'], array('output_kg' => round($sum, 2), 'loss_kg' => $loss, 'difference_kg' => $diff), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_wo_view(ehms_wo_get($uuid)), false);
}

/* A draft is simply cancelled; an order in progress gets its issued stock put back by compensating ledger rows. */
function ehms_wo_cancel($actor, $uuid, $in, $ip)
{
	$wo = ehms_wo_get($uuid);
	$reason = ehms_quality_reason($in);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from work_order where id=? for update", array((int)$wo['id']));
		if ($cur['status'] === 'cancelled') { $db->commit(); return ehms_wo_view(ehms_wo_get($uuid)); }
		if (!in_array($cur['status'], array('draft', 'in_progress'), true)) { throw new ApiError(422, 'invalid_work_order_status', 'A ' . $cur['status'] . ' work order cannot be cancelled.'); }
		if ($cur['status'] === 'in_progress') {
			foreach (hq("select * from work_order_input where work_order_id=? order by id", array((int)$cur['id'])) as $i) {
				ehms_stock_post_in_tx($actor, (int)$i['lot_id'], (int)$i['location_id'], 'issue_undo', (float)$i['qty_kg'], 'workorder', $cur['uuid'], $reason);
			}
		}
		hq("update work_order set status='cancelled', cancel_reason=? where id=?", array($reason, (int)$cur['id']));
		ehms_audit($actor, 'processing.cancel', 'work_order', $cur['uuid'], array('reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_wo_view(ehms_wo_get($uuid));
}
