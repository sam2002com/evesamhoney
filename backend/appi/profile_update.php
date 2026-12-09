<?php

set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$authdata=json_decode($rid,true);
if(!is_array($authdata)){ $authdata = array(); }
$act= string_sanitize(@$authdata['act']); 
if(!empty($rid))
{  
	if(@$authdata['HTTP_USER_AGENT']=="ANDROID")  
	{  	   
		$imei = string_sanitize(@$authdata['imei']);

		/* The device id IS the credential here: the account is resolved by
		   client.deviceid. An empty one matches any account whose device was
		   never set, which serves - and on an update endpoint, rewrites - that
		   account for a caller who presented nothing. Reject it before the
		   lookup. json_decode also returns a non-array for a malformed or
		   scalar body, and indexing that is a fatal TypeError in PHP 8. */
		if(trim($imei)===""){
			echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"401",
				"data"=>"","client_known"=>"0",
				"statusMessage"=>"This device is not linked to an account. Please sign in."));
			return;
		}
		$idnumber = string_sanitize(trim(@$authdata['idnumber'])); 
		$email = string_sanitize(trim(@$authdata['email'])); 
		$currency=string_sanitize(trim(@$authdata['currency']));
		 
		$rs_client=fetchValue_array("select * from `client` where `deviceid` = '".$imei."'   ");
		 
		if($act=="delete_profile"){
			$clientid=$rs_client[0][0];
			if(@$authdata['do']=="deleteupload"){   
				//delete upload  
				$filename =  "../media/profile/img_".$clientid.".jpg";	
				if(is_file( __DIR__ ."/".$filename) ){
				 	unlink( __DIR__ ."/".$filename); 	 
				} 
			}else if(@$authdata['do']=="deletefinancial"){ 
				$rs_=@fetchValue_query("delete from `networth` c where `clientid` = '$clientid'  ","" );  
				$rs_=@fetchValue_query("delete from `cashflow` c where `clientid` = '$clientid'  ","" );  
				$rs_=@fetchValue_query("delete from `client_currency` c where `clientid` = '$clientid'  ","" ); 
			}else if (@$authdata['do']== "deletebudget") { 
				$rs_=@fetchValue_query("delete from `budget` c where `clientid` = '$clientid' ","" );  
			}else if (@$authdata['do']=="deletepayments") {
				 $rs_=@fetchValue_query("delete from `payments` c where `clientid` = '$clientid'  ","" );  
			}else if (@$authdata['do']=="deleteprofile") {
				$rs_=@fetchValue_query("delete from `client` c where `id` = '$clientid'  ","" ); 
			}  
			
			$data["res"]="$act";
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=@$client;
			$data["statusMessage"]="Success";
			echo json_encode($data);
		}else if(sizeof($rs_client)==1)  
		{   
			if($act=="update_names"){
				$names = string_sanitize(trim(@$authdata['names'])); 
				$rs_=fetchValue_query("update client set names='$names'  where `deviceid` = '".$imei."' ",""); 
			}else if($act=="update_mobile"){
				$mobile = string_sanitize(trim(@$authdata['mobile']));
					if($mobile=="" || (int)fetchValue_query("select count(1) from client where mobile='$mobile' and id<>'".$rs_client[0][0]."'",0)>0){
						echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"100","data"=>"",
							"statusMessage"=>$mobile=="" ? "Enter a mobile number" : "That mobile number is already registered"));
						return;
					} 
				$rs_=fetchValue_query("update client set mobile='$mobile'  where `deviceid` = '".$imei."' ",""); 
			}else if($act=="update_email"){
				$email = string_sanitize(trim(@$authdata['email'])); 
				if(!filter_var($email,FILTER_VALIDATE_EMAIL) || (int)fetchValue_query("select count(1) from client where email='$email' and id<>'".$rs_client[0][0]."'",0)>0){
						echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"100","data"=>"",
							"statusMessage"=>"Enter an e-mail address that is not already registered"));
						return;
					}
					$rs_=fetchValue_query("update client set email='$email'  where `deviceid` = '".$imei."' ",""); 
			}else if($act=="update_password"){
				/* This used to read:
				       where deviceid='$imei' or email='$idnumber'
				   with no check of the existing password. `idnumber` comes straight
				   from the caller, so any registered user could set any other
				   account's password simply by naming their email - a full account
				   takeover, and the OR changed the caller's row at the same time.
				
				   The device alone identifies the account now, and the current
				   password has to be right before a new one is written. */
				$new_password = (string)@$authdata['password'];
				$current      = (string)@$authdata['current_password'];
				$imei_sql     = string_sanitize($imei);
				$clientid=$rs_client[0][0];
					$stored=(string)fetchValue_query("select password from `client` where `deviceid`='$imei_sql'",0);
				
				if(strlen($new_password)<6){
					$data["res"]="update_password"; $data["status"]="Error";
					$data["statusCode"]="100"; $data["data"]="";
					$data["statusMessage"]="Use a password of at least 6 characters";
					echo json_encode($data); return;
				}
				if(!password_check($current, $stored, $clientid)){
					$data["res"]="update_password"; $data["status"]="Error";
					$data["statusCode"]="100"; $data["data"]="";
					$data["statusMessage"]="Your current password is not correct";
					echo json_encode($data); return;
				}
				$password = string_sanitize(password_make($new_password));
				$rs_=fetchValue_query("update client set password='$password' where `deviceid`='$imei_sql'","");
			}else if($act=="update_currency"){
				/* The client picks their billing currency at sign-up; this lets
				   them change it later from the app's settings tab.

				   Whitelisted rather than taken as given: prices are only
				   published in these two, and an unknown currency would leave
				   packages and amenities with no cost to show. The display
				   label is derived here too, so the client cannot mislabel it. */
				$labels=array("KES"=>"Kenya Shillings","USD"=>"US Dollars");
				$currency=strtoupper(string_sanitize(trim(@$authdata['currency'])));

				if(!isset($labels[$currency])){
					$data["res"]="$act";
					$data["status"]="Error";
					$data["statusCode"]="101";
					$data["data"]="";
					$data["statusMessage"]="Unsupported currency";
					echo json_encode($data);
					return;
				}

				$currencydetails=$labels[$currency];
				$thisclientid=fetchValue_query("select id from client where `deviceid`='$imei'",0);

				/* One row per client, and the table has no unique key, so clear
				   any existing row before writing rather than risking duplicates
				   that the profile read would then pick between arbitrarily. */
				fetchValue_query("delete from `client_currency` where clientid='$thisclientid'","");
				fetchValue_query("insert into `client_currency` values (NULL,'$thisclientid','$currency','$currencydetails')","");

				proc_log("client",$thisclientid,"Billing currency changed to $currency","Profile");
			}
			  
			$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status  from client c where `deviceid` = '$imei'  ");
			$client=$rs_client[0];
			/* id is column 4 of the select above, not 0 - 0 is names. Reading
			   the name as the id meant the profile photo was looked up as
			   img_<name>.jpg (uploads are saved as img_<id>.jpg), the director
			   QR update matched no row, and the currency read below always fell
			   through to its KES default whatever the client had chosen. */
			$clientid= $client[4];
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
			
			$data["res"]="$act";
			$data["status"]="Ok";
			$data["statusCode"]="1";
			$data["data"]=@$client;
			$data["statusMessage"]="Success";
			echo json_encode($data);
		  
		}
		else 
		{ 
			  
			$data["res"]="profile_update";
			$data["status"]="Error";
			$data["statusCode"]="100";
			$data["data"]="";
			$data["statusMessage"]="You account has an error, please contact us for assistance"; 
			echo json_encode($data);
			 
		}  
	}
	else 
	{  
		$msg = "Error";
		$StatusCode = 101;
		$StatusMessage ="Access Denied!";
		echo  "{\"res\":\"profile_update\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
	}
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"profile_update\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}

?>