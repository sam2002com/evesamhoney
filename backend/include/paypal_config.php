<?php
require_once __DIR__.'/dbinfo.inc.php';
require_once __DIR__.'/admin.func.php';
$paypal_method=payment_method_runtime_config('paypal');
$paypal_config=is_array($paypal_method) ? $paypal_method['configuration'] : array();
if(trim((string)@$paypal_config['client_id'])!=='' && trim((string)@$paypal_config['client_secret'])!=='' && trim((string)@$paypal_config['base_url'])!==''){
	define('PAYPAL_CLIENT_ID',(string)$paypal_config['client_id']);
	define('PAYPAL_SECRET',(string)$paypal_config['client_secret']);
	define('PAYPAL_BASE_URL',(string)$paypal_config['base_url']);
}else{
	/* No active encrypted PayPal method yet: retain the deployed legacy
	   configuration until an administrator saves a complete one. */
	require __DIR__.'/paypal_config_legacy.php';
}
?>
