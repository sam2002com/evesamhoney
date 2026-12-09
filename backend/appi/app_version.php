<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid'];
 
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE); 
	//$USER_AGENT = @$authdata['HTTP_USER_AGENT'];  
	//$rs_order=fetchValue_array("select * from `order_process` where `id` = '".$orderid."' and supplierid='$clientid'"); 
	 
	$APP_VERSION = @$authdata['APP_VERSION'];
	 
	$current_app_version= fetchValue_array("select * from app_version" );
	if(sizeof($current_app_version)>0){
		$version=$current_app_version[0]; 
		if(@$version[2]=="1"){
			if((int)(str_replace(".","", $version[1]))<=(int)(str_replace(".","", $APP_VERSION))){
				$data["res"]="app_version";
				$data["status"]="Ok";
				$data["statusCode"]="1";
				$data["data"]="";
				$data["statusMessage"]="Success4"; 
				echo json_encode($data);				
			}else{ 
				$end_date=@$version[4];
				$date=date("Y-m-d");
				$days =getDays($end_date,$date); 
				$app_store=""; 
				if( (int)$days >=0){
					$response[0]="To continue, please download our updated app from app store";
					$response[1]="0";
					$response[2]="1";
					$response[3]=@$app_store;
					$response[4]=@$version[1];
				}else{
					$response[0]="We have updated our app, please update from app store to continue enjoying our services";
					$response[1]= "$days";
					$response[2]="0";
					$response[3]=@$app_store;
					$response[4]=@$version[1];
				} 
				$data["res"]="app_version";
				$data["status"]="Old_version";
				$data["statusCode"]="100";
				$data["data"]=$response;
				$data["statusMessage"]="Success3"; 
				echo json_encode($data);
			}
		}else{
			$data["res"]="app_version";
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]="";
			$data["statusMessage"]="Success2"; 
			echo json_encode($data);
		}		
	}else{ 
		$data["res"]="app_version";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]="";
		$data["statusMessage"]="Success1"; 
		echo json_encode($data);
	} 
	 
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"get_order_status\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}

?>