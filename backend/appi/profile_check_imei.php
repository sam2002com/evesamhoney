<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$act="profile_check_imei"; 
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE);  	  
	$imei = @$authdata['imei'];
	$dup=fetchValue_query("select count(1)  from `client`  where `deviceid` = '$imei' ","0");
 	
	if((int)$dup==1)
	{   
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=NULL;
		$data["statusMessage"]="Success";
		echo json_encode($data); 
	} 
	else 
	{  
		$data["res"]="$act";
		$data["status"]="Error";
		$data["statusCode"]="100";
		$data["data"]="";
		$data["statusMessage"]="This device has no account"; 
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