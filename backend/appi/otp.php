<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$act="get_otp";
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE); 
	if(@$authdata['do']=="verify_mobile"){ 
		$imei = @$authdata['imei']; 
		$mobile= @$authdata['mobile'];  
		if(strlen($mobile)==9){
			$mobile="0".$mobile;
		}
		$otp = @$authdata['otp'];
		/* Each send rings a real phone and costs a real message. Limited per
		   number, so nobody can be made to ring on demand. */
		$rl_msg = rate_limit_hit("otp",$mobile,5,15);
		if($rl_msg!==""){
			echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"429",
				"data"=>"","statusMessage"=>$rl_msg));
			return;
		}
		$response=sendSMS($mobile,$otp);
		if(strpos ($response,"Message successfully queued")>0 ){
			$res=array(); 	  
			$data["res"]="$act";
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=$res;
			$data["statusMessage"]="Success";
			echo json_encode($data); 
		}else{
			$msg = "Error";
			$StatusCode = 101;
			$StatusMessage ="Message was not sent $response";
			echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}"; 
		}

	}else if(@$authdata['do']=="verify_mobile_attach_staff"){ 
		$imei = @$authdata['imei']; 
		$mobile= @$authdata['mobile']; 
		$imei=string_sanitize($imei);
		$clientid= trim($imei)=="" ? "" : fetchValue_query("select id from client where deviceid='$imei'",0);
		if(strlen($mobile)==9){
			$mobile="0".$mobile;
		}
		$rs_staff=fetchValue_array("select id,names,email from `client` where mobile='$mobile'" );
		$dup=fetchValue_query("select count(1) from `client` where mobile='$mobile' and carwashid in (select id from carwash where clientid='$clientid')",0);
		if((int)$dup==0){
			if(sizeof($rs_staff)==1){
				$otp = @$authdata['otp']; 
				$response=sendSMS($mobile,$otp);
				if(strpos ($response,"Message successfully queued")>0 ){
					$res=$rs_staff[0]; 	  
					$data["res"]="$act";
					$data["status"]="Ok";
					$data["statusCode"]="1";
					$data["data"]=$res;
					$data["statusMessage"]="Success";
					echo json_encode($data); 
				}else{
					$msg = "Error";
					$StatusCode = 101;
					$StatusMessage ="Message was not sent $response";
					echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}"; 
				}
			}else{
				$msg = "Error";
				$StatusCode = 101;
				$StatusMessage ="Staff with specified mobile number was not found";
				echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
			}
		}else{
			$msg = "Error";
			$StatusCode = 101;
			$StatusMessage ="The mobile belongs to one of your staff, please move them instead";
			echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
		}

	}else{
		$authdata = json_decode($rid, TRUE);  	  
		$imei = @$authdata['imei'];
		$idnumber = @$authdata['idnumber']; 
		$mobile=@fetchValue_query("select mobile from client where  email='$idnumber' ","0");  
		if(strlen($mobile)==9){
			$mobile="0".$mobile;
		}
		$otp = @$authdata['otp'];
		/* Each send rings a real phone and costs a real message. Limited per
		   number, so nobody can be made to ring on demand. */
		$rl_msg = rate_limit_hit("otp",$mobile,5,15);
		if($rl_msg!==""){
			echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"429",
				"data"=>"","statusMessage"=>$rl_msg));
			return;
		}
		$response=sendSMS($mobile,$otp);
		//echo $response;
		if(@$mobile!=""){
			if(strpos ($response,"Message successfully queued")>0 ){
				$res=array(); 	  
				$data["res"]="$act";
				$data["status"]="Ok";
				$data["statusCode"]="1";
				$data["data"]=$res;
				$data["statusMessage"]="Success";
				echo json_encode($data); 
			}else{
				$msg = "Error";
				$StatusCode = 101;
				$StatusMessage ="Message was not sent $response";
				echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
		
			}
		}else{
			$msg = "Error";
			$StatusCode = 101;
			$StatusMessage ="The email provide is not registered";
			echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}"; 
		}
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