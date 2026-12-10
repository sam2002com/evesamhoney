<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json'); 
require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php"); 
session_start();
if(@$_SESSION["tour_logged"] != 1){ http_response_code(403); exit; }
$ticket_no = string_sanitize(@$_POST['ticket_no']);   
if(!empty($ticket_no))
{   
	$res =fetchValue_array("select * from `complaint_chat` where ticket_no='$ticket_no' order by id asc");
	foreach($res as $msg)
	{
		if($msg[11]=="mobile" and $msg[7]=="1" ){ 
			$rs_=fetchValue_query("update `complaint_chat`  set status='2' where id='".$msg[0]."'  ","");
		}
	}
	$data["res"]="get_complaint_message";
	$data["status"]="Ok";
	$data["statusCode"]="1";
	$data["data"]=$res; 
	echo json_encode($data); 
}
else
{ 
	echo "";
}

?>