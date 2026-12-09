<?php
/* Phase 7E: traceability and recall (FR-20). Upward: finished serial -> packaging run -> bulk lot -> processing inputs (blends) -> harvest or procurement -> hive/farm.
   Downward: any lot, harvest or delivery -> every lot made from it -> customers who received it. Internal only: it includes farm and hive references. */

function ehms_trace_lot_brief($lot)
{
	return array('uuid' => $lot['uuid'], 'lot_no' => $lot['lot_no'], 'batch_no' => $lot['batch_no'], 'item' => $lot['item'], 'status' => $lot['status'], 'source_type' => $lot['source_type'], 'on_hand' => ehms_stock_balance($lot['id']), 'unit' => $lot['unit']);
}

function ehms_trace_up_node($lotId, $depth = 0)
{
	$lot = hone("select * from stock_lot where id=?", array((int)$lotId));
	if (!$lot) { return null; }
	$n = ehms_trace_lot_brief($lot); $n['origin'] = null; $n['inputs'] = array();
	if ($depth > 12) { return $n; }
	if ($lot['source_type'] === 'harvest') {
		$h = hone("select x.batch_no,x.harvested_on,h.uuid hive_uuid,a.uuid apiary_uuid,fm.uuid farm_uuid,fm.county from harvest x join beehive h on h.id=x.hive_id join apiary a on a.id=h.apiaryid join farm fm on fm.id=a.farmid where x.uuid=?", array($lot['source_uuid']));
		$n['origin'] = $h ? array('type' => 'harvest', 'harvest_uuid' => $lot['source_uuid'], 'harvest_batch' => $h['batch_no'], 'harvested_on' => $h['harvested_on'], 'hive_uuid' => $h['hive_uuid'], 'apiary_uuid' => $h['apiary_uuid'], 'farm_uuid' => $h['farm_uuid'], 'county' => $h['county']) : array('type' => 'harvest', 'harvest_uuid' => $lot['source_uuid']);
	} elseif ($lot['source_type'] === 'procurement') {
		$d = hone("select d.no,d.delivery_date,d.unit_price,s.uuid su,s.name sn from procurement_delivery d join supplier s on s.id=d.supplier_id where d.uuid=?", array($lot['source_uuid']));
		$n['origin'] = $d ? array('type' => 'procurement', 'delivery_uuid' => $lot['source_uuid'], 'delivery_no' => $d['no'], 'delivery_date' => $d['delivery_date'], 'supplier_uuid' => $d['su'], 'supplier_name' => $d['sn']) : array('type' => 'procurement');
	} elseif ($lot['source_type'] === 'processing') {
		$w = hone("select id,no,family,completed_at from work_order where uuid=?", array($lot['source_uuid']));
		if ($w) {
			$n['origin'] = array('type' => 'processing', 'work_order_uuid' => $lot['source_uuid'], 'work_order_no' => $w['no'], 'completed_at' => $w['completed_at']);
			foreach (hq("select lot_id,qty_kg from work_order_input where work_order_id=? order by id", array((int)$w['id'])) as $i) { $c = ehms_trace_up_node($i['lot_id'], $depth + 1); $c['used_kg'] = (float)$i['qty_kg']; $n['inputs'][] = $c; }
		}
	} elseif ($lot['source_type'] === 'packaging') {
		$r = hone("select r.id,r.no,r.packed_on,r.bulk_lot_id,r.material_lot_id,r.bulk_kg,s.code from packaging_run r join sku s on s.id=r.sku_id where r.uuid=?", array($lot['source_uuid']));
		if ($r) {
			$n['origin'] = array('type' => 'packaging', 'run_uuid' => $lot['source_uuid'], 'run_no' => $r['no'], 'packed_on' => $r['packed_on'], 'sku' => $r['code']);
			$c = ehms_trace_up_node($r['bulk_lot_id'], $depth + 1); $c['used_kg'] = (float)$r['bulk_kg']; $n['inputs'][] = $c;
			$m = hone("select * from stock_lot where id=?", array((int)$r['material_lot_id']));
			if ($m) { $n['packaging_material'] = array('lot_no' => $m['lot_no'], 'name' => $m['batch_no']); }
		}
	}
	return $n;
}

