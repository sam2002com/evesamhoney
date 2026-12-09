<?php
/* Phase 7: stock lots and the immutable ledger (FR-17). A lot's quantity is the sum of its ledger rows; rows are only ever inserted.
   Negative stock is impossible: every outgoing row locks the lot and checks the balance at that location first. */

const EHMS_STOCK_ITEMS = array('raw_honey', 'raw_wax', 'bulk_honey', 'bulk_wax', 'packaging', 'finished');
const EHMS_LOT_STATUSES = array('quarantine', 'released', 'rejected', 'recalled', 'closed');

function ehms_stock_loc($code)
{
	$r = hone("select id from stock_location where code=? and active=1", array(strtoupper((string)$code)));
	if (!$r) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('location' => 'Unknown stock location.')); }
	return (int)$r['id'];
}

function ehms_stock_lot_create_in_tx($item, $sourceType, $sourceUuid, $batchNo, $status = 'quarantine', $expiry = null, $unit = 'kg')
{
	$uuid = ehms_new_uuid();
	$r = hq("insert into stock_lot (uuid,lot_no,batch_no,item,source_type,source_uuid,status,expiry_on,unit,created_at) values (?,?,?,?,?,?,?,?,?,?)",
		array($uuid, 'TMP' . substr($uuid, 0, 12), $batchNo, $item, $sourceType, $sourceUuid, $status, $expiry, $unit, ehms_utc_now()));
	$id = (int)$r[1];
	hq("update stock_lot set lot_no=? where id=?", array(sprintf('L%s-%06d', gmdate('Y'), $id), $id));
	return $id;
}

function ehms_stock_balance($lotId, $locationId = null)
{
	$q = "select coalesce(sum(qty_kg),0) q from stock_ledger where lot_id=?"; $p = array((int)$lotId);
	if ($locationId !== null) { $q .= " and location_id=?"; $p[] = (int)$locationId; }
	return round((float)hone($q, $p)['q'], 2);
}

/* Appends one ledger row inside the caller's transaction. A repeat of the same (lot, kind, reference, location) returns the first row. */
function ehms_stock_post_in_tx($actor, $lotId, $locationId, $kind, $qty, $refType, $refUuid, $reason = null)
{
	$lot = hone("select id,item from stock_lot where id=? for update", array((int)$lotId));
	$dup = hone("select id from stock_ledger where lot_id=? and kind=? and ref_type=? and ref_uuid=? and location_id=?", array((int)$lotId, $kind, $refType, $refUuid, (int)$locationId));
	if ($dup) { return array((int)$dup['id'], true); }
	$qty = round((float)$qty, 2);
	if ($qty == 0) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array('qty_kg' => 'Quantity cannot be zero.')); }
	if ($qty < 0 && ehms_stock_balance($lotId, $locationId) + $qty < -0.004) {
		throw new ApiError(422, 'insufficient_stock', 'Not enough stock in this lot at that location.', array('available_kg' => ehms_stock_balance($lotId, $locationId)));
	}
	$r = hq("insert into stock_ledger (uuid,lot_id,location_id,item,kind,qty_kg,ref_type,ref_uuid,reason,actor_client_id,created_at) values (?,?,?,?,?,?,?,?,?,?,?)",
		array(ehms_new_uuid(), (int)$lotId, (int)$locationId, $lot['item'], $kind, $qty, $refType, $refUuid, $reason, $actor ? (int)$actor['id'] : null, ehms_utc_now()));
	return array((int)$r[1], false);
}

/* Harvest receipt: one lot per item at the field location, in quarantine until quality releases it. */
function ehms_stock_receive_harvest_in_tx($actor, $harvestUuid, $batchNo, $honey, $wax)
{
	$field = ehms_stock_loc('FIELD');
	foreach (array('raw_honey' => $honey, 'raw_wax' => $wax) as $item => $qty) {
		if ($qty > 0) {
			$lot = ehms_stock_lot_create_in_tx($item, 'harvest', $harvestUuid, $batchNo);
			ehms_stock_post_in_tx($actor, $lot, $field, 'receipt', $qty, 'harvest', $harvestUuid);
		}
	}
}

