<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");
//echo   $_POST['rid'] ."<<here";exit;
$rid = @$_POST['rid'];
$act="get_employee_details";
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE);
	if(!is_array($authdata)){ $authdata = array(); }
	$imei = @$authdata['imei'];

	/* The device id IS the credential here: the account is resolved by
	   client.deviceid. An empty one matches any account whose device was
	   never set, which serves - and on an update endpoint, rewrites - that
	   account for a caller who presented nothing. Reject it before the
	   lookup. json_decode also returns a non-array for a malformed or
	   scalar body, and indexing that is a fatal TypeError in PHP 8. */
	if(trim((string)$imei)===""){
		echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"401",
			"data"=>array(),"client_known"=>"0",
			"statusMessage"=>"This device is not linked to an account. Please sign in."));
		return;
	}
	$clientid=@fetchValue_query("select id from client where deviceid='$imei'","0");   
	$rs_client=@fetchValue_array("SELECT id,names,email,mobile FROM `client` where  id='$clientid' ");
	
	$res=array();
	if(sizeof($rs_client)>0  )  
	{ 
		$client=$rs_client[0]; 
	  	     
		$res[0]=$client[0];  
		$res[1]=$client[1];  
		$res[2]=$client[2];  
		$res[3]= $client[3];  
			$newname = "img_".$client[0].".jpg";	
			$target =  '../media/profile/'.$newname; 
		$res[4]= $target;
	}
		 
	$data["res"]="$act";
	$data["status"]="Ok"; 
	$data["statusCode"]="1";
	$data["data"]=$res; 
	$data["statusMessage"]="Success"; 
	echo json_encode($data); 
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}

?>