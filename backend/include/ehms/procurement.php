<?php
/* Phase 7A: suppliers, procurement deliveries and payables (FR-13). Money is KES with two decimals. Payments are recorded; nothing is transferred. */

const EHMS_SUPPLIER_KINDS = array('farmer', 'trader', 'cooperative', 'other');
const EHMS_PAY_METHODS = array('cash', 'mpesa', 'bank', 'cheque', 'other');

function ehms_supplier_view($r)
{
	return array('uuid' => $r['uuid'], 'number' => $r['no'], 'name' => $r['name'], 'kind' => $r['kind'], 'phone' => $r['phone'], 'status' => $r['status'], 'farmer_uuid' => isset($r['farmer_uuid']) ? $r['farmer_uuid'] : null, 'created_at' => $r['created_at']);
}

function ehms_supplier_get($uuid)
{
	$r = ehms_is_uuid($uuid) ? hone("select s.*,f.uuid farmer_uuid from supplier s left join farmer f on f.id=s.farmer_id where s.uuid=?", array(strtolower($uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Supplier not found.'); }
	return $r;
}

function ehms_supplier_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['q'])) { $w .= " and (s.name like ? or s.no like ? or s.phone like ?)"; $l = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), trim((string)$q['q'])) . '%'; array_push($p, $l, $l, $l); }
	if (!empty($q['status'])) { $w .= " and s.status=?"; $p[] = (string)$q['status']; }
	$total = (int)hone("select count(*) c from supplier s" . $w, $p)['c'];
	$rows = hq("select s.*,f.uuid farmer_uuid from supplier s left join farmer f on f.id=s.farmer_id" . $w . " order by s.name limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_supplier_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_supplier_save($actor, $in, $ip, $existing = null)
{
	$err = array();
	$name = ehms_fw_text($in, 'name', 120, $err, $existing === null);
	$kind = isset($in['kind']) ? $in['kind'] : ($existing ? $existing['kind'] : 'farmer');
	if (!in_array($kind, EHMS_SUPPLIER_KINDS, true)) { $err['kind'] = 'Use farmer, trader, cooperative or other.'; }
	$phone = ehms_fw_text($in, 'phone', 20, $err);
	if ($phone !== null && !preg_match('/^\+?[0-9 ]{7,20}$/', $phone)) { $err['phone'] = 'Enter a valid phone number.'; }
	$farmerId = $existing ? $existing['farmer_id'] : null;
	if (!empty($in['farmer_uuid'])) {
		$f = ehms_is_uuid($in['farmer_uuid']) ? hone("select id from farmer where uuid=?", array(strtolower((string)$in['farmer_uuid']))) : null;
		if (!$f) { $err['farmer_uuid'] = 'Farmer not found.'; } else { $farmerId = (int)$f['id']; }
	}
	$status = $existing ? $existing['status'] : 'active';
	if (isset($in['status'])) { if (!in_array($in['status'], array('active', 'inactive'), true)) { $err['status'] = 'Use active or inactive.'; } else { $status = $in['status']; } }
	ehms_fw_err($err);
	if ($existing === null) {
		$uuid = ehms_new_uuid();
		$r = hq("insert into supplier (uuid,name,kind,farmer_id,phone,created_at) values (?,?,?,?,?,?)", array($uuid, $name, $kind, $farmerId, $phone, ehms_utc_now()));
		hq("update supplier set no=? where id=?", array(sprintf('S%06d', (int)$r[1]), (int)$r[1]));
		ehms_audit($actor, 'supplier.create', 'supplier', $uuid, array('name' => $name), $ip);
		return ehms_supplier_view(ehms_supplier_get($uuid));
	}
	hq("update supplier set name=?,kind=?,farmer_id=?,phone=?,status=? where id=?", array($name !== null ? $name : $existing['name'], $kind, $farmerId, $phone !== null ? $phone : $existing['phone'], $status, (int)$existing['id']));
	ehms_audit($actor, 'supplier.update', 'supplier', $existing['uuid'], array(), $ip);
	return ehms_supplier_view(ehms_supplier_get($existing['uuid']));
}

function ehms_delivery_view($r)
{
	$pay = hone("select p.uuid,p.amount,p.status,(select coalesce(sum(amount),0) from payable_payment where payable_id=p.id) paid from payable p where p.delivery_id=?", array((int)$r['id']));
	return array('uuid' => $r['uuid'], 'number' => $r['no'], 'supplier' => array('uuid' => $r['supplier_uuid'], 'name' => $r['supplier_name']), 'delivery_date' => $r['delivery_date'], 'item' => $r['item'],
		'gross_kg' => $r['gross_kg'] === null ? null : (float)$r['gross_kg'], 'net_kg' => (float)$r['net_kg'], 'unit_price' => (float)$r['unit_price'], 'amount' => (float)$r['amount'],
		'source_batch' => $r['source_batch'], 'status' => $r['status'], 'lot' => array('uuid' => $r['lot_uuid'], 'lot_no' => $r['lot_no'], 'status' => $r['lot_status']), 'notes' => $r['notes'],
		'payable' => $pay ? array('uuid' => $pay['uuid'], 'amount' => (float)$pay['amount'], 'paid' => (float)$pay['paid'], 'balance' => round((float)$pay['amount'] - (float)$pay['paid'], 2), 'status' => $pay['status']) : null);
}

const EHMS_DELIVERY_SELECT = "select d.*,s.uuid supplier_uuid,s.name supplier_name,l.uuid lot_uuid,l.lot_no,l.status lot_status from procurement_delivery d join supplier s on s.id=d.supplier_id join stock_lot l on l.id=d.lot_id";

function ehms_delivery_get($uuid)
{
	$r = ehms_is_uuid($uuid) ? hone(EHMS_DELIVERY_SELECT . " where d.uuid=?", array(strtolower($uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Delivery not found.'); }
	return $r;
}

function ehms_delivery_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	foreach (array('supplier_uuid' => 's.uuid', 'status' => 'd.status', 'item' => 'd.item') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = (string)$q[$k]; } }
	if (!empty($q['from']) && ehms_lc_valid_date($q['from'])) { $w .= " and d.delivery_date>=?"; $p[] = $q['from']; }
	if (!empty($q['to']) && ehms_lc_valid_date($q['to'])) { $w .= " and d.delivery_date<=?"; $p[] = $q['to']; }
	$total = (int)hone("select count(*) c from procurement_delivery d join supplier s on s.id=d.supplier_id" . $w, $p)['c'];
	$rows = hq(EHMS_DELIVERY_SELECT . $w . " order by d.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_delivery_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

/* Receipt: delivery record, a quarantined lot and its ledger receipt in one transaction. Own harvest batches cannot be bought. */
function ehms_delivery_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$sup = ehms_supplier_get(isset($in['supplier_uuid']) ? (string)$in['supplier_uuid'] : '');
	if ($sup['status'] !== 'active') { $err['supplier_uuid'] = 'The supplier is inactive.'; }
	$today = ehms_today_nairobi();
	$on = isset($in['delivery_date']) && $in['delivery_date'] !== '' ? $in['delivery_date'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['delivery_date'] = 'Enter a valid date that is not in the future.'; }
	$item = isset($in['item']) ? $in['item'] : '';
	if (!in_array($item, array('raw_honey', 'raw_wax'), true)) { $err['item'] = 'Use raw_honey or raw_wax.'; }
	$net = ehms_lc_decimal(isset($in['net_kg']) ? $in['net_kg'] : null);
	if ($net === null || $net <= 0) { $err['net_kg'] = 'Net weight must be a positive number.'; }
	$gross = null;
	if (isset($in['gross_kg']) && $in['gross_kg'] !== '') { $gross = ehms_lc_decimal($in['gross_kg']); if ($gross === null) { $err['gross_kg'] = 'Gross weight must be a non-negative number.'; } elseif ($net !== null && $gross < $net) { $err['gross_kg'] = 'Gross weight cannot be less than the net weight.'; } }
	$price = isset($in['unit_price']) && is_numeric($in['unit_price']) ? round((float)$in['unit_price'], 2) : null;
	if ($price === null || $price <= 0 || $price > 1000000) { $err['unit_price'] = 'Agreed unit price (KES per kg) must be a positive amount.'; }
	$srcBatch = ehms_fw_text($in, 'source_batch', 40, $err); $notes = ehms_fw_text($in, 'notes', 500, $err);
	if ($srcBatch !== null && hone("select id from harvest where batch_no=?", array($srcBatch))) { $err['source_batch'] = 'This is one of our own harvest batches; it cannot be bought as purchased stock.'; }
	ehms_fw_err($err);
	$amount = round($net * $price, 2);
	$hash = ehms_fw_hash('delivery', array($sup['uuid'], $on, $item, $net, $gross, $price, $srcBatch, $notes));
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select id,request_hash from procurement_delivery where uuid=?", array($uuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'A delivery with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_delivery_view(hone(EHMS_DELIVERY_SELECT . " where d.id=?", array((int)$dup['id']))), true);
		}
		$lot = ehms_stock_lot_create_in_tx($item, 'procurement', $uuid, null);
		$r = hq("insert into procurement_delivery (uuid,supplier_id,lot_id,delivery_date,item,gross_kg,net_kg,unit_price,amount,source_batch,notes,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$sup['id'], $lot, $on, $item, $gross, $net, $price, $amount, $srcBatch, $notes, $hash, (int)$actor['id'], ehms_utc_now()));
		$id = (int)$r[1]; $no = sprintf('D%06d', $id);
		hq("update procurement_delivery set no=? where id=?", array($no, $id));
		hq("update stock_lot set batch_no=? where id=?", array($no, $lot));
		ehms_stock_post_in_tx($actor, $lot, ehms_stock_loc('QUAR'), 'receipt', $net, 'delivery', $uuid);
		ehms_audit($actor, 'procurement.receive', 'delivery', $uuid, array('supplier' => $sup['uuid'], 'net_kg' => $net, 'amount' => $amount), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_delivery_view(hone(EHMS_DELIVERY_SELECT . " where d.id=?", array($id))), false);
}

/* Acceptance needs quality approval (a released lot) and creates the payable exactly once. */
function ehms_delivery_accept($actor, $uuid, $ip)
{
	$d = ehms_delivery_get($uuid);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from procurement_delivery where id=? for update", array((int)$d['id']));
		if ($cur['status'] === 'accepted') { $db->commit(); return array(ehms_delivery_view(ehms_delivery_get($uuid)), true); }
		if ($cur['status'] !== 'received') { throw new ApiError(422, 'invalid_delivery_status', 'This delivery is ' . $cur['status'] . '.'); }
		$lot = hone("select status from stock_lot where id=?", array((int)$d['lot_id']));
		if ($lot['status'] !== 'released') { throw new ApiError(422, 'quality_not_approved', 'Quality must release the lot before the delivery can be accepted.'); }
		hq("update procurement_delivery set status='accepted', decided_at=?, decided_by=? where id=?", array(ehms_utc_now(), (int)$actor['id'], (int)$d['id']));
		hq("insert into payable (uuid,supplier_id,delivery_id,amount,created_at) values (?,?,?,?,?)", array(ehms_new_uuid(), (int)$d['supplier_id'], (int)$d['id'], $d['amount'], ehms_utc_now()));
		ehms_audit($actor, 'procurement.accept', 'delivery', $d['uuid'], array('amount' => (float)$d['amount']), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_delivery_view(ehms_delivery_get($uuid)), false);
}

function ehms_delivery_reject($actor, $uuid, $in, $ip)
{
	$d = ehms_delivery_get($uuid);
	$reason = ehms_quality_reason($in);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select status from procurement_delivery where id=? for update", array((int)$d['id']));
		if ($cur['status'] !== 'received') { throw new ApiError(422, 'invalid_delivery_status', 'Only a received delivery can be rejected (this one is ' . $cur['status'] . ').'); }
		hq("update procurement_delivery set status='rejected', decided_at=?, decided_by=?, notes=concat(coalesce(notes,''),' [rejected: ', ?, ']') where id=?", array(ehms_utc_now(), (int)$actor['id'], $reason, (int)$d['id']));
		ehms_lot_set_status_in_tx($actor, (int)$d['lot_id'], 'rejected', 'reject', $reason, null);
		ehms_audit($actor, 'procurement.reject', 'delivery', $d['uuid'], array('reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_delivery_view(ehms_delivery_get($uuid));
}

/* ---- payables ---- */

const EHMS_PAYABLE_SELECT = "select p.*,s.uuid supplier_uuid,s.name supplier_name,d.uuid delivery_uuid,d.no delivery_no,(select coalesce(sum(amount),0) from payable_payment where payable_id=p.id) paid from payable p join supplier s on s.id=p.supplier_id join procurement_delivery d on d.id=p.delivery_id";

function ehms_payable_view($r, $withPayments = false)
{
	$v = array('uuid' => $r['uuid'], 'supplier' => array('uuid' => $r['supplier_uuid'], 'name' => $r['supplier_name']), 'delivery' => array('uuid' => $r['delivery_uuid'], 'number' => $r['delivery_no']),
		'amount' => (float)$r['amount'], 'paid' => round((float)$r['paid'], 2), 'balance' => round((float)$r['amount'] - (float)$r['paid'], 2), 'status' => $r['status'], 'created_at' => $r['created_at']);
	if ($withPayments) { $v['payments'] = array_map(function ($x) { $x['amount'] = (float)$x['amount']; return $x; }, hq("select uuid,amount,method,reference,paid_on,created_at from payable_payment where payable_id=? order by id", array((int)$r['id']))); }
	return $v;
}

function ehms_payable_get($uuid)
{
	$r = ehms_is_uuid($uuid) ? hone(EHMS_PAYABLE_SELECT . " where p.uuid=?", array(strtolower($uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Payable not found.'); }
	return $r;
}

function ehms_payable_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	foreach (array('supplier_uuid' => 's.uuid', 'status' => 'p.status') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = (string)$q[$k]; } }
	$total = (int)hone("select count(*) c from payable p join supplier s on s.id=p.supplier_id" . $w, $p)['c'];
	$rows = hq(EHMS_PAYABLE_SELECT . $w . " order by p.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	$sum = hone("select coalesce(sum(p.amount),0) a, coalesce(sum((select coalesce(sum(amount),0) from payable_payment where payable_id=p.id)),0) paid from payable p join supplier s on s.id=p.supplier_id" . $w, $p);
	return array(array_map('ehms_payable_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total, 'amount' => (float)$sum['a'], 'paid' => round((float)$sum['paid'], 2), 'balance' => round((float)$sum['a'] - (float)$sum['paid'], 2), 'currency' => 'KES'));
}

function ehms_payable_pay($actor, $uuid, $in, $ip)
{
	$pay = ehms_payable_get($uuid);
	$err = array();
	$puuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($puuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$amount = isset($in['amount']) && is_numeric($in['amount']) ? round((float)$in['amount'], 2) : null;
	if ($amount === null || $amount <= 0) { $err['amount'] = 'Amount must be a positive number.'; }
	$method = isset($in['method']) ? $in['method'] : '';
	if (!in_array($method, EHMS_PAY_METHODS, true)) { $err['method'] = 'Use cash, mpesa, bank, cheque or other.'; }
	$ref = ehms_fw_text($in, 'reference', 60, $err, true);
	$today = ehms_today_nairobi();
	$on = isset($in['paid_on']) && $in['paid_on'] !== '' ? $in['paid_on'] : $today;
	if (!ehms_lc_valid_date($on) || $on > $today) { $err['paid_on'] = 'Enter a valid date that is not in the future.'; }
	ehms_fw_err($err);
	$db = honey_db(); $db->begin_transaction();
	try {
		hone("select id from payable where id=? for update", array((int)$pay['id']));
		$dup = hone("select * from payable_payment where uuid=?", array($puuid));
		if ($dup) {
			if ((int)$dup['payable_id'] !== (int)$pay['id'] || abs((float)$dup['amount'] - $amount) > 0.004 || $dup['reference'] !== $ref) { throw new ApiError(409, 'uuid_conflict', 'A payment with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_payable_view(ehms_payable_get($uuid), true), true);
		}
		if (hone("select id from payable_payment where payable_id=? and reference=?", array((int)$pay['id'], $ref))) { throw new ApiError(409, 'duplicate_reference', 'This payment reference has already been recorded for this payable.'); }
		$paid = round((float)hone("select coalesce(sum(amount),0) s from payable_payment where payable_id=?", array((int)$pay['id']))['s'], 2);
		$balance = round((float)$pay['amount'] - $paid, 2);
		if ($amount > $balance + 0.004) { throw new ApiError(422, 'exceeds_balance', 'The payment is more than the balance of KES ' . number_format($balance, 2, '.', '') . '.', array('balance' => $balance)); }
		hq("insert into payable_payment (uuid,payable_id,amount,method,reference,paid_on,actor_client_id,created_at) values (?,?,?,?,?,?,?,?)", array($puuid, (int)$pay['id'], $amount, $method, $ref, $on, (int)$actor['id'], ehms_utc_now()));
		hq("update payable set status=? where id=?", array(abs($balance - $amount) < 0.005 ? 'paid' : 'partial', (int)$pay['id']));
		ehms_audit($actor, 'payable.pay', 'payable', $pay['uuid'], array('amount' => $amount, 'method' => $method, 'reference' => $ref), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_payable_view(ehms_payable_get($uuid), true), false);
}

function ehms_supplier_statement($uuid)
{
	$s = ehms_supplier_get($uuid);
	$d = hq(EHMS_DELIVERY_SELECT . " where d.supplier_id=? order by d.id", array((int)$s['id']));
	$a = hone("select coalesce(sum(amount),0) a from payable where supplier_id=?", array((int)$s['id']))['a'];
	$p = hone("select coalesce(sum(pp.amount),0) p from payable_payment pp join payable b on b.id=pp.payable_id where b.supplier_id=?", array((int)$s['id']))['p'];
	return array('supplier' => ehms_supplier_view($s), 'deliveries' => array_map('ehms_delivery_view', $d), 'payable_total' => (float)$a, 'paid_total' => (float)$p, 'balance' => round((float)$a - (float)$p, 2), 'currency' => 'KES');
}