function ehms_trace_serial($serial)
{
	$s = hone("select * from pack_serial where serial=?", array((string)$serial));
	if (!$s) { throw new ApiError(404, 'not_found', 'Serial not found.'); }
	$run = hone(EHMS_RUN_SELECT . " where r.id=?", array((int)$s['run_id']));
	return array('serial' => $s['serial'], 'times_scanned' => (int)$s['scans'], 'flagged_for_review' => (bool)$s['flagged'], 'run' => ehms_run_view($run),
		'trace' => ehms_trace_up_node($s['finished_lot_id']), 'distribution' => ehms_lot_distribution(array((int)$s['finished_lot_id'])));
}

/* The lot itself plus every lot made from it, following processing outputs and packaging runs. */
function ehms_lot_descendants($rootIds)
{
	$seen = array(); $queue = array_map('intval', $rootIds);
	while ($queue) {
		$id = array_shift($queue);
		if (isset($seen[$id])) { continue; }
		$seen[$id] = true;
		foreach (hq("select o.lot_id from work_order_output o join work_order_input i on i.work_order_id=o.work_order_id where i.lot_id=?", array($id)) as $c) { $queue[] = (int)$c['lot_id']; }
		foreach (hq("select finished_lot_id from packaging_run where bulk_lot_id=?", array($id)) as $c) { $queue[] = (int)$c['finished_lot_id']; }
		if (count($seen) > 2000) { break; }
	}
	return array_keys($seen);
}

/* Customers who received packs from these finished lots, from dispatched orders. */
function ehms_lot_distribution($lotIds)
{
	if (!$lotIds) { return array(); }
	$in = implode(',', array_map('intval', $lotIds));
	return array_map(function ($r) { return array('order_uuid' => $r['ouuid'], 'order_no' => $r['ono'], 'customer_uuid' => $r['cuuid'], 'customer_name' => $r['cname'], 'customer_phone' => $r['cphone'], 'lot_no' => $r['lot_no'], 'packs' => (int)$r['qty'], 'returned' => (int)$r['returned_qty'], 'dispatched_at' => $r['dispatched_at']); },
		hq("select o.uuid ouuid,o.no ono,c.uuid cuuid,c.name cname,c.phone cphone,l.lot_no,x.qty,x.returned_qty,o.dispatched_at from sales_reservation x join sales_order o on o.id=x.order_id join customer c on c.id=o.customer_id join stock_lot l on l.id=x.lot_id where x.lot_id in ($in) and x.state='dispatched' order by o.id"));
}

function ehms_trace_roots($kind, $uuid)
{
	if (!ehms_is_uuid((string)$uuid)) { throw new ApiError(404, 'not_found', 'Not found.'); }
	$uuid = strtolower((string)$uuid);
	if ($kind === 'lots') { return array((int)ehms_lot_get($uuid)['id']); }
	if ($kind === 'harvests') { $r = hq("select id from stock_lot where source_type='harvest' and source_uuid=?", array($uuid)); }
	elseif ($kind === 'deliveries') { $r = hq("select id from stock_lot where source_type='procurement' and source_uuid=?", array($uuid)); }
	else { throw new ApiError(404, 'not_found', 'Unknown endpoint.'); }
	if (!$r) { throw new ApiError(404, 'not_found', 'Nothing recorded for this reference.'); }
	return array_map(function ($x) { return (int)$x['id']; }, $r);
}

function ehms_trace_down($kind, $uuid)
{
	$roots = ehms_trace_roots($kind, $uuid);
	$ids = ehms_lot_descendants($roots);
	$lots = array_map(function ($id) { return ehms_trace_lot_brief(hone("select * from stock_lot where id=?", array((int)$id))); }, $ids);
	$fin = array();
	foreach ($ids as $id) { if (hone("select id from stock_lot where id=? and item='finished'", array((int)$id))) { $fin[] = $id; } }
	return array('roots' => count($roots), 'lots' => $lots, 'finished_packs_on_hand' => (int)array_sum(array_map(function ($id) { return ehms_stock_balance($id); }, $fin)), 'distribution' => ehms_lot_distribution($fin));
}

/* ---- recalls ---- */

const EHMS_RECALL_ACTIONS = array('customer_notified', 'stock_retrieved', 'stock_disposed', 'note');

function ehms_recall_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone("select r.*,l.uuid root_uuid,l.lot_no root_lot_no from recall r join stock_lot l on l.id=r.root_lot_id where r.uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Recall not found.'); }
	return $r;
}

function ehms_recall_view($r, $detail = true)
{
	$v = array('uuid' => $r['uuid'], 'number' => $r['no'], 'status' => $r['status'], 'reason' => $r['reason'], 'root_lot' => array('uuid' => $r['root_uuid'], 'lot_no' => $r['root_lot_no']), 'created_at' => $r['created_at'], 'closed_at' => $r['closed_at'], 'close_note' => $r['close_note']);
	if ($detail) {
		$lots = hq("select rl.lot_id,rl.previous_status,rl.qty_on_hand,l.uuid,l.lot_no,l.item,l.status,l.unit from recall_lot rl join stock_lot l on l.id=rl.lot_id where rl.recall_id=? order by rl.id", array((int)$r['id']));
		$v['lots'] = array_map(function ($l) { return array('uuid' => $l['uuid'], 'lot_no' => $l['lot_no'], 'item' => $l['item'], 'unit' => $l['unit'], 'previous_status' => $l['previous_status'], 'status' => $l['status'], 'qty_at_recall' => (float)$l['qty_on_hand'], 'on_hand_now' => ehms_stock_balance($l['lot_id'])); }, $lots);
		$ids = array_map(function ($l) { return (int)$l['lot_id']; }, $lots);
		$v['distribution'] = ehms_lot_distribution($ids);
		$v['blocked_orders'] = $ids ? array_map(function ($o) { return array('order_uuid' => $o['uuid'], 'order_no' => $o['no'], 'status' => $o['status']); }, hq("select distinct o.uuid,o.no,o.status from sales_reservation x join sales_order o on o.id=x.order_id where x.lot_id in (" . implode(',', $ids) . ") and x.state='reserved'")) : array();
		$v['actions'] = hq("select a.uuid,a.action,a.note,a.created_at,l.lot_no from recall_action a left join stock_lot l on l.id=a.lot_id where a.recall_id=? order by a.id", array((int)$r['id']));
	}
	return $v;
}

function ehms_recall_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['status'])) { $w .= " and r.status=?"; $p[] = (string)$q['status']; }
	$total = (int)hone("select count(*) c from recall r" . $w, $p)['c'];
	$rows = hq("select r.*,l.uuid root_uuid,l.lot_no root_lot_no from recall r join stock_lot l on l.id=r.root_lot_id" . $w . " order by r.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map(function ($r) { return ehms_recall_view($r, false); }, $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_recall_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters).'; }
	ehms_fw_err($err);
	$root = ehms_lot_get(isset($in['lot_uuid']) ? (string)$in['lot_uuid'] : '');
	$hash = ehms_fw_hash('recall', array($root['uuid'], $reason));
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select id,request_hash from recall where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'A recall with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_recall_view(ehms_recall_get($uuid)), true);
		}
		$r = hq("insert into recall (uuid,root_lot_id,reason,request_hash,created_by,created_at) values (?,?,?,?,?,?)", array($uuid, (int)$root['id'], $reason, $hash, (int)$actor['id'], ehms_utc_now()));
		$id = (int)$r[1];
		hq("update recall set no=? where id=?", array(sprintf('RC%06d', $id), $id));
		foreach (ehms_lot_descendants(array((int)$root['id'])) as $lotId) {
			$cur = hone("select id,status from stock_lot where id=? for update", array($lotId));
			hq("insert into recall_lot (recall_id,lot_id,previous_status,qty_on_hand) values (?,?,?,?)", array($id, $lotId, $cur['status'], ehms_stock_balance($lotId)));
			if (in_array($cur['status'], array('quarantine', 'released'), true)) { ehms_lot_set_status_in_tx($actor, $lotId, 'recalled', 'recall', $reason, null); }
		}
		ehms_audit($actor, 'recall.open', 'recall', $uuid, array('root_lot' => $root['uuid'], 'reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_recall_view(ehms_recall_get($uuid)), false);
}

function ehms_recall_action($actor, $uuid, $in, $ip)
{
	$rc = ehms_recall_get($uuid);
	$err = array();
	$au = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($au)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$action = isset($in['action']) ? $in['action'] : '';
	if (!in_array($action, EHMS_RECALL_ACTIONS, true)) { $err['action'] = 'Use ' . implode(', ', EHMS_RECALL_ACTIONS) . '.'; }
	$note = ehms_fw_text($in, 'note', 500, $err);
	$lotId = null;
	if (!empty($in['lot_uuid'])) {
		$l = ehms_is_uuid((string)$in['lot_uuid']) ? hone("select l.id from stock_lot l join recall_lot rl on rl.lot_id=l.id where l.uuid=? and rl.recall_id=?", array(strtolower((string)$in['lot_uuid']), (int)$rc['id'])) : null;
		if (!$l) { $err['lot_uuid'] = 'This lot is not part of the recall.'; } else { $lotId = (int)$l['id']; }
	}
	if (in_array($action, array('stock_retrieved', 'stock_disposed'), true) && $lotId === null && !isset($err['lot_uuid'])) { $err['lot_uuid'] = 'Name the lot.'; }
	ehms_fw_err($err);
	$hash = ehms_fw_hash('rca', array($rc['uuid'], $action, $note, $lotId));
	$dup = hone("select request_hash,recall_id from recall_action where uuid=?", array($au));
	if ($dup) {
		if ($dup['request_hash'] !== $hash || (int)$dup['recall_id'] !== (int)$rc['id']) { throw new ApiError(409, 'uuid_conflict', 'An action with this UUID already exists with different content.'); }
		return array(ehms_recall_view($rc), true);
	}
	if ($rc['status'] !== 'open') { throw new ApiError(422, 'recall_closed', 'This recall is closed.'); }
	hq("insert into recall_action (uuid,recall_id,lot_id,action,note,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?)", array($au, (int)$rc['id'], $lotId, $action, $note, $hash, (int)$actor['id'], ehms_utc_now()));
	ehms_audit($actor, 'recall.action', 'recall', $rc['uuid'], array('action' => $action), $ip);
	return array(ehms_recall_view(ehms_recall_get($uuid)), false);
}

/* A recall can close only when every affected lot that still holds stock has a retrieval or disposal recorded against it. */
function ehms_recall_close($actor, $uuid, $in, $ip)
{
	$rc = ehms_recall_get($uuid);
	$note = trim((string)(isset($in['note']) ? $in['note'] : ''));
	if (mb_strlen($note) < 5 || mb_strlen($note) > 255) { ehms_fw_err(array('note' => 'Give a closing note (5-255 characters).')); }
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select status from recall where id=? for update", array((int)$rc['id']));
		if ($cur['status'] === 'closed') { $db->commit(); return ehms_recall_view(ehms_recall_get($uuid)); }
		$open = array();
		foreach (hq("select rl.lot_id,l.lot_no from recall_lot rl join stock_lot l on l.id=rl.lot_id where rl.recall_id=?", array((int)$rc['id'])) as $l) {
			if (ehms_stock_balance($l['lot_id']) > 0.004 && !hone("select id from recall_action where recall_id=? and lot_id=? and action in ('stock_retrieved','stock_disposed')", array((int)$rc['id'], (int)$l['lot_id']))) { $open[] = $l['lot_no']; }
		}
		if ($open) { throw new ApiError(422, 'recall_open_items', 'These lots still hold stock with no retrieval or disposal recorded.', array('lots' => $open)); }
		hq("update recall set status='closed', closed_by=?, closed_at=?, close_note=? where id=?", array((int)$actor['id'], ehms_utc_now(), $note, (int)$rc['id']));
		ehms_audit($actor, 'recall.close', 'recall', $rc['uuid'], array('note' => $note), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_recall_view(ehms_recall_get($uuid));
}
