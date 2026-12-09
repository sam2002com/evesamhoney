<?php
set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

if($_GET["sessid"]=="ATTMAS55c3e945dc5e4b6aa03bba7c335db88a"){
	$data = json_decode(file_get_contents('php://input'), true); 
	
	/*  $file = 'paymentcallback.txt';
	// Open the file to get existing content
	$current = @file_get_contents($file);
	// Append a new person to the file
	$current .="\n\n\n". file_get_contents('php://input');
	// Write the contents back to the file
	file_put_contents($file, $current);*/  
	
	 
	
	$response=str_replace("'","''",file_get_contents('php://input'));
	$MerchantRequestID=@$data["MerchantRequestID"]; 
	$invoice_no=@fetchValue_query("select invoice_no from `myacc_credit_invoice` where id='$MerchantRequestID' ","0");  
	if( @$data["ResultDesc"]=="Transaction processed successfully.")
	{  
		$rs_=fetchValue_query("update `myacc_credit_invoice` set status='99', instruction='$response',message='".@$data["ResultDesc"]."'   where id='$MerchantRequestID' ","");  
		$rs_=fetchValue_query("update `myacc_credit` set status='99'  where credit_ref='$invoice_no' ","");  
		
		$ownerid=fetchValue_query("select clientid from `myacc_credit_invoice`  where id='$MerchantRequestID' ","0"); 
		proc_log_payment_gateway($ownerid ,$MerchantRequestID , "Withdrawal confirmation", "-" ,file_get_contents('php://input')); 
		 
	} else{  
		$rs_=fetchValue_query("update `myacc_credit_invoice` set status='97', instruction='$response',message='".@$data["ResultDesc"]."'   where id='$MerchantRequestID' ","");  
		$rs_=fetchValue_query("update `myacc_credit` set status='97'  where credit_ref='$invoice_no' ","");  
		
		$ownerid=fetchValue_query("select clientid from `myacc_credit_invoice`  where id='$MerchantRequestID' ","0");
		proc_log_payment_gateway($ownerid ,$MerchantRequestID , "Withdrawal confirmation", "-" ,file_get_contents('php://input')); 
	}
}
?>
