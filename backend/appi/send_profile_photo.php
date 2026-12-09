<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$imei = @$_POST['imei'];  
$act= @$_POST['act'];
//$rid ='{"latitude":0,"longitude":0,"imei":"76AE41752DAC53AC","txtPermit":"1794","HTTP_USER_AGENT":"ANDROID"}';
    
	if($imei!="" )  
	{ 
		//echo json_encode($_FILES);
		if(isset($_FILES['profile_photo']['name']))
		{	
			$ext = pathinfo($_FILES['profile_photo']['name'], PATHINFO_EXTENSION); 
			$id=fetchValue_query("select id from client where deviceid ='$imei'",0); 
			if($id==""){
				$id=fetchValue_query("select id from client_visitor where deviceid ='$imei'",0); 
			}
			$newname = "img_".$id.".jpg";	
			$target =  '../media/profile/'.$newname;  
			
			if(is_file($target)){
				unlink($target);
			}  
			move_uploaded_file( $_FILES['profile_photo']['tmp_name'], __DIR__ ."/".$target);  
			$data["res"]=$act;
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]="$target"; 
		} else
		{ 
			$data["res"]=$act;
			$data["status"]="Error";
			$data["statusCode"]="101";
			$data["statusMessage"]= "Invalid image";
			$data["data"]="";
		} 
		echo json_encode($data);
			 
	}
	else 
	{
		$data = array(
			"res"=>"send_profile_photo",
		  	"status" => "Error",
		  	"statusCode" => "101",
		  	"statusMessage" => "Access Denied!"
			);
			echo json_encode($data);
	}   
	

 

?>