<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../../include/dbinfo.inc.php");  
require_once("../../include/admin.func.php");

$rid = @$_POST['rid'];
//$rid='{"latlng":"0.0,0.0","latlng2":"0.0,0.0","imei":"76AE41752DAC53AC","productid":"1","act":"create_order","quantity":"400","HTTP_USER_AGENT":"ANDROID"}';
 
$protocol = ((!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] != 'off') || $_SERVER['SERVER_PORT'] == 443) ? "https://" : "http://"; 
$url = $protocol . $_SERVER['HTTP_HOST'] . $_SERVER['REQUEST_URI'];
$path=str_replace("/appi/mpesa/subscription_stk_push.php","", $url); 
$push_url=$path ."/settings/mpesa_stkpush/subscription_stk_push.php"; 
$check_url=$path ."/settings/mpesa_stkpush/subscription_stk_check.php"; 
 
if(!empty($rid))
{  
	$authdata = json_decode($rid, TRUE); 
	$imei = string_sanitize(@$authdata['imei']);  
	$clientid=fetchValue_query("select id from client where deviceid='$imei' ",0); 
	//$clientid= $imei;
	$invoiceid = string_sanitize(@$authdata['invoiceid']); 
	$act= string_sanitize(@$authdata['act']);
	$mobile=trim(@string_sanitize(@$authdata['mobile']));   
	$selectedMonths=(float)@$authdata['selectedMonths'];
	$selectedDays=(float)@$authdata['selectedDays'];
	$subscription_type=@$authdata['subscription_type'];
	
	if($subscription_type==""){$subscription_type="Monthly";} //Backward Compatibility
	if($selectedDays==""){$selectedDays=1;} //Backward Compatibility
	
	if($act=="push")
	{   
		if(@$invoiceid==""){
			$dated=date("Y-m-d");
			$subscription_option=trim(@string_sanitize(@$authdata['subscription_option']));   
			$regfee=@fetchValue_query("select value from `settings`  where settings='$subscription_option' ","0");  
			
			
			if($subscription_type=="Monthly"){ 
				if(@$regfee==""){
					$regfee=100; 
				} 
				$regfee= $regfee*$selectedMonths;
				$period=$selectedMonths;
			}else { 
				if(@$regfee==""){
					$regfee=10;
				} 
				$regfee= $regfee*$selectedDays;
				$period=$selectedDays;
			}
			 
			$res=array(); 
			$rs_=fetchValue_query("INSERT INTO `client_license_invoice` 
			(`id`, `clientid`, `invoice_no`, `dated`, `amount_due`, `payment_ref`, `status`, `amount_paid`,`payer_phone`, `date_paid`,`method`,`expiry_date`,`currency`,`subscription_type`,`period`) 
			VALUES (NULL, '$clientid', '', '$dated', '$regfee', '', '0', '', '', '', '','','KES','$subscription_type','$period' ) ","");
			 
			 
			 
			$invoiceid=fetchValue_query("select id from `client_license_invoice` where clientid='$clientid' order by id desc","0");
			 
			$invoice_no="EVC/".str_pad($invoiceid, 9, "0", STR_PAD_LEFT);
			$rs_=fetchValue_query("update `client_license_invoice` set invoice_no='$invoice_no'  where id='$invoiceid' ","");
		}
		
		if($invoiceid!="")
		{
			$fields["cid"]=$invoiceid;
			$fields["clientid"]=@$clientid; 
			$fields["mobile"]=$mobile;
			$get=curl_init(); 
			 
			curl_setopt($get,CURLOPT_URL,$push_url);
			curl_setopt($get, CURLOPT_HTTPAUTH, CURLAUTH_ANY);
			//curl_setopt($get, CURLOPT_USERPWD, $username . ":" . $password);
			curl_setopt($get,CURLOPT_RETURNTRANSFER,1);
			curl_setopt($get,CURLOPT_CONNECTTIMEOUT ,60);
			curl_setopt($get, CURLOPT_SSL_VERIFYHOST, 0);
			curl_setopt($get, CURLOPT_SSL_VERIFYPEER, 0);
			curl_setopt($get, CURLOPT_POSTFIELDS,$fields);
			$result=curl_exec($get); 
			curl_close($get);
			 
			//echo $result;
			$temp=json_decode($result,true);
			if(@$temp["payment_request"]["0"]=="OK")
			{ 
				$rs_obj = fetchValue_array("select id,clientid, dated,amount_due,amount_paid,invoice_no,date_paid,payer_phone,status from client_license_invoice where id='$invoiceid'"); 
				$obj=$rs_obj[0];     
				$data["res"]=$act;
				$data["status"]="Ok";
				$data["statusCode"]="1";
				$data["data"]=$obj;
				$data["statusMessage"]="Success";
			}else
			{
				$data["res"]=$act;
				$data["status"]="Error";
				$data["statusCode"]="0";
				$data["data"]=NULL;
				$data["statusMessage"]=$temp["payment_request"]["1"];
			}  
			echo json_encode($data);
		}else
		{
			$data["res"]=$act;
			$data["status"]="Error";
			$data["statusCode"]="0";
			$data["data"]=NULL;
			$data["statusMessage"]="Invalid invoice";
		}
	}else if($act=="check")
	{  
		$fields["cid"]=$invoiceid;
		$fields["clientid"]=@$clientid; 
		$fields["employeeid"]=@$employeeid;  
		$get=curl_init();
		 
		curl_setopt($get,CURLOPT_URL,$check_url);
		curl_setopt($get, CURLOPT_HTTPAUTH, CURLAUTH_ANY);
		//curl_setopt($get, CURLOPT_USERPWD, $username . ":" . $password);
		curl_setopt($get,CURLOPT_RETURNTRANSFER,1);
		curl_setopt($get,CURLOPT_CONNECTTIMEOUT ,60);
		curl_setopt($get, CURLOPT_SSL_VERIFYHOST, 0);
		curl_setopt($get, CURLOPT_SSL_VERIFYPEER, 0);
		curl_setopt($get, CURLOPT_POSTFIELDS,$fields);
		$result=curl_exec($get);  
 		 
		
		curl_close($get);
		 
		 
		$temp=json_decode($result,true);
		if($temp["order_paid"]["0"]=="OK")
		{   
			$dated=date("Y-m-d H:i:s"); 
			$amount_paid=fetchValue_query("select amount_due from client_license_invoice where id='$invoiceid'",0);
			$regfee=@fetchValue_query("select value from `settings`  where settings='subscription_fee' ","0"); 
			$period= fetchValue_query("select period from client_license_invoice where id='$invoiceid'",0);
			$subscription_type= fetchValue_query("select subscription_type from client_license_invoice where id='$invoiceid'",0);
			
			if($subscription_type==""){$subscription_type="Monthly";} //Backward Compatibility
			if($period==""){$period=$selectedMonths;} //Backward Compatibility
			
			if($subscription_type=="Monthly"){
				$expirydate=date('Y-m-d', strtotime("+$period month", strtotime($dated)) ); 
			}else{
				$expirydate=date('Y-m-d', strtotime("+$period day", strtotime($dated)) ); 
			}
			 
			$invoice_no=fetchValue_query("select invoice_no from client_license_invoice where id='$invoiceid'",0);   
			$rs_=fetchValue_query("INSERT INTO `client_license` (`id`, `clientid`, `invoice_no`, `status`, `dated`, `expiry_date`) VALUES (NULL, '$clientid', '$invoice_no', '1', '$dated', '$expirydate');","" );   
			$rs_obj = fetchValue_array("select id,clientid, dated,amount_due,amount_paid,invoice_no,date_paid,payer_phone,status from client_license_invoice  where id='$invoiceid' "); 
			   
			
			$obj=$rs_obj[0];  
			$data["res"]=$act;
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=$obj; 
			$data["statusMessage"]="Success";
		}else
		{
			$data["res"]=$act;
			$data["status"]="Error";
			$data["statusCode"]="0";
			$data["data"]=NULL;
			$data["statusMessage"]=$temp["order_paid"]["1"];
		} 
		echo json_encode($data);
	}else if($act=="get_license")
	{   
			$rs_license=fetchValue_array("select * from `client_license`  where clientid='$clientid' order by id desc"  ); 
			$res=array();
			if(sizeof($rs_license)>0){
				$dated=date("Y-m-d");
				$res[0]=$rs_license[0][2];
				$res[1]=$rs_license[0][4];
				$res[2]=$rs_license[0][5];
				$res[3]=(int)days_to_expiry($dated,$rs_license[0][5])>=0?"Valid":"Expired";
			} else{ 
				$startdate=date("Y-m-d"); 
				$dated=date("Y-m-d H:i:s"); 
				$expirydate=date('Y-m-d', strtotime('+30 day', strtotime($startdate)) ); 
				$invoiceid="Free License";
				$rs_=fetchValue_query("INSERT INTO `client_license` (`id`, `clientid`, `invoice_no`, `status`, `dated`, `expiry_date`) VALUES (NULL, '$clientid', '$invoiceid', '1', '$dated', '$expirydate');","" );
				$rs_license=fetchValue_array("select * from `client_license`  where clientid='$clientid' order by id desc"  ); 
				 
				if(sizeof($rs_license)>0){
					$dated=date("Y-m-d");
					$res[0]=$rs_license[0][2];
					$res[1]=$rs_license[0][4];
					$res[2]=$rs_license[0][5];
					$res[3]=(int)days_to_expiry($dated,$rs_license[0][5])>0?"Valid":"Expired";
				} 
			}
			
			   
			$data["res"]=$act;
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=$res; 
			$data["statusMessage"]="Success"; 
		 
		echo json_encode($data);
	} 
	else if($act=="free_license")
	{    
			$startdate=date("Y-m-d"); 
			$dated=date("Y-m-d H:i:s"); 
			$expirydate=date('Y-m-d', strtotime('+30 day', strtotime($startdate)) ); 
			$invoiceid="Free License";
			$rs_=fetchValue_query("INSERT INTO `client_license` (`id`, `clientid`, `invoice_no`, `status`, `dated`, `expiry_date`) VALUES (NULL, '$clientid', '$invoiceid', '1', '$dated', '$expirydate');","" ); 
			  
			
			$rs_obj =[]; 
			$obj=$rs_obj[0];  
			$data["res"]=$act;
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=$obj; 
			$data["statusMessage"]="Success"; 
		 
		echo json_encode($data);
	}
	 else  if($act=="get_invoice")
	{ 
		$rs_obj = @fetchValue_array("select id,clientid, dated,amount_due,amount_paid,invoice_no,date_paid,payer_phone,status from client_license_invoice where clientid='$clientid' and status='99' "); 
		 if(sizeof($rs_obj )>0){
			$obj=$rs_obj[0];      
			$data["res"]=$act;
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=$obj;
			$data["statusMessage"]="";
		}else{
			//$rs_  =@fetchValue_query("delete from expert_call_license_invoice where clientid='$clientid' and brokerid='$brokerid'  and status<>'1' ",""); 
			$data["res"]="get_invoice";
			$data["status"]="NotOk";
			$data["statusCode"]="1";
			$data["data"]="";
			$data["statusMessage"]="";
		}
		echo json_encode($data); 
	}else  if($act=="reset")
	{  
		$rs_=fetchValue_query("update `client_license_invoice` set   payment_ref ='',payer_phone ='',status ='' where id='$invoiceid' ","");
		$rs_obj = fetchValue_array("select id,clientid, dated,amount_due,amount_paid,invoice_no,date_paid,payer_phone,status from client_license_invoice where id='$invoiceid' ");
		
		$obj=$rs_obj[0];      
		$data["res"]="get_invoice";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$obj;
		$data["statusMessage"]="";
		
		echo json_encode($data); 
	}else{
		$data["res"]="pay_invoice";
		$data["status"]="Error";
		$data["statusCode"]="0";
		$data["data"]=NULL; 
		$data["statusMessage"]="Invalid instruction";
		echo json_encode($data);
	} 
	 
}else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"pay_invoice\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
} 
?>