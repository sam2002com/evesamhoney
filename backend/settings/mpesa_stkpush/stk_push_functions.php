<?php
function mpesa_payment_setting($key,$legacy_value='')
{
	static $configuration=null; static $loaded=false;
	if(!$loaded){
		$loaded=true; $method=payment_method_runtime_config('mpesa');
		$configuration=is_array($method) ? $method['configuration'] : array();
	}
	$value=is_array($configuration) ? trim((string)@$configuration[$key]) : '';
	return $value!=='' ? $value : $legacy_value;
}

function query_mpesa_stkpush($CheckoutRequestID)
{
	global $business_code;
	
	$passkey = mpesa_payment_setting('passkey',"bebb2ce50ffe5ce25d36b7bedae3737857fe92cc846fc8f5a69042ee98178f49");
	$stkpushqueryendpoint = mpesa_payment_setting('stk_query_endpoint','https://api.safaricom.co.ke/mpesa/stkpushquery/v1/query'); // Query STK Push Status
	$access_token =generate_access_token();
	$timestamp = date("YmdHis");
	$password = base64_encode($business_code.$passkey.$timestamp);
	$curl = curl_init();
	curl_setopt($curl, CURLOPT_URL, $stkpushqueryendpoint);
	curl_setopt($curl, CURLOPT_HTTPHEADER, array('Content-Type:application/json','Authorization:Bearer '.$access_token.'')); //setting custom header


$curl_post_data = array(
  //Fill in the request parameters with valid values
  'BusinessShortCode' => ''.$business_code.'',
  'Password' => ''.$password.'',
  'Timestamp' => ''.$timestamp.'',
  'CheckoutRequestID' => ''.$CheckoutRequestID.''
);

$data_string = json_encode($curl_post_data);

curl_setopt($curl, CURLOPT_RETURNTRANSFER, true);
curl_setopt($curl, CURLOPT_POST, true);
curl_setopt($curl, CURLOPT_POSTFIELDS, $data_string);
curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, 0);
curl_setopt($curl, CURLOPT_SSL_VERIFYHOST, 0);

$curl_response = curl_exec($curl);
//print_r($curl_response);

return $curl_response;
}

function process_mpesa_stkpush($customer_phone,$accountno,$transactiondesc,$amount,$callback_url="")
{
$url = 'https://api.safaricom.co.ke/mpesa/stkpush/v1/processrequest'; $url=mpesa_payment_setting('stk_push_endpoint',$url);
$access_token =generate_access_token();
global $business_code;
global $till_number;

$passkey = mpesa_payment_setting('passkey',"bebb2ce50ffe5ce25d36b7bedae3737857fe92cc846fc8f5a69042ee98178f49");
$timestamp = date("YmdHis");
$password = base64_encode($business_code.$passkey.$timestamp);
$transactiontype = "CustomerBuyGoodsOnline";
$curl = curl_init();
curl_setopt($curl, CURLOPT_URL, $url);

curl_setopt($curl, CURLOPT_HTTPHEADER, array('Content-Type:application/json','Authorization:Bearer '.$access_token.'')); //setting custom header


$curl_post_data = array(
  //Fill in the request parameters with valid values
  'BusinessShortCode' => ''.$business_code.'',
  'Password' => ''.$password.'',
  'Timestamp' => ''.$timestamp.'',
  'TransactionType' => ''.$transactiontype.'',
  'Amount' => ''.$amount.'',
  'PartyA' => ''.$customer_phone.'',
  'PartyB' => ''.$till_number.'',
  'PhoneNumber' => ''.$customer_phone.'',
  'CallBackURL' => ($callback_url!=='' ? $callback_url : 'https://www.eveskitchen.co.ke'),
  'AccountReference' => ''.$accountno.'',
  'TransactionDesc' => ''.$transactiondesc.''
);

$data_string = json_encode($curl_post_data);

//echo $data_string;
curl_setopt($curl, CURLOPT_RETURNTRANSFER, true);
curl_setopt($curl, CURLOPT_POST, true);
curl_setopt($curl, CURLOPT_POSTFIELDS, $data_string);
curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, 0);
curl_setopt($curl, CURLOPT_SSL_VERIFYHOST, 0);

$curl_response = curl_exec($curl);

return $curl_response;
}

function generate_access_token()
{
$url = mpesa_payment_setting('token_endpoint','https://api.safaricom.co.ke/oauth/v1/generate?grant_type=client_credentials'); //test server

$curl = curl_init();
curl_setopt($curl, CURLOPT_URL, $url);
$consumer_key=mpesa_payment_setting('consumer_key','');
$consumer_secret=mpesa_payment_setting('consumer_secret','');
if($consumer_key!=='' && $consumer_secret!==''){
	$credentials=base64_encode($consumer_key.':'.$consumer_secret);
}else{
	$credentials=base64_encode('febqjFmLYevxsh4GuukOwj5p5lboSJBO:3GRgif6L54OUUpLM');
}
curl_setopt($curl, CURLOPT_HTTPHEADER, array('Authorization: Basic '.$credentials)); //setting a custom header
curl_setopt($curl, CURLOPT_RETURNTRANSFER, true);
curl_setopt($curl, CURLOPT_HEADER, false);
curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, false);


$curl_response = curl_exec($curl);

//echo $curl_response;

$arrays=json_decode($curl_response,true);
$access_token = $arrays['access_token'];

return $access_token;

}


?>
