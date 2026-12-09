<?php
/* Phase 7D: customers, sales orders, stock reservation, invoices, dispatch, payments and returns (FR-18). KES, two decimals.
   Confirming reserves released, unexpired finished stock first-expiry-first-out; dispatch issues it from the ledger exactly once. */

const EHMS_CUSTOMER_KINDS = array('retail', 'wholesale', 'distributor', 'other');

function ehms_sales_settings()
{
	$o = array();
	foreach (hq("select name,value,provisional,reason,updated_at from sales_setting order by name") as $r) { $o[$r['name']] = array('value' => (float)$r['value'], 'provisional' => (bool)$r['provisional'], 'reason' => $r['reason'], 'updated_at' => $r['updated_at']); }
	return $o;
}

function ehms_sales_setting($name) { return (float)hone("select value v from sales_setting where name=?", array($name))['v']; }

function ehms_sales_settings_update($actor, $in, $ip)
{
	$cur = ehms_sales_settings();
	$vals = isset($in['settings']) && is_array($in['settings']) ? $in['settings'] : array();
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	$err = array();
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters), for example who approved the rate.'; }
	if (!$vals) { $err['settings'] = 'Send the settings to confirm or change.'; }
	foreach ($vals as $k => $v) {
		if (!isset($cur[$k])) { $err[$k] = 'Unknown setting.'; continue; }
		if (!is_numeric($v) || $v < 0 || $v > ($k === 'vat_rate_pct' ? 30 : 100)) { $err[$k] = 'Out of range.'; }
	}
	ehms_fw_err($err);
	foreach ($vals as $k => $v) { hq("update sales_setting set value=?, provisional=0, reason=?, updated_by=?, updated_at=? where name=?", array(round((float)$v, 2), $reason, (int)$actor['id'], ehms_utc_now(), $k)); }
	ehms_audit($actor, 'sales.settings', 'sales', null, array('settings' => $vals, 'reason' => $reason), $ip);
	return ehms_sales_settings();
}

/* ---- customers ---- */

function ehms_customer_view($r) { return array('uuid' => $r['uuid'], 'number' => $r['no'], 'name' => $r['name'], 'kind' => $r['kind'], 'phone' => $r['phone'], 'email' => $r['email'], 'status' => $r['status']); }

function ehms_customer_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone("select * from customer where uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Customer not found.'); }
	return $r;
}

function ehms_customer_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['q'])) { $l = '%' . str_replace(array('\\', '%', '_'), array('\\\\', '\\%', '\\_'), trim((string)$q['q'])) . '%'; $w .= " and (name like ? or no like ? or phone like ?)"; array_push($p, $l, $l, $l); }
	$total = (int)hone("select count(*) c from customer" . $w, $p)['c'];
	$rows = hq("select * from customer" . $w . " order by name limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map('ehms_customer_view', $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_customer_save($actor, $in, $ip, $existing = null)
{
	$err = array();
	$name = ehms_fw_text($in, 'name', 120, $err, $existing === null);
	$kind = isset($in['kind']) ? $in['kind'] : ($existing ? $existing['kind'] : 'retail');
	if (!in_array($kind, EHMS_CUSTOMER_KINDS, true)) { $err['kind'] = 'Use retail, wholesale, distributor or other.'; }
	$phone = ehms_fw_text($in, 'phone', 20, $err);
	if ($phone !== null && !preg_match('/^\+?[0-9 ]{7,20}$/', $phone)) { $err['phone'] = 'Enter a valid phone number.'; }
	$email = ehms_fw_text($in, 'email', 120, $err);
	if ($email !== null && !filter_var($email, FILTER_VALIDATE_EMAIL)) { $err['email'] = 'Enter a valid email address.'; }
	$status = $existing ? $existing['status'] : 'active';
	if (isset($in['status'])) { if (!in_array($in['status'], array('active', 'inactive'), true)) { $err['status'] = 'Use active or inactive.'; } else { $status = $in['status']; } }
	ehms_fw_err($err);
	if ($existing === null) {
		$uuid = ehms_new_uuid();
		$r = hq("insert into customer (uuid,name,kind,phone,email,created_at) values (?,?,?,?,?,?)", array($uuid, $name, $kind, $phone, $email, ehms_utc_now()));
		hq("update customer set no=? where id=?", array(sprintf('C%06d', (int)$r[1]), (int)$r[1]));
		ehms_audit($actor, 'customer.create', 'customer', $uuid, array('name' => $name), $ip);
		return ehms_customer_view(ehms_customer_get($uuid));
	}
	hq("update customer set name=?,kind=?,phone=?,email=?,status=? where id=?", array($name !== null ? $name : $existing['name'], $kind, $phone !== null ? $phone : $existing['phone'], $email !== null ? $email : $existing['email'], $status, (int)$existing['id']));
	ehms_audit($actor, 'customer.update', 'customer', $existing['uuid'], array(), $ip);
	return ehms_customer_view(ehms_customer_get($existing['uuid']));
}

/* ---- costing (documented rule): purchased honey at the agreed price, own harvest honey at zero, processing spreads input cost over output kg,
   finished packs carry the bulk cost per kg times pack weight. Packaging material and expenses are not capitalised into product cost. ---- */

function ehms_lot_cost_per_kg($lotId, $depth = 0)
{
	if ($depth > 12) { return 0.0; }
	$lot = hone("select * from stock_lot where id=?", array((int)$lotId));
	if (!$lot) { return 0.0; }
	if ($lot['source_type'] === 'procurement') { $d = hone("select unit_price from procurement_delivery where uuid=?", array($lot['source_uuid'])); return $d ? (float)$d['unit_price'] : 0.0; }
	if ($lot['source_type'] === 'processing') {
		$w = hone("select id,input_kg,output_kg from work_order where uuid=?", array($lot['source_uuid']));
		if (!$w || (float)$w['output_kg'] <= 0) { return 0.0; }
		$cost = 0.0;
		foreach (hq("select lot_id,qty_kg from work_order_input where work_order_id=?", array((int)$w['id'])) as $i) { $cost += ehms_lot_cost_per_kg($i['lot_id'], $depth + 1) * (float)$i['qty_kg']; }
		return $cost / (float)$w['output_kg'];
	}
	if ($lot['source_type'] === 'packaging') {
		$r = hone("select r.bulk_lot_id,s.pack_size_g from packaging_run r join sku s on s.id=r.sku_id where r.uuid=?", array($lot['source_uuid']));
		return $r ? ehms_lot_cost_per_kg($r['bulk_lot_id'], $depth + 1) : 0.0;
	}
	return 0.0;
}

/* ---- orders ---- */

const EHMS_ORDER_SELECT = "select o.*,c.uuid customer_uuid,c.name customer_name,c.no customer_no from sales_order o join customer c on c.id=o.customer_id";

function ehms_invoice_numbers($inv)
{
	$p = hone("select coalesce(sum(case when kind='payment' then amount end),0) paid, coalesce(sum(case when kind='refund' then amount end),0) refunded from invoice_payment where invoice_id=?", array((int)$inv['id']));
	$paid = round((float)$p['paid'], 2); $ref = round((float)$p['refunded'], 2);
	$balance = round((float)$inv['total'] - (float)$inv['credited'] - ($paid - $ref), 2);
	if ($inv['void']) { $status = 'void'; }
	elseif ($balance > 0.004) { $status = ($paid - $ref) > 0.004 ? 'partial' : 'unpaid'; }
	elseif ($balance < -0.004) { $status = 'refund_due'; }
	else { $status = 'paid'; }
	return array('paid' => $paid, 'refunded' => $ref, 'balance' => $balance > 0 ? $balance : 0.0, 'refund_due' => $balance < 0 ? round(-$balance, 2) : 0.0, 'status' => $status);
}

function ehms_invoice_view($inv, $payments = true)
{
	$n = ehms_invoice_numbers($inv);
	$o = hone("select o.uuid,o.no,o.status,c.uuid cu,c.name cn from sales_order o join customer c on c.id=o.customer_id where o.id=?", array((int)$inv['order_id']));
	$v = array('uuid' => $inv['uuid'], 'number' => $inv['no'], 'order' => array('uuid' => $o['uuid'], 'number' => $o['no'], 'status' => $o['status']), 'customer' => array('uuid' => $o['cu'], 'name' => $o['cn']),
		'issued_on' => $inv['issued_on'], 'total' => (float)$inv['total'], 'credited' => (float)$inv['credited'], 'paid' => $n['paid'], 'refunded' => $n['refunded'], 'balance' => $n['balance'], 'refund_due' => $n['refund_due'], 'status' => $n['status'], 'currency' => 'KES');
	if ($payments) { $v['payments'] = array_map(function ($x) { $x['amount'] = (float)$x['amount']; return $x; }, hq("select uuid,kind,amount,method,reference,paid_on from invoice_payment where invoice_id=? order by id", array((int)$inv['id']))); }
	return $v;
}

function ehms_order_view($r, $detail = true)
{
	$v = array('uuid' => $r['uuid'], 'number' => $r['no'], 'status' => $r['status'], 'customer' => array('uuid' => $r['customer_uuid'], 'name' => $r['customer_name'], 'number' => $r['customer_no']), 'order_date' => $r['order_date'],
		'tax_rate_pct' => (float)$r['tax_rate_pct'], 'subtotal' => (float)$r['subtotal'], 'discount_total' => (float)$r['discount_total'], 'tax_total' => (float)$r['tax_total'], 'total' => (float)$r['total'], 'notes' => $r['notes'],
		'confirmed_at' => $r['confirmed_at'], 'dispatched_at' => $r['dispatched_at'], 'cancel_reason' => $r['cancel_reason'], 'currency' => 'KES');
	if ($detail) {
		$v['lines'] = array_map(function ($l) { return array('line_id' => (int)$l['id'], 'sku' => array('uuid' => $l['sku_uuid'], 'code' => $l['code'], 'name' => $l['name'], 'pack_size_g' => (int)$l['pack_size_g']), 'qty' => (int)$l['qty'], 'unit_price' => (float)$l['unit_price'], 'discount_pct' => (float)$l['discount_pct'], 'net_amount' => (float)$l['net_amount'], 'returned_qty' => (int)$l['returned_qty']); },
			hq("select l.*,s.uuid sku_uuid,s.code,s.name,s.pack_size_g from sales_order_line l join sku s on s.id=l.sku_id where l.order_id=? order by l.id", array((int)$r['id'])));
		$v['reservations'] = array_map(function ($x) { return array('lot_no' => $x['lot_no'], 'qty' => (int)$x['qty'], 'state' => $x['state']); }, hq("select x.qty,x.state,l.lot_no from sales_reservation x join stock_lot l on l.id=x.lot_id where x.order_id=? order by x.id", array((int)$r['id'])));
		$inv = hone("select * from invoice where order_id=?", array((int)$r['id']));
		$v['invoice'] = $inv ? ehms_invoice_view($inv, false) : null;
	}
	return $v;
}

function ehms_order_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone(EHMS_ORDER_SELECT . " where o.uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Order not found.'); }
	return $r;
}

function ehms_order_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	foreach (array('status' => 'o.status', 'customer_uuid' => 'c.uuid') as $k => $col) { if (!empty($q[$k])) { $w .= " and $col=?"; $p[] = (string)$q[$k]; } }
	$total = (int)hone("select count(*) c from sales_order o join customer c on c.id=o.customer_id" . $w, $p)['c'];
	$rows = hq(EHMS_ORDER_SELECT . $w . " order by o.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	return array(array_map(function ($r) { return ehms_order_view($r, false); }, $rows), array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_order_create($actor, $in, $ip)
{
	$err = array();
	$uuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($uuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$cust = null;
	try { $cust = ehms_customer_get(isset($in['customer_uuid']) ? $in['customer_uuid'] : ''); if ($cust['status'] !== 'active') { $err['customer_uuid'] = 'The customer is inactive.'; } } catch (ApiError $e) { $err['customer_uuid'] = 'Customer not found.'; }
	$notes = ehms_fw_text($in, 'notes', 500, $err);
	$today = ehms_today_nairobi();
	$lines = isset($in['lines']) && is_array($in['lines']) ? $in['lines'] : array();
	if (!$lines) { $err['lines'] = 'Add at least one line.'; }
	$maxDisc = ehms_sales_setting('max_discount_pct');
	$canDisc = ehms_can_role($actor['role'], 'sales', 'approve_discount');
	$rows = array(); $seen = array();
	foreach ($lines as $i => $l) {
		$k = "lines.$i";
		$sku = is_array($l) && isset($l['sku_uuid']) && ehms_is_uuid((string)$l['sku_uuid']) ? hone("select * from sku where uuid=?", array(strtolower((string)$l['sku_uuid']))) : null;
		if (!$sku) { $err[$k] = 'SKU not found.'; continue; }
		if ($sku['status'] !== 'active') { $err[$k] = 'The SKU is inactive.'; continue; }
		if (isset($seen[$sku['id']])) { $err[$k] = 'The same SKU is listed twice.'; continue; }
		$seen[$sku['id']] = true;
		$qty = isset($l['qty']) ? $l['qty'] : null;
		if (!is_numeric($qty) || (int)$qty != $qty || $qty < 1 || $qty > 100000) { $err[$k] = 'Quantity is a whole number of packs.'; continue; }
		$price = isset($l['unit_price']) && $l['unit_price'] !== '' ? $l['unit_price'] : $sku['list_price'];
		if ($price === null || !is_numeric($price) || $price <= 0 || $price > 10000000) { $err[$k] = 'Give a unit price (the SKU has no list price).'; continue; }
		$disc = isset($l['discount_pct']) && $l['discount_pct'] !== '' ? $l['discount_pct'] : 0;
		if (!is_numeric($disc) || $disc < 0 || $disc > 100) { $err[$k] = 'Discount must be between 0 and 100.'; continue; }
		if ($disc > $maxDisc + 0.0001 && !$canDisc) { $err[$k] = 'A discount above ' . $maxDisc . '% needs approval from an administrator.'; continue; }
		$rows[] = array('sku' => $sku, 'qty' => (int)$qty, 'price' => round((float)$price, 2), 'disc' => round((float)$disc, 2));
	}
	ehms_fw_err($err);
	$hash = ehms_fw_hash('so', array($cust['uuid'], $notes, $lines));
	$dup = hone("select id,request_hash from sales_order where uuid=?", array($uuid));
	if ($dup) {
		if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'An order with this UUID already exists with different content.'); }
		return array(ehms_order_view(ehms_order_get($uuid)), true);
	}
	$rate = ehms_sales_setting('vat_rate_pct');
	$sub = 0; $net = 0;
	foreach ($rows as &$r) { $r['net'] = round($r['qty'] * $r['price'] * (1 - $r['disc'] / 100), 2); $sub += round($r['qty'] * $r['price'], 2); $net += $r['net']; } unset($r);
	$tax = round($net * $rate / 100, 2);
	$db = honey_db(); $db->begin_transaction();
	try {
		$res = hq("insert into sales_order (uuid,customer_id,order_date,tax_rate_pct,subtotal,discount_total,tax_total,total,notes,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?,?,?,?)",
			array($uuid, (int)$cust['id'], $today, $rate, round($sub, 2), round($sub - $net, 2), $tax, round($net + $tax, 2), $notes, $hash, (int)$actor['id'], ehms_utc_now()));
		$id = (int)$res[1];
		hq("update sales_order set no=? where id=?", array(sprintf('SO%06d', $id), $id));
		foreach ($rows as $r) { hq("insert into sales_order_line (order_id,sku_id,qty,unit_price,discount_pct,net_amount) values (?,?,?,?,?,?)", array($id, (int)$r['sku']['id'], $r['qty'], $r['price'], $r['disc'], $r['net'])); }
		ehms_audit($actor, 'sales.create', 'sales_order', $uuid, array('total' => round($net + $tax, 2)), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_order_view(ehms_order_get($uuid)), false);
}

/* Reserve first-expiry-first-out from released, unexpired finished lots at MAIN, net of other open reservations. Invoice is issued in the same transaction. */
function ehms_order_confirm($actor, $uuid, $ip)
{
	$o = ehms_order_get($uuid);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from sales_order where id=? for update", array((int)$o['id']));
		if ($cur['status'] === 'confirmed' || $cur['status'] === 'dispatched') { $db->commit(); return ehms_order_view(ehms_order_get($uuid)); }
		if ($cur['status'] !== 'draft') { throw new ApiError(422, 'invalid_order_status', 'This order is ' . $cur['status'] . '.'); }
		$main = ehms_stock_loc('MAIN'); $today = ehms_today_nairobi(); $short = array();
		foreach (hq("select l.*,s.code,s.name from sales_order_line l join sku s on s.id=l.sku_id where l.order_id=? order by l.id", array((int)$o['id'])) as $line) {
			$need = (int)$line['qty'];
			$lots = hq("select l.id from stock_lot l join packaging_run pr on pr.finished_lot_id=l.id where pr.sku_id=? and l.status='released' and (l.expiry_on is null or l.expiry_on>=?) order by l.expiry_on is null, l.expiry_on, l.id for update", array((int)$line['sku_id'], $today));
			foreach ($lots as $lt) {
				if ($need <= 0) { break; }
				$res = (int)hone("select coalesce(sum(qty),0) q from sales_reservation where lot_id=? and state='reserved'", array((int)$lt['id']))['q'];
				$avail = (int)floor(ehms_stock_balance($lt['id'], $main)) - $res;
				if ($avail <= 0) { continue; }
				$take = min($avail, $need);
				hq("insert into sales_reservation (order_id,line_id,lot_id,qty) values (?,?,?,?)", array((int)$o['id'], (int)$line['id'], (int)$lt['id'], $take));
				$need -= $take;
			}
			if ($need > 0) { $short[$line['code']] = array('short_by' => $need, 'ordered' => (int)$line['qty']); }
		}
		if ($short) { throw new ApiError(422, 'insufficient_stock', 'Not enough released stock to fill this order.', $short); }
		hq("update sales_order set status='confirmed', confirmed_at=? where id=?", array(ehms_utc_now(), (int)$o['id']));
		$r = hq("insert into invoice (uuid,order_id,customer_id,total,issued_on,created_at) values (?,?,?,?,?,?)", array(ehms_new_uuid(), (int)$o['id'], (int)$o['customer_id'], $o['total'], $today, ehms_utc_now()));
		hq("update invoice set no=? where id=?", array(sprintf('INV%06d', (int)$r[1]), (int)$r[1]));
		ehms_audit($actor, 'sales.confirm', 'sales_order', $o['uuid'], array('total' => (float)$o['total']), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_order_view(ehms_order_get($uuid));
}

/* Fulfilled once: stock is issued per lot under lock; the cost of goods is snapshotted per pack. */
function ehms_order_dispatch($actor, $uuid, $ip)
{
	$o = ehms_order_get($uuid);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from sales_order where id=? for update", array((int)$o['id']));
		if ($cur['status'] === 'dispatched') { $db->commit(); return ehms_order_view(ehms_order_get($uuid)); }
		if ($cur['status'] !== 'confirmed') { throw new ApiError(422, 'invalid_order_status', 'Only a confirmed order can be dispatched (this one is ' . $cur['status'] . ').'); }
		$today = ehms_today_nairobi(); $per = array(); $main = ehms_stock_loc('MAIN');
		foreach (hq("select x.*,l.status lot_status,l.expiry_on,l.lot_no from sales_reservation x join stock_lot l on l.id=x.lot_id where x.order_id=? and x.state='reserved' order by x.id", array((int)$o['id'])) as $x) {
			hone("select id from stock_lot where id=? for update", array((int)$x['lot_id']));
			$st = hone("select status,expiry_on from stock_lot where id=?", array((int)$x['lot_id']));
			if ($st['status'] !== 'released') { throw new ApiError(422, 'lot_not_released', 'Lot ' . $x['lot_no'] . ' is ' . $st['status'] . '; it cannot be dispatched.'); }
			if ($st['expiry_on'] !== null && $st['expiry_on'] < $today) { throw new ApiError(422, 'lot_expired', 'Lot ' . $x['lot_no'] . ' is past its best-before date.'); }
			$per[(int)$x['lot_id']] = (isset($per[(int)$x['lot_id']]) ? $per[(int)$x['lot_id']] : 0) + (int)$x['qty'];
		}
		foreach ($per as $lotId => $qty) { ehms_stock_post_in_tx($actor, $lotId, $main, 'issue', -$qty, 'dispatch', $o['uuid']); }
		foreach (hq("select l.id,l.qty,s.pack_size_g from sales_order_line l join sku s on s.id=l.sku_id where l.order_id=?", array((int)$o['id'])) as $line) {
			$cost = 0.0; $n = 0;
			foreach (hq("select lot_id,qty from sales_reservation where line_id=?", array((int)$line['id'])) as $x) { $cost += ehms_lot_cost_per_kg($x['lot_id']) * (int)$x['qty']; $n += (int)$x['qty']; }
			$perKg = $n > 0 ? $cost / $n : 0.0;
			hq("update sales_order_line set cogs_unit=? where id=?", array(round($perKg * (int)$line['pack_size_g'] / 1000, 4), (int)$line['id']));
		}
		hq("update sales_reservation set state='dispatched' where order_id=? and state='reserved'", array((int)$o['id']));
		hq("update sales_order set status='dispatched', dispatched_at=? where id=?", array(ehms_utc_now(), (int)$o['id']));
		ehms_audit($actor, 'sales.dispatch', 'sales_order', $o['uuid'], array(), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_order_view(ehms_order_get($uuid));
}

function ehms_order_cancel($actor, $uuid, $in, $ip)
{
	$o = ehms_order_get($uuid);
	$reason = ehms_quality_reason($in);
	$db = honey_db(); $db->begin_transaction();
	try {
		$cur = hone("select * from sales_order where id=? for update", array((int)$o['id']));
		if ($cur['status'] === 'cancelled') { $db->commit(); return ehms_order_view(ehms_order_get($uuid)); }
		if (!in_array($cur['status'], array('draft', 'confirmed'), true)) { throw new ApiError(422, 'invalid_order_status', 'A ' . $cur['status'] . ' order cannot be cancelled; use a return.'); }
		$inv = hone("select * from invoice where order_id=? for update", array((int)$o['id']));
		if ($inv) {
			$n = ehms_invoice_numbers($inv);
			if ($n['paid'] - $n['refunded'] > 0.004) { throw new ApiError(422, 'has_payments', 'Refund the payments on the invoice before cancelling the order.'); }
			hq("update invoice set void=1 where id=?", array((int)$inv['id']));
		}
		hq("update sales_reservation set state='released' where order_id=? and state='reserved'", array((int)$o['id']));
		hq("update sales_order set status='cancelled', cancel_reason=? where id=?", array($reason, (int)$o['id']));
		ehms_audit($actor, 'sales.cancel', 'sales_order', $o['uuid'], array('reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return ehms_order_view(ehms_order_get($uuid));
}

/* ---- invoices and payments ---- */

function ehms_invoice_get($uuid)
{
	$r = ehms_is_uuid((string)$uuid) ? hone("select * from invoice where uuid=?", array(strtolower((string)$uuid))) : null;
	if (!$r) { throw new ApiError(404, 'not_found', 'Invoice not found.'); }
	return $r;
}

function ehms_invoice_list($q, $page, $perPage)
{
	$w = " where 1=1"; $p = array();
	if (!empty($q['customer_uuid'])) { $w .= " and c.uuid=?"; $p[] = (string)$q['customer_uuid']; }
	$total = (int)hone("select count(*) c from invoice i join customer c on c.id=i.customer_id" . $w, $p)['c'];
	$rows = hq("select i.* from invoice i join customer c on c.id=i.customer_id" . $w . " order by i.id desc limit " . (int)$perPage . " offset " . (int)(($page - 1) * $perPage), $p);
	$list = array_map(function ($r) { return ehms_invoice_view($r, false); }, $rows);
	if (!empty($q['status'])) { $list = array_values(array_filter($list, function ($x) use ($q) { return $x['status'] === $q['status']; })); }
	return array($list, array('page' => $page, 'per_page' => $perPage, 'total' => $total));
}

function ehms_invoice_money($actor, $uuid, $in, $ip, $kind)
{
	$inv = ehms_invoice_get($uuid);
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
		$cur = hone("select * from invoice where id=? for update", array((int)$inv['id']));
		$dup = hone("select * from invoice_payment where uuid=?", array($puuid));
		if ($dup) {
			if ((int)$dup['invoice_id'] !== (int)$inv['id'] || $dup['kind'] !== $kind || abs((float)$dup['amount'] - $amount) > 0.004 || $dup['reference'] !== $ref) { throw new ApiError(409, 'uuid_conflict', 'A record with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_invoice_view(ehms_invoice_get($uuid)), true);
		}
		if ($cur['void']) { throw new ApiError(422, 'invoice_void', 'This invoice is void.'); }
		if (hone("select id from invoice_payment where invoice_id=? and kind=? and reference=?", array((int)$inv['id'], $kind, $ref))) { throw new ApiError(409, 'duplicate_reference', 'This reference has already been recorded for this invoice.'); }
		$n = ehms_invoice_numbers($cur);
		if ($kind === 'payment' && $amount > $n['balance'] + 0.004) { throw new ApiError(422, 'exceeds_balance', 'The payment is more than the balance of KES ' . number_format($n['balance'], 2, '.', '') . '.', array('balance' => $n['balance'])); }
		if ($kind === 'refund' && $amount > $n['refund_due'] + 0.004) { throw new ApiError(422, 'exceeds_refund_due', 'The refund is more than the refund due of KES ' . number_format($n['refund_due'], 2, '.', '') . '.', array('refund_due' => $n['refund_due'])); }
		hq("insert into invoice_payment (uuid,invoice_id,kind,amount,method,reference,paid_on,actor_client_id,created_at) values (?,?,?,?,?,?,?,?,?)", array($puuid, (int)$inv['id'], $kind, $amount, $method, $ref, $on, (int)$actor['id'], ehms_utc_now()));
		ehms_audit($actor, 'invoice.' . $kind, 'invoice', $inv['uuid'], array('amount' => $amount, 'method' => $method, 'reference' => $ref), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_invoice_view(ehms_invoice_get($uuid)), false);
}

/* ---- returns: credit note per returned pack; stock goes back to quarantine only when restock is requested ---- */

function ehms_order_return($actor, $uuid, $in, $ip)
{
	$o = ehms_order_get($uuid);
	$err = array();
	$ruuid = isset($in['uuid']) && $in['uuid'] !== '' ? strtolower((string)$in['uuid']) : ehms_new_uuid();
	if (!ehms_is_uuid($ruuid)) { $err['uuid'] = 'Must be a valid UUID.'; }
	$reason = trim((string)(isset($in['reason']) ? $in['reason'] : ''));
	if (mb_strlen($reason) < 5 || mb_strlen($reason) > 255) { $err['reason'] = 'Give a reason (5-255 characters).'; }
	$restock = !empty($in['restock']);
	$lines = isset($in['lines']) && is_array($in['lines']) ? $in['lines'] : array();
	if (!$lines) { $err['lines'] = 'Select at least one line to return.'; }
	ehms_fw_err($err);
	$hash = ehms_fw_hash('ret', array($o['uuid'], $reason, $restock, $lines));
	$db = honey_db(); $db->begin_transaction();
	try {
		$dup = hone("select * from sales_return where uuid=?", array($ruuid));
		if ($dup) {
			if ($dup['request_hash'] !== $hash) { throw new ApiError(409, 'uuid_conflict', 'A return with this UUID already exists with different content.'); }
			$db->commit(); return array(ehms_order_view(ehms_order_get($uuid)), true);
		}
		$cur = hone("select * from sales_order where id=? for update", array((int)$o['id']));
		if ($cur['status'] !== 'dispatched') { throw new ApiError(422, 'invalid_order_status', 'Only a dispatched order can have returns.'); }
		$inv = hone("select * from invoice where order_id=? for update", array((int)$o['id']));
		$net = 0.0; $picked = array(); $restockLots = array();
		foreach ($lines as $i => $l) {
			$line = is_array($l) && isset($l['line_id']) ? hone("select * from sales_order_line where id=? and order_id=? for update", array((int)$l['line_id'], (int)$o['id'])) : null;
			if (!$line) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array("lines.$i" => 'Line not found on this order.')); }
			$q = isset($l['qty']) ? $l['qty'] : null;
			if (!is_numeric($q) || (int)$q != $q || $q < 1 || (int)$q > (int)$line['qty'] - (int)$line['returned_qty']) { throw new ApiError(422, 'validation_failed', 'Some fields are invalid.', array("lines.$i" => 'Return between 1 and ' . ((int)$line['qty'] - (int)$line['returned_qty']) . ' packs.')); }
			$q = (int)$q;
			$net += round($q * (float)$line['net_amount'] / (int)$line['qty'], 2);
			$picked[] = array($line, $q);
		}
		$net = round($net, 2); $credit = round($net * (1 + (float)$o['tax_rate_pct'] / 100), 2);
		$r = hq("insert into sales_return (uuid,order_id,invoice_id,reason,restock,credit_net,credit_total,request_hash,created_by,created_at) values (?,?,?,?,?,?,?,?,?,?)", array($ruuid, (int)$o['id'], (int)$inv['id'], $reason, $restock ? 1 : 0, $net, $credit, $hash, (int)$actor['id'], ehms_utc_now()));
		hq("update sales_return set no=? where id=?", array(sprintf('RT%06d', (int)$r[1]), (int)$r[1]));
		foreach ($picked as $pk) {
			list($line, $q) = $pk;
			hq("insert into sales_return_line (return_id,line_id,qty) values (?,?,?)", array((int)$r[1], (int)$line['id'], $q));
			hq("update sales_order_line set returned_qty=returned_qty+?, restocked_qty=restocked_qty+? where id=?", array($q, $restock ? $q : 0, (int)$line['id']));
			if ($restock) {
				$left = $q;
				foreach (hq("select * from sales_reservation where line_id=? and state='dispatched' order by id for update", array((int)$line['id'])) as $x) {
					if ($left <= 0) { break; }
					$take = min($left, (int)$x['qty'] - (int)$x['returned_qty']);
					if ($take <= 0) { continue; }
					hq("update sales_reservation set returned_qty=returned_qty+? where id=?", array($take, (int)$x['id']));
					$restockLots[(int)$x['lot_id']] = (isset($restockLots[(int)$x['lot_id']]) ? $restockLots[(int)$x['lot_id']] : 0) + $take;
					$left -= $take;
				}
			}
		}
		foreach ($restockLots as $lotId => $qty) { ehms_stock_post_in_tx($actor, $lotId, ehms_stock_loc('QUAR'), 'return_in', $qty, 'salesreturn', $ruuid, $reason); }
		hq("update invoice set credited=credited+? where id=?", array($credit, (int)$inv['id']));
		ehms_audit($actor, 'sales.return', 'sales_order', $o['uuid'], array('credit' => $credit, 'restock' => $restock, 'reason' => $reason), $ip);
		$db->commit();
	} catch (Throwable $e) { $db->rollback(); throw $e; }
	return array(ehms_order_view(ehms_order_get($uuid)), false);
}
