<?php
function test_dashboard_cards_follow_role()
{
	$keys = function ($role) { return array_column(ehms_dashboard_cards($role), 'key'); };
	assert_eq(array('stock', 'quality', 'sales', 'receivables', 'payables'), $keys('administrator'), 'administrator sees all cards');
	assert_eq(array('stock', 'quality'), $keys('quality_officer'), 'quality officer sees stock and quality only');
	assert_eq(array(), $keys('field_officer'), 'field officer sees no business cards');
	assert_eq(array(), $keys(''), 'no role, no cards');
}

function test_dashboard_cards_figures()
{
	lc_clock('2027-03-14');
	$t = cs_tok('administrator');
	list($sku) = cd_stock($t);
	$order = cd_dispatched($t, cd_customer($t), $sku, 10);
	cd_pay($t, $order['invoice']['uuid'], 2500, 'MP1');
	$card = function () { return array_column(ehms_dashboard_cards('administrator'), null, 'key'); };
	$c = $card();
	assert_eq('88 finished packs', $c['stock']['note']);
	assert_eq('3,500', $c['receivables']['value']);
	assert_eq('1 unpaid, 0 over 30 days old', $c['receivables']['note']);
	lc_clock(gmdate('Y-m-d'));
	assert_eq('6,000', $card()['sales']['value']);
	lc_clock('2027-05-01');
	assert_eq('1 unpaid, 1 over 30 days old', $card()['receivables']['note']);
}
