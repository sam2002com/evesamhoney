<?php
include "../../include/dbinfo.inc.php";
include "../../include/admin.func.php"; 
include "till_number.php";
include "stk_push_functions.php"; 

$cid=@$_POST["cid"];
$clientid=@$_POST["clientid"];  
$rs_license=fetchValue_array("select payment_ref,payer_phone from client_director_license_invoice where id='$cid'" );  
$mpesa_code=$rs_license[0][0];
$mobile=$rs_license[0][1];
 
$stkPush= query_mpesa_stkpush($mpesa_code);
$var_payment=array();
$var_payment=json_decode($stkPush,true);
$strData["order_paid"]=array();
if(@$var_payment["ResultDesc"]=="The service request is processed successfully.")
{
	$date_time=date("Y-m-d H:i:s");   
	 
	$amount_paid=fetchValue_query("select amount_due from client_director_license_invoice where id='$cid'",0);  
	$client_names=fetchValue_query("select names from client where id='$clientid'",0);  
	$invoiceid=fetchValue_query("select invoice_no from client_director_license_invoice where id='$cid'",0); 
	$mpesa_code=fetchValue_query("select payment_ref from client_director_license_invoice where id='$cid'",0);
	
	$rs=fetchValue_query("update client_director_license_invoice set status='1',date_paid='$date_time',  amount_paid='$amount_paid',method='MPESA'  where id='$cid' and payment_ref='$mpesa_code'","");  
	$rs=fetchValue_query("insert into payments values(NULL,'Susbcription fee' ,'$cid','$mpesa_code','$amount_paid', '$date_time', 'MPESA', '$client_names','$clientid','$mobile','')" ,""); 
	  
 
	//$rs_=fetchValue_query("INSERT INTO `client_license` (`id`, `clientid`, `invoice_no`, `status`, `dated`, `expiry_date`) VALUES (NULL, '$clientid', '$invoiceid', '1', '$date_time', '$expiry_date');","" );
	
	$strData["order_paid"][0]="OK";
	$strData["order_paid"][1]="";
}else if(@$var_payment["ResultDesc"]=="The transaction is being processed" || @$var_payment["errorMessage"]=="The transaction is being processed")
{
	$strData["order_paid"][0]="NOTOK";
	$strData["order_paid"][1]="The transaction is being processed";
}
else{
	$strData["order_paid"][0]="NOTOK";
	$strData["order_paid"][1]="Payment not detected";		
	
}
echo json_encode($strData);



?>


 