/* Compensating reversal. Refused when the lot has already been consumed or moved, because stock would go negative. */
function ehms_stock_reverse_harvest_in_tx($actor, $harvestUuid, $reason)
{
	foreach (hq("select id,status from stock_lot where source_type='harvest' and source_uuid=? for update", array($harvestUuid)) as $lot) {
		foreach (hq("select location_id,sum(qty_kg) q from stock_ledger where lot_id=? group by location_id having q<>0", array((int)$lot['id'])) as $b) {
			try { ehms_stock_post_in_tx($actor, (int)$lot['id'], (int)$b['location_id'], 'reversal', -(float)$b['q'], 'harvest', $harvestUuid, $reason); }
			catch (ApiError $e) { if ($e->codeName === 'insufficient_stock') { throw new ApiError(422, 'stock_already_used', 'Part of this harvest has already been moved or used, so it cannot be reversed.'); } throw $e; }
		}
		ehms_lot_set_status_in_tx($actor, (int)$lot['id'], 'closed', 'harvest_reversed', $reason, null);
	}
}

/* Single place that changes a lot's status; every change leaves a lot_decision row. */
function ehms_lot_set_status_in_tx($actor, $lotId, $to, $action, $reason, $sampleId)
{
	$lot = hone("select status from stock_lot where id=? for update", array((int)$lotId));
	if ($lot['status'] === $to) { return; }
	hq("update stock_lot set status=? where id=?", array($to, (int)$lotId));
	hq("insert into lot_decision (uuid,lot_id,action,from_status,to_status,sample_id,reason,actor_client_id,created_at) values (?,?,?,?,?,?,?,?,?)",
		array(ehms_new_uuid(), (int)$lotId, $action, $lot['status'], $to, $sampleId, $reason, $actor ? (int)$actor['id'] : 0, ehms_utc_now()));
}

function ehms_lot_view($r)
{
	$bal = array();
	foreach (hq("select l.code,round(sum(g.qty_kg),2) q from stock_ledger g join stock_location l on l.id=g.location_id where g.lot_id=? group by l.code having q<>0 order by l.code", array((int)$r['id'])) as $b) { $bal[$b['code']] = (float)$b['q']; }
	return array('uuid' => $r['uuid'], 'lot_no' => $r['lot_no'], 'batch_no' => $r['batch_no'], 'item' => $r['item'], 'status' => $r['status'], 'source_type' => $r['source_type'], 'source_uuid' => $r['source_uuid'],
		'unit' => $r['unit'], 'qty_kg' => round(array_sum($bal), 2), 'locations' => $bal, 'expiry_on' => $r['expiry_on'], 'created_at' => $r['created_at']);
}

