<?php 
	set_time_limit(60*60); // set title limit
	header('Content-Type: text/json');
	
	require_once("../include/dbinfo.inc.php");  
	require_once("../include/admin.func.php"); 
session_start();
if(@$_SESSION["tour_logged"] != 1){ http_response_code(403); exit; }
	$ticket_no = string_sanitize(@$_POST['ticket_no']);   
	$message=string_sanitize(@$_POST['msg']);  
	$quoteid="";
	$remoteid=""; 
	$type="message";
	$deviceid=fetchValue_query("select deviceid from  complaints where ticket_no='$ticket_no'
	union select deviceid from  complaints_closed  where ticket_no='$ticket_no'
	union select deviceid from  complaints_processing where  ticket_no='$ticket_no'  ","0");
	sendMessage($ticket_no,$message,$quoteid,$type,$deviceid);
 

?>