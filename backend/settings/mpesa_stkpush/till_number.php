<?php
require_once dirname(__DIR__,2).'/include/dbinfo.inc.php';
require_once dirname(__DIR__,2).'/include/admin.func.php';
$mpesa_method=payment_method_runtime_config('mpesa');
$mpesa_config=is_array($mpesa_method) ? $mpesa_method['configuration'] : array();
if(trim((string)@$mpesa_config['business_shortcode'])!=='' && trim((string)@$mpesa_config['till_number'])!==''){
	$accountno=trim((string)@$mpesa_config['account_reference']);
	$transactiondesc=trim((string)@$mpesa_config['transaction_description']);
	$business_code=trim((string)@$mpesa_config['business_shortcode']);
	$till_number=trim((string)@$mpesa_config['till_number']);
}else{
	require __DIR__.'/till_number_legacy.php';
}
?>