function ehms_lot_get($uuid)
{
	$r = ehms_is_uuid($uuid) ? hone("select * from stock_lot where uuid=?", array(strtolower($uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Lot not found.'); }
	return $r;
}

function ehms_lot_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	foreach (array('item' => 'l.item', 'status' => 'l.status', 'source_type' => 'l.source_type', 'batch_no' => 'l.batch_no', 'lot_no' => 'l.lot_no') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = (string)$q[$k]; } }
	if (!empty($q['in_stock'])) { $w .= " and (select coalesce(sum(qty_kg),0) from stock_ledger g where g.lot_id=l.id)>0"; }
	$total = (int)hone("select count(*) c from stock_lot l" . $w, $p)['c'];
	$rows = hq("select l.* from stock_lot l" . $w . " order by l.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_lot_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_lot_ledger($uuid)
{
	$lot = ehms_lot_get($uuid);
	return array('lot' => ehms_lot_view($lot), 'ledger' => array_map(function ($r) { $r['qty_kg'] = (float)$r['qty_kg']; return $r; },
		hq("select g.uuid,l.code location,g.kind,g.qty_kg,g.ref_type,g.ref_uuid,g.reason,g.created_at from stock_ledger g join stock_location l on l.id=g.location_id where g.lot_id=? order by g.id", array((int)$lot['id']))),
		'decisions' => hq("select action,from_status,to_status,reason,created_at from lot_decision where lot_id=? order by id", array((int)$lot['id'])));
}

function ehms_stock_transfer($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$qty = ehms_lc_decimal(isset($in['qty_kg']) ? $in['qty_kg'] : null);
	if ($qty === null || $qty <= 0) { $err['qty_kg'] = 'Quantity must be a positive number.'; }
	$from = isset($in['from']) ? strtoupper((string)$in['from']) : ''; $to = isset($in['to']) ? strtoupper((string)$in['to']) : '';
	if ($from === '' || $to === '' || $from === $to) { $err['to'] = 'Choose two different locations.'; }
	ehms_fw_err($err);
	$lot = ehms_lot_get(isset($in['lot_uuid']) ? (string)$in['lot_uuid'] : '');
	$a = ehms_stock_loc($from); $b = ehms_stock_loc($to);
	$db = honey_db(); $db->begin_transaction();
	try {
		if (in_array($lot['status'], array('closed', 'rejected'), true)) { throw new ApiError(422, 'lot_not_movable', 'A ' . $lot['status'] . ' lot cannot be transferred.'); }
		ehms_stock_post_in_tx($actor, $lot['id'], $a, 'transfer_out', -$qty, 'transfer', $uuid, isset($in['reason']) ? mb_substr((string)$in['reason'], 0, 255) : null);
		ehms_stock_post_in_tx($actor, $lot['id'], $b, 'transfer_in', $qty, 'transfer', $uuid, isset($in['reason']) ? mb_substr((string)$in['reason'], 0, 255) : null);
		ehms_audit($actor, 'stock.transfer', 'lot', $lot['uuid'], array('from' => $from, 'to' => $to, 'qty_kg' => $qty), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_lot_view(ehms_lot_get($lot['uuid']));
}

/* Stock count corrections: a signed quantity with a reason; never edits history. */
function ehms_stock_adjust($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$qty = isset($in['qty_kg']) && is_numeric($in['qty_kg']) ? round((float)$in['qty_kg'], 2) : null;
	if ($qty === null || $qty == 0) { $err['qty_kg'] = 'Give a non-zero signed quantity.'; }
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters).'; }
	ehms_fw_err($err);
	$lot = ehms_lot_get(isset($in['lot_uuid']) ? (string)$in['lot_uuid'] : '');
	$loc = ehms_stock_loc(isset($in['location']) ? (string)$in['location'] : '');
	$db = honey_db(); $db->begin_transaction();
	try {
		if ($lot['status'] === 'closed') { throw new ApiError(422, 'lot_not_movable', 'A closed lot cannot be adjusted.'); }
		ehms_stock_post_in_tx($actor, $lot['id'], $loc, 'adjustment', $qty, 'adjustment', $uuid, $reason);
		ehms_audit($actor, 'stock.adjust', 'lot', $lot['uuid'], array('qty_kg' => $qty, 'reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_lot_view(ehms_lot_get($lot['uuid']));
}

function ehms_stock_summary($actor)
{
	$conv = function ($r) { $r['qty_kg'] = (float)$r['qty_kg']; return $r; };
	$items = hq("select item, round(sum(qty_kg),2) qty_kg from stock_ledger group by item order by item");
	$byStatus = hq("select l.item, l.status, round(sum(g.qty_kg),2) qty_kg from stock_ledger g join stock_lot l on l.id=g.lot_id group by l.item, l.status having qty_kg<>0 order by l.item, l.status");
	$byLoc = hq("select g.item, c.code location, round(sum(g.qty_kg),2) qty_kg from stock_ledger g join stock_location c on c.id=g.location_id group by g.item, c.code having qty_kg<>0 order by g.item, c.code");
	$batches = hq("select l.batch_no, l.lot_no, l.uuid lot_uuid, l.item, l.status, l.source_type, round(sum(g.qty_kg),2) qty_kg from stock_lot l join stock_ledger g on g.lot_id=l.id group by l.id having qty_kg<>0 or l.status='closed' order by l.id desc limit 200");
	return array('items' => array_map($conv, $items), 'by_status' => array_map($conv, $byStatus), 'by_location' => array_map($conv, $byLoc), 'batches' => array_map($conv, $batches),
		'note' => 'Quantities are sums of the immutable stock ledger. Quarantined lots are not available for processing or sale until quality releases them.');
}
