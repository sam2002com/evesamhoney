<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$authdata=json_decode($rid,true);
if(!empty($rid))
{  
	if(@$authdata['HTTP_USER_AGENT']=="ANDROID")  
	{  	   
		$imei = string_sanitize(@$authdata['imei']); 
		$mobile = string_sanitize(trim(@$authdata['mobile'])); 
		$email = string_sanitize(trim(@$authdata['email'])); 
		if(trim($imei)==""){
				echo json_encode(array("res"=>"profile_setup","status"=>"Error","statusCode"=>"100",
					"data"=>"","statusMessage"=>"This device could not be identified"));
				return;
			}
			$rs_client=fetchValue_query("select count(1) from `client` where `deviceid` = '".$imei."' or mobile='".$mobile."'  or email='".$email."' ",0); 
		 
		if((int)$rs_client ==0)  
		{  
			$names = string_sanitize(trim(@$authdata['names'])); 
			$mobile = string_sanitize(trim(@$authdata['mobile']));
			$email = string_sanitize(trim(@$authdata['email'])); 
			$password = @$authdata['password'];
			$password  = string_sanitize(password_make($password));	 		 
			/* Travellers are "tourist" throughout the rest of the system: it is what
			   the traveller site admits, what the staff login refuses, and what the
			   portal lists under Tourists. Registering them as "client" put them in
			   neither camp. */
			$client_type= "tourist";
			$currency=string_sanitize(trim(@$authdata['currency'])); 
			$currencydetails=string_sanitize(trim(@$authdata['currencydetails'])); 
			
			if(@$names!="" &&  $mobile!="" &&   $email!="" &&   @$authdata['password']!=""  )  
			{  
				$dated=date("Y-m-d");   
				/* Named columns, because `client` has sixteen and this listed ten -
				   MySQL rejected the row with "Column count doesn't match value count",
				   which under PHP 8 is a fatal, so registering from the app could never
				   succeed. All sixteen are NOT NULL with no default, so the six staff
				   columns are written empty rather than left out. */
				$rs_=fetchValue_query("insert into `client`
					(`names`,`deviceid`,`mobile`,`date_created`,`email`,`password`,`client_type`,`pointqr`,`status`,`companyid`,`branchid`,`rights`,`sectionid`,`extension`,`role`)
					values ('$names','$imei','$mobile','$dated','$email','$password','$client_type','','1','','','','','','')","");
				$clientid=fetchValue_query("select id from client where email='$email' and mobile='$mobile' and deviceid='$imei'","0"); 
				$dated=date("Y-m-d");
				/* A free-licence row used to be written here against a client_license
				   table that does not exist in this database. */
				
				$rs_=fetchValue_query("insert into client_currency values (NULL,'$clientid' ,'$currency','$currencydetails'  )","");  
				  
				$rs_client=fetchValue_array("select id,names from client where `deviceid` = '$imei' ");
				
				if(sizeof($rs_client)>0)
				{ 
					@$client=$rs_client[0];  
					$data["res"]="profile_setup";
					$data["status"]="Ok";
					$data["statusCode"]="1";
					$data["data"]=@$client;
					$data["statusMessage"]="Success";
					echo json_encode($data);
				}else
				{
					$data = array(
				  "res" => "profile_setup",
				  "status" => "Error",
				  "statusCode" => "101",
				  "statusMessage" => "Setting up account failed, contact Globals Comely Consult",
				  "data"=>"" );
				  echo json_encode($data);
				} 
			}
			else 
			{ 
				  
				$data["res"]="profile_setup";
				$data["status"]="Error";
				$data["statusCode"]="100";
				$data["data"]="";
				$data["statusMessage"]="Enter correct details";  
				echo json_encode($data);
				 
			}  
		}
		else 
		{ 
			  
			$data["res"]="profile_setup";
			$data["status"]="Error";
			$data["statusCode"]="100";
			$data["data"]="";
			$data["statusMessage"]="The mobile device, mobile number or e-mail is already registered"; 
			echo json_encode($data);
			 
		}  
	}
	else 
	{  
		$msg = "Error";
		$StatusCode = 101;
		$StatusMessage ="Access Denied!";
		echo  "{\"res\":\"profile_setup\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
	}
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"profile_setup\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}

?>