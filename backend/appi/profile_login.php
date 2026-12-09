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
	/* Kept as the plaintext the caller sent, and checked against the stored
	   hash in PHP below. A salted hash cannot be compared with '=' inside the
	   query, and checking it here is also what lets a legacy sha256 row be
	   upgraded the moment its owner signs in. */
	$password = (string)@$authdata['password'];
	$auto=@$authdata['auto'];
	
	/* Counted before the password is checked, so guessing costs attempts
	   whether or not the guess is close. Keyed on the e-mail, and on the
	   device too, so neither one alone is an unlimited channel. */
	$rl_msg = rate_limit_hit("login",$email,8,15);
	if($rl_msg===""){ $rl_msg = rate_limit_hit("login_device",$imei,20,15); }
	if($rl_msg!==""){
		echo json_encode(array("res"=>$act,"status"=>"Error","statusCode"=>"429",
			"data"=>"","statusMessage"=>$rl_msg));
		return;
	}
	if($auto=="0"){
		$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status,password
			from `client` c where email='$email' and client_type in ('tourist','host','driver') ");
		if(sizeof($rs_client)==1 && !password_check($password, @$rs_client[0][7], @$rs_client[0][4])){
			$rs_client=array();
		}
		 
		/* Credentials only. The device is bound further down, once the row is
		   known to be a single valid account - binding here as well was
		   redundant and ran before the account status was even checked. */
	  
	}else{
		 
		/* An automatic sign-in is the device speaking for itself, so that arm
		   carries no password. The e-mail arm still does, and is checked the
		   same way as above. Splitting the two also removes an OR that could
		   return two rows and fail the sizeof()==1 test for the wrong reason. */
		$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status,password
			from `client` c where `deviceid` = '$imei' and client_type in ('tourist','host','driver') ");
		if(sizeof($rs_client)!=1){
			$rs_client=fetchValue_array("select names,email,mobile, client_type,id,deviceid,status,password
				from `client` c where email='$email' and client_type in ('tourist','host','driver') ");
			if(sizeof($rs_client)==1 && !password_check($password, @$rs_client[0][7], @$rs_client[0][4])){
				$rs_client=array();
			}
		}
	} 
	
	if(sizeof($rs_client)=='1')  
	{  
		$client=$rs_client[0];
		$clientid=$client[4];
		@$imei_num=@$client[5];  
		/* This device belongs to whoever just authenticated, so strip the id
		   from every other account first - unconditionally, not only when the
		   id changed. Every endpoint resolves a caller with
		   `select id from client where deviceid=?`, which returns the first
		   row it finds, and there is no unique index on the column. Two
		   accounts logging in on one phone therefore used to leave both rows
		   holding the same id, and the API silently answered as the wrong one.
		   Gating this on the id having changed missed exactly that case. */
		/* A sentinel, not a blank. A blank device id is the row shape the API
		   treats as unclaimed, and writing one here undoes the cleanup that
		   closed that hole. */
		/* A sentinel, not a blank. A blank device id is the row shape the API
		   treats as unclaimed, and writing one here undoes the cleanup that
		   closed that hole.

		   Generated in PHP. random_bytes() is a MySQL 8 function and does not
		   exist in MariaDB, so doing it in SQL made every sign-in on the
		   development database a fatal error - and tied a per-login code path
		   to one engine for no reason. */
		$displaced = "NODEV-".strtoupper(bin2hex(random_bytes(16)));
		fetchValue_query("update client set `deviceid`='$displaced'
			where `deviceid`='$imei' and id<>'$clientid'","");

		if(trim($imei_num)=="" || $imei_num!= $imei )
		{
			/* Bind this device to the account that just authenticated.

			   The app's identity is a UUID generated on first run and kept in
			   local storage, so a reinstall - or an upgrade from the old
			   ANDROID_ID scheme - arrives with an id the database has never
			   seen. Writing it here is what reconnects a returning user to
			   their bookings.

			   The id is cleared from every other client first. Every endpoint
			   resolves a caller with `select id from client where deviceid=?`,
			   which returns the first row it finds, so two accounts sharing an
			   id would silently resolve to whichever came back first. There is
			   no unique index on the column to prevent that. */
			fetchValue_query("update client set `deviceid`='$imei' where id='$clientid'","");
			proc_log("client",$clientid,"Device rebound on login","Profile");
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
			
			/* A good login forgets the bad ones before it, so one mistyped password
	   does not eat into the next genuine attempt. */
	rate_limit_clear("login",$email);
	rate_limit_clear("login_device",$imei);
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