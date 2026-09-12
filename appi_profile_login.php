<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$act="profile_login";
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE);  
	$imei = string_sanitize(@$authdata['imei']); 
	$email = string_sanitize(trim(@$authdata['email']));
	$password = @$authdata['password'];
	$password  = hash('sha256', @$password); 
	$auto=@$authdata['auto'];
	if($auto=="0"){
		$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status from `client` c where email='$email' and password='$password' and client_type='tourist' ");
		if(sizeof($rs_client)>0){
			$clientid=$rs_client[0][4];
			$rs_=fetchValue_query("update client set deviceid='$imei' where id='$clientid'","");
		}
	  
	}else{
		 
		$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status from `client` c where (`deviceid` = '$imei'   and client_type='tourist' ) or (email='$email' and password='$password' and client_type='tourist' ) ");
	} 
	
	if(sizeof($rs_client)=='1')  
	{  
		$client=$rs_client[0];
		$clientid=$client[4];
		@$imei_num=@$client[5];  
		if(trim($imei_num)=="" || $imei_num!= $imei )
		{
			fetchValue_query("update client set `deviceid`='$imei' where id='$clientid'","");
		}
		
		$status=@$client[6];  
		if($status=="1"){ 
			$newname = "img_".$clientid.".jpg";	
			$target =  '../media/profile/'.$newname; 
			if(is_file($target)){
				$client[7]=$target;
			}else{
				$client[7]="";
			} 
			  
			if( $client[3]=="director"){  
				$strv_qr="ST#!".strtoupper(hash('sha256', $clientid.date("YmdHi")));
				$rs_=fetchValue_query("update `client` set pointqr='$strv_qr' where id='$clientid'","");
				$client[8]=$strv_qr;
			} else{
				$client[8]="";
			}
			
			$currency=fetchValue_query("select currency from `client_currency` where clientid='$clientid'","0");
			$currencydetails=fetchValue_query("select details from `client_currency` where clientid='$clientid'","0");
			
			$client[9]=$currency==""?"KES":$currency; 
			$client[10]=$currencydetails==""?"Kenya Shilling":$currencydetails;
			$client[11]= fetchValue_query("select role from client where id='$clientid'","0");
			$client[12]= fetchValue_query("select companyid from client where id='$clientid'","0");
			
			$_SESSION["imei"]=$imei;
			
			$data["res"]="$act";
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=@$client;
			$data["statusMessage"]="Success";
			echo json_encode($data);
		} else {
			$data["res"]="$act";
			$data["status"]="Error";
			$data["statusCode"]="100";
			$data["data"]="";
			$data["statusMessage"]="Your account is disabled, please contact Carwash Masters to resolve the problem"; 
			echo json_encode($data); 
		}
	}
	else 
	{  
		$data["res"]="$act";
		$data["status"]="Error";
		$data["statusCode"]="100";
		$data["data"]="";
		$data["statusMessage"]="Invalid username or password"; 
		echo json_encode($data); 
	}  
	 
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}

?>