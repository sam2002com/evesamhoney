<?php
include "../../include/dbinfo.inc.php";
include "../../include/admin.func.php"; 
include "till_number.php";
include "stk_push_functions.php";


$cid=@$_POST["cid"];
$clientid=@$_POST["clientid"]; 
$customer_phone = @$_POST["mobile"]; 
$amount=fetchValue_query("select amount_due from client_director_license_invoice where id='$cid'",0); 
$transactiondesc="Subscription fee"; 
$accountno=fetchValue_query("select invoice_no from client_director_license_invoice where id='$cid'",0); 

$strData["payment_request"]=array();
if(strlen($customer_phone)==12 && substr($customer_phone,0,3)=="254")
{
		//mobile ok
}else if(strlen($customer_phone)==10 && (substr($customer_phone,0,2)=="07" || substr($customer_phone,0,2)=="01" )){
	$customer_phone="254".substr($customer_phone,1,strlen($customer_phone)-1);		
}else
{
	$strData["payment_request"][0]="NOTOK";
	$strData["payment_request"][1]="Invalid mobile number";
	echo json_encode($strData);
	exit;
} 
/*
if($customer_phone=="")
{
	$client_mobile=fetchValue_query("update client set mobile='$customer_phone' where id='$clientid'",0);
}*/ 
 
$stkPush=  process_mpesa_stkpush($customer_phone,$accountno,$transactiondesc,$amount);
$var_request=array();
$var_request=json_decode($stkPush,true);
if(@$var_request["CustomerMessage"]=="Success. Request accepted for processing" )
{
	$mpesa_code=@$var_request["CheckoutRequestID"];
	$query="update client_director_license_invoice set  payment_ref='$mpesa_code', status='99',payer_phone='$customer_phone' where id='$cid'";
	$rs=fetchValue_query( $query,"");
	$strData["payment_request"][0]="OK";
	$strData["payment_request"][1]="";	
}else
{
	$strData["payment_request"][0]="NOTOK";
	if(@$var_request["CustomerMessage"]=="Bad Request - Invalid PhoneNumber" || @$var_request["errorMessage"]=="Bad Request - Invalid PhoneNumber")
	{
		$strData["payment_request"][1]="Invalid mobile number provided, edit your paying mobile number";
	}else if(@$var_request["CustomerMessage"]=="[CBS - ] No ICCID found" || @$var_request["errorMessage"]=="[CBS - ] No ICCID found" )
	{
		$strData["payment_request"][1]="Invalid mpesa mobile number, change paying mobile number";
	}
	else
	{
		$strData["payment_request"][1]="Your mobile failed to accept payment request, change paying mobile number";
		//$strData["payment_request"][1]=@$var_request["CustomerMessage"];
	}
}
echo json_encode($strData);





?>


 