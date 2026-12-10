<?php
require_once __DIR__."/session_harden.php";
date_default_timezone_set("Africa/Nairobi"); 
//$search_in_my_branch=" branch_id='".@$_SESSION['branch_id']."' and church_id='".@$_SESSION['church_id']."' ";
function is_allowed($act){
 
	/* Reports used to be allowed to everybody. That was harmless while nobody
	   held any rights at all, but it means customer support opens the same
	   Financial Summary the investors read - company revenue, margin and cost
	   base - because no right was ever consulted. They are ordinary acts now,
	   with rights of their own. */
	/* New stages of the same pipeline. They answer to the rights of the
	   queue they sit beside, so nobody has to be re-permissioned to see a
	   stage that was carved out of one they already had. */
	if($act=="view-confirmed-bookings" || $act=="view-completed-bookings")
	{
		$act="view-active-bookings";
	}
	/* The invoice queues used to be folded onto the invoicing right, on the
	   grounds that whoever could invoice should see all five. That was true
	   while the rights table was empty. It stopped being true the moment each
	   queue got a right of its own: a reservations officer holding the
	   Bookings > Invoicing queue was silently handed the paid and cancelled
	   invoice registers as well, and no amount of unticking boxes took them
	   away, because the check never looked at their rights for those acts.

	   Each queue now answers to itself, like every other act. */
	/* The tour-guide list once answered to the conductor right, from when the
	   two were the same screen. With rights actually issued that shortcut takes
	   the decision away from whoever ticked the boxes: granting "View Tour
	   Guide" did nothing, and granting "View Conductor" granted both. The
	   details page still follows its list. */
	/* Report pages answer to the two report rights. */
	if($act=="report-commercial")
	{
		$act="commercial-reports";
	}else if(strpos((string)$act, "report-")===0)
	{
		$act="honey-reports";
	}
	if($act=="client-host-details")
	{
		$act="view-client-host";
	}
	if($act=="dashboard" || $act=="")
	{
		return true;
	}else{ 
		if(@$_SESSION['roleid']!='director')
		{  
			if(strpos("rights".@$_SESSION["rights"],"#".$act."#")>0   )
			{
				return true;
			}else{
				return false;
			}
		}else{
			return true;
		}
	}
}
function is_role_selected($right,$rights){
 
	if($right=="dashboard" || $right=="")
	{
		return true;
	}else{  
		if(strpos("rights".@$rights,"#".$right."#")>0   )
		{
			return true;
		}else{
			return false;
		} 
	}
}
function is_allowed_role($act,$roleid){
 
	if($act=="dashboard" || $act=="")
	{
		return true;
	}else{ 
		 @$role_rights=fetchValue_query("select rights from  users_roles where id='$roleid'",0);
		if(strpos("rights".@$role_rights,"#".$act."#")>0   )
		{
			return true;
		}else{
			return false;
		}
		 
	}
}

function is_allowed_user($act,$userid){
 
	if($act=="dashboard" || $act=="")
	{
		return true;
	}else{ 
		 @$staff_rights=fetchValue_query("select rights from client where id='$userid'",0);
		if(strpos("rights".@$staff_rights,"#".$act."#")>0   )
		{
			return true;
		}else{
			return false;
		}
		 
	}
}

 
function fetchValue_array_MSSQL($query) 
{    
	$con= connect_DB_MSSQL();
	$rs_data=array();
	$rs_json="";
	
 	if($con)
	{
		
		$rs_res=odbc_exec($con,$query); 
		 
		if(odbc_num_rows($rs_res)>0)
		{	 
			for($x=0;$x<odbc_num_rows($rs_res);$x++)
			{ 
				$rs_temp=array_map('utf8_encode',odbc_fetch_array($rs_res)); 
				$rs_data[$x]=$rs_temp;  
			}  
		}
	} 
	return  $rs_data;
} 
function fetchValue_query($query,$field)
	{
		$con= connect_DB();
		$rs_result="";		 
		$rs = mysqli_query($con,$query);	
		if($rs)
		{			
				
			if("$field"!="" )
			{ 	
				$data=mysqli_fetch_array($rs);		
				$rs_result=@$data[(int)$field];
			}			
		}		 
		return $rs_result;
	}
	/* Run an INSERT and return the id it generated, on the same connection.

	   connect_DB() hands out a new connection per call, so a later
	   mysqli_insert_id() would be asking the wrong link. Reading the id back
	   with "select id ... order by id desc" instead - which several handlers
	   used to do - races any concurrent insert by the same client, and can
	   attach child rows to somebody else's parent. Returns "" if the insert
	   failed. */
	function insertRow_query($query)
	{
		$con= connect_DB();
		$rs = mysqli_query($con,$query);
		if(!$rs){ return ""; }
		return (string)mysqli_insert_id($con);
	}

	function fetchValue_array($query)
	{
		$con= connect_DB();
		$rs_result=array();
		 
		$rs = mysqli_query($con,$query);	
		if($rs)
		{
			$data=mysqli_fetch_all($rs);
			$rs_result=$data;
		}	
		 
		return $rs_result;
	}
	if(!function_exists("string_sanitize"))
	{
		function string_sanitize($strData)
		{
			$strTemp=stripslashes($strData);
			$strTemp=str_replace("'","\'",$strTemp);
			$strTemp=str_replace("`","",$strTemp);
			$strTemp=str_replace("--","",$strTemp);
			$strTemp=strip_tags($strTemp);
			
			return $strTemp;
		}
	}
	function _fieldName($table,$field)
	{
		$field=(int)$field+1;
		 return fetchValue_query("SELECT COLUMN_NAME FROM information_schema.columns WHERE TABLE_SCHEMA ='server_mon' AND TABLE_NAME='$table' and ORDINAL_POSITION=$field","0");
	}
function disablecache() {
	header("Expires: Tue, 03 Jul 2001 06:00:00 GMT");
	header("Last-Modified: " . gmdate("D, d M Y H:i:s") . " GMT");
	header("Cache-Control: no-store, no-cache, must-revalidate, max-age=0");
	header("Cache-Control: post-check=0, pre-check=0", false);
	header("Pragma: no-cache");
}

 
/* Makes a value safe to place between quotes in a query. Backslashes must be
   escaped too, or one typed before a quote cancels the escaping. */
function sql_escape($value)
{
	return str_replace(array("\\","'",'"',"\0"), array("\\\\","\\'",'\\"',""), (string)$value);
}

/* Evidence uploads sit under the web root, so only passive file types may land. */
function attachment_allowed($name)
{
	return in_array(strtolower(pathinfo((string)$name, PATHINFO_EXTENSION)),
		array("jpg","jpeg","png","gif","webp","pdf","txt","doc","docx","xls","xlsx","mp3","mp4","3gp","amr"), true);
}

function string_sanitize($strData)
{
	$strData = stripslashes($strData); 
	$strData = html_entity_decode($strData, ENT_QUOTES);
	$strTemp=sql_escape($strData);
	$strTemp=str_replace("`","",$strTemp);
	$strTemp=str_replace("--","",$strTemp);
	return $strTemp;
}
	 

function ActivationCode()
{
	$code[] = rand(0,9);
	$code[] = rand(0,9);
	$code[] = rand(0,9);
	$code[] = rand(0,9);
	
	shuffle($code);
  $c = implode("", $code);
  return strtoupper($c);
}
 
function sendmail($from, $to, $cc, $subj, $msg )
{

	$emailto = $to;	
	$subject = $subj;	
	$emailfrom = $from;
	$ecc = $cc;
	
	$mime_boundary="==Multipart_Boundary_x".md5(mt_rand())."x";
	
	// now we'll build the message headers
	
	$headers = "From: $emailfrom\r\n" .
	
	"BCC: $ecc\r\n" .
	
	"MIME-Version: 1.0\r\n" .
	
	  "Content-Type: multipart/mixed;\r\n" .
	
	  " boundary=\"{$mime_boundary}\"";
	
	$message = $msg;
	
	
	
	$message .= "This is a multi-part message in MIME format.\n\n" .
	
	  "--{$mime_boundary}\n" .
	
	  "Content-Type: text/html; charset=\"iso-8859-1\"\n" .
	
	  "Content-Transfer-Encoding: 7bit\n\n" .
	
	$message . "\n\n";
	
	
	
	$message.="--{$mime_boundary}--\n";
	
	
	
	if (@mail($emailto, $subject, $message, $headers))
	
		return 1;
	
	else
	
		return 0;	

}

function move_rows_into_table($old_table,$new_table,$field_to_check,$value)
 { 	 
 	$error="";
	if($old_table!="" && $new_table!="" && $field_to_check!="" )
	{
		 $dup=fetchValue_query("select count(1) from $old_table where `$field_to_check`='$value'",0);  
		 if((int)$dup>0)
		 {
			$rs_=fetchValue_query("insert into $new_table (select * from $old_table where `$field_to_check`='$value')",""); 
			$dup1=fetchValue_query("select count(1) from $new_table where `$field_to_check`='$value'",0);  
			 if((int)$dup1>0)
			 {
				$rs_=fetchValue_query("delete from $old_table where `$field_to_check`='$value'",""); 
				return  "Successful";
				 
			 }else{
			 	return  "Error moving record";
			 } 
		 }else
		 {
		 	return  "No record to move";
		 }
	 }else
	 {
	 	return  "Missing parameters";
	 } 
 }

function getDays($date1,$date2)
{
 	$earlier = new DateTime($date1); //"2010-07-06"
	$later = new DateTime($date2); //"2010-07-09"
	$diff = $earlier->diff($later)->format("%R%a"); 
	return $diff; 
}
function get_years($date1,$date2)
{
 	$earlier = new DateTime($date1); //"2010-07-06"
	$later = new DateTime($date2); //"2010-07-09"
	$diff = $earlier->diff($later)->format("%y"); 
	return $diff; 
}
 
function days_to_expiry($start_date,$end_date){
	$earlier = new DateTime(@$start_date);
	$later = new DateTime(@$end_date); 
	$abs_diff = $earlier->diff($later)->format("%r%a"); 
	return $abs_diff;
	
} 

function proc_log($table,$entityid,$log,$action){ 
	$table=sql_escape(stripslashes((string)$table)); $entityid=sql_escape(stripslashes((string)$entityid)); $log=sql_escape(stripslashes((string)$log)); $action=sql_escape(stripslashes((string)$action));
	$userid=@$_SESSION["myid"];
	$dated=date("Y-m-d");
	$timed=date("H:i:s");
	fetchValue_query("insert into proc_log values(NULL,'$userid','$entityid','$table','$log','$action','$dated','$timed')",""); 
}
function production_alert($ownerid,$companyid,$branchid,$production_processid,$alert,$subject,$subjectid,$staffid,$auditable,$alertindex ){ 
	 
	$dated=date("Y-m-d H:i:s");
	$indexed= "$ownerid-$production_processid-$subjectid-$staffid-$alertindex";
	$staffname=fetchValue_query("select names from client where id='$staffid'",0); 
	$staff_mobile=fetchValue_query("select mobile from client where id='$staffid'",0);  
 
	$s_alertees=fetchValue_query("select alertee_notification from production_process where  id ='$production_processid'",0);
	
	if($s_alertees!=""){
		$temp_alertees=json_decode($s_alertees,true);
	}else{
		$temp_alertees=[];
	}
 	
	foreach($temp_alertees as $alertee){
		fetchValue_query("INSERT INTO `production_alert` 
(`id`, `clientid`, `companyid`, `branchid`, `production_processid`, `dated`, `alert`, `alert_subject`, `subjectid`, `staffid`, `staff_name`, `staff_mobile`, `notified`, `read_by`, `status`,`auditable`) VALUES 
(NULL, '$ownerid', '$companyid', '$branchid', '$production_processid', '$dated', '$alert', '$subject', '$subjectid', '$staffid', '$staffname', '$staff_mobile', '$alertee', '', '0','$auditable');","");
	}
	 
	
	$s_alertees=fetchValue_query("select alertee_sms from production_process where  id ='$production_processid'",0);
	if($s_alertees!=""){
		$temp_alertees=json_decode($s_alertees,true);
	}else{
		$temp_alertees=[];
	}
	
	foreach($temp_alertees as $alertee){
		$mobile=@fetchValue_query("SELECT mobile FROM `client` where id='$alertee'","0");  
		sendSMS("$mobile",$alert,$ownerid);
	}
	 
	 
}

function proc_log_payment_gateway($clientid ,$processid , $process, $request ,$response){  
	$dated=date("Y-m-d");
	$timed=date("H:i:s");
	
	$response=str_replace("'","''",$response);
	$request=str_replace("'","''",$request);
	$rs_=fetchValue_query("INSERT INTO `proc_log_payment_gateway` (`id`, `clientid`, `processid`, `process`, `request`,`response`, `dated`, `timed`) 
	VALUES (NULL, '$clientid', '$processid', '$process', '$request','$response', '$dated', '$timed');",""); 
	 
}

function sendMessage($ticket_number,$message,$quoteid,$type,$deviceid){ 
	$ticket_number=sql_escape(stripslashes((string)$ticket_number)); $message=sql_escape(stripslashes((string)$message)); $quoteid=sql_escape(stripslashes((string)$quoteid)); $type=sql_escape(stripslashes((string)$type)); $deviceid=sql_escape(stripslashes((string)$deviceid));
	if($message!="")
	{
		$userid=@$_SESSION["myid"];
		$dated=date("Y-m-d H:i:s");
		$timed=date("H:i:s");
		$indexed=date("YmdHis"); 
		$remoteid="-"; 
		$rs=fetchValue_query("INSERT INTO `complaint_chat` (`id`, `ticket_no`, `message`, `quotedid`, `dated`, `timed`, `indexed`, `status`, `remoteid`, `type`,`deviceid`,`sender`) 
		VALUES (NULL, '$ticket_number', '$message', '$quoteid', '$dated', '$timed', '$indexed', '1', '$remoteid', '$type','$deviceid','server') ","");  
		 
		 
		$id=fetchValue_query("select id from `complaint_chat` where `ticket_no`='$ticket_number' and indexed='$indexed'",0);
		return $id;
	}
	return "";
}

 

function addAction($ticket_number,$support_channel,$issued_by,$issued_to,$previous_action,$action_expected,$action_type){ 
	$ticket_number=sql_escape(stripslashes((string)$ticket_number)); $support_channel=sql_escape(stripslashes((string)$support_channel)); $issued_by=sql_escape(stripslashes((string)$issued_by)); $issued_to=sql_escape(stripslashes((string)$issued_to)); $previous_action=sql_escape(stripslashes((string)$previous_action)); $action_expected=sql_escape(stripslashes((string)$action_expected)); $action_type=sql_escape(stripslashes((string)$action_type));
 
	if($ticket_number!="")
	{
		$userid=@$_SESSION["myid"];
		$dated=date("Y-m-d H:i:s");
		$timed=date("H:i:s");
		$indexed=date("YmdHis");
		$complaint_before_status=fetchValue_query("select status from complaints where ticket_no='$ticket_number' union select status from complaints_processing where ticket_no='$ticket_number'",0);
		$complaint_after_status="";  
		$rs=fetchValue_query("INSERT INTO `complaints_action` (`id`, `ticket_no`, `support_channel`, `date_issued`, `time_issued`, `issued_by`, `issued_to`, `status`, `previous_actionid`, `next_actionid`, `action_required`, `action_taken`, `resolution_date`, `resolution_time`, `indexed`,`complaint_before_status`,`complaint_after_status`,`action_type`) VALUES (NULL, '$ticket_number', '$support_channel', '$dated', '$timed', '$issued_by', '$issued_to', '0', '$previous_action', '', '$action_expected', '', '', '', '$indexed','$complaint_before_status','$complaint_after_status','$action_type')","");
		 
		 
		$id=fetchValue_query("select id from `complaints_action` where `ticket_no`='$ticket_number' and indexed='$indexed'",0);
		return $id;
		 
	}
	return  "";
}

function credit_supplier_acc($transaction_ref,$transaction_type,$clientid,$amount)
 {  
 	
	if((int)$amount>0 && $clientid!="" && $transaction_ref!="")
	{  
		$dup=fetchValue_query("select count(1) from myacc where clientid='$clientid'",0);
		if((int)$dup>0)
		{	
			$cur_balance=fetchValue_query("select amount from myacc where clientid='$clientid'",0);  
			$new_balance=(int)$cur_balance+(int)$amount;
			$dated=date("d/m/Y H:i:s");
			$rs=fetchValue_query("insert into myacc_credit values(NULL,'$transaction_ref','$transaction_type','$clientid','$amount','$cur_balance','$new_balance','$dated')",""); 
			$digsig=get_digsig($new_balance);
			$rs1=fetchValue_query("update myacc set amount='$new_balance',digsig='$digsig' where imei='$clientid'",""); 
			return true;
		}else
		{
			$cur_balance=0; 
			$new_balance= (int)$amount;
			$dated=date("d/m/Y H:i:s");
			$rs=fetchValue_query("insert into myacc_credit values(NULL,'$transaction_ref','$transaction_type','$clientid','$amount','$cur_balance','$new_balance','$dated')","");  
			$digsig=get_digsig($new_balance);  
			$rs1=fetchValue_query("insert into myacc values (NULL,'$clientid','$new_balance','$digsig')","");
			return true;
		}
		
		
	}else{
		return false; 
	}  
 }
 function debit_supplier_acc($transaction_ref,$transaction_type,$clientid,$amount)
 {
 	if((int)$amount>0 && $clientid!="" && $transaction_ref!="")
	{  
		$dup=fetchValue_query("select count(1) from myacc where clientid='$clientid'",0);
		if((int)$dup>0)
		{	
			$cur_balance=fetchValue_query("select amount from myacc where clientid='$clientid'",0);  
			if((int)$cur_balance>=(int)$amount && (int)$cur_balance>0)
			{
				$new_balance=(int)$cur_balance-(int)$amount;
				$dated=date("d/m/Y H:i:s");
				$rs=fetchValue_query("insert into myacc_debit values(NULL,'$transaction_ref','$transaction_type','$clientid','$amount','$cur_balance','$new_balance','$dated')",""); 
				$digsig=get_digsig($new_balance);
				$rs1=fetchValue_query("update myacc set amount='$new_balance',digsig='$digsig' where clientid='$clientid'","");
				return true; 
			}else
			{
				return false;
			}
		}else
		{
			return false; 
		} 
	}else{
		return false; 
	} 
 }
 function get_acc_balance($clientid)
 { 		
	$dup=fetchValue_query("select count(1) from myacc where clientid='$clientid'",0);
	if((int)$dup>0)
	{	
		$cur_balance=fetchValue_query("select amount from myacc where clientid='$clientid'",0);  
		 return (int)$cur_balance;
	}else
	{
		return 0; 
	} 
	 
 }
 
 function get_digsig($str_value)
 {
 	return   base64_encode(hash_hmac('sha256', $str_value, '$123#456@'));
 }  
 
 function encrypt_str($data,$key)
{
	$ciphering = "AES-128-CTR"; 
	$iv_length = openssl_cipher_iv_length($ciphering);
	$options = 0; 
	$encryption_iv ="1234567891011121"; 
	$encryption_key = openssl_digest($key, 'MD5', TRUE); 
	$encryption = openssl_encrypt($data, $ciphering, $encryption_key, $options, $encryption_iv);
	return $encryption;
} 

function decrypt_str($encryption,$key)
{
	$ciphering = "AES-128-CTR";
	$iv_length = openssl_cipher_iv_length($ciphering);
	$options = 0; 
	$decryption_iv = "1234567891011121"; 
	$decryption_key = openssl_digest($key, 'MD5', TRUE); 
	$decryption = openssl_decrypt ($encryption, $ciphering, $decryption_key, $options, $decryption_iv); 
	return  $decryption;
}


/* ---------------------------------------------------------------------------
   Payment-method configuration.

   Provider payloads are kept as authenticated, encrypted JSON so a new
   payment channel is a row and its JSON schema, not a migration to every
   booking/payment table. The key is deliberately outside source control:
   set LAQUETE_PAYMENT_CONFIG_KEY to a base64 32-byte key, or create
   include/payment_config_key.php which returns that string.
   --------------------------------------------------------------------------- */
function payment_config_key()
{
	static $key=false;
	if($key!==false){ return $key; }
	$raw=(string)getenv('LAQUETE_PAYMENT_CONFIG_KEY');
	if($raw==='' && defined('LAQUETE_PAYMENT_CONFIG_KEY')){ $raw=(string)LAQUETE_PAYMENT_CONFIG_KEY; }
	if($raw===''){
		$key_file=__DIR__.'/payment_config_key.php';
		if(is_file($key_file)){
			$candidate=include $key_file;
			if(is_string($candidate)){ $raw=$candidate; }
		}
	}
	if($raw===''){ $key=null; return $key; }
	$decoded=base64_decode($raw,true);
	if($decoded!==false && strlen($decoded)===32){ $key=$decoded; return $key; }
	/* An explicitly configured non-base64 secret still gets a stable 256-bit
	   key. Reject short values so an accidental placeholder cannot protect
	   credentials. */
	if(strlen($raw)<32){ $key=null; return $key; }
	$key=hash('sha256',$raw,true);
	return $key;
}

function payment_config_ready(){ return payment_config_key()!==null; }

function payment_config_encrypt($payload)
{
	$key=payment_config_key();
	if($key===null){ return false; }
	$json=is_string($payload) ? $payload : json_encode($payload,JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES);
	if($json===false){ return false; }
	$iv=random_bytes(12);
	$tag='';
	$ciphertext=openssl_encrypt($json,'aes-256-gcm',$key,OPENSSL_RAW_DATA,$iv,$tag);
	if($ciphertext===false){ return false; }
	$envelope=json_encode(array('v'=>1,'iv'=>base64_encode($iv),'tag'=>base64_encode($tag),'data'=>base64_encode($ciphertext)),JSON_UNESCAPED_SLASHES);
	return base64_encode($envelope);
}

function payment_config_decrypt($envelope,&$error=null)
{
	$error=null;
	$key=payment_config_key();
	if($key===null){ $error='The server payment encryption key is not configured.'; return null; }
	$decoded=base64_decode((string)$envelope,true);
	$parts=$decoded===false ? null : json_decode($decoded,true);
	if(!is_array($parts) || (int)@$parts['v']!==1){ $error='The stored payment configuration is invalid.'; return null; }
	$iv=base64_decode((string)@$parts['iv'],true);
	$tag=base64_decode((string)@$parts['tag'],true);
	$data=base64_decode((string)@$parts['data'],true);
	if($iv===false || $tag===false || $data===false){ $error='The stored payment configuration is invalid.'; return null; }
	$json=openssl_decrypt($data,'aes-256-gcm',$key,OPENSSL_RAW_DATA,$iv,$tag);
	if($json===false){ $error='The stored payment configuration could not be authenticated.'; return null; }
	$value=json_decode($json,true);
	if(!is_array($value)){ $error='The stored payment configuration is not a JSON object.'; return null; }
	return $value;
}

function payment_config_merge($saved,$changes)
{
	if(!is_array($saved)){ $saved=array(); }
	if(!is_array($changes)){ return $saved; }
	foreach($changes as $key=>$value){
		if(is_array($value) && isset($saved[$key]) && is_array($saved[$key])){ $saved[$key]=payment_config_merge($saved[$key],$value); }
		else{ $saved[$key]=$value; }
	}
	return $saved;
}

function payment_config_is_secret_key($key)
{
	return preg_match('/(secret|passkey|password|token|private|api[_-]?key|signature)/i',(string)$key)===1;
}

function payment_config_mask($value)
{
	$value=(string)$value;
	if($value===''){ return ''; }
	if(strlen($value)<=4){ return str_repeat('*',strlen($value)); }
	return str_repeat('*',max(4,strlen($value)-4)).substr($value,-4);
}

function payment_config_redact($value,$key='')
{
	if(payment_config_is_secret_key($key)){ return payment_config_mask($value); }
	if(is_array($value)){
		$out=array(); foreach($value as $k=>$v){ $out[$k]=payment_config_redact($v,$k); } return $out;
	}
	return $value;
}

function payment_method_runtime_config($method_code)
{
	static $cache=array();
	$method_code=strtolower(trim((string)$method_code));
	if(isset($cache[$method_code])){ return $cache[$method_code]; }
	$code=string_sanitize($method_code);
	$rows=fetchValue_array("select id,method_code,provider,environment,configuration from payment_method_setting where method_code='$code' and is_active='1' limit 1");
	if(sizeof($rows)===0){ $cache[$method_code]=null; return null; }
	$error=null; $configuration=payment_config_decrypt($rows[0][4],$error);
	if(!is_array($configuration)){ $cache[$method_code]=null; return null; }
	$cache[$method_code]=array('id'=>(int)$rows[0][0],'method_code'=>$rows[0][1],'provider'=>$rows[0][2],'environment'=>$rows[0][3],'configuration'=>$configuration);
	return $cache[$method_code];
}
function sendSMS($mobile,$sms,$ownerid=""){
	// Resolve this project's web path from disk so the gateway URL is correct in
	// both environments (/laquete_tours locally and on the server) instead of
	// the hard-coded /production_master path inherited from the source project.
	$project_dir = rtrim(str_replace("\\","/",dirname(__DIR__)),"/");
	$doc_root = rtrim(str_replace("\\","/",@$_SERVER['DOCUMENT_ROOT']),"/");
	$web_path = ($doc_root!="" && strpos($project_dir,$doc_root)===0)
		? substr($project_dir,strlen($doc_root))
		: "/laquete_tours";
	$url = "https://".$_SERVER['HTTP_HOST'].$web_path."/include/bulk_smssend.php";
	$login="superride"; 
	$password="ABCDEFGHHABCD123456D";  
	$param="txtMobile=".$mobile."&txtMsg=".$sms."&ownerid=".$ownerid; 
	$curl = curl_init();
	curl_setopt($curl, CURLOPT_URL, $url);
	curl_setopt($curl, CURLOPT_RETURNTRANSFER, true);
	curl_setopt($curl, CURLOPT_POST, true);
	curl_setopt($curl, CURLOPT_HTTPAUTH, CURLAUTH_BASIC);
	curl_setopt($curl, CURLOPT_USERPWD, "$login:$password");
	curl_setopt($curl, CURLOPT_POSTFIELDS, $param);
	curl_setopt($curl,CURLOPT_CONNECTTIMEOUT ,60);
	curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, 0);
	curl_setopt($curl, CURLOPT_SSL_VERIFYHOST, 0); 
	$curl_response = curl_exec($curl); 
	//echo "$curl_response";
	return $curl_response; 
 }
 
 function getTimeDiffInMinues($expected_time,$actual_time){
 	$date1 = new DateTime($expected_time);
	$date2 = new DateTime($actual_time);
	$realtimediff = $date1->getTimestamp() - $date2->getTimestamp() ;  
	return (int)$realtimediff;
 }
 
 function encryptGET($param){
	$hash=implode("", unpack('H*',encrypt_str($param,"samcom")));
 	return "$hash=enc&";  
 }
 function decryptGET($GET){ 
	$trr= array_keys($GET)[0] ; 
	if($GET[$trr]=="enc"){
		$tt=pack("H*", $trr); 
		$temp=decrypt_str($tt,"samcom");
		parse_str($temp, $parsed);
		unset( $GET[$trr]);
		$parsed=array_merge($parsed, $GET); 
		return  $parsed ; 
	}else{
		return "";
	}	 
 }
 
 /* ---------------------------------------------------------------------------
   Booking promotion: package_reservation -> package_booking

   A booking lives in package_reservation while it is being confirmed (status 0)
   and invoiced (status 1). The first time one of its invoices is paid it moves
   to package_booking, which is what "my bookings" reads from. Ids are preserved,
   so package_booking_invoice.reservationid and
   package_reservation_destination.reservationid stay valid across the move.

   The column list is spelled out on purpose. The old implementation used
   move_rows_into_table(), i.e. INSERT ... SELECT *, which broke with
   "error 1136: Column count doesn't match value count" the moment the two
   tables drifted apart. Naming columns makes the move immune to that.
   --------------------------------------------------------------------------- */
// A booking's public number is deliberately separate from its numeric row id.
// The id remains an implementation detail; this number is what a traveller
// and staff member can quote to one another. Both parent tables carry it so
// the number is unchanged when a reservation is promoted.
function booking_reference_schema_ready()
{
	static $ready=null;
	if($ready!==null){ return $ready; }
	$reservation=(int)fetchValue_query("select count(1) from information_schema.columns
		where table_schema=database() and table_name='package_reservation' and column_name='booking_number'",0);
	$booking=(int)fetchValue_query("select count(1) from information_schema.columns
		where table_schema=database() and table_name='package_booking' and column_name='booking_number'",0);
	$ready=($reservation>0 && $booking>0);
	return $ready;
}

function booking_number_for($reservationid,$table="")
{
	$rid=trim((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$rid) || !booking_reference_schema_ready()){ return ""; }
	$tables=in_array($table,array('package_reservation','package_booking'),true)
		? array($table) : array('package_reservation','package_booking');
	foreach($tables as $one){
		$found=trim((string)fetchValue_query("select booking_number from `$one` where id='$rid'",0));
		if($found!==""){ return $found; }
	}
	$target=in_array($table,array('package_reservation','package_booking'),true)
		? $table : booking_table_for($rid);
	if(!in_array($target,array('package_reservation','package_booking'),true)){ return ""; }
	$dated=(string)fetchValue_query("select dated from `$target` where id='$rid'",0);
	$year=preg_match('/^(20[0-9]{2})[-\\/]/',$dated,$match) ? $match[1] : date('Y');
	$base='LQT-'.$year.'-'.str_pad((string)(int)$rid,7,'0',STR_PAD_LEFT);
	$candidate=$base;
	$suffix=2;
	while((int)fetchValue_query("select count(1) from package_reservation where booking_number='$candidate'",0)>0
		|| (int)fetchValue_query("select count(1) from package_booking where booking_number='$candidate'",0)>0){
		$candidate=$base.'-'.$suffix;
		$suffix++;
	}
	fetchValue_query("update `$target` set booking_number='$candidate'
		where id='$rid' and (booking_number='' or booking_number is null)","");
	return trim((string)fetchValue_query("select booking_number from `$target` where id='$rid'",0));
}

function booking_transfer_columns()
{
	$columns="`id`,`packageid`,`package`,`residence`,`currency`,`additional_info`,`amount_due`,"
		. "`end_date`,`entity_type`,`start_date`,`room_order`,`tourist_manifest`,`status`,"
		. "`clientid`,`email`,`contact`,`dated`,`prefered_vehicle_type`,`prefered_hotel_type`,"
		. "`confirmation_status`,`days`,`arrival_mode`,`arrival_mode_details`,`departure_mode`,"
		. "`departure_mode_details`,`hostid`,`booking_status`,`payment_deposit_confirmed`,"
		. "`travel_date_actual`,`deposit_authorised_by`,`budget_fx`";
	if(booking_reference_schema_ready()){ $columns.=",`booking_number`"; }
	return $columns;
}

/* Returns "already" if the booking was promoted by an earlier call, "promoted"
   if this call just did it, or false if it could not be promoted. Callers that
   only care about success can still treat the result as a bool. */
function move_reservation_to_booking($reservationid)
{
	if(trim($reservationid)==""){ return false; }

	// Idempotent: already promoted.
	$already=(int)fetchValue_query("select count(1) from package_booking where id='$reservationid'",0);
	if($already>0){ return "already"; }

	$exists=(int)fetchValue_query("select count(1) from package_reservation where id='$reservationid'",0);
	if($exists==0){ return false; }

	booking_number_for($reservationid,'package_reservation');
	$cols=booking_transfer_columns();

	// connect_DB() hands out a new connection per call, so the insert+delete
	// below run explicitly on one connection of our own - a transaction across
	// connect_DB()'s usual per-query connections would be a no-op.
	$con=connect_DB();
	mysqli_begin_transaction($con);
	try{
		mysqli_query($con,"insert into package_booking ($cols) select $cols from package_reservation where id='$reservationid'");

		$moved_rs=mysqli_query($con,"select count(1) from package_booking where id='$reservationid'");
		$moved=(int)@mysqli_fetch_array($moved_rs)[0];
		if($moved==0){
			mysqli_rollback($con);
			return false;
		}

		mysqli_query($con,"delete from package_reservation where id='$reservationid'");
		mysqli_commit($con);
	}catch(Throwable $e){
		mysqli_rollback($con);
		proc_log("package_booking",$reservationid,"Promotion to booking failed and was rolled back: ".$e->getMessage(),"Booking");
		return false;
	}

	proc_log("package_booking",$reservationid,"Reservation promoted to booking","Booking");
	return "promoted";
}

/* How long an untouched, unpaid reservation stays in the queues. */
function reservation_expiry_days(){ return 45; }

/* Age out reservations nobody ever acted on.

   Nothing is held against a reservation, so an abandoned one leaks no
   inventory - the cost is queue clutter and counts that overstate the pipeline.
   It is therefore marked, never deleted: status 97 keeps the row, its manifest
   and its history intact and simply stops it crowding the working queues.

   Deliberately conservative. A reservation is skipped if it carries any
   payment, any invoice, any confirmed step, or a travel date still ahead -
   somebody planning far in advance is not an abandoned booking. Returns the
   number expired. */
function expire_stale_reservations($days=0)
{
	$days=(int)($days>0 ? $days : reservation_expiry_days());
	$today=date("Y-m-d");

	$rs=fetchValue_array("select id,confirmation_status,dated,start_date
		from `package_reservation`
		where status='0'
		  and dated<>'' and dated < DATE_SUB('$today', INTERVAL $days DAY)");

	$expired=0;
	foreach($rs as $row){
		$rid=string_sanitize((string)$row[0]);

		/* A future trip is not abandoned, however long ago it was booked. */
		if(trim((string)$row[3])!=="" && $row[3] >= $today){ continue; }

		$paid=(float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_booking_invoice` where reservationid='$rid'","0");
		if($paid>0){ continue; }
		$invoices=(int)fetchValue_query("select count(1) from `package_booking_invoice` where reservationid='$rid'","0");
		if($invoices>0){ continue; }

		/* Any office work at all means somebody is on it. Uses the same
		   always-"0"-at-creation set the deletion guard relies on, so a
		   pre-satisfied amenity key never counts as work. */
		$cs=@json_decode((string)$row[1],true);
		$worked=false;
		if(is_array($cs)){
			foreach(array("travel_dates","additional_info","manifest","itinerary","amount_payable") as $k){
				if((string)@$cs[$k]==="1"){ $worked=true; break; }
			}
		}
		if($worked){ continue; }

		fetchValue_query("update `package_reservation` set status='97' where id='$rid'","");
		proc_log("package_reservation",$rid,"Reservation expired after $days days with no activity","Expire");
		$expired++;
	}
	return $expired;
}

/* What a cancelled booking still owes back.

   Returns the amount collected, the amount already refunded and the balance
   outstanding, so the figure staff act on comes from the ledger rather than
   from a note somewhere. Returns "" for currency when nothing was ever paid. */
function booking_refund_position($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	$out=array("paid"=>0.0,"refunded"=>0.0,"outstanding"=>0.0,"currency"=>"","refunds"=>array());
	if($rid===""){ return $out; }

	$paid=(float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_invoice_payment` where reservationid='$rid'","0");
	if($paid<=0){
		/* Older bookings predate the payment ledger; fall back to the invoices. */
		$paid=(float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_booking_invoice` where reservationid='$rid'","0");
	}
	$refunded=(float)fetchValue_query("select coalesce(sum(amount),0) from `booking_refund` where reservationid='$rid'","0");

	$out["paid"]=$paid;
	$out["refunded"]=$refunded;
	$out["outstanding"]=max(0.0,$paid-$refunded);
	$out["currency"]=(string)fetchValue_query("select currency from `package_booking_invoice` where reservationid='$rid' limit 1","0");
	$out["refunds"]=fetchValue_array("select id,amount,currency,method,reference,reason,authorised_by,dated
		from `booking_refund` where reservationid='$rid' order by id desc");
	return $out;
}

/* Record a refund. Returns "" on success, or the reason it was refused.

   The transfer itself happens outside this system - through M-Pesa, a bank, or
   PayPal's own console - so this records the fact rather than moving money. It
   still refuses to record more than was taken, because a ledger that accepts
   impossible figures is worse than no ledger. */
function booking_refund_record($reservationid,$amount,$method,$reference,$reason,$authorised_by)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return "No booking was given."; }

	$amount=(float)$amount;
	if($amount<=0){ return "Enter a refund amount greater than zero."; }

	$pos=booking_refund_position($rid);
	if($amount > $pos["outstanding"]+0.001){
		return "That is more than is outstanding. ".$pos["currency"]." "
			.number_format($pos["outstanding"],2)." remains to be refunded.";
	}

	$clientid=(string)fetchValue_query("select clientid from `package_booking` where id='$rid'","0");
	if(trim($clientid)===""){
		$clientid=(string)fetchValue_query("select clientid from `package_reservation` where id='$rid'","0");
	}

	$cur=string_sanitize($pos["currency"]);
	$amt=number_format($amount,2,'.','');
	$m  =string_sanitize((string)$method);
	$ref=string_sanitize((string)$reference);
	$rsn=string_sanitize((string)$reason);
	$by =string_sanitize((string)$authorised_by);
	$d  =date("Y-m-d"); $t=date("H:i:s");

	fetchValue_query("insert into `booking_refund`
		(`id`,`reservationid`,`invoiceid`,`clientid`,`currency`,`amount`,`method`,`reference`,`reason`,`authorised_by`,`dated`,`timed`)
		values (NULL,'$rid','','".string_sanitize($clientid)."','$cur','$amt','$m','$ref','$rsn','$by','$d','$t')","");

	proc_log("package_booking",$rid,"Refund recorded: ".$cur." ".$amt.($m!==""?" via ".$m:""),"Refund");

	notify_client($clientid,"payment","Refund issued",
		"A refund of ".$cur." ".$amt." has been issued for your cancelled booking."
		.($ref!=="" ? " Reference: ".$ref."." : ""),
		$rid,"",true);

	return "";
}

/* Acknowledge a reservation the moment it is received.

   The traveller used to hear nothing at all between submitting and an invoice
   arriving - however long the office took to work through seven confirmation
   steps. That is precisely the window in which someone doubts the booking
   landed, so it is the one place an acknowledgement is worth most.

   In-app only, deliberately: this is reassurance, not a document, and it should
   not compete with the invoice e-mail that follows. */
function notify_reservation_received($reservationid,$what="")
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return; }
	$clientid=fetchValue_query("select clientid from `package_reservation` where id='$rid'","0");
	if(trim((string)$clientid)===""){ return; }
	if(trim((string)$what)===""){
		$what=(string)fetchValue_query("select package from `package_reservation` where id='$rid'","0");
	}
	notify_client(
		$clientid,
		"booking",
		"We have your request",
		"Your request for ".$what." has been received. Our team is confirming "
		."availability and the final amount, and will send you an invoice shortly.",
		$rid,
		"",
		false
	);
}

/* Other trips this guide is already committed to over the same dates.

   Availability is settled by the office rather than by the system, so this
   reports rather than forbids: it returns a human-readable list of clashing
   trips, or "" when there are none. Two trips overlap when neither ends before
   the other begins. Blank dates are skipped - an undated booking cannot be
   shown to clash with anything. */
function guide_booking_clashes($hostid,$reservationid)
{
	$h=string_sanitize((string)$hostid);
	$r=string_sanitize((string)$reservationid);
	if($h===""||$r===""){ return ""; }

	$start=(string)fetchValue_query("select start_date from `package_reservation` where id='$r'","0");
	$end  =(string)fetchValue_query("select end_date   from `package_reservation` where id='$r'","0");
	if(trim($start)===""){
		$start=(string)fetchValue_query("select start_date from `package_booking` where id='$r'","0");
		$end  =(string)fetchValue_query("select end_date   from `package_booking` where id='$r'","0");
	}
	if(trim($start)===""||trim($end)===""){ return ""; }
	$start=string_sanitize($start); $end=string_sanitize($end);

	$clashes=array();
	foreach(array("package_booking","package_reservation") as $tbl){
		$rs=fetchValue_array("select id,package,start_date,end_date from `$tbl`
			where hostid='$h' and id<>'$r'
			  and start_date<>'' and end_date<>''
			  and start_date<='$end' and end_date>='$start'
			  and (booking_status is null or booking_status not in ('cancelled','completed'))
			order by start_date asc");
		foreach($rs as $row){
			$clashes[]=$row[1]." (".$row[2]." to ".$row[3].")";
		}
	}
	return sizeof($clashes)>0 ? implode("; ",$clashes) : "";
}

/* Other trips this vehicle is already committed to over the same dates.

   A vehicle has no assignment row of its own: it is recorded as a registration
   number inside package_reservation_destination.transport_details, on each leg
   it carries. So the search is over destination rows, matched back to whichever
   table now holds their parent.

   Matched on the quoted JSON value rather than a bare substring, so KCW099E
   cannot be found inside KCW099EX. Only "Vehicle" legs are considered - a
   Plane leg puts an airline name in the same field.

   Reports rather than forbids, exactly as guide_booking_clashes does: the
   office settles availability, this only makes the clash visible. */
function vehicle_booking_clashes($regno,$reservationid)
{
	$v=trim((string)$regno);
	$r=string_sanitize((string)$reservationid);
	if($v===""||$r===""){ return ""; }
	$v_sql=string_sanitize($v);

	$start=(string)fetchValue_query("select start_date from `package_reservation` where id='$r'","0");
	$end  =(string)fetchValue_query("select end_date   from `package_reservation` where id='$r'","0");
	if(trim($start)===""){
		$start=(string)fetchValue_query("select start_date from `package_booking` where id='$r'","0");
		$end  =(string)fetchValue_query("select end_date   from `package_booking` where id='$r'","0");
	}
	if(trim($start)===""||trim($end)===""){ return ""; }
	$start=string_sanitize($start); $end=string_sanitize($end);

	/* Prefiltered in SQL on the quoted registration, then verified in PHP,
	   because mode_identity holds a string for one vehicle and an array for
	   several - a leg reading ["KCW099E","KDJ120E"] would be missed by a
	   match on the single-value form alone. The quotes also stop KCW099E
	   being found inside KCW099EX. */
	$like = "d.transport_details like '%\"$v_sql\"%'";
	
	$clashes=array();
	foreach(array("package_booking","package_reservation") as $tbl){
		$rs=fetchValue_array("select p.id,p.package,p.start_date,p.end_date,d.transport_details
			from `package_reservation_destination` d
			inner join `$tbl` p on p.id=d.reservationid
			where $like
			  and (d.travel_mode in ('Vehicle','Tour vehicle') or d.destination_transport_mode in ('Vehicle','Tour vehicle'))
			  and p.id<>'$r'
			  and p.start_date<>'' and p.end_date<>''
			  and p.start_date<='$end' and p.end_date>='$start'
			  and (p.booking_status is null or p.booking_status not in ('cancelled','completed'))
			order by p.start_date asc");
		foreach($rs as $row){
			$td=@json_decode((string)$row[4],true);
			if(!is_array($td)){ continue; }
			$assigned=false;
			foreach(array("travel","destination_transport") as $leg){
				if((string)@$td[$leg]["mode"]!=="Vehicle"){ continue; }
				$ident=@$td[$leg]["mode_identity"];
				$list=is_array($ident) ? $ident : array($ident);
				foreach($list as $one){
					if(trim((string)$one)===$v){ $assigned=true; break 2; }
				}
			}
			if(!$assigned){ continue; }
			$label=$row[1]." (".$row[2]." to ".$row[3].")";
			if(!in_array($label,$clashes)){ $clashes[]=$label; }
		}
	}
	return sizeof($clashes)>0 ? implode("; ",$clashes) : "";
}

/* ---------------------------------------------------------------------------
   Actual expenditure against a booking.

   The budget was already in the data and nobody was reading it as one:
   package_reservation_charges.total_amount is what a component was costed at,
   facilitation_fee is the margin on top, and amount_due is what the client
   pays. What was actually paid out to suppliers had nowhere to live, so a
   trip's real margin could not be checked once it had run.
   --------------------------------------------------------------------------- */

/* Company financials for a period, for people who fund the business rather
   than run it.

   Everything is stated in KES at the rate fixed when each reservation was
   approved - the same locked rate the budget uses - so a period reported last
   month still reads the same this month.

   The period is by travel date, not invoice date. A trip's revenue and its
   costs then sit in the same period, which is the only way the margin on a
   line means anything. Reporting revenue by receipt date and cost by trip date
   would put the two halves of one trip in different months.

   Revenue has two figures because they answer different questions: invoiced is
   what was earned, collected is what actually arrived. Margin is struck on
   invoiced revenue against actual spend - the accrual view - and the cash gap
   is reported separately rather than blended in.

   Returns totals, a per-type breakdown, and anything that could not be
   converted. */
function company_financials($from_date,$to_date)
{
	$from=string_sanitize(trim((string)$from_date));
	$to  =string_sanitize(trim((string)$to_date));
	if(!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/',$from)){ $from=date("Y-01-01"); }
	if(!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/',$to)){   $to=date("Y-m-d"); }

	$blank=array("invoiced"=>0.0,"collected"=>0.0,"budget"=>0.0,"actual"=>0.0,"bookings"=>0);
	$out=array("from"=>$from,"to"=>$to,"totals"=>$blank,
	           "by_type"=>array(),"unconvertible"=>array(),"unlocked"=>0);

	$rows=fetchValue_array("select id,entity_type from `package_booking`
		where start_date<>'' and start_date>='$from' and start_date<='$to'");

	foreach($rows as $b){
		$bid=string_sanitize((string)$b[0]);
		$type=strtolower(trim((string)$b[1])); if($type===""){ $type="package"; }

		$ba=booking_budget_actual($bid);
		$fx=$ba["fx"];
		if(!$fx["locked"]){ $out["unlocked"]+=1; }

		/* Revenue, converted at the same locked rate as the costs. */
		$invoiced=0.0; $collected=0.0;
		foreach(fetchValue_array("select currency,amount_due,amount_paid
			from `package_booking_invoice` where reservationid='$bid'") as $inv){
			$cur=strtoupper(trim((string)$inv[0])); if($cur===""){ $cur="KES"; }
			$rate = $cur=="KES" ? 1.0 : (float)@$fx["rates"][$cur];
			if($rate<=0){
				$out["unconvertible"][$cur]=true;
				continue;
			}
			$invoiced  += (float)$inv[1]*$rate;
			$collected += (float)$inv[2]*$rate;
		}

		if(!isset($out["by_type"][$type])){ $out["by_type"][$type]=$blank; }
		foreach(array("invoiced"=>$invoiced,"collected"=>$collected,
		              "budget"=>$ba["kes"]["budget"],"actual"=>$ba["kes"]["actual"]) as $k=>$v){
			$out["by_type"][$type][$k] += $v;
			$out["totals"][$k]         += $v;
		}
		$out["by_type"][$type]["bookings"] += 1;
		$out["totals"]["bookings"]         += 1;

		foreach(array_keys($ba["unconvertible"]) as $cur){ $out["unconvertible"][$cur]=true; }
	}

	$derive=function(&$r){
		$r["margin"]      = $r["invoiced"] - $r["actual"];
		$r["margin_pct"]  = $r["invoiced"]>0 ? ($r["margin"]/$r["invoiced"])*100 : 0;
		$r["outstanding"] = $r["invoiced"] - $r["collected"];
		/* What was costed against what was spent: the operational half of the
		   margin, separated from whatever was earned on top. */
		$r["cost_variance"] = $r["budget"] - $r["actual"];
	};
	$derive($out["totals"]);
	foreach($out["by_type"] as $t=>$r){ $derive($out["by_type"][$t]); }
	ksort($out["by_type"]);
	$out["unconvertible"]=array_keys($out["unconvertible"]);
	return $out;
}

/* The exchange rates this booking's budget is measured at.

   Snapshotted when the reservation is approved and never recalculated. A live
   rate would make a finished trip's variance move every time the report was
   opened, and a variance that changes on its own is not a variance anybody can
   act on.

   Returns array("rates"=>array("USD"=>129.0,...), "locked_at"=>"...",
                 "locked"=>bool). When nothing was locked - a booking approved
   before this existed - today's rates are returned with locked=false, so the
   screen can say so rather than quietly implying a figure it does not have. */
function booking_budget_fx($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	$out=array("rates"=>array(),"locked_at"=>"","locked"=>false);
	if($r===""){ return $out; }

	$raw=(string)fetchValue_query("select budget_fx from `package_booking` where id='$r'","0");
	if(trim($raw)===""){
		$raw=(string)fetchValue_query("select budget_fx from `package_reservation` where id='$r'","0");
	}
	$saved=@json_decode($raw,true);
	if(is_array($saved) && isset($saved["rates"]) && is_array($saved["rates"]) && sizeof($saved["rates"])>0){
		foreach($saved["rates"] as $ccy=>$rate){
			$out["rates"][strtoupper(trim((string)$ccy))]=(float)$rate;
		}
		$out["locked_at"]=(string)@$saved["locked_at"];
		$out["locked"]=true;
		return $out;
	}

	/* Nothing locked. Quote today's rates, flagged as such. */
	foreach(booking_budget_currencies($r) as $ccy){
		$out["rates"][$ccy] = $ccy=="KES" ? 1.0 : (float)exchange_rate($ccy,"KES");
	}
	return $out;
}

/* Every currency this booking has money in, budgeted or spent. */
function booking_budget_currencies($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	$out=array();
	foreach(array("select distinct currency from `package_reservation_charges` where reservationid='$r'",
	              "select distinct currency from `booking_expense` where reservationid='$r'") as $sql){
		foreach(fetchValue_array($sql) as $row){
			$c=strtoupper(trim((string)$row[0]));
			if($c!==""){ $out[$c]=true; }
		}
	}
	ksort($out);
	return array_keys($out);
}

/* Fix the rates for this booking's budget. Called when the reservation is
   approved.

   Idempotent on purpose: re-approving, or approving something already locked,
   must not move a rate that figures have already been reported against. */
function booking_lock_budget_fx($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return false; }

	$existing=booking_budget_fx($r);
	if($existing["locked"]){ return true; }

	$rates=array();
	foreach(booking_budget_currencies($r) as $ccy){
		$rate = $ccy=="KES" ? 1.0 : (float)exchange_rate($ccy,"KES");
		/* A currency with no rate on file is stored as 0 rather than skipped,
		   so the report can say "no rate" instead of silently dropping the
		   money from the KES total. */
		$rates[$ccy]=$rate;
	}
	if(sizeof($rates)==0){ return false; }

	$payload=string_sanitize(json_encode(array(
		"rates"=>$rates,
		"locked_at"=>date("Y-m-d H:i:s")
	)));
	$table=booking_source_table($r);
	if($table===""){ return false; }
	fetchValue_query("update `$table` set budget_fx='$payload' where id='$r'","");
	proc_log($table,$r,"Budget exchange rates fixed at approval","Budget");
	return true;
}

/* Categories line up with the entity_type on a charge line, so budget and
   actual can be compared without a translation table in between. */
function booking_expense_categories()
{
	return array(
		"hotel"     => "Accommodation",
		"site"      => "Park & site fees",
		"transport" => "Transport",
		"guide"     => "Guide & crew",
		"other"     => "Other"
	);
}

/* A charge line's entity_type is not always one of the five above - transport
   lines have been written as both "transport" and "vehicle". Folded here so a
   vehicle cost and a transport expense meet in the same bucket. */
function booking_expense_category_of($entity_type)
{
	$t=strtolower(trim((string)$entity_type));
	if($t=="vehicle"){ return "transport"; }
	$known=booking_expense_categories();
	return isset($known[$t]) ? $t : "other";
}

/* Which table currently holds this booking. It moves on first payment. */
function booking_source_table($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	if($r===""){ return ""; }
	if((int)fetchValue_query("select count(1) from `package_booking` where id='$r'","0")>0){ return "package_booking"; }
	if((int)fetchValue_query("select count(1) from `package_reservation` where id='$r'","0")>0){ return "package_reservation"; }
	return "";
}

/* Budget against actual, by category, for one booking.

   Amounts are kept per currency rather than summed across them. Charges and
   expenses each carry their own currency and there is no rate table here;
   adding a shilling to a dollar to make one total would be inventing a number.
   Returns: rows[category][currency] => array(budget, actual, variance). */
function booking_budget_actual($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	$out=array("rows"=>array(),"totals"=>array(),"currencies"=>array());
	if($r===""){ return $out; }

	$cats=booking_expense_categories();
	$touch=function(&$out,$cat,$cur) use ($cats){
		if(!isset($out["rows"][$cat])){ $out["rows"][$cat]=array(); }
		if(!isset($out["rows"][$cat][$cur])){
			$out["rows"][$cat][$cur]=array("budget"=>0.0,"actual"=>0.0);
		}
		if(!isset($out["totals"][$cur])){ $out["totals"][$cur]=array("budget"=>0.0,"actual"=>0.0); }
		$out["currencies"][$cur]=true;
	};

	/* Budget: what each component was costed at, before the margin. */
	foreach(fetchValue_array("select entity_type,currency,total_amount
		from `package_reservation_charges` where reservationid='$r'") as $c){
		$cat=booking_expense_category_of($c[0]);
		$cur=strtoupper(trim((string)$c[1])); if($cur===""){ $cur="KES"; }
		$touch($out,$cat,$cur);
		$out["rows"][$cat][$cur]["budget"] += (float)$c[2];
		$out["totals"][$cur]["budget"]     += (float)$c[2];
	}

	/* Actual: what was paid out. */
	foreach(fetchValue_array("select category,currency,amount
		from `booking_expense` where reservationid='$r'") as $e){
		$cat=booking_expense_category_of($e[0]);
		$cur=strtoupper(trim((string)$e[1])); if($cur===""){ $cur="KES"; }
		$touch($out,$cat,$cur);
		$out["rows"][$cat][$cur]["actual"] += (float)$e[2];
		$out["totals"][$cur]["actual"]     += (float)$e[2];
	}

	foreach($out["rows"] as $cat=>$byc){
		foreach($byc as $cur=>$v){
			$out["rows"][$cat][$cur]["variance"] = $v["budget"] - $v["actual"];
		}
	}
	foreach($out["totals"] as $cur=>$v){
		$out["totals"][$cur]["variance"] = $v["budget"] - $v["actual"];
	}
	ksort($out["currencies"]);

	/* Everything again in KES, at the rates fixed when the reservation was
	   approved.

	   Both sides are converted at the same locked rate on purpose. Converting
	   spend at today's rate instead would fold currency movement into the
	   variance, and an officer reading "we overspent" could not tell whether
	   anyone actually overspent or the shilling simply moved. Held constant,
	   the variance means exactly one thing: what was spent against what was
	   costed.

	   A currency with no rate on file converts to nothing and is counted in
	   "unconvertible" rather than dropped, so the KES total is never quietly
	   short of money that exists. */
	$fx=booking_budget_fx($r);
	$out["fx"]=$fx;
	$out["kes"]=array("budget"=>0.0,"actual"=>0.0,"variance"=>0.0);
	$out["unconvertible"]=array();

	foreach($out["totals"] as $cur=>$v){
		$rate = $cur=="KES" ? 1.0 : (float)@$fx["rates"][$cur];
		if($rate<=0){
			$out["unconvertible"][$cur]=$v;
			continue;
		}
		$out["kes"]["budget"] += $v["budget"]*$rate;
		$out["kes"]["actual"] += $v["actual"]*$rate;
	}
	$out["kes"]["variance"] = $out["kes"]["budget"] - $out["kes"]["actual"];

	foreach($out["rows"] as $cat=>$byc){
		$kb=0.0; $ka=0.0;
		foreach($byc as $cur=>$v){
			$rate = $cur=="KES" ? 1.0 : (float)@$fx["rates"][$cur];
			if($rate<=0){ continue; }
			$kb += $v["budget"]*$rate;
			$ka += $v["actual"]*$rate;
		}
		$out["kes_rows"][$cat]=array("budget"=>$kb,"actual"=>$ka,"variance"=>$kb-$ka);
	}
	return $out;
}

/* Record one expense. Returns "" on success or the reason it was refused. */
function booking_expense_add($reservationid,$category,$amount,$currency,$dated,
                             $supplier="",$description="",$payment_ref="",$chargeid="")
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return "Booking not found"; }
	if(booking_source_table($r)===""){ return "Booking not found"; }

	$amt=(float)$amount;
	if($amt<=0){ return "Enter an amount greater than zero"; }

	$cat=booking_expense_category_of($category);
	$cur=string_sanitize(strtoupper(trim((string)$currency))); if($cur===""){ $cur="KES"; }
	$d=string_sanitize(trim((string)$dated));
	if(!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/',$d)){ $d=date("Y-m-d"); }

	$sup=string_sanitize(trim((string)$supplier));
	$des=string_sanitize(trim((string)$description));
	$ref=string_sanitize(trim((string)$payment_ref));
	$chg=string_sanitize(trim((string)$chargeid));
	$who=string_sanitize((string)@$_SESSION["myid"]);
	$amt_sql=number_format($amt,2,'.','');

	fetchValue_query("insert into `booking_expense`
		(reservationid,chargeid,category,supplier,description,amount,currency,dated,payment_ref,recorded_by)
		values ('$r','$chg','$cat','$sup','$des','$amt_sql','$cur','$d','$ref','$who')","");
	proc_log("booking_expense",$r,"Recorded $cur $amt_sql against $cat","Expense");
	return "";
}

function booking_expense_delete($expenseid)
{
	$e=string_sanitize((string)$expenseid);
	if(!preg_match('/^[0-9]+$/',$e)){ return "Expense not found"; }
	$res=(string)fetchValue_query("select reservationid from `booking_expense` where id='$e'","0");
	if(trim($res)===""){ return "Expense not found"; }
	fetchValue_query("delete from `booking_expense` where id='$e'","");
	proc_log("booking_expense",$res,"Removed expense $e","Expense");
	return "";
}

/* ---------------------------------------------------------------------------
   Rate limiting for the endpoints reachable without an account.

   Login and OTP counted nothing, so a password could be guessed at machine
   speed and somebody else's phone could be made to ring indefinitely.

   Attempts are counted against a key - an e-mail, a phone number, a device -
   inside a sliding window. There is no lockout flag to get stuck in: once the
   window passes, the attempts age out on their own.
   --------------------------------------------------------------------------- */
function rate_limit_table_ready()
{
	static $ready=null;
	if($ready!==null){ return $ready; }
	fetchValue_query("CREATE TABLE IF NOT EXISTS `rate_limit` (
		`id` int(11) NOT NULL AUTO_INCREMENT,
		`bucket` varchar(40) NOT NULL,
		`ref` varchar(160) NOT NULL,
		`attempted_at` datetime NOT NULL,
		PRIMARY KEY (`id`),
		KEY `idx_rl` (`bucket`,`ref`,`attempted_at`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4","");
	$ready=true;
	return $ready;
}

/* Record one attempt and say whether the caller has had too many.
   Returns "" when the attempt may proceed, or the message to refuse with. */
function rate_limit_hit($bucket,$ref,$limit=5,$minutes=15)
{
	$ref=trim((string)$ref);
	if($ref===""){ return ""; }
	rate_limit_table_ready();

	$b=string_sanitize((string)$bucket);
	$r=string_sanitize(strtolower($ref));
	$mins=(int)$minutes;
	$now=date("Y-m-d H:i:s");

	/* Housekeeping first, so the table cannot grow without bound even if
	   nothing else ever prunes it. */
	fetchValue_query("delete from `rate_limit`
		where attempted_at < DATE_SUB('$now', INTERVAL 24 HOUR)","");

	$recent=(int)fetchValue_query("select count(1) from `rate_limit`
		where bucket='$b' and ref='$r'
		  and attempted_at >= DATE_SUB('$now', INTERVAL $mins MINUTE)","0");

	fetchValue_query("insert into `rate_limit` (bucket,ref,attempted_at)
		values ('$b','$r','$now')","");

	if($recent >= (int)$limit){
		proc_log("rate_limit",0,"Blocked $b for $r after $recent attempts","Security");
		return "Too many attempts. Please wait ".$mins." minutes and try again.";
	}
	return "";
}

/* Forget a key's attempts - called after a success, so one bad password
   followed by the right one does not count against the next login. */
function rate_limit_clear($bucket,$ref)
{
	$ref=trim((string)$ref);
	if($ref===""){ return; }
	rate_limit_table_ready();
	fetchValue_query("delete from `rate_limit`
		where bucket='".string_sanitize((string)$bucket)."'
		  and ref='".string_sanitize(strtolower($ref))."'","");
}

/* What is still outstanding on a finished trip.

   A Completed queue existed but nothing said what "finished" required, so a
   trip could sit there with expenses unrecorded, money uncollected or a refund
   still owed and look exactly like one that was properly closed.

   Nothing here blocks anything. It surfaces the four things somebody has to
   deal with and says which are done. Returns array(label, done, detail) rows. */
function booking_closeout($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	$out=array();
	if($rid===""){ return $out; }

	/* 1. money in */
	$due =(float)fetchValue_query("select coalesce(sum(amount_due),0)  from `package_booking_invoice` where reservationid='$rid'","0");
	$paid=(float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_booking_invoice` where reservationid='$rid'","0");
	$owing=$due-$paid;
	$out[]=array("Balance collected", $owing<=0.005,
		$owing<=0.005 ? "Paid in full" : number_format($owing,2)." still outstanding");

	/* 2. money out. A trip with no expenses recorded has not been costed, and
	   its margin in the reports is a guess. */
	$exp=(int)fetchValue_query("select count(1) from `booking_expense` where reservationid='$rid'","0");
	$out[]=array("Expenditure recorded", $exp>0,
		$exp>0 ? $exp." expense".($exp==1?"":"s")." recorded" : "No expenses recorded yet");

	/* 3. refunds, where one is owed */
	$pos=booking_refund_position($rid);
	$out[]=array("Refunds settled", $pos["outstanding"]<=0.005,
		$pos["outstanding"]<=0.005 ? "Nothing outstanding"
			: trim($pos["currency"]." ".number_format($pos["outstanding"],2))." still to refund");

	/* 4. the review. The only item that depends on the traveller rather than
	   the office, so it is reported rather than chased. */
	$rev=(int)fetchValue_query("select count(1) from `package_booking_review` where reservationid='$rid'","0");
	$out[]=array("Review received", $rev>0, $rev>0 ? "Reviewed" : "No review yet");

	return $out;
}

/* ---------------------------------------------------------------------------
   CSRF protection for portal forms.

   A signed-in member of staff visiting any page elsewhere could have their
   browser post to this portal on their behalf - confirming a booking, assigning
   a guide, recording a payment - because no form carried a token.

   The token is per session and constant for its life: rotating per request
   breaks the back button and every page opened in a second tab.
   --------------------------------------------------------------------------- */
function csrf_token()
{
	if(empty($_SESSION["csrf_token"])){
		$_SESSION["csrf_token"] = bin2hex(random_bytes(32));
	}
	return $_SESSION["csrf_token"];
}

/* Whether this request carries the right token. GET is not checked: it is
   supposed to be safe, and the portal's own navigation is all GET. */
function csrf_ok()
{
	if(strtoupper((string)@$_SERVER["REQUEST_METHOD"]) !== "POST"){ return true; }
	$sent = (string)@$_POST["csrf_token"];
	$held = (string)@$_SESSION["csrf_token"];
	if($sent==="" || $held===""){ return false; }
	return hash_equals($held, $sent);
}

/* Enforcement switch.

   Off means: check, log what would have been refused, and let it through. That
   is how a form nobody remembered to cover gets found - in the log, rather than
   by an officer being locked out mid-booking. Turn it on once the log stays
   quiet. */
function csrf_enforced()
{
	return defined("CSRF_ENFORCE") && CSRF_ENFORCE === true;
}

/* Called once per request from dashboard.php. */
function csrf_guard()
{
	if(strtoupper((string)@$_SERVER["REQUEST_METHOD"]) !== "POST"){ return; }
	if(csrf_ok()){ return; }

	$where = (string)@$_REQUEST["act"];
	proc_log("csrf", 0, "POST without a valid token from act=".$where
		.($this_would_block = csrf_enforced() || preg_match('/complaint|ticket/i', $where) ? " (blocked)" : " (allowed - enforcement off)"), "Security");

	if(csrf_enforced() || preg_match('/complaint|ticket/i', $where)){
		header("HTTP/1.1 403 Forbidden");
		echo "<h3>That form has expired</h3>"
			."<p>Please go back, reload the page and try again.</p>";
		exit;
	}
}

/* Which bookings a caller may see.

   Moved here from get_tourism.php: it is the rule that keeps one traveller out
   of another's booking, and it belongs in the shared include where the portal,
   the reports and the tests can all reach the same copy. */
function booking_scope_sql($alias,$clientid,$is_tourist,$is_host)
{
	$prefix = $alias!="" ? "$alias." : "";

	/* Fail closed. An unrecognised device has no clientid and no client type,
	   so it would otherwise fall through to the unrestricted staff branch below
	   and read every client's bookings. Staff are real client rows and still
	   have an id, so they are unaffected. */
	if(trim((string)$clientid)==""){
		return " AND 1=0";
	}
	if($is_tourist){
		return " AND ".$prefix."clientid='".string_sanitize((string)$clientid)."'";
	}
	if($is_host){
		return " AND ".$prefix."hostid='".string_sanitize((string)$clientid)."'";
	}
	return "";
}

/* The five flows a booking can be. package_reservation and package_booking
   both carry all of them, told apart by entity_type. */
function booking_types()
{
	return array("package"=>"Package","hotel"=>"Hotel","site"=>"Site",
	             "vehicle"=>"Vehicle","custom"=>"Custom");
}

/* Type filter for a booking queue: draws the chip row and hands back the SQL
   fragment for the chosen type.

   Booking type is an attribute of a booking, not a stage of one, so it belongs
   inside a queue rather than splitting the menu. view_active_bookings.php had
   this working already; it lives here so every stage can share it instead of
   each growing its own copy. */
function booking_type_chips($table,$where_notype,$act)
{
	$types=booking_types();
	$sel=trim((string)@$_REQUEST["filt_t"]);
	if(!isset($types[$sel])){ $sel=""; }

	$chip=function($key,$label,$count,$active) use ($act){
		$style=$active ? "background:#005656;color:#fff;" : "background:#eee;color:#333;";
		echo "<a href=\"home.php?act=".htmlspecialchars($act)."&filt_t=".htmlspecialchars($key)."\" style=\"$style"
			." padding:7px 13px;margin-right:6px;border-radius:16px;display:inline-block;"
			."text-decoration:none;font-size:12px;\">".htmlspecialchars($label)." (".(int)$count.")</a>";
	};

	echo "<div style=\"padding:0 0 12px 0;\">";
	$chip("","All",(int)fetchValue_query("select count(1) from `$table` $where_notype","0"),$sel=="");
	foreach($types as $k=>$lbl){
		$c=(int)fetchValue_query("select count(1) from `$table` $where_notype and entity_type='$k'","0");
		$chip($k,$lbl,$c,$sel==$k);
	}
	echo "</div>";

	return $sel!=""
		? " and entity_type='".string_sanitize($sel)."' "
		: " and entity_type in ('package','hotel','site','vehicle','custom') ";
}

/* How much work is waiting at each stage of the pipeline, for the menu.

   One query per stage, run once per page render. Without these the only way to
   find where work had piled up was to open all nine queues in turn. */
function booking_stage_counts()
{
	$n=function($sql){ return (int)fetchValue_query($sql,"0"); };
	return array(
		"requests"   => $n("select count(1) from `package_reservation` where status='0'"),
		"invoicing"  => $n("select count(1) from `package_reservation` where status='1'"),
		"confirmed"  => $n("select count(1) from `package_booking` where booking_status='confirmed' and status<>'98'"),
		"active"     => $n("select count(1) from `package_booking` where status='3' and status<>'98'"),
		"completed"  => $n("select count(1) from `package_booking` where booking_status='completed'"),
		"cancelled"  => $n("select count(1) from `package_booking` where status='98'")
		              + $n("select count(1) from `package_reservation` where status='98'"),
		"amendments" => $n("select count(1) from `package_booking_action_request` where status='pending'")
	);
}

/* The share of the total that has to be paid before a booking is confirmed.
   Below it, a director may still authorise the booking by hand. */
function booking_deposit_threshold(){ return 0.50; }

/* Where a reservation stands against the deposit rule.

   Returns due, paid, the ratio, whether the threshold is met, who authorised it
   if anyone, and `ok` - the single answer to "may this become a booking?".

   Money is compared as a float, never through an integer cast: a part-payment
   of 0.60 is not zero, and treating it as zero is how the manual button and the
   automatic path came to disagree about what counted as paid. */
function booking_deposit_status($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	$out=array("due"=>0.0,"paid"=>0.0,"ratio"=>0.0,"threshold"=>booking_deposit_threshold(),
	           "met"=>false,"authorised_by"=>"","authorised_name"=>"","ok"=>false);
	if($rid===""){ return $out; }

	$due=(float)fetchValue_query("select amount_due from `package_reservation` where id='$rid'","0");
	if($due<=0){
		$due=(float)fetchValue_query("select amount_due from `package_booking` where id='$rid'","0");
	}
	/* Fall back to the invoiced total where the header amount was never set,
	   so a booking cannot slip through simply because amount_due is blank. */
	if($due<=0){
		$due=(float)fetchValue_query("select sum(amount_due) from `package_booking_invoice` where reservationid='$rid'","0");
	}
	$paid=(float)fetchValue_query("select sum(amount_paid) from `package_booking_invoice` where reservationid='$rid'","0");

	$auth=trim((string)fetchValue_query("select deposit_authorised_by from `package_reservation` where id='$rid'","0"));
	if($auth===""){
		$auth=trim((string)fetchValue_query("select deposit_authorised_by from `package_booking` where id='$rid'","0"));
	}

	$out["due"]=$due;
	$out["paid"]=$paid;
	$out["ratio"]=$due>0 ? ($paid/$due) : 0.0;
	/* No total to measure against yet: any payment counts, because there is
	   nothing to be short of. */
	$out["met"]=$due>0 ? ($paid >= ($due*booking_deposit_threshold())) : ($paid>0);
	$out["authorised_by"]=$auth;
	if($auth!==""){
		$out["authorised_name"]=(string)fetchValue_query("select names from `client` where id='".string_sanitize($auth)."'","0");
	}
	$out["ok"]=($out["met"] || $auth!=="");
	return $out;
}

/* Called when an invoice for a reservation is paid. Safe to call repeatedly and
   safe to call for a booking that has already been promoted.

   A payment alone no longer confirms a booking. Until the deposit rule is
   satisfied - half the amount due, or a director's authorisation - the payment
   is banked and the reservation stays a reservation. */
function confirm_booking_first_payment($reservationid)
{
	if(trim($reservationid)==""){ return false; }

	$deposit=booking_deposit_status($reservationid);
	if(!$deposit["ok"]){
		/* Thank them for what they paid, and tell them plainly what is still
		   outstanding - silence here reads as a booking that failed. */
		$short_client=fetchValue_query("select clientid from `package_reservation` where id='$reservationid'",0);
		$short_pkg=fetchValue_query("select package from `package_reservation` where id='$reservationid'",0);
		$cur=(string)fetchValue_query("select currency from `package_reservation` where id='$reservationid'","0");
		$outstanding=number_format(($deposit["due"]*booking_deposit_threshold())-$deposit["paid"],2,'.','');
		notify_client(
			$short_client,
			"payment",
			"Payment received - booking not yet confirmed",
			"We have received your payment for ".$short_pkg.". A deposit of "
			.(int)(booking_deposit_threshold()*100)."% is needed to confirm the booking - "
			.$cur." ".$outstanding." is still outstanding. Our team will be in touch.",
			$reservationid,
			"",
			true
		);
		proc_log("package_reservation",$reservationid,
			"Payment received but below the ".(int)(booking_deposit_threshold()*100)."% deposit threshold; awaiting authorisation","Payment");
		return false;
	}

	fetchValue_query("update `package_reservation` set status='2', booking_status='confirmed', payment_deposit_confirmed='1'
		where id='$reservationid' and status in ('0','1')","");

	$ok=move_reservation_to_booking($reservationid);
	if($ok===false){
		proc_log("package_reservation",$reservationid,"Reservation could not be promoted to booking after a qualifying payment","Booking");
		return false;
	}

	// Only the call that actually performs the promotion should announce it -
	// a later installment payment on an already-confirmed booking must not
	// re-send "your booking is confirmed".
	if($ok==="promoted"){
		/* The tourist's booking has just become real - worth an email as well as
		   the in-app notice. Looked up from either table because the row moves. */
		$notify_client_id = fetchValue_query("select clientid from `package_booking` where id='$reservationid'",0);
		if(trim((string)$notify_client_id)==""){
			$notify_client_id = fetchValue_query("select clientid from `package_reservation` where id='$reservationid'",0);
		}
		$notify_package = fetchValue_query("select package from `package_booking` where id='$reservationid'",0);
		if(trim((string)$notify_package)==""){
			$notify_package = fetchValue_query("select package from `package_reservation` where id='$reservationid'",0);
		}
		notify_client(
			$notify_client_id,
			"booking",
			"Your booking is confirmed",
			"Your deposit for ".$notify_package." has been received and your booking is confirmed. "
			."Open the app to see your itinerary.",
			$reservationid,
			"",
			true
		);
	}

	// Already-promoted bookings still need the deposit flag set; never downgrade
	// a booking that is already under way or finished.
	fetchValue_query("update `package_booking` set payment_deposit_confirmed='1',
		booking_status=case when booking_status in ('','pending') or booking_status is null then 'confirmed' else booking_status end
		where id='$reservationid'","");

	/* The party now has a claim on seats. Held rather than merely counted, so
	   the next booking on the same vehicle over the same dates is offered what
	   is actually left. */
	booking_allocate_seats($reservationid,"booked");
	booking_register_vehicles($reservationid,"booked");

	return true;
}

/* Seasonal price book for one entity in charges_settings.
   Three JSON books are stored per entity (low/mid/high); mid and high each carry
   a "season":"MM/DD - MM/DD" window and win when $on_date falls inside it. High
   is tested first and mid second, so mid takes precedence where the two windows
   overlap - the behaviour the booking screens already relied on.

   $entity_type is the charges_settings value, e.g. "package", "hotel room",
   "entry fee". $on_date is any strtotime-able date; empty means today.

   Returns:
     charges       winning book as raw JSON, "" when the entity has no prices
     charges_array winning book decoded
     season        "Low season" | "Mid season" | "High season"
     mid, high     those books decoded, for callers that publish the windows */
function seasonal_charges($entity_type,$entityid,$on_date="")
{
	$empty=array("charges"=>"","charges_array"=>array(),"season"=>"Low season","mid"=>array(),"high"=>array());

	$rs=fetchValue_array("select charges_low,charges_mid,charges_high from charges_settings
		where entity_type='$entity_type' and entityid='$entityid'");
	if(sizeof($rs)==0){ return $empty; }

	$charges=$rs[0][0];
	$season="Low season";
	$date=$on_date!="" ? strtotime($on_date) : strtotime(date("Y-m-d"));
	$y=date("Y",$date);

	$books=array("high"=>$rs[0][2],"mid"=>$rs[0][1]);
	$decoded=array("high"=>array(),"mid"=>array());
	$labels=array("high"=>"High season","mid"=>"Mid season");

	foreach($books as $key=>$json){
		if($json==""){ continue; }
		$book=json_decode($json,true);
		if(!is_array($book)){ continue; }
		$decoded[$key]=$book;
		if(@$book["season"]==""){ continue; }

		$window=explode("-",$book["season"]);
		if(sizeof($window)<2){ continue; }
		$begin=strtotime("$y-".trim(str_replace('/','-',$window[0])));
		$end=strtotime("$y-".trim(str_replace('/','-',$window[1])));
		if($begin===false || $end===false){ continue; }

		if($date>=$begin && $date<=$end){
			$charges=$json;
			$season=$labels[$key];
		}
	}

	return array(
		"charges"=>$charges,
		"charges_array"=>$charges!="" ? json_decode($charges,true) : array(),
		"season"=>$season,
		"mid"=>$decoded["mid"],
		"high"=>$decoded["high"],
	);
}

/* ---- Amenity booking (hotel / site / vehicle booked on its own) -------------
   Amenity reservations live in package_reservation alongside tour packages and
   are told apart by entity_type. These helpers map an amenity kind onto the
   naming the rest of the system already uses. */

/* charges_settings.entity_type holding prices for an amenity kind. */
function amenity_charge_entity_type($kind)
{
	if($kind=="hotel"){ return "hotel room"; }
	if($kind=="site"){ return "entry fee"; }
	if($kind=="vehicle"){ return "vehicle hire"; }
	return "";
}

/* package_reservation_charges (entity_type,item_type) for an amenity kind,
   matching the values the package flow already writes. */
function amenity_charge_line_types($kind)
{
	if($kind=="hotel"){ return array("hotel","Room"); }
	if($kind=="site"){ return array("site","Entry fee"); }
	if($kind=="vehicle"){ return array("transport","vehicle transport"); }
	return array("","");
}

/* confirmation_status key the portal ticks for this kind of amenity. */
function amenity_confirmation_key($kind)
{
	if($kind=="hotel"){ return "hotels"; }
	if($kind=="site"){ return "sites"; }
	return "transport";
}

/* Name of the amenity, or "" when the id does not resolve. */
function amenity_entity_name($kind,$entityid)
{
	if($kind=="hotel"){ return fetchValue_query("select name from `hotel` where id='$entityid'",0); }
	if($kind=="site"){ return fetchValue_query("select name from `site` where id='$entityid'",0); }
	if($kind=="vehicle"){ return fetchValue_query("select regno from `vehicle` where id='$entityid'",0); }
	return "";
}

/* "lat,lng" of the amenity for the itinerary row, or "" when it has none.
   A vehicle is not a place, so it never has one. */
function amenity_entity_latlng($kind,$entityid)
{
	if($kind=="hotel"){ return fetchValue_query("select latlng from `hotel` where id='$entityid'",0); }
	if($kind=="site"){ return fetchValue_query("select latlng from `site` where id='$entityid'",0); }
	return "";
}

/* Is this amenity priced per night/day, or once per person? Hotel rooms and
   vehicle hire multiply by the length of stay; a site entry fee does not. */
function amenity_charges_per_day($kind)
{
	return ($kind=="hotel" || $kind=="vehicle");
}

/* How a price book is shaped per amenity kind: the field naming the outer row,
   then the nested list of priced variants and the field naming each one.
     hotel room : room_type -> room[] -> boarding_type
     entry fee  : age_group -> site[] -> fee_type
   A book with no nested list is read as a flat "amount" on the currency, which
   is how the package books are written. */
function amenity_book_shape($kind)
{
	if($kind=="hotel"){ return array("room_type","room","boarding_type"); }
	if($kind=="site"){ return array("age_group","site","fee_type"); }
	return array("age_group","","");
}

/* Flatten a seasonal price book into pickable options for one residence and
   currency. Each option is array(code,label,amount), the code being
   "<outer>|<variant>" or just "<outer>" for a flat book.
   An entity with no price book - today that is every vehicle, since
   charges_settings has no "vehicle hire" rows - returns an empty list, and the
   portal prices it by hand at the amount_payable step. */
/* Every room type and board a hotel can be asked for, priced or not.

   Deliberately not read from the rate book: a hotel that has entered no prices
   still has rooms, and the office settles the figure when it checks
   availability. Room types come from the hotel's own list - the same column
   the portal's rate form reads, with the same fallback - and the boards are the
   house list every hotel is priced against.

   Returns array(room_types, boarding_types). */
function hotel_room_vocabulary($entityid)
{
	$entityid = string_sanitize((string)$entityid);
	$rooms = (string)fetchValue_query("select room_types from `hotel` where id='$entityid'",0);
	$rooms = trim($rooms)==="" ? "single,double,twin" : $rooms;

	$room_types = array();
	foreach(explode(",",$rooms) as $room){
		$room = trim($room);
		if($room!=="" && !in_array($room,$room_types,true)){ $room_types[] = $room; }
	}

	$boards = json_decode((string)fetchValue_query("select value from `settings` where settings='boarding_type'",0), true);
	if(!is_array($boards) || sizeof($boards)==0){
		$boards = array("Full board","Half board","Bed and breakfast","Bed only");
	}

	$boarding_types = array();
	foreach($boards as $board){
		$board = trim((string)$board);
		if($board!=="" && !in_array($board,$boarding_types,true)){ $boarding_types[] = $board; }
	}

	return array($room_types,$boarding_types);
}

function amenity_price_options($kind,$entityid,$residence,$currency,$on_date="")
{
	$charge_type=amenity_charge_entity_type($kind);
	if($charge_type==""){ return array(); }

	$book=seasonal_charges($charge_type,$entityid,$on_date);
	$rows=@$book["charges_array"][$residence];
	if(!is_array($rows)){ return array(); }

	list($outer_field,$variant_list,$variant_field)=amenity_book_shape($kind);

	$options=array();
	foreach($rows as $row){
		$outer=trim(@$row[$outer_field]);
		foreach((array)@$row["charges"] as $c){
			if(@$c["currency"]!=$currency){ continue; }

			if($variant_list!="" && is_array(@$c[$variant_list])){
				foreach($c[$variant_list] as $variant){
					$label=trim(@$variant[$variant_field]);
					/* A pair the hotel has not priced is still a pair it sells, so it is
					   offered with no amount rather than dropped. The app shows those as
					   "Priced on confirmation" and the office settles the figure when it
					   checks availability - which is the step that decides it anyway.
					   Skipped only when there is no label, since a blank one names
					   nothing a traveller could choose. */
					if($label===""){ continue; }
					$options[]=array($outer."|".$label,$outer." - ".$label,trim(@$variant["amount"]));
				}
			}else if(trim(@$c["amount"])!==""){
				$options[]=array($outer,$outer,$c["amount"]);
			}
		}
	}
	return $options;
}

/* Currencies the price book quotes for one residence, for the app's picker. */
function amenity_price_currencies($kind,$entityid,$residence,$on_date="")
{
	$charge_type=amenity_charge_entity_type($kind);
	if($charge_type==""){ return array(); }

	$book=seasonal_charges($charge_type,$entityid,$on_date);
	$rows=@$book["charges_array"][$residence];
	if(!is_array($rows)){ return array(); }

	$currencies=array();
	foreach($rows as $row){
		foreach((array)@$row["charges"] as $c){
			$cur=trim(@$c["currency"]);
			if($cur!="" && !in_array($cur,$currencies)){ $currencies[]=$cur; }
		}
	}
	return $currencies;
}

function getPaypalAccessToken($baseurl,$clientid,$secret)
{
    $curl = curl_init();

    curl_setopt_array($curl, [
        CURLOPT_URL => $baseurl . "/v1/oauth2/token",
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_USERPWD => $clientid . ":" . $secret,
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => "grant_type=client_credentials"
    ]);

    $response = curl_exec($curl);

    curl_close($curl);

    return @json_decode($response, true)['access_token'];
}

/* Tourism complaint categories.

   The complaints module was inherited from a standards-body app - its columns
   still carry smark_number, product_name, staff_id_number - and the only
   channel value in the data is "SafeMat mobile app". These are the categories
   that actually apply to a safari operator, kept in settings so staff can edit
   them without a code change. */
function complaint_categories()
{
	$raw = trim((string)fetchValue_query("select value from `settings` where settings='complaint_categories'",0));
	$list = $raw!="" ? @json_decode($raw,true) : null;
	if(!is_array($list) || sizeof($list)==0){
		$list = array(
			"Booking or reservation",
			"Payment or invoice",
			"Accommodation",
			"Transport or vehicle",
			"Tour guide or host",
			"Itinerary or activities",
			"Safety or security",
			"Other"
		);
	}
	return array_values($list);
}

/* The channel app-raised complaints are recorded under. */
function complaint_app_channel(){ return "Evesam Honey app"; }

/* Find one complaint wherever it currently lives.

   A complaint moves between tables as it is worked: `complaints` while new,
   `complaints_processing` once someone picks it up, `complaints_closed` when
   it is resolved or disregarded. Anything reading a complaint has to look in
   all three, which is what this does.

   Returns array(table, row) or array() when nothing matches. When $clientid is
   given the complaint must also belong to that client's device. */
function find_complaint($ticket_no,$deviceid="")
{
	$ticket_no = string_sanitize(trim((string)$ticket_no));
	if($ticket_no==""){ return array(); }
	$scope = trim((string)$deviceid)!=""
		? " and deviceid='".string_sanitize($deviceid)."'" : "";

	/* One table now. complaints_processing and complaints_closed are views
	   over it, so the three-way search this used to do is gone - and with it
	   the UNION every read had to pay for. */
	/* rating is appended rather than slotted in beside status: callers index
	   this row by position, so anything new has to go on the end. */
	$rs = fetchValue_array("SELECT id,ticket_no,deviceid,complaint,complaint_details,
		complaint_type,dated,timed,status,channel,photo,reservationid,rating
		FROM `complaints` WHERE ticket_no='$ticket_no' $scope");
	if(sizeof($rs)==0){ return array(); }
	return array("table"=>complaint_table_for_status($rs[0][8]),"row"=>$rs[0]);
}

/* One label the app can show for a complaint, from the table it sits in plus
   its status. The portal spreads this across five screens; the tourist only
   needs to know whether anyone is working on it. */
/* Which queue a status belongs to. The row no longer moves between tables,
   so this is what the old table name used to tell us. */
function complaint_table_for_status($status)
{
	$status=(string)$status;
	if(in_array($status,array("97","99"),true)){ return "complaints_closed"; }
	if(in_array($status,array("2","3","4","5","6"),true)){ return "complaints_processing"; }
	return "complaints";
}

/* Where a complaint's status sends a director who clicks it, and the colour
   that status is drawn in. The wording itself comes from
   complaint_status_label(), so a row on the all-complaints list reads exactly
   the same as the Status row on that complaint's own details page.

   complaint_state() above is the coarse three-way label the app shows a
   tourist; this is the portal side of the same column.

       ''/0  new          2  opened by staff
       3     forwarded    4  being actioned
       5     resolved     6  under review
       97    disregarded  99 closed                                          */
/* What a complaint's status means in the words staff use on the details
   pages. This ladder used to be copied into all six obj_*_complaints_details
   pages, twice each, and carried the same two faults in every copy: it tested
   for 98, which is not a complaint status - closed is 99 - so every closed
   complaint fell through to the catch-all and read "Pending forwarding for
   action"; and in the first copy the 5 and 6 branches assigned a different
   variable than the one printed, leaving the row blank. */
/* Every value client.client_type can hold, and how it reads on screen.
   The seven pages that edit a client each carried their own hand-written
   option list, and each list was missing values the others had - view_driver
   had no "host", view_tourist no "director", view_pending_driver only three
   of the eight. A <select> cannot keep a value selected that is not among its
   options, so the browser fell back to the first one and saving quietly
   rewrote the client's role. Sharing one list is what stops those lists
   drifting apart again. */
/* Staff-initiated password reset for a client account.

   Generates a temporary password rather than letting staff choose one: a
   password an operator picked is a password an operator knows, and these
   accounts belong to drivers, guides and travellers, not to the portal.
   Stored the same way login.php checks it - sha256 of the plain text.

   Returns the plain temporary password so the caller can show it once and
   pass it on. Returns "" if the client does not exist. */
function reset_client_password($clientid)
{
	$clientid=trim((string)$clientid);
	if(!preg_match('/^[0-9]+$/',$clientid)){ return ""; }

	$rs=fetchValue_array("select id,names,mobile,email from `client` where id='$clientid'");
	if(sizeof($rs)==0){ return ""; }
	$names  = (string)$rs[0][1];
	$mobile = (string)$rs[0][2];
	$email  = (string)$rs[0][3];

	/* Avoid 0/O and 1/l - these get read out over the phone. */
	$alphabet="ABCDEFGHJKMNPQRSTUVWXYZ23456789";
	$plain="";
	for($i=0;$i<8;$i++){ $plain.=$alphabet[random_int(0,strlen($alphabet)-1)]; }

	$hashed=hash('sha256',$plain);
	fetchValue_query("update `client` set password='$hashed' where id='$clientid'","");

	$message="Your Evesam Honey password has been reset. Your temporary password is $plain - please change it after signing in.";
	if(trim($mobile)!=""){ @sendSMS($mobile,$message,@$_SESSION["ownerid"]); }
	if(trim($email)!=""){ @send_notification_email($email,"Your password has been reset","Password reset",$message); }

	/* The password itself never goes in the log. */
	proc_log("client",$clientid,"Password reset for ".$names." by ".@$_SESSION["names"],"Password reset");

	return $plain;
}

function client_type_list()
{
	return array(
		"driver"         => "Driver",
		"host"           => "Tour Guide",
		"tourist"        => "Tourist",
		"conductor"      => "Conductor",
		"stage operator" => "Stage Operator",
		"datacapture"    => "Datacapture",
		"stakeholder"    => "Stakeholder",
		"director"       => "Director",
	);
}

/* Renders the option tags with $selected marked. */
function client_type_options($selected)
{
	$selected=(string)$selected;
	$html="";
	foreach(client_type_list() as $value=>$label){
		$mark = ($selected===$value) ? ' selected="selected"' : '';
		$html.='<option value="'.$value.'"'.$mark.'>'.$label.'</option>'."
";
	}
	return $html;
}

function complaint_status_label($status)
{
	$status=(string)$status;
	switch($status){
		case "3":  return "Pending action";
		case "4":  return "Pending action result";
		case "5":
		case "6":  return "Pending ticket closure";
		case "97": return "Disregarded";
		case "99": return "Closed";
		/* 0, '' and 2 all mean nobody has forwarded it yet. */
		default:   return "Pending forwarding for action";
	}
}

function complaint_stage($status)
{
	$status=(string)$status;
	if($status=="3" || $status=="4"){
		return array("act"=>"process-complaints-details","colour"=>"#0066FF");
	}
	if($status=="5" || $status=="6"){
		return array("act"=>"resolved-complaints-details","colour"=>"#00AA00");
	}
	if($status=="97"){
		return array("act"=>"disregarded-complaints-details","colour"=>"#999999");
	}
	if($status=="99"){
		return array("act"=>"closed-complaints-details","colour"=>"#666666");
	}
	if($status=="2"){
		return array("act"=>"new-complaints-details","colour"=>"#FF9900");
	}
	return array("act"=>"new-complaints-details","colour"=>"#FF0000");
}

/* The status values behind each stage label, for filtering a mixed list. */
function complaint_stage_statuses($stage)
{
	/* Deliberately the same sets the stage queues filter on, so a director
	   filtering here sees exactly what that queue shows. Status 2 sits under
	   "new": a complaint someone opened, or reopened from closed, is still
	   waiting to be triaged. */
	$map=array(
		"new"=>array("0","","2"),
		"processing"=>array("3","4"),
		"resolved"=>array("5","6"),
		"disregarded"=>array("97"),
		"closed"=>array("99"),
	);
	return isset($map[$stage]) ? $map[$stage] : array();
}

function complaint_state($table,$status)
{
	$status=(string)$status;
	if($table=="complaints_closed"){
		return $status=="97" ? "disregarded" : "resolved";
	}
	if($table=="complaints_processing"){ return "in_progress"; }
	return "new";
}

/* Send one HTML notification email.

   A correctly formed single-part HTML message. The legacy sendmail() below
   builds a multipart body that embeds its own message inside itself, so the
   text arrives duplicated and the boundary preamble lands after the content -
   it also has no callers, so nothing depended on that behaviour.

   Returns true when PHP accepted the message for delivery. That is NOT proof
   it arrived: delivery depends on an MTA or SMTP relay being configured on the
   host. Failures are logged rather than surfaced, because a notification email
   must never block the booking or payment that triggered it. */
function send_notification_email($to,$subject,$title,$body)
{
	$to=trim((string)$to);
	if($to=="" || !filter_var($to,FILTER_VALIDATE_EMAIL)){ return false; }

	$from = "Evesam Honey <no-reply@".preg_replace('/^www\./','',(string)@$_SERVER['HTTP_HOST']).">";
	if(strpos($from,"@>")!==false){ $from = "Evesam Honey <no-reply@localhost>"; }

	$safe_title = htmlspecialchars($title,ENT_QUOTES,'UTF-8');
	$safe_body  = nl2br(htmlspecialchars($body,ENT_QUOTES,'UTF-8'));

	$html = "<html><body style=\"margin:0;padding:24px;background:#f4f6f4;"
		. "font-family:Arial,Helvetica,sans-serif;color:#1f2421;\">"
		. "<div style=\"max-width:560px;margin:0 auto;background:#ffffff;border-radius:12px;"
		. "padding:24px;border:1px solid #e3e7e3;\">"
		. "<h2 style=\"margin:0 0 12px;font-size:18px;color:#6b4308;\">".$safe_title."</h2>"
		. "<p style=\"margin:0;font-size:14px;line-height:1.6;color:#3c443e;\">".$safe_body."</p>"
		. "<hr style=\"border:none;border-top:1px solid #e3e7e3;margin:20px 0;\">"
		. "<p style=\"margin:0;font-size:11px;color:#8a938c;\">"
		. "You are receiving this because you have an Evesam Honey account. "
		. "Open the app to see the details.</p>"
		. "</div></body></html>";

	$headers  = "From: ".$from."\r\n";
	$headers .= "Reply-To: ".$from."\r\n";
	$headers .= "MIME-Version: 1.0\r\n";
	$headers .= "Content-Type: text/html; charset=UTF-8\r\n";

	$sent = @mail($to,$subject,$html,$headers);
	if(!$sent){
		error_log("Notification email to $to could not be queued: $subject");
	}
	return $sent ? true : false;
}

/* Tell a client something happened.

   Writes the in-app notification the bell and the notification list read, and
   optionally emails it. Email is for the events worth interrupting somebody
   over - an invoice raised, a booking confirmed, a payment received - because
   it reaches a traveller who is roaming, out of data, or has not opened the
   app in a week. Everything else is in-app only.

   Never throws and never blocks: a failed notification must not take down the
   payment or booking that caused it. Returns the notification id, or "".

   $type: invoice | booking | payment | request | itinerary | review | general */
function notify_client($clientid,$type,$title,$body,$reservationid="",$invoiceid="",$send_email=false)
{
	$clientid=trim((string)$clientid);
	if($clientid==""){ return ""; }

	$type          = string_sanitize(trim((string)$type));
	$title_sql     = string_sanitize(trim((string)$title));
	$body_sql      = string_sanitize(trim((string)$body));
	$reservationid = string_sanitize(trim((string)$reservationid));
	$invoiceid     = string_sanitize(trim((string)$invoiceid));
	if($title_sql==""){ return ""; }

	$emailed="0";
	if($send_email){
		$to = fetchValue_query("select email from `client` where id='$clientid'",0);
		if(send_notification_email((string)$to,(string)$title,(string)$title,(string)$body)){
			$emailed="1";
		}
	}

	$created_at=date("Y-m-d H:i:s");
	$id=insertRow_query("INSERT INTO `client_notification`
		(id,clientid,type,title,body,reservationid,invoiceid,read_at,emailed,created_at)
		VALUES (NULL,'$clientid','$type','$title_sql','$body_sql','$reservationid','$invoiceid','','$emailed','$created_at')");

	return (string)$id;
}

/* Derive a booking's stage from how far its itinerary has got.

   Shared by the guide app (update_itinerary_progress) and the staff override,
   so the two can never disagree about what "active" or "completed" means.

     every stop done  -> 99 / completed
     otherwise        -> 3 / active, but only from a confirmed booking; a
                         booking already completed is not dragged backwards.

   A booking with no itinerary rows at all is left alone. The previous inline
   version counted zero not-done stops as "all done" and would have marked such
   a booking complete the first time anyone touched it.

   Returns the status it settled on, or "" when nothing was changed. */
function sync_booking_progress_status($reservationid)
{
	$reservationid=trim((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$reservationid)){ return ""; }

	$stops=(int)fetchValue_query("select count(1) from `package_reservation_destination`
		where reservationid='$reservationid'",0);
	if($stops==0){ return ""; }

	$outstanding=(int)fetchValue_query(
		"SELECT COUNT(1) FROM package_reservation_destination prd
		 LEFT JOIN package_booking_itinerary_progress pbip
		   ON pbip.destination_id=prd.id
		 WHERE prd.reservationid='$reservationid'
		   AND COALESCE(pbip.status,'pending') != 'done'",0);

	if($outstanding==0){
		fetchValue_query("update `package_booking` set status='99', booking_status='completed'
			where id='$reservationid'","");
		/* The trip is over; the vehicle is free again. */
		booking_release_seats($reservationid,"tour completed");
		booking_release_vehicles($reservationid,"tour completed");
		return "99";
	}

	fetchValue_query("update `package_booking` set status='3', booking_status='active'
		where id='$reservationid' and status in ('2',2,'pending','confirmed')","");
	/* Under way: the seats are not merely spoken for, somebody is in them. Only
	   the status moves - the party keeps the seat numbers it was given, because
	   renumbering people mid-tour would be its own kind of wrong. */
	booking_allocate_seats($reservationid,"occupied");
	booking_register_vehicles($reservationid,"active");
	return "3";
}

/* Staff override for a booking's stage.

   Statuses 3 (active) and 99 (completed) were only ever written by the guide
   app as it worked through the itinerary. A booking whose guide never used the
   app therefore sat at "confirmed" forever - invisible in the tourist's Active
   and Past tabs, and never eligible for a review - with no way for staff to
   correct it. This is that way.

   $stage: active | completed | reopen | cancelled
     active    - the trip has started
     completed - the trip is over; every stop is marked done so the itinerary
                 the tourist and guide see agrees with the booking stage
     reopen    - undo a premature completion, back to active
     cancelled - the trip is off; 98 is the status the app's Past tab and the
                 portal reports both read as cancelled

   Returns array(ok, message). */
function staff_set_booking_stage($reservationid,$stage,$staff_notes="")
{
	$reservationid=trim((string)$reservationid);
	$stage=strtolower(trim((string)$stage));
	if(!preg_match('/^[0-9]+$/',$reservationid)){
		return array("ok"=>false,"message"=>"Invalid booking.");
	}
	if(!in_array($stage,array("active","completed","reopen","cancelled"),true)){
		return array("ok"=>false,"message"=>"Unknown action.");
	}

	$rs=fetchValue_array("SELECT clientid,package,status FROM `package_booking` WHERE id='$reservationid'");
	if(sizeof($rs)==0){
		return array("ok"=>false,"message"=>"That booking has not been paid for yet, so it has no stage to set.");
	}
	$clientid=(string)$rs[0][0];
	$package =(string)$rs[0][1];
	$current =(string)$rs[0][2];

	if($current=="98" || strtolower($current)=="cancelled"){
		return array("ok"=>false,"message"=>$stage=="cancelled"
			? "This booking is already cancelled."
			: "A cancelled booking cannot be reactivated.");
	}

	$now=date("Y-m-d H:i:s");

	if($stage=="active"){
		if($current=="3"){ return array("ok"=>false,"message"=>"That booking is already active."); }
		fetchValue_query("update `package_booking` set status='3', booking_status='active'
			where id='$reservationid'","");
		notify_client($clientid,"booking","Your trip has started",
			"Your trip for ".$package." is now under way. Follow your itinerary in the app.",
			$reservationid,"",false);
		booking_allocate_seats($reservationid,"occupied");
		booking_register_vehicles($reservationid,"active");
		proc_log("package_booking",$reservationid,"Staff marked booking active".($staff_notes!=""?": ".$staff_notes:""),"Booking");
		return array("ok"=>true,"message"=>"Booking marked active.");
	}

	if($stage=="completed"){
		if($current=="99"){ return array("ok"=>false,"message"=>"That booking is already complete."); }

		/* Close out every stop so the itinerary the tourist and the guide see
		   matches the stage. Without this a "completed" booking still shows
		   pending stops. */
		$rs_stops=fetchValue_array("SELECT id,destination_index FROM `package_reservation_destination`
			WHERE reservationid='$reservationid'");
		foreach($rs_stops as $stop){
			$did=(int)$stop[0];
			$didx=(int)$stop[1];
			$exists=fetchValue_query("select id from `package_booking_itinerary_progress`
				where reservationid='$reservationid' and destination_id='$did'",0);
			if(trim((string)$exists)==""){
				fetchValue_query("INSERT INTO `package_booking_itinerary_progress`
					(reservationid,destination_id,destination_index,status,completed_at,notes)
					VALUES ('$reservationid','$did','$didx','done','$now','Closed by staff')","");
			}else if(fetchValue_query("select status from `package_booking_itinerary_progress`
				where reservationid='$reservationid' and destination_id='$did'",0)!="done"){
				fetchValue_query("UPDATE `package_booking_itinerary_progress`
					SET status='done', completed_at='$now'
					WHERE reservationid='$reservationid' AND destination_id='$did'","");
			}
		}

		fetchValue_query("update `package_booking` set status='99', booking_status='completed'
			where id='$reservationid'","");
		notify_client($clientid,"review","How was your trip?",
			"Your trip for ".$package." is complete. Tell us how it went - your rating helps other travellers.",
			$reservationid,"",false);
		booking_release_seats($reservationid,"tour completed");
		booking_release_vehicles($reservationid,"tour completed");
		proc_log("package_booking",$reservationid,"Staff marked booking complete".($staff_notes!=""?": ".$staff_notes:""),"Booking");
		return array("ok"=>true,"message"=>"Booking marked complete and the traveller invited to review it.");
	}

	if($stage=="cancelled"){
		/* Both tables are written because a booking can be cancelled either
		   before or after it was promoted out of package_reservation, and the
		   portal reports read whichever row still exists. Same statuses the
		   booking-request approval path writes, so a cancellation reached from
		   either route looks identical. */
		fetchValue_query("update `package_booking` set status='98', booking_status='cancelled'
			where id='$reservationid'","");
		fetchValue_query("update `package_reservation` set status='98', booking_status='cancelled'
			where id='$reservationid'","");
		notify_client($clientid,"booking","Your booking has been cancelled",
			"Your booking for ".$package." has been cancelled. Please contact us if this is unexpected.",
			$reservationid,"",true);
		booking_release_seats($reservationid,"booking cancelled");
		booking_release_vehicles($reservationid,"booking cancelled");
		proc_log("package_booking",$reservationid,"Staff cancelled the booking".($staff_notes!=""?": ".$staff_notes:""),"Booking");
		return array("ok"=>true,"message"=>"Booking cancelled and the traveller notified.");
	}

	/* reopen */
	if($current!="99"){
		return array("ok"=>false,"message"=>"Only a completed booking can be reopened.");
	}
	fetchValue_query("update `package_booking` set status='3', booking_status='active'
		where id='$reservationid'","");
	/* Reopened means back on the road, so the seats are taken again. They were
	   released when it completed, so this hands out fresh numbers - the only
	   case where a party can change seats, and the only one where that is
	   right, because the trip is starting over. */
	booking_allocate_seats($reservationid,"occupied");
	booking_register_vehicles($reservationid,"active");
	proc_log("package_booking",$reservationid,"Staff reopened a completed booking".($staff_notes!=""?": ".$staff_notes:""),"Booking");
	return array("ok"=>true,"message"=>"Booking reopened as active.");
}

/* Tell the tourist their itinerary was edited.

   In-app only, no email: an itinerary tweak is worth knowing about but not
   worth an inbox interruption, unlike an invoice or a payment.

   Two deliberate suppressions:
     - Nothing is sent while the booking is still being set up (status 0/1).
       The tourist has not seen the itinerary yet, so "your itinerary changed"
       would be meaningless.
     - Staff edit several stops in a row, and one notification per stop would
       bury everything else in the list. A second notice for the same booking
       inside an hour is dropped.  */
/* Tells a tour guide they have been put on a trip.

   Guides are `client` rows like travellers, so load_notifications already
   scopes to them - but nothing ever addressed one, which made their
   notification list permanently empty. Assignment is the moment that matters:
   it is the first a guide hears of a trip they are expected to run. */
/* A receipt has to be reachable from the app as well as the website, and the
   app has no browser session to lend it. Rather than build a second, weaker
   login for one page, the app asks the API for a short-lived signed link and
   opens it in the device browser - where the browser's own Print handles the
   saving, so there is no PDF library on either side.

   The signature covers the invoice, the client and the expiry together, so a
   link cannot be edited to point at somebody else's receipt or to outlive its
   window. */
function receipt_secret()
{
	/* Tied to the install rather than hardcoded, so a codebase copied to
	   another host cannot mint links that this one would accept. The path is
	   the only install-specific value available here - dbinfo.inc.php keeps
	   its credentials as locals inside connect_DB(), not as constants. */
	return hash('sha256','laquete-receipt|'.__DIR__);
}

function receipt_token($invoiceid,$clientid,$ttl_minutes=60)
{
	$invoiceid=(string)$invoiceid;
	$clientid=(string)$clientid;
	$expiry=time()+((int)$ttl_minutes*60);
	$sig=hash_hmac('sha256',$invoiceid.'|'.$clientid.'|'.$expiry,receipt_secret());
	return $expiry.'.'.substr($sig,0,32);
}

function receipt_token_valid($invoiceid,$clientid,$token)
{
	$parts=explode('.',(string)$token,2);
	if(sizeof($parts)!=2){ return false; }
	$expiry=(int)$parts[0];
	if($expiry<time()){ return false; }

	$expected=hash_hmac('sha256',(string)$invoiceid.'|'.(string)$clientid.'|'.$expiry,receipt_secret());
	/* Constant time: a plain === leaks how much of the signature was right. */
	return hash_equals(substr($expected,0,32),(string)$parts[1]);
}

function notify_guide_assigned($reservationid,$hostid)
{
	$reservationid=trim((string)$reservationid);
	$hostid=trim((string)$hostid);
	if(!preg_match('/^[0-9]+$/',$reservationid)){ return false; }
	if(!preg_match('/^[0-9]+$/',$hostid)){ return false; }

	$rs=fetchValue_array("SELECT package,start_date,end_date FROM `package_booking`
		WHERE id='$reservationid'");
	if(sizeof($rs)==0){
		$rs=fetchValue_array("SELECT package,start_date,end_date FROM `package_reservation`
			WHERE id='$reservationid'");
	}
	if(sizeof($rs)==0){ return false; }

	$package=(string)$rs[0][0];
	$start  =(string)$rs[0][1];
	$end    =(string)$rs[0][2];

	/* Reassignment to the same guide should not notify twice. */
	$recent=(int)fetchValue_query("select count(1) from `client_notification`
		where clientid='$hostid' and type='assignment' and reservationid='$reservationid'",0);
	if($recent>0){ return false; }

	notify_client($hostid,"assignment","You have a new trip",
		"You are the tour guide for ".$package." running ".$start." to ".$end.
		". Open the app to see the itinerary and travellers.",
		$reservationid,"",true);

	proc_log("package_booking",$reservationid,"Tour guide notified of assignment","Assignment");
	return true;
}

function notify_itinerary_changed($reservationid)
{
	$reservationid=trim((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$reservationid)){ return false; }

	/* Only bookings the tourist can already see. */
	$rs=fetchValue_array("SELECT clientid,package FROM `package_booking` WHERE id='$reservationid'");
	if(sizeof($rs)==0){ return false; }

	$clientid=(string)$rs[0][0];
	$package =(string)$rs[0][1];
	if(trim($clientid)==""){ return false; }

	$recent=(int)fetchValue_query("select count(1) from `client_notification`
		where clientid='$clientid' and type='itinerary' and reservationid='$reservationid'
		and created_at > date_sub(now(), interval 1 hour)",0);
	if($recent>0){ return false; }

	notify_client($clientid,"itinerary","Your itinerary was updated",
		"The day-by-day plan for ".$package." has changed. Open the app to see the latest version.",
		$reservationid,"",false);

	return true;
}

/* Append one settled payment to the ledger.

   The invoice row only ever holds the LAST payment (payment_ref, amount_paid,
   date_paid, method), so a deposit followed by a balance leaves no trace of
   the deposit. This records each payment separately, with the balance either
   side, which is what the app's payment history reads.

   Idempotent on (provider, payment_ref): the PayPal return_url and the M-Pesa
   status check can both be replayed by the payer's browser or a second tap,
   and a replay must not add a second row. Returns true when a row was written.

   Call this only from a path that has already VERIFIED the payment with the
   provider - never from something the client asserts. */
/* Everything ever paid against one invoice.

   The invoice row's own `amount_paid` holds only the latest payment - the
   PayPal callback says so where it writes the column - so it understates
   anything settled in instalments. A 25,000 invoice paid as a 10,000 deposit
   and then a 15,000 balance reads "already paid 15,000", which is wrong and
   alarming to the person who paid it in full.

   The ledger has one row per payment and is what a traveller should be shown.
   Invoices raised before the ledger existed have no rows in it, and for those
   the invoice column is all there is. */
function invoice_paid_total($invoiceid)
{
	$iid=string_sanitize((string)$invoiceid);
	if($iid===""){ return "0.00"; }
	$rows=(int)fetchValue_query("select count(1) from `package_invoice_payment` where invoiceid='$iid'","0");
	$sum = $rows>0
		? (float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_invoice_payment` where invoiceid='$iid'","0")
		: (float)fetchValue_query("select coalesce(amount_paid,0) from `package_booking_invoice` where id='$iid'","0");
	return number_format($sum,2,".","");
}

function record_invoice_payment_ledger($invoiceid,$provider,$method,$amount,$payment_ref,$payer_names="")
{
	$invoiceid = trim((string)$invoiceid);
	if(!preg_match('/^[0-9]+$/',$invoiceid)){ return false; }

	$provider    = string_sanitize(strtolower(trim((string)$provider)));
	$method      = string_sanitize(trim((string)$method));
	$payment_ref = string_sanitize(trim((string)$payment_ref));
	$payer_names = string_sanitize(trim((string)$payer_names));
	$amount      = (float)$amount;
	if($amount<=0 || $payment_ref==""){ return false; }

	$already=(int)fetchValue_query("select count(1) from `package_invoice_payment`
		where provider='$provider' and payment_ref='$payment_ref'",0);
	if($already>0){ return false; }

	$rs=fetchValue_array("SELECT reservationid,invoice_no,currency,amount_due
		FROM `package_booking_invoice` WHERE id='$invoiceid'");
	if(sizeof($rs)==0){ return false; }

	$reservationid = string_sanitize((string)$rs[0][0]);
	$receipt_no    = string_sanitize((string)$rs[0][1]);
	$currency      = string_sanitize((string)$rs[0][2]);
	$amount_due    = (float)$rs[0][3];

	$clientid = fetchValue_query("select clientid from `package_booking` where id='$reservationid'",0);
	if(trim((string)$clientid)==""){
		$clientid = fetchValue_query("select clientid from `package_reservation` where id='$reservationid'",0);
	}
	$clientid = string_sanitize((string)$clientid);

	/* Balance runs off what the ledger already holds, not off the invoice's
	   amount_paid, which the settlement path overwrites. */
	$paid_so_far = (float)fetchValue_query("select coalesce(sum(amount_paid),0)
		from `package_invoice_payment` where invoiceid='$invoiceid'",0);

	$balance_before = $amount_due - $paid_so_far;
	$balance_after  = $balance_before - $amount;
	if($balance_after < 0){ $balance_after = 0; }

	$before = number_format($balance_before,2,'.','');
	$after  = number_format($balance_after,2,'.','');
	$paid   = number_format($amount,2,'.','');
	$paid_at= date("Y-m-d H:i:s");

	fetchValue_query("INSERT INTO `package_invoice_payment`
		(id,invoiceid,reservationid,clientid,receipt_no,provider,method,currency,
		 amount_paid,balance_before,balance_after,status,payer_names,payment_ref,paid_at)
		VALUES (NULL,'$invoiceid','$reservationid','$clientid','$receipt_no','$provider','$method','$currency',
		 '$paid','$before','$after','settled','$payer_names','$payment_ref','$paid_at')","");

	return true;
}

/* Recompute a package's star rating from the reviews its tourists left.

   package.rating is what the app draws stars from, so it is kept as the
   rounded mean of that package's reviews. Called after every review save.
   A package with no reviews keeps an empty rating rather than a zero - the
   app renders "" as no stars, which is honest, whereas 0 would read as a
   package everybody hated.

   Only real packages are touched: amenity and custom bookings carry an
   entityid or the literal 'custom' in packageid, and there is no package row
   for those to rate. Returns the value written. */
function recalculate_package_rating($packageid)
{
	$packageid=trim((string)$packageid);
	if($packageid=="" || !preg_match('/^[0-9]+$/',$packageid)){ return ""; }

	$exists=(int)fetchValue_query("select count(1) from `package` where id='$packageid'",0);
	if($exists==0){ return ""; }

	$count=(int)fetchValue_query("select count(1) from `package_booking_review`
		where packageid='$packageid' and rating between 1 and 5",0);

	if($count==0){
		fetchValue_query("update `package` set rating='' where id='$packageid'","");
		return "";
	}

	$average=(float)fetchValue_query("select avg(rating) from `package_booking_review`
		where packageid='$packageid' and rating between 1 and 5",0);

	$rating=(string)max(1,min(5,(int)round($average)));
	fetchValue_query("update `package` set rating='$rating' where id='$packageid'","");
	return $rating;
}

/* Rate for converting $from into $to, or 0 when it is not known.

   Rates live in the settings table as fx_rate_<from>_<to>, e.g.
   fx_rate_usd_kes = 129.50 meaning one USD buys 129.50 KES. Only one direction
   of a pair needs storing - the reverse is derived here so the two can never
   drift apart. Same currency is always 1. */
function exchange_rate($from,$to)
{
	$from=strtolower(trim((string)$from));
	$to=strtolower(trim((string)$to));
	if($from=="" || $to==""){ return 0; }
	if($from==$to){ return 1; }
	if(!preg_match('/^[a-z]{3}$/',$from) || !preg_match('/^[a-z]{3}$/',$to)){ return 0; }

	$direct=(float)fetchValue_query("select value from `settings` where settings='fx_rate_".$from."_".$to."'",0);
	if($direct>0){ return $direct; }

	$inverse=(float)fetchValue_query("select value from `settings` where settings='fx_rate_".$to."_".$from."'",0);
	if($inverse>0){ return 1/$inverse; }

	return 0;
}

/* Exactly what M-Pesa will ask for, in whole shillings.

   Safaricom collects in KES only, so an invoice in any other currency is
   converted at the rate on file. This is the single place that figure is
   worked out: the payment screen shows it, the STK push charges it, and the
   confirmation reconciles against it, so the traveller is never quoted one
   number and prompted for another.

   Returns "" when no rate to KES exists for the invoice's currency - the
   caller then has an honest choice between hiding M-Pesa and explaining why,
   rather than raising a charge nobody can justify. */
function mpesa_kes_amount($amount_due,$invoice_currency)
{
	$ccy  = strtoupper(trim((string)$invoice_currency));
	$rate = $ccy=="KES" ? 1 : exchange_rate($ccy,"KES");
	if($rate<=0){ return ""; }

	$kes = (float)$amount_due * $rate;
	/* mpesa_chargeable_amount carries the rounding rule and is loaded with the
	   payment flow; the same rule applies here when only the API is loaded. */
	return (string)(function_exists("mpesa_chargeable_amount")
		? mpesa_chargeable_amount($kes)
		: (int)ceil($kes));
}

/* Remove a booking invoice that was never paid.

   Refuses anything with money against it - a settled status, an amount paid, or
   a row in the payment ledger - because deleting one of those erases the only
   record that somebody handed money over. An unpaid invoice carries no such
   history, and staff raise them by mistake often enough that leaving them on the
   books misstates what a booking is owed.

   Returns "" when the invoice is gone, or the reason it was refused. */
/* ---------------------------------------------------------------------------
   Seats on a vehicle.

   `vehicle.seating` describes the shape of a vehicle - one row per line, '0' a
   passenger seat, 'x' the space between seats, '3' the driver. It said nothing
   about who was sitting in it, so the seat plan in the app had only one state
   it could honestly draw.

   Seats are held at the two moments the office already recognises:

     confirmed  the deposit has landed and the booking is real -> booked
     active     the tour is under way                          -> occupied

   and released when a booking is cancelled or finished, because a seat on a
   trip that is over is not taken.

   Which vehicle comes from the itinerary, not from the booking header: a
   vehicle is attached to a leg in package_reservation_destination, the same
   place vehicle_booking_clashes() reads.
   --------------------------------------------------------------------------- */

/* How many passenger seats a plan describes. The driver is not one of them.
   Mirrors VehicleSeatMap.seatCount() in the app, deliberately - the two have to
   agree about what seat 7 is or the picture and the ledger drift apart. */
function vehicle_plan_seats($plan)
{
	$plan=(string)$plan;
	return substr_count($plan,"0");
}

/* The plan a vehicle publishes, or "" when it has none on file. */
function vehicle_seat_plan($regno)
{
	$r=string_sanitize(trim((string)$regno));
	if($r===""){ return ""; }
	return (string)fetchValue_query("select seating from `vehicle` where regno='$r'","0");
}

/* Every registration this booking's itinerary puts on the road.

   transport_details holds mode_identity as a single registration on one leg and
   as an array on another, so both shapes are read. Returned unique, because a
   vehicle carrying a party for three stops is still one vehicle and one set of
   seats - travellers do not change seat between stops. */
function booking_vehicles($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	if($r===""){ return array(); }

	$out=array();
	$rs=fetchValue_array("select transport_details from `package_reservation_destination`
		where reservationid='$r'");
	foreach($rs as $row){
		$td=@json_decode((string)$row[0],true);
		if(!is_array($td)){ continue; }
		foreach(array("travel","destination_transport") as $leg){
			if((string)@$td[$leg]["mode"]!=="Vehicle"){ continue; }
			$ident=@$td[$leg]["mode_identity"];
			$list=is_array($ident) ? $ident : array($ident);
			foreach($list as $one){
				$one=trim((string)$one);
				if($one!=="" && !in_array($one,$out,true)){ $out[]=$one; }
			}
		}
	}
	return $out;
}

/* How many seats this booking needs.

   The manifest is the party, so its length is the answer. A booking with no
   manifest still needs somewhere to sit, so the floor is one - allocating zero
   seats would quietly mean the vehicle looks empty while it is carrying people. */
function booking_traveller_count($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	if($r===""){ return 0; }

	$manifest=(string)fetchValue_query("select tourist_manifest from `package_booking` where id='$r'","0");
	if(trim($manifest)===""){
		$manifest=(string)fetchValue_query("select tourist_manifest from `package_reservation` where id='$r'","0");
	}
	$people=@json_decode($manifest,true);
	$n=is_array($people) ? sizeof($people) : 0;
	return $n>0 ? $n : 1;
}

/* The travel window, from whichever table currently holds the booking. */
function booking_travel_window($reservationid)
{
	$r=string_sanitize((string)$reservationid);
	$out=array("from"=>"","to"=>"");
	if($r===""){ return $out; }

	foreach(array("package_booking","package_reservation") as $tbl){
		$from=(string)fetchValue_query("select start_date from `$tbl` where id='$r'","0");
		$to  =(string)fetchValue_query("select end_date   from `$tbl` where id='$r'","0");
		if(trim($from)!=="" && trim($to)!==""){
			$out["from"]=$from; $out["to"]=$to; return $out;
		}
	}
	return $out;
}

/* Seat numbers already spoken for on this vehicle over a window.

   Overlap, not containment: a seat held for the 3rd to the 7th is unavailable
   to a booking running the 6th to the 9th. The booking being allocated is
   excluded so re-running the allocation does not treat its own seats as taken. */
function vehicle_seats_taken($regno,$from,$to,$except_reservation="")
{
	$r=string_sanitize(trim((string)$regno));
	$f=string_sanitize((string)$from);
	$t=string_sanitize((string)$to);
	if($r===""||$f===""||$t===""){ return array(); }

	$skip = trim((string)$except_reservation)!==""
		? " and reservationid<>'".string_sanitize((string)$except_reservation)."' "
		: "";

	$out=array();
	$rs=fetchValue_array("select seat_no from `vehicle_seat_allocation`
		where regno='$r' $skip
		  and travel_from<>'' and travel_to<>''
		  and travel_from<='$t' and travel_to>='$f'");
	foreach($rs as $row){ $out[]=(int)$row[0]; }
	return $out;
}

/* Give this booking its seats on every vehicle its itinerary uses.

   $status is 'booked' or 'occupied'. Called again with a different status, it
   moves the seats it already holds rather than taking more - which is what
   makes confirm-then-activate work without the party doubling in size.

   Seats are handed out in the order the plan reads, lowest free number first,
   which is how a conductor fills a vehicle and means the numbers on screen
   match the numbers people are told.

   Returns the number of seats now held. */
function booking_allocate_seats($reservationid,$status="booked")
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return 0; }
	if(!in_array($status,array("booked","occupied"),true)){ return 0; }
	if(!seat_allocation_ready()){ return 0; }

	$window=booking_travel_window($r);
	if($window["from"]===""||$window["to"]===""){ return 0; }
	$from=string_sanitize($window["from"]);
	$to  =string_sanitize($window["to"]);

	$needed=booking_traveller_count($r);
	$held=0;

	foreach(booking_vehicles($r) as $regno){
		$capacity=vehicle_plan_seats(vehicle_seat_plan($regno));
		if($capacity<=0){
			/* No plan on file means no seat numbers to hand out. Not an error -
			   most vehicles have none - so the booking simply holds no seats on
			   that vehicle and the app draws nothing for it. */
			continue;
		}

		$reg=string_sanitize(trim((string)$regno));

		/* Seats this booking already holds keep their numbers; only their
		   status moves. Re-seating a party that is already on board would
		   renumber people mid-tour. */
		fetchValue_query("update `vehicle_seat_allocation` set status='".string_sanitize($status)."'
			where regno='$reg' and reservationid='$r'","");
		$already=(int)fetchValue_query("select count(1) from `vehicle_seat_allocation`
			where regno='$reg' and reservationid='$r'","0");
		$held+=$already;
		if($already>=$needed){ continue; }

		$taken=vehicle_seats_taken($regno,$window["from"],$window["to"],$r);
		$mine=array();
		foreach(fetchValue_array("select seat_no from `vehicle_seat_allocation`
			where regno='$reg' and reservationid='$r'") as $row){ $mine[]=(int)$row[0]; }

		$dated=date("Y-m-d H:i:s");
		for($seat=1; $seat<=$capacity && $already<$needed; $seat++){
			if(in_array($seat,$taken,true) || in_array($seat,$mine,true)){ continue; }
			fetchValue_query("insert into `vehicle_seat_allocation`
				(regno,reservationid,seat_no,status,travel_from,travel_to,dated)
				values ('$reg','$r','$seat','".string_sanitize($status)."','$from','$to','$dated')","");
			$already++; $held++;
		}

		if($already<$needed){
			/* Said plainly rather than swallowed: the party is larger than the
			   free seats on that vehicle, and somebody has to know. */
			proc_log("vehicle_seat_allocation",$r,
				"Only ".$already." of ".$needed." seats could be held on ".$regno
				." for ".$window["from"]." to ".$window["to"],"Booking");
		}
	}

	if($held>0){
		proc_log("vehicle_seat_allocation",$r,
			ucfirst($status)." ".$held." seat(s) for this booking","Booking");
	}
	return $held;
}

/* Let the seats go. A cancelled or finished trip is not occupying anything. */
function booking_release_seats($reservationid,$why="")
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return 0; }
	if(!seat_allocation_ready()){ return 0; }

	$n=(int)fetchValue_query("select count(1) from `vehicle_seat_allocation`
		where reservationid='$r'","0");
	if($n==0){ return 0; }

	fetchValue_query("delete from `vehicle_seat_allocation` where reservationid='$r'","");
	proc_log("vehicle_seat_allocation",$r,
		"Released ".$n." seat(s)".($why!==""?" - ".$why:""),"Booking");
	return $n;
}

/* What each seat on this vehicle is doing, for the app to draw.

   Only holds that have not yet ended, so a plan does not stay red because of a
   trip that finished last year. Occupied wins over booked where a vehicle is
   somehow both - being on the road now is the more urgent fact. */
function vehicle_seat_status($regno)
{
	$out=array();
	$r=string_sanitize(trim((string)$regno));
	if($r===""||!seat_allocation_ready()){ return $out; }

	$today=date("Y-m-d");
	$rs=fetchValue_array("select seat_no,status from `vehicle_seat_allocation`
		where regno='$r' and (travel_to='' or travel_to>='$today')");
	foreach($rs as $row){
		$seat=(string)(int)$row[0];
		$state=(string)$row[1];
		if(isset($out[$seat]) && $out[$seat]==="occupied"){ continue; }
		$out[$seat]=$state;
	}
	return $out;
}

/* Whether migration 022 has run.

   Everything above is guarded by this. A portal that fatals on a missing table
   is worse than one that cannot hold seats yet, and the booking flow must not
   break because a migration is outstanding. Cached per request. */
function seat_allocation_ready()
{
	static $ready=null;
	if($ready===null){
		$ready=(int)fetchValue_query("select count(1) from information_schema.tables
			where table_schema=database() and table_name='vehicle_seat_allocation'","0")>0;
	}
	return $ready;
}

/* Sanitise a field that may arrive as one value or as several.

   A <select multiple> posts an array, and string_sanitize() takes a string:
   under PHP 8 handing it an array is a fatal TypeError, not a warning. The
   itinerary's transport form does exactly that - its registration field is a
   multi-select for every travel mode except Plane - so assigning a vehicle to a
   leg brought the page down.

   Arrays keep their shape rather than being flattened to a string, because
   mode_identity is read as one registration or a list of them in half a dozen
   places, and both forms are already stored in production. Empty values are
   dropped: a multi-select with nothing chosen should mean no vehicle, not a
   list containing one blank. */
/* Per-package Kenyan transport terminals. Kept outside the legacy `package`
   table because that table is still read by positional indexes in many pages. */
function package_transport_defaults_ready()
{
	static $ready=null;
	if($ready!==null){ return $ready; }
	$ready=(int)fetchValue_query("select count(1) from information_schema.tables where table_schema=database() and table_name='package_transport_defaults'",'0')>0;
	return $ready;
}

function package_transport_defaults($packageid)
{
	$out=array(
		'arrival_airport'=>array('id'=>'','name'=>''),
		'departure_airport'=>array('id'=>'','name'=>''),
		'arrival_sgr_station'=>array('id'=>'','name'=>''),
		'departure_sgr_station'=>array('id'=>'','name'=>''));
	if(!package_transport_defaults_ready()){ return $out; }
	$pid=(int)$packageid;
	$rows=fetchValue_array("select d.arrival_airport_id,coalesce(ai.name,''),d.departure_airport_id,coalesce(di.name,''),d.arrival_sgr_station_id,coalesce(asi.name,''),d.departure_sgr_station_id,coalesce(dsi.name,'') from package_transport_defaults d left join transit_point ai on ai.id=d.arrival_airport_id and ai.type='Airport' left join transit_point di on di.id=d.departure_airport_id and di.type='Airport' left join transit_point asi on asi.id=d.arrival_sgr_station_id and asi.type='SGR Station' left join transit_point dsi on dsi.id=d.departure_sgr_station_id and dsi.type='SGR Station' where d.packageid='$pid' limit 1");
	if(sizeof($rows)===0){ return $out; }
	$row=$rows[0];
	$out['arrival_airport']=array('id'=>(string)@$row[0],'name'=>(string)@$row[1]);
	$out['departure_airport']=array('id'=>(string)@$row[2],'name'=>(string)@$row[3]);
	$out['arrival_sgr_station']=array('id'=>(string)@$row[4],'name'=>(string)@$row[5]);
	$out['departure_sgr_station']=array('id'=>(string)@$row[6],'name'=>(string)@$row[7]);
	return $out;
}

function package_transport_terminal_options($type)
{
	$type=$type==='SGR Station' ? 'SGR Station' : 'Airport';
	return fetchValue_array("select id,name from transit_point where type='".string_sanitize($type)."' order by name asc");
}

function package_transport_defaults_save($packageid,$values)
{
	if(!package_transport_defaults_ready()){ return false; }
	$pid=(int)$packageid;
	$fields=array('arrival_airport_id'=>'Airport','departure_airport_id'=>'Airport','arrival_sgr_station_id'=>'SGR Station','departure_sgr_station_id'=>'SGR Station');
	$clean=array();
	foreach($fields as $field=>$type){
		$id=(int)@$values[$field];
		if($id>0 && (int)fetchValue_query("select count(1) from transit_point where id='$id' and type='".string_sanitize($type)."'",'0')!==1){ $id=0; }
		$clean[$field]=$id>0 ? (string)$id : 'NULL';
	}
	fetchValue_query("insert into package_transport_defaults (packageid,arrival_airport_id,departure_airport_id,arrival_sgr_station_id,departure_sgr_station_id) values ('$pid',".$clean['arrival_airport_id'].",".$clean['departure_airport_id'].",".$clean['arrival_sgr_station_id'].",".$clean['departure_sgr_station_id'].") on duplicate key update arrival_airport_id=values(arrival_airport_id),departure_airport_id=values(departure_airport_id),arrival_sgr_station_id=values(arrival_sgr_station_id),departure_sgr_station_id=values(departure_sgr_station_id)",'');
	return true;
}
/* Shared public flight reference data. Operators can replace the JSON in
   settings.local_airports or settings.airlines without changing booking code. */
function flight_reference_options($key)
{
	$defaults=array(
		'local_airports'=>array('Jomo Kenyatta International Airport (NBO)','Wilson Airport (WIL)','Moi International Airport (MBA)','Kisumu International Airport (KIS)','Eldoret International Airport (EDL)','Malindi Airport (MYD)','Ukunda Airport (UKA)'),
		'airlines'=>array('Kenya Airways (KQ)','Jambojet (JM)','Safarilink Aviation','Air Kenya','Ethiopian Airlines (ET)','Qatar Airways (QR)','Emirates (EK)','KLM (KL)','Turkish Airlines (TK)')
	);
	if(!isset($defaults[$key])){ return array(); }
	$raw=(string)fetchValue_query("select value from settings where settings='".string_sanitize($key)."'",'0');
	$list=json_decode($raw,true);
	if(!is_array($list) || sizeof($list)===0){ $list=$defaults[$key]; }
	$out=array(); foreach($list as $value){ if(is_array($value)){ $value=@$value['name']; } $value=trim((string)$value); if($value!=='' && !in_array($value,$out,true)){ $out[]=$value; } }
	sort($out,SORT_NATURAL|SORT_FLAG_CASE); return $out;
}

function string_sanitize_any($value)
{
	if(!is_array($value)){ return string_sanitize((string)$value); }

	$out=array();
	foreach($value as $one){
		/* Nothing here posts nested arrays, and quietly accepting one would be
		   accepting something nobody wrote a form for. */
		if(is_array($one)){ continue; }
		$one=trim((string)$one);
		if($one===""){ continue; }
		$out[]=string_sanitize($one);
	}
	return $out;
}

/* Recursively string_sanitize() every string leaf of an array (any depth,
   keys included), leaving other scalar types (numbers, bools, null) alone.
   For POST data such as a decoded traveller/manifest JSON blob that gets
   re-encoded and embedded in SQL - unlike string_sanitize_any(), this keeps
   nested associative arrays instead of dropping them. */
function string_sanitize_deep($value)
{
	if(is_array($value)){
		$out=array();
		foreach($value as $k=>$v){
			$k=is_string($k)?string_sanitize($k):$k;
			$out[$k]=string_sanitize_deep($v);
		}
		return $out;
	}
	if(is_string($value)){ return string_sanitize($value); }
	return $value;
}

/* ---------------------------------------------------------------------------
   Age groups, and the ages that put somebody in one.

   The system has always had a list of group names in settings.age_grouping -
   "Infant", "Below 5 Yrs", "Adult" - offered as a dropdown on every manifest
   and priced against on every rate card. Which group a traveller belonged to
   was somebody's opinion, typed next to their age: the same eleven-year-old
   could be entered as a child on one booking and an adult on the next, and the
   price followed the typing rather than the child.

   The ages that define each group live in settings.age_group_bands. The names
   list is left exactly as it was, because twenty-eight places read it and
   iterate it as strings - changing its shape would have broken all of them for
   no gain. The settings screen writes both keys together, so there is one
   editor and no chance of the two drifting apart.
   --------------------------------------------------------------------------- */

/* The bands, oldest-last, each as name/from/to.

   Defaults reproduce the names the system already uses, so a database with
   nothing saved behaves as it always did and pricing keyed on those names keeps
   matching. */
function age_group_bands()
{
	$raw = (string)fetchValue_query("select value from `settings` where settings='age_group_bands'","0");
	$bands = $raw!=="" ? @json_decode($raw,true) : null;

	if(!is_array($bands) || sizeof($bands)==0){
		$names = age_group_names();
		/* No ranges saved yet. Rather than invent bands for names we do not
		   recognise, only the three the system shipped with get a range; the
		   rest are listed with none, which the settings screen shows as
		   something to fill in. */
		$known = array("infant"=>array(0,2), "below 5 yrs"=>array(3,4), "adult"=>array(5,120));
		$bands = array();
		foreach($names as $n){
			$k = strtolower(trim((string)$n));
			$bands[] = array(
				"name" => (string)$n,
				"from" => isset($known[$k]) ? $known[$k][0] : -1,
				"to"   => isset($known[$k]) ? $known[$k][1] : -1,
			);
		}
	}

	$out=array();
	foreach($bands as $b){
		if(!is_array($b)){ continue; }
		$name=trim((string)@$b["name"]);
		if($name===""){ continue; }
		$from=(string)@$b["from"]; $to=(string)@$b["to"];
		$out[]=array(
			"name"=>$name,
			"from"=>($from==="" ? -1 : (int)$from),
			"to"  =>($to==="" ? -1 : (int)$to),
		);
	}

	/* Ordered by the age they start at, so a list of bands reads like a life.
	   Bands with no range yet sort last, where they are noticed. */
	usort($out, function($a,$b){
		if($a["from"]<0 && $b["from"]<0){ return 0; }
		if($a["from"]<0){ return 1; }
		if($b["from"]<0){ return -1; }
		return $a["from"] - $b["from"];
	});
	return $out;
}

/* Just the names - what the rate cards and the older manifest screens read. */
function age_group_names()
{
	$raw = (string)fetchValue_query("select value from `settings` where settings='age_grouping'","0");
	$names = $raw!=="" ? @json_decode($raw,true) : null;
	if(!is_array($names) || sizeof($names)==0){
		return array("Infant","Below 5 Yrs","Adult");
	}
	$out=array();
	foreach($names as $n){
		if(is_array($n)){ $n=@$n["name"]; }
		$n=trim((string)$n);
		if($n!==""){ $out[]=$n; }
	}
	return sizeof($out)>0 ? $out : array("Infant","Below 5 Yrs","Adult");
}

/* Which group an age falls in, or "" when the age is not a number.

   An age nobody has given is not an error - a manifest is often filled in
   before passports are to hand - so it simply has no group yet rather than
   being forced into the first one. */
function age_group_for($age)
{
	$a=trim((string)$age);
	if($a===""||!preg_match('/^[0-9]{1,3}$/',$a)){ return ""; }
	$a=(int)$a;

	foreach(age_group_bands() as $b){
		if($b["from"]<0 || $b["to"]<0){ continue; }
		if($a>=$b["from"] && $a<=$b["to"]){ return $b["name"]; }
	}

	/* Older than every band. The oldest band is the honest answer - a ninety
	   year old is not ungrouped just because somebody wrote 120 as the top of
	   the adult range. */
	$oldest=""; $highest=-1;
	foreach(age_group_bands() as $b){
		if($b["to"]>$highest){ $highest=$b["to"]; $oldest=$b["name"]; }
	}
	return ($highest>=0 && $a>$highest) ? $oldest : "";
}

/* Save the bands, and the names beside them.

   Both keys are written together and only here, so the list the rate cards read
   can never disagree with the ranges the manifests use. Returns "" on success
   or the reason it was refused. */
/* The group a traveller belongs to, for any form that collects a manifest.

   The age decides, and only where there is no age does the posted value stand -
   a manifest is often filled in before passports are to hand, and an existing
   group should not be wiped just because nobody has written the age yet.

   The portal's manifest and all three of the tourist web's booking forms call
   this, so a traveller cannot be a child on one and an adult on another. */
function manifest_age_group($age,$posted="")
{
	$derived=age_group_for($age);
	return $derived!=="" ? $derived : trim((string)$posted);
}

function age_group_save($bands)
{
	if(!is_array($bands)){ return "Nothing to save"; }

	$clean=array(); $names=array();
	foreach($bands as $b){
		if(!is_array($b)){ continue; }
		$name=trim((string)@$b["name"]);
		if($name===""){ continue; }
		$from=trim((string)@$b["from"]);
		$to  =trim((string)@$b["to"]);
		if($from!=="" && !preg_match('/^[0-9]{1,3}$/',$from)){ return "Ages must be whole numbers"; }
		if($to!=="" && !preg_match('/^[0-9]{1,3}$/',$to)){ return "Ages must be whole numbers"; }
		if($from!=="" && $to!=="" && (int)$from > (int)$to){
			return "\"".$name."\" starts at an age above the one it ends at";
		}
		if(in_array(strtolower($name),array_map('strtolower',$names),true)){
			return "\"".$name."\" is listed twice";
		}
		$clean[]=array("name"=>$name,"from"=>($from===""?-1:(int)$from),"to"=>($to===""?-1:(int)$to));
		$names[]=$name;
	}
	if(sizeof($clean)==0){ return "Keep at least one age group"; }

	/* Overlapping bands would make the group an age falls into depend on the
	   order they happen to be stored in, which is not a thing anybody should
	   have to know. */
	$ranged=array();
	foreach($clean as $c){ if($c["from"]>=0 && $c["to"]>=0){ $ranged[]=$c; } }
	usort($ranged, function($a,$b){ return $a["from"] - $b["from"]; });
	for($i=1;$i<sizeof($ranged);$i++){
		if($ranged[$i]["from"] <= $ranged[$i-1]["to"]){
			return "\"".$ranged[$i]["name"]."\" overlaps \"".$ranged[$i-1]["name"]."\"";
		}
	}

	$bands_json=string_sanitize(json_encode($clean));
	$names_json=string_sanitize(json_encode($names));
	foreach(array("age_group_bands"=>$bands_json,"age_grouping"=>$names_json) as $key=>$json){
		$have=(int)fetchValue_query("select count(1) from `settings` where settings='$key'","0");
		if($have>0){
			fetchValue_query("update `settings` set value='$json' where settings='$key'","");
		}else{
			fetchValue_query("insert into `settings` (settings,value) values ('$key','$json')","");
		}
	}

	proc_log("settings",0,"Age groups saved: ".implode(", ",$names),"Settings");
	return "";
}

/* ---------------------------------------------------------------------------
   Building a custom itinerary that has times in it.

   A custom booking arrived as a list of stops with a day number and nothing
   else: every time column was written empty, and destination_index was set to
   the day rather than the stop's place within it. So the itinerary had no
   schedule and no order inside a day - two stops on day 2 were simply both
   "day 2", and the office had to invent the whole timetable by hand.

   This turns that list into a day-by-day schedule. Where the traveller gave a
   time it is honoured; where they did not, the stop follows the one before it
   using the house timings below. Getting to a place and being picked up or
   dropped off become stops of their own, because they take time, they need a
   vehicle, and they cost money - none of which can be attached to a step that
   exists only as a gap between two other steps.
   --------------------------------------------------------------------------- */

/* The house day, in one place so it can be argued with in one place.

   Minutes past midnight, and durations in minutes. */
/* A site's or hotel's own classification - "Game park", "Beach", "4 Star".

   The schedule reads it to tell a park from a beach, because the two are
   visited at very different hours. Empty for anything else, which the caller
   treats as "an ordinary stop". */
function amenity_entity_subtype($kind,$entityid)
{
	$id=string_sanitize((string)$entityid);
	if($id===""){ return ""; }
	if(strtolower((string)$kind)==="site"){
		return (string)fetchValue_query("select site_type from `site` where id='$id'","0");
	}
	if(strtolower((string)$kind)==="hotel"){
		return (string)fetchValue_query("select hotel_type from `hotel` where id='$id'","0");
	}
	return "";
}

/* The operator's own numbers, from `settings.itinerary_durations`.

   Seeded defaults stand until somebody saves a set, and a saved set is merged
   over them rather than replacing them, so a half-filled row cannot leave the
   scheduler without a day start. The app reads this same row, so the two
   cannot disagree about how long a game drive takes. */
function itinerary_duration_defaults()
{
	return array(
		"day_start"     => "08:00",
		"site_day_end"  => "18:00",   /* the recommended end of site activity  */
		"hard_day_end"  => "23:00",   /* nothing may be scheduled past this    */
		"full_day"      => 600,       /* one site alone: 08:00-18:00           */
		"gap"           => 30,
		"travel"        => 120,
		"transfer"      => 45,
		"check_in"      => "14:00",
		"check_out"     => "10:00",
		/* Roads are longer than the line between two points, and a safari
		   vehicle on murram is slower than a car on tarmac. Both are the
		   operator's to tune. */
		"road_factor"   => 1.35,
		"road_speed_kph"=> 60,
		"travel_min"    => 30,     /* nothing counts as less than this  */
		"travel_round"  => 15,     /* rounded, because it is an estimate */
		"categories"    => array(
			"game park"          => 300,
			"beach"              => 240,
			"nature walk"        => 120,
			"historical site"    => 120,
			"museum"             => 120,
			"tourist attraction" => 120,
			"restaurant"         => 90,
			"tour"               => 180,
			"other"              => 180,
		),
	);
}

function itinerary_duration_rules()
{
	static $cached=null;
	if($cached!==null){ return $cached; }

	$rules=itinerary_duration_defaults();
	$raw=(string)fetchValue_query("select value from `settings` where settings='itinerary_durations'","0");
	if($raw!==""){
		$saved=json_decode($raw,true);
		if(is_array($saved)){
			foreach($saved as $key=>$value){
				if($key==="categories"){
					if(is_array($value)){
						foreach($value as $name=>$minutes){
							$minutes=(int)$minutes;
							if($minutes>0){ $rules["categories"][strtolower(trim((string)$name))]=$minutes; }
						}
					}
					continue;
				}
				if(isset($rules[$key]) && $value!==""){ $rules[$key]=$value; }
			}
		}
	}
	$cached=$rules;
	return $cached;
}

/* Anything the traveller sleeps in. The star rating in `hotel.hotel_type` is a
   grade, not a category, so it is the entity kind that decides this - a lodge
   and a resort are hotels to this system. */
function itinerary_is_accommodation($entity_type)
{
	$k=strtolower(trim((string)$entity_type));
	return $k==="hotel"||$k==="lodge"||$k==="resort";
}

/* An airport or an SGR station: a place reached by vehicle like any other
   stop, but left by air or rail rather than by road. Two of these back to
   back are not a drivable leg - see itinerary_sync_travel_step()'s "Flight
   from"/"Train from" wording and itinerary_transit_verb() below. */
function itinerary_is_transit_point($entity_type)
{
	$k=strtolower(trim((string)$entity_type));
	return in_array($k,array('airport','sgr station','sgr_station'),true);
}

/* "Flight" or "Train", decided by the place being arrived at - nobody flies
   into a railway station. */
function itinerary_transit_verb($destination_type)
{
	return trim((string)$destination_type)==="Airport" ? "Flight" : "Train";
}

/* Names used in itinerary editors and published itineraries. Terminal master-data
   types stay unchanged so configured routes and historical records remain valid. */
function itinerary_destination_type_label($type)
{
	$type=trim((string)$type);
	if($type==='Airport'){ return 'Air transport'; }
	if($type==='SGR Station'){ return 'SGR transport'; }
	return $type;
}
function itinerary_transit_handover_label($type,$terminal,$arriving=false)
{
	$terminal=trim((string)$terminal); $verb=$type==='Airport' ? 'Air transport' : 'SGR transport';
	return ($arriving ? 'Pick-up from ' : 'Drop-off at ').$terminal.($terminal!=='' ? ' Ã‚Â· '.$verb : '');
}

/* Which duration rule a stop falls under.

   Only three site types exist in the data - Game park, Beach, Nature walk,
   with Historical site offered at entry - so the aliases are what let a
   National Park or a Game Reserve resolve sensibly if that data ever arrives,
   without standing up a second category system nobody maintains. */
function itinerary_category($entity_type,$sub_type,$name="")
{
	if(itinerary_is_accommodation($entity_type)){ return "accommodation"; }

	$hay=strtolower(trim((string)$sub_type));
	if($hay===""){ $hay=strtolower(trim((string)$name)); }

	$aliases=array(
		"national park"=>"game park", "game reserve"=>"game park",
		"conservancy"=>"game park", "game park"=>"game park", "park"=>"game park",
		"beach"=>"beach", "nature walk"=>"nature walk", "walk"=>"nature walk",
		"historical site"=>"historical site", "history"=>"historical site",
		"museum"=>"museum", "restaurant"=>"restaurant",
		"tourist attraction"=>"tourist attraction", "attraction"=>"tourist attraction",
		"tour"=>"tour", "experience"=>"tour",
	);
	foreach($aliases as $needle=>$category){
		if(strpos($hay,$needle)!==false){ return $category; }
	}
	return "other";
}

/* How long the system thinks a stop takes, before the traveller has a view.

   `$only_site` is the one-destination case the brief calls a full-day visit:
   somebody who picks a single park for the day means the day, not three hours
   of it. */
function itinerary_suggested_duration($entity_type,$sub_type,$name="",$only_site=false)
{
	$rules=itinerary_duration_rules();
	if(itinerary_is_accommodation($entity_type)){ return 0; }
	if($only_site){ return (int)$rules["full_day"]; }

	$category=itinerary_category($entity_type,$sub_type,$name);
	$minutes=(int)@$rules["categories"][$category];
	if($minutes<=0){ $minutes=(int)@$rules["categories"]["other"]; }
	return $minutes>0 ? $minutes : 180;
}

function itinerary_timings()
{
	$rules=itinerary_duration_rules();
	$start=itinerary_time_minutes($rules["day_start"]);
	$site_end=itinerary_time_minutes($rules["site_day_end"]);
	$hard_end=itinerary_time_minutes($rules["hard_day_end"]);
	$check_in=itinerary_time_minutes($rules["check_in"]);
	$check_out=itinerary_time_minutes($rules["check_out"]);
	return array(
		"day_start"        => $start>=0 ? $start : 8*60,
		"gap"              => (int)$rules["gap"],
		"travel"           => (int)$rules["travel"],
		"site_visit"       => (int)@$rules["categories"]["other"],
		"game_drive"       => (int)@$rules["categories"]["game park"],

		"hotel_checkin"    => $check_in>=0 ? $check_in : 14*60,
		"hotel_checkout"   => $check_out>=0 ? $check_out : 10*60,
		"hotel_stay"       => 120,
		"transfer"         => (int)$rules["transfer"],
		"site_day_end"     => $site_end>=0 ? $site_end : 18*60,
		"day_end"          => $hard_end>=0 ? $hard_end : 23*60,
		/* The shortest visit worth making, and the earliest a day's first drive
		   leaves - the same numbers the app's planner uses. */
		"min_visit"        => 90,
		"earliest_departure" => 5*60,
	);
}


/* "HH:MM" from minutes, and back. Anything unreadable comes back as -1 so a
   caller can tell "not given" from "midnight". */
function itinerary_time_str($minutes)
{
	$m=(int)$minutes;
	if($m<0){ return ""; }
	$m=$m % (24*60);
	return str_pad((string)floor($m/60),2,"0",STR_PAD_LEFT).":".str_pad((string)($m%60),2,"0",STR_PAD_LEFT);
}

function itinerary_time_minutes($text)
{
	$t=trim((string)$text);
	if($t===""){ return -1; }
	if(!preg_match('/^([0-9]{1,2}):([0-9]{2})/',$t,$m)){ return -1; }
	$h=(int)$m[1]; $mi=(int)$m[2];
	if($h<0||$h>23||$mi<0||$mi>59){ return -1; }
	return $h*60+$mi;
}

/* Whether a stop is a park, which is the only distinction the timings make:
   a park is visited on a game drive, early or late, and a beach or a nature
   walk is visited in the middle of the day like anything else. */
/* Kilometres between two "lat,lng" strings, or -1 if either is unusable. */
function itinerary_distance_km($from,$to)
{
	$a=explode(",",trim((string)$from));
	$b=explode(",",trim((string)$to));
	if(sizeof($a)!=2||sizeof($b)!=2){ return -1; }
	foreach(array($a[0],$a[1],$b[0],$b[1]) as $n){
		if(!is_numeric(trim($n))){ return -1; }
	}
	$lat1=deg2rad((float)$a[0]); $lng1=deg2rad((float)$a[1]);
	$lat2=deg2rad((float)$b[0]); $lng2=deg2rad((float)$b[1]);
	$dlat=$lat2-$lat1; $dlng=$lng2-$lng1;
	$h=sin($dlat/2)*sin($dlat/2)+cos($lat1)*cos($lat2)*sin($dlng/2)*sin($dlng/2);
	return 6371.0*2*atan2(sqrt($h),sqrt(1-$h));
}

/* How long that drive is likely to take.

   Returns 0 when the coordinates will not support an answer, and the caller
   falls back to the flat allowance rather than guessing from nothing. */
function itinerary_travel_minutes($from,$to)
{
	$rules=itinerary_duration_rules();
	$km=itinerary_distance_km($from,$to);
	if($km<0){ return 0; }

	$speed=(float)@$rules["road_speed_kph"];
	if($speed<=0){ $speed=60; }
	$factor=(float)@$rules["road_factor"];
	if($factor<1){ $factor=1.35; }

	$minutes=($km*$factor/$speed)*60;

	$round=(int)@$rules["travel_round"]; if($round<1){ $round=15; }
	$minutes=(int)(ceil($minutes/$round)*$round);

	$min=(int)@$rules["travel_min"]; if($min<1){ $min=30; }
	if($minutes<$min){ $minutes=$min; }
	/* Nobody is driven for more than a long day; beyond that it is a flight or
	   an overnight stop, and the office plans it by hand. */
	if($minutes>10*60){ $minutes=10*60; }
	return $minutes;
}

function itinerary_is_park($entity_type,$sub_type,$name="")
{
	/* One definition of what a place is, shared with the duration rules.

	   This used to search the name as well as the type, while the category -
	   which decides how long the visit runs - reads the operator's site_type
	   and only falls back to the name when there is no type at all. A site
	   called "Amboseli game park" but typed Beach was therefore given a beach's
	   four hours and a game drive's four-o'clock start: two answers to the same
	   question. The type the operator chose wins. */
	return itinerary_category($entity_type,$sub_type,$name)==="game park";
}

/* Does this leg need us to move the party ourselves?

   "Personal means" and an empty mode both mean the traveller is making their
   own way, and inventing a transfer for them would put a vehicle and a charge
   against a journey nobody asked us to make. */
function itinerary_needs_travel($mode)
{
	$m=strtolower(trim((string)$mode));
	if($m===""||$m==="none"||$m==="--none--"){ return false; }
	if($m==="personal means"||$m==="own arrangement"||$m==="self drive"){ return false; }
	return true;
}

/* A booking's row, wherever it currently lives.

   It sits in `package_reservation` while it is being confirmed and invoiced,
   and moves to `package_booking` the first time an invoice for it is paid.
   Migration 004 made both tables structurally identical, so the fallback is a
   second read rather than a special case.

   Every screen that manages a trip needs this. Reading only the first table is
   why a paid booking's confirm screens rendered empty. */
/* One field of a booking, from whichever table holds it.

   The long way round - booking_source_table() then a read - written out at
   every call site was how screens ended up reading the wrong table. */
/* The table name, ready to interpolate, never empty. */
function booking_table_for($id)
{
	$t=booking_source_table($id);
	return $t!=="" ? $t : "package_reservation";
}

function booking_field($id,$column)
{
	$table=booking_source_table($id);
	if($table===""){ return ""; }
	$rid=string_sanitize((string)$id);
	$col=preg_replace('/[^a-z_]/','',strtolower((string)$column));
	if($col===""){ return ""; }
	return (string)fetchValue_query("select `$col` from `$table` where id='$rid'","0");
}

function reservation_or_booking($id)
{
	$rid=string_sanitize((string)$id);
	if($rid===""){ return array(); }
	$rows=fetchValue_array("select * from `package_reservation` where id='$rid'");
	if(sizeof($rows)==0){
		$rows=fetchValue_array("select * from `package_booking` where id='$rid'");
	}
	return sizeof($rows)>0 ? $rows[0] : array();
}

/* The terminal route is a journey in its own right. At the beginning or end
   of a booking, the road vehicle takes the party only between the handover
   point and that route's terminal; it must not also be recorded on the SGR or
   air route. */
function reservation_terminal_handover_route($reservationid,$handover_id,$kind)
{
	$rid=string_sanitize((string)$reservationid); $hid=(int)$handover_id;
	if($rid==='' || $hid<=0 || !in_array($kind,array('pickup','dropoff'),true)){ return array(); }
	$anchor=fetchValue_array("select day,destination_index,destination from package_reservation_destination where reservationid='$rid' and id='$hid' limit 1");
	if(sizeof($anchor)===0){ return array(); }
	if($kind==='pickup'){
		$row=fetchValue_array("select id,booking_details from package_reservation_destination where reservationid='$rid'
			and (day+0>".(int)$anchor[0][0]." or (day+0=".(int)$anchor[0][0]." and destination_index+0>".(float)$anchor[0][1]."))
			and (booking_details is null or booking_details not like '%\"auto_kind\"%') order by day+0 asc,destination_index+0 asc,id+0 asc limit 1");
	}else{
		$row=fetchValue_array("select id,booking_details from package_reservation_destination where reservationid='$rid'
			and (day+0<".(int)$anchor[0][0]." or (day+0=".(int)$anchor[0][0]." and destination_index+0<".(float)$anchor[0][1]."))
			and (booking_details is null or booking_details not like '%\"auto_kind\"%') order by day+0 desc,destination_index+0 desc,id+0 desc limit 1");
	}
	if(sizeof($row)===0){ return array(); }
	$route=itinerary_route_metadata($row[0][1]);
	if(!$route){ return array(); }
	$terminal=trim((string)($kind==='pickup' ? @$route['transit_route_origin'] : @$route['transit_route_destination']));
	$point=trim((string)$anchor[0][2]);
	if($terminal==='' || $point===''){ return array(); }
	return array('route_id'=>(int)$row[0][0],'from'=>$kind==='pickup' ? $point : $terminal,'to'=>$kind==='pickup' ? $terminal : $point,'route'=>$route);
}
function reservation_terminal_pickup_route($reservationid,$route_id)
{
	$rid=string_sanitize((string)$reservationid); $route_id=(int)$route_id;
	if($rid==='' || $route_id<=0){ return array(); }
	$pickups=fetchValue_array("select id from package_reservation_destination where reservationid='$rid' and booking_details like '%\"auto_kind\":\"pickup\"%'");
	foreach($pickups as $pickup){
		$handover=reservation_terminal_handover_route($rid,(int)$pickup[0],'pickup');
		if((int)@$handover['route_id']===$route_id){ return $handover; }
	}
	return array();
}
function reservation_normalise_terminal_handover_transport($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===''){ return; }
	foreach(fetchValue_array("select id,transport_details from package_reservation_destination where reservationid='$rid' and booking_details like '%\"auto_kind\":\"pickup\"%'") as $pickup){
		$handover=reservation_terminal_handover_route($rid,(int)$pickup[0],'pickup');
		$route_id=(int)@$handover['route_id']; if($route_id<=0){ continue; }
		$route_rows=fetchValue_array("select travel_mode,transport_details from package_reservation_destination where reservationid='$rid' and id='$route_id' limit 1");
		if(sizeof($route_rows)===0){ continue; }
		$route_td=json_decode((string)$route_rows[0][1],true); if(!is_array($route_td)){ continue; }
		$route_leg=@$route_td['travel'];
		if(!is_array($route_leg) || !in_array((string)@$route_leg['mode'],array('Vehicle','Tour vehicle'),true)){ continue; }
		$route_ids=@$route_leg['mode_identity']; $route_ids=is_array($route_ids) ? $route_ids : array($route_ids);
		$route_ids=array_values(array_filter(array_map('trim',$route_ids),function($v){ return $v!==''; }));
		if(sizeof($route_ids)===0){ continue; }
		$pickup_td=json_decode((string)$pickup[1],true); if(!is_array($pickup_td)){ $pickup_td=array(); }
		$pickup_leg=@$pickup_td['travel']; if(!is_array($pickup_leg)){ $pickup_leg=array(); }
		$pickup_ids=@$pickup_leg['mode_identity']; $pickup_ids=is_array($pickup_ids) ? $pickup_ids : array($pickup_ids);
		$pickup_ids=array_values(array_filter(array_map('trim',$pickup_ids),function($v){ return $v!==''; }));
		if(sizeof($pickup_ids)>0 && $pickup_ids!==$route_ids){ continue; }
		$pickup_td['travel']=$route_leg;
		if(!isset($pickup_td['charges']) || !is_array($pickup_td['charges'])){ $pickup_td['charges']=array(); }
		if(isset($route_td['charges']['vehicle']) && !isset($pickup_td['charges']['vehicle'])){ $pickup_td['charges']['vehicle']=$route_td['charges']['vehicle']; }
		$route_td['travel']=array('mode'=>'','mode_identity'=>'','mode_airport'=>'','mode_attachment'=>'');
		if(isset($route_td['charges']['vehicle'])){ unset($route_td['charges']['vehicle']); }
		fetchValue_query("update package_reservation_destination set travel_mode='".string_sanitize((string)@$route_leg['mode'])."',transport_details='".string_sanitize(json_encode($pickup_td))."' where id='".(int)$pickup[0]."' and reservationid='$rid'",'');
		fetchValue_query("update package_reservation_destination set travel_mode='',transport_details='".string_sanitize(json_encode($route_td))."' where id='$route_id' and reservationid='$rid'",'');
	}
}

/* The vehicle that actually collects or drops the party off is never set on
   the auto pickup/dropoff row itself - it is implied by the real stop next
   to it. Pickup borrows the first real stop's "getting there" vehicle (the
   same vehicle that must have collected them to get them there); dropoff
   borrows the last real stop's "getting around" vehicle (the same one that
   takes them on to the airport). Returns a list of regnos, empty when that
   leg was not a vehicle. $kind is "pickup" or "dropoff". */
function reservation_handover_vehicle($reservationid,$kind)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return array(); }
	/* A vehicle assigned to the pickup or drop-off itself is what does it; only
	   without one is it taken from the stop beside it. */
	$own=fetchValue_array("select transport_details from package_reservation_destination
		where reservationid='$rid' and booking_details like '%\"auto_kind\":\"".($kind==="pickup" ? "pickup" : "dropoff")."\"%' limit 1");
	if(sizeof($own)>0 && trim((string)$own[0][0])!==""){
		$own_td=json_decode($own[0][0],true);
		if(is_array($own_td) && in_array((string)@$own_td["travel"]["mode"],array("Vehicle","Tour vehicle"),true)){
			$ident=@$own_td["travel"]["mode_identity"];
			$found=array();
			foreach(is_array($ident) ? $ident : array($ident) as $v){ $v=trim((string)$v); if($v!==""){ $found[]=$v; } }
			if(sizeof($found)>0){ return $found; }
		}
	}
	if($kind==='pickup' && sizeof(reservation_terminal_handover_route($rid,(int)fetchValue_query("select id from package_reservation_destination where reservationid='$rid' and booking_details like '%\"auto_kind\":\"pickup\"%' limit 1",0),'pickup'))>0){ return array(); }
	if($kind==="pickup"){
		$row=fetchValue_array("select transport_details from package_reservation_destination
			where reservationid='$rid' and (booking_details is null or booking_details not like '%\"auto_kind\"%')
			order by cast(day as unsigned) asc, cast(destination_index as signed) asc limit 1");
		$legs=array("travel","destination_transport");
	}else{
		$row=fetchValue_array("select transport_details from package_reservation_destination
			where reservationid='$rid' and (booking_details is null or booking_details not like '%\"auto_kind\"%')
			order by cast(day as unsigned) desc, cast(destination_index as signed) desc limit 1");
		$legs=array("destination_transport","travel");
	}
	if(sizeof($row)==0 || trim((string)@$row[0][0])===""){ return array(); }
	$transport=json_decode($row[0][0],true);
	if(!is_array($transport)){ return array(); }
	/* Both of the neighbouring stop's legs: how they got there and what carries
	   them about once there. The pickup takes those of the stop that follows it,
	   the drop-off those of the stop before it - the vehicle that already works
	   that end of the trip. */
	$out=array();
	foreach($legs as $leg){
		if(!in_array((string)@$transport[$leg]["mode"],array("Vehicle","Tour vehicle"),true)){ continue; }
		$ident=@$transport[$leg]["mode_identity"];
		foreach(is_array($ident)?$ident:array($ident) as $v){
			$v=trim((string)$v);
			if($v!=="" && !in_array($v,$out,true)){ $out[]=$v; }
		}
	}
	return $out;
}

/* A custom booking keeps its hotel rooms on the hotel's own stay row, but
   the arrival/transfer step the system adds before each stay is also a
   'Hotel' row and comes first. SQL fragment that leaves those steps out;
   empty for package and amenity bookings, whose rows are all real. */
function hotel_stay_filter($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return ""; }
	$type=strtolower((string)fetchValue_query("select entity_type from `".booking_table_for($rid)."` where id='$rid'",0));
	if($type!=="custom"){ return ""; }
	return " and (booking_details is null or booking_details not like '%\"auto_kind\"%')";
}

/* A custom booking's stop (a stay or a visit) has its own origin equal to
   its destination - the journey INTO it is the auto "travel" step the system
   adds just before it. Naming the stop "Hillton to Hillton" reads as a trip
   within Hillton; the trip is from wherever the traveller was before. */
function reservation_stop_route($rowid)
{
	$id=(int)$rowid;
	$row=fetchValue_array("select origin,destination from package_reservation_destination where id='$id'");
	if(sizeof($row)==0){ return ""; }
	return trim((string)$row[0][0])." to ".trim((string)$row[0][1]);
}

/* The transport rows of one itinerary day, named in the itinerary's own words.
   A stop's vehicle is recorded on the stop but covers two itinerary
   activities: the journey into it ("Travel to Hillton"), listed when the way
   of getting there is a vehicle, and the stay itself, listed as
   "Hillton - transport" when the logistics while there are a vehicle. Both
   pages draw their tables from this list so they cannot disagree. kind is
   pickup, dropoff, travel or destination; id is the row the vehicles are
   stored on. */
function reservation_transport_items($reservationid,$day,$include_handover)
{
	$rid=string_sanitize((string)$reservationid); $d=string_sanitize((string)$day);
	$vehicle=array("Vehicle","Tour vehicle");
	/* No separate "Travel to X" row exists anymore - a stop's own
	   travel_mode/origin/destination already say everything a travel item
	   needs (see itinerary_sync_travel_step()), so this reads only real
	   rows and, where travel_mode calls for a vehicle, synthesizes the
	   travel item from that same row rather than looking a second row up. */
	$rows=fetchValue_array("select id,destination,itinerary,destination_transport_mode,destination_index,booking_details,travel_mode,origin from package_reservation_destination
		where reservationid='$rid' and day='$d' and (booking_details is null or booking_details not like '%\"auto_kind\":\"travel\"%')
		order by cast(destination_index as signed) asc");
	$items=array();
	foreach($rows as $r){
		$meta=json_decode((string)$r[5],true);
		$auto=is_array($meta) ? (string)@$meta["auto_kind"] : "";
		$text=trim((string)$r[2]);
		if($auto==="pickup" || $auto==="dropoff"){
			if($include_handover){
				$handover=reservation_terminal_handover_route($rid,(int)$r[0],$auto);
				$label=sizeof($handover)>0
					? 'Pickup from '.htmlspecialchars((string)$handover['from'],ENT_QUOTES).' - Drop off at '.htmlspecialchars((string)$handover['to'],ENT_QUOTES)
					: ($text!=="" ? htmlspecialchars($text,ENT_QUOTES) : ($auto==="pickup" ? "Pickup &ndash; " : "Drop-off &ndash; ").htmlspecialchars((string)$r[1],ENT_QUOTES));
				$items[]=array("id"=>$r[0],"kind"=>$auto,"label"=>$label);
			}
			continue;
		}
		$route_meta=itinerary_route_metadata($r[5]);
		$terminal_pickup_route=reservation_terminal_pickup_route($rid,(int)$r[0]);
		if(in_array((string)$r[6],$vehicle,true) && sizeof($terminal_pickup_route)===0){
			$road_label=$route_meta
				? 'Pickup from '.trim((string)$r[7]).' - Drop off at '.trim((string)@$route_meta['transit_route_origin'])
				: reservation_stop_route($r[0]);
			$items[]=array("id"=>$r[0],"kind"=>"travel","label"=>htmlspecialchars($road_label,ENT_QUOTES));
		}
		if(in_array((string)$r[3],array_merge($vehicle,array('SGR','Flight','Plane')),true)){
			$stop=$route_meta ? itinerary_route_transport_label((string)(@$route_meta['transit_route_type']==='Flight' ? 'Airport' : 'SGR Station'),$route_meta) : ($text!=="" ? $text : trim((string)$r[1])." transport");
			$items[]=array("id"=>$r[0],"kind"=>"destination","label"=>htmlspecialchars($stop,ENT_QUOTES));
		}
	}
	return $items;
}

/* Who drives a vehicle on one particular trip.

   client_driver_vehicle says who is allowed to drive a vehicle, with no dates,
   so with two active drivers on a registration it cannot say who is driving
   THIS booking. The office's choice is recorded with the trip itself, in the
   transport details of the legs that use the vehicle:
   {"travel":{"mode_identity":["KCW001A"],"drivers":{"KCW001A":"114"}}}.

   Order: the choice made for this trip; else the vehicle's only active driver;
   else nobody - source says whether that is "ambiguous" (several drivers, none
   chosen) or "none". Guessing the alphabetically first name is what this
   replaces. */
function trip_vehicle_driver($reservationid,$regno)
{
	$blank=array("id"=>"","name"=>"","source"=>"none","candidates"=>array());
	$rid=string_sanitize((string)$reservationid); $reg=trim((string)$regno);
	if($rid==="" || $reg===""){ return $blank; }
	$reg_sql=string_sanitize($reg);
	$candidates=array();
	foreach(fetchValue_array("select distinct dv.clientid from client_driver_vehicle dv inner join client c on c.id=dv.clientid
		where dv.regno='$reg_sql' and dv.status='1' order by dv.clientid asc") as $c){ $candidates[]=(string)$c[0]; }
	$chosen="";
	foreach(fetchValue_array("select transport_details from package_reservation_destination
		where reservationid='$rid' and transport_details like '%\"$reg_sql\"%'") as $row){
		$td=json_decode((string)$row[0],true);
		if(!is_array($td)){ continue; }
		foreach(array("travel","destination_transport") as $leg){
			$ident=@$td[$leg]["mode_identity"];
			if(!in_array($reg,array_map("strval",is_array($ident) ? $ident : array($ident)),true)){ continue; }
			$pick=@$td[$leg]["drivers"][$reg];
			if(is_scalar($pick) && trim((string)$pick)!==""){ $chosen=trim((string)$pick); break 2; }
		}
	}
	$id=""; $source="none";
	if($chosen!=="" && (int)fetchValue_query("select count(1) from client where id='".string_sanitize($chosen)."'",0)>0){
		$id=$chosen; $source="trip";
	}else if(sizeof($candidates)===1){
		$id=$candidates[0]; $source="vehicle";
	}else if(sizeof($candidates)>1){
		$source="ambiguous";
	}
	$name=$id!=="" ? trim((string)fetchValue_query("select names from client where id='".string_sanitize($id)."'",0)) : "";
	return array("id"=>$id,"name"=>$name,"source"=>$source,"candidates"=>$candidates);
}

/* Record the driver chosen for a vehicle on this trip, on every leg that uses
   it. An empty driver clears the choice. */
function trip_set_vehicle_driver($reservationid,$regno,$driverid)
{
	$rid=string_sanitize((string)$reservationid); $reg=trim((string)$regno);
	$driver=trim((string)$driverid);
	if($rid==="" || $reg===""){ return 0; }
	$reg_sql=string_sanitize($reg); $saved=0;
	foreach(fetchValue_array("select id,transport_details from package_reservation_destination
		where reservationid='$rid' and transport_details like '%\"$reg_sql\"%'") as $row){
		$td=json_decode((string)$row[1],true);
		if(!is_array($td)){ continue; }
		$changed=false;
		foreach(array("travel","destination_transport") as $leg){
			if(!isset($td[$leg]) || !is_array($td[$leg])){ continue; }
			$ident=$td[$leg]["mode_identity"] ?? array();
			$list=is_array($ident) ? $ident : array($ident);
			if(!in_array($reg,array_map("strval",$list),true)){ continue; }
			if(!isset($td[$leg]["drivers"]) || !is_array($td[$leg]["drivers"])){ $td[$leg]["drivers"]=array(); }
			if($driver===""){ unset($td[$leg]["drivers"][$reg]); }else{ $td[$leg]["drivers"][$reg]=$driver; }
			if(sizeof($td[$leg]["drivers"])===0){ unset($td[$leg]["drivers"]); }
			$changed=true;
		}
		if($changed){
			$c=connect_DB();
			$j=mysqli_real_escape_string($c,json_encode($td));
			mysqli_query($c,"update package_reservation_destination set transport_details='$j' where id='".(int)$row[0]."'");
			$saved++;
		}
	}
	return $saved;
}

/* The journey into a stop.

   A hotel or site is somewhere the traveller stays or visits; getting there is
   its own itinerary step, "Travel to <it>", placed just before it and derived
   from the stop's travel information (where from, how, and when). Stops the
   app plans already come this way. The portal's stop editor now keeps the same
   shape, so an itinerary reads the same whoever built it and the transport
   tables have a step to hang each vehicle on.

   The step remembers which stop it belongs to ("for") so that it follows the
   stop when that is moved, and goes when that is removed. */
/* Where the itinerary stood just before a point in it: the destination of the
   nearest earlier row (the pickup, or a hotel or site, this day or one before).
   That is where a stop placed there starts from. null when nothing precedes it -
   the traveller is still waiting for a pickup. */
function itinerary_chain_origin($reservationid,$day,$index,$excludeid=0,$table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	$rid=string_sanitize((string)$reservationid); $ex=(int)$excludeid;
	$row=fetchValue_array("select destination_type,destination,destination_latlng,destinationid from $table
		where $scope_column='$rid' and id<>'$ex' and coalesce(booking_details,'') not like '%\"for\":\"$ex\"%'
		and (day+0 < ".(float)$day." or (day+0 = ".(float)$day." and destination_index+0 < ".(float)$index."))
		and destination_type in ('Arrival','Hotel','Site') order by day+0 desc,destination_index+0 desc,id+0 desc limit 1");
	return sizeof($row)>0 ? array((string)$row[0][0],(string)$row[0][1],(string)$row[0][2],(string)$row[0][3]) : null;
}

/* The scope column is selected twice on purpose for a package template: it
   has both a packageid (which package this row belongs to - the scope) and
   its own separate reservationid column (always blank, a booking's column
   inherited by a table that otherwise matches it exactly). Selecting the
   scope column first keeps $x[0] meaning "which itinerary this row is
   part of" either way, without a second, table-specific column list to
   keep in step with this one. */
function itinerary_stop_row_columns($table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	return "$scope_column,packageid,day,day_description,trip_type,origin_type,origin,origin_latlng,originid,"
		."destination_type,destination,destination_latlng,destinationid,travel_mode,travel_starttime,travel_endtime,"
		."destination_starttime,destination_endtime,destination_index,dated,booking_details,id";
}

/* 'reservationid' for a booking's own itinerary, 'packageid' for a package
   template's - the one column name that differs between the two tables
   everything in this file's itinerary_* functions can otherwise share. */
function itinerary_scope_column($table)
{
	return $table==='package_destination' ? 'packageid' : 'reservationid';
}

/* Work out one stop's own journey into it, straight onto that stop's own
   row - no second "Travel to X" row anymore (see the chat that removed it:
   the stop's own travel_starttime/travel_endtime already said the same
   thing a whole extra row was being kept just to repeat). "Travel from X to
   Y" is composed at display time from these same fields, never stored.
   Returns the stop's own id once its travel fields are set, or 0 when the
   row is not a stop (or needs none - see the "same place" branch below).
   Works the same over a booking's own itinerary or a package template. */
function itinerary_sync_travel_step($stopid,$table='package_reservation_destination',$align=true)
{
	$sid=(int)$stopid;
	$scope_column=itinerary_scope_column($table);
	$r=fetchValue_array("select ".itinerary_stop_row_columns($table)." from $table where id='$sid'");
	if(sizeof($r)==0){ return 0; }
	$x=$r[0];
	$meta=json_decode((string)$x[20],true);
	if(is_array($meta) && trim((string)@$meta["auto_kind"])!==""){ return 0; }
	if(!in_array((string)$x[9],array("Hotel","Site","Airport","SGR Station"),true)){ return 0; }

	$rid=string_sanitize((string)$x[0]);
	$mode=(string)$x[13];
	$travel_start=trim((string)$x[14]); $travel_end=trim((string)$x[15]);
	$stop_start=trim((string)$x[16]);
	/* A stop that only says it is AT its place has no journey of its own: it is
	   reached from wherever the itinerary stood just before it. */
	if((string)$x[5]===(string)$x[9] && (string)$x[6]===(string)$x[10] && (string)$x[8]===(string)$x[12]){
		$before=fetchValue_array("select destination_type,destination,destination_latlng,destinationid from $table
			where $scope_column='$rid' and id<>'$sid' and (day+0 < ".(float)$x[2]." or (day+0 = ".(float)$x[2]." and destination_index+0 < ".(float)$x[18]."))
			and destination_type in ('Arrival','Hotel','Site','Airport','SGR Station') order by day+0 desc,destination_index+0 desc,id+0 desc limit 1");
		if(sizeof($before)==0){ return 0; }
		/* The traveller was already here: the same hotel the night before, with
		   nothing else in between. There is nowhere to travel from, so no
		   travel fields of its own - destination_starttime instead just
		   carries straight on from the stay before it (see
		   itinerary_retime_scope(), the only place that still runs a clock
		   across stops). (A site is not a place to stay: a second visit
		   always has a journey to it.) */
		$came_from=(string)$x[9]==="Hotel" ? itinerary_chain_origin($rid,$x[2],$x[18],$sid,$table) : null;
		if($came_from!==null && $came_from[0]==="Hotel" && (string)$x[12]!=="" && $came_from[3]===(string)$x[12]){
			$e=function($v){ return string_sanitize((string)$v); };
			fetchValue_query("update $table set
				origin_type='".$e($x[9])."', origin='".$e($x[10])."', origin_latlng='".$e($x[11])."', originid='".$e($x[12])."',
				travel_mode='', travel_distance='', travel_duration='0', travel_starttime='', travel_endtime=''
				where id='$sid'","");
			if($align){ itinerary_align_travel_steps($rid,$table); }
			return 0;
		}
		$x[5]=$before[0][0]; $x[6]=$before[0][1]; $x[7]=$before[0][2]; $x[8]=$before[0][3];
		$travel_start=$stop_start; $travel_end=$stop_start;
		if($mode===""){ $mode="Tour vehicle"; }
	}
	/* No travel window given: the step sits at the moment the stop begins -
	   unless nothing precedes it at all (no pickup, no earlier real stop), in
	   which case there is no "moment the stop begins" to borrow yet either,
	   so it opens at a sensible hour for its own kind instead: a site visit
	   defaults to 06:00, a hotel check-in to 10:00. */
	if($travel_start==="" || $travel_end===""){
		if(itinerary_chain_origin($rid,$x[2],$x[18],$sid,$table)===null){
			$travel_start=itinerary_is_accommodation((string)$x[9]) ? "10:00" : "06:00";
			$travel_end=$travel_start;
		}else{
			$travel_start=$stop_start; $travel_end=$stop_start;
		}
	}
	$minutes=max(0,itinerary_time_minutes($travel_end)-itinerary_time_minutes($travel_start));
	$journey=itinerary_route_metadata($meta);
	$target_latlng=$journey ? (string)$journey['transit_route_origin_latlng'] : (string)$x[11];
	$km=(trim((string)$x[7])!=='' && trim($target_latlng)!=='') ? (int)round(itinerary_distance_km((string)$x[7],$target_latlng)) : '';
	$route_minutes=0; $route_mode='';
	if(is_array($meta) && ((int)@$meta['transit_route_id']>0 || (int)@$meta['transit_route_custom']===1) && (int)@$meta['transit_route_duration']>0){
		$route_minutes=(int)$meta['transit_route_duration'];
		$route_mode=(string)@$meta['transit_route_type'];
	}
	/* Two transit points back to back - an airport or an SGR station reached
	   from another one - are not a drivable leg. The traveller flies or rides
	   the rails between them, so no vehicle, no distance - the label still
	   reads "Flight"/"Train" rather than "Travel" at display time, and its
	   own departure/arrival time is kept the same way as any other leg (see
	   itinerary_retime_scope()). */
	$is_transit_leg=!itinerary_route_metadata($meta) && itinerary_is_transit_point((string)$x[5]) && itinerary_is_transit_point((string)$x[9]);
	if($is_transit_leg){
		$km="";
		if((string)$x[5]===(string)$x[9] && $route_minutes>0 && in_array($route_mode,array('Flight','SGR'),true)){
			$minutes=$route_minutes; $mode=$route_mode;
			$end_minutes=itinerary_time_minutes($travel_end);
			if($end_minutes>=0){ $travel_start=itinerary_time_str($end_minutes-$minutes); }
		}else{ $mode=""; }
	}

	$e=function($v){ return string_sanitize((string)$v); };
	/* Origin is re-written from $x[5..8], not $x[9..12] - the stop's OWN
	   origin (the "same place, no journey" branch above may have just
	   corrected it to wherever the traveller actually came from), never its
	   own destination. Writing the destination fields here made every stop
	   arrive from itself. */
	fetchValue_query("update $table set
		origin_type='".$e($x[5])."', origin='".$e($x[6])."', origin_latlng='".$e($x[7])."', originid='".$e($x[8])."',
		travel_mode='".$e($mode)."', travel_distance='$km',
		travel_starttime='".$e($travel_start)."', travel_endtime='".$e($travel_end)."', travel_duration='$minutes'
		where id='$sid'","");
	if($align){ itinerary_align_travel_steps($rid,$table); }
	return $sid;
}

/* The next real stop in the whole itinerary after a given position - not
   just the same day. A hotel's own end time is its check-out, which lands
   the next calendar day by definition; whatever follows a hotel is
   normally dated the day after, not later the same day, so anchoring this
   lookup to one day would miss it and silently chain nothing. A step's own
   travel row and the pickup/drop-off anchors are never the answer. 0 when
   nothing follows (the last real stop of the trip). */
function itinerary_next_real_stop($reservationid,$day,$after_index,$table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	$rid=string_sanitize((string)$reservationid); $day=(float)$day; $after_index=(float)$after_index;
	return (int)fetchValue_query("select id from $table
		where $scope_column='$rid'
		and (day+0 > $day or (day+0 = $day and destination_index+0 > $after_index))
		and coalesce(booking_details,'') not like '%\"auto_kind\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc limit 1",0);
}

/* Slide a "Travel to" step so it still starts or ends exactly on a time
   that just moved on the stop next to it, its own length unchanged, then
   mirrors the shifted step onto the stop it belongs to - the same
   relationship itinerary_sync_travel_step keeps, read the other way round:
   there the stop's entered times drove the step, here a neighbour's edited
   time drives the step and the step's owner follows it.

   $anchor is "start" (a stop's end time just moved - the step leading away
   from it departs from there) or "end" (a stop's start time just moved -
   the step leading into it arrives there). Chaining stops at this one step;
   it does not ripple past the stop it belongs to. */
/* Slide a stop's own travel leg so it still starts or ends exactly on a
   time that just moved on the stop next to it, its own length unchanged -
   the step and the stop it belongs to are the same row now, so there is no
   companion left to shift separately; this just moves that one row's own
   travel_starttime/endtime, and - since the chain rule is strict equality,
   not a gap - its own destination_starttime along with it. */
function itinerary_chain_shift($anchor,$new_time,$owner_stop_id,$table='package_reservation_destination')
{
	$new_minutes=itinerary_time_minutes($new_time);
	if($new_minutes<0 || (int)$owner_stop_id<=0){ return; }
	$row=fetchValue_array("select travel_starttime,travel_endtime from $table where id='".(int)$owner_stop_id."'");
	if(sizeof($row)===0){ return; }
	$start=trim((string)$row[0][0]); $end=trim((string)$row[0][1]);
	$start_minutes=itinerary_time_minutes($start); $end_minutes=itinerary_time_minutes($end);
	if($start_minutes<0 || $end_minutes<0){ return; }
	$delta=$new_minutes-($anchor==="start" ? $start_minutes : $end_minutes);
	if($delta===0){ return; }
	$new_start=itinerary_time_str($start_minutes+$delta); $new_end=itinerary_time_str($end_minutes+$delta);
	if($new_start===""||$new_end===""){ return; }
	$e=function($v){ return string_sanitize((string)$v); };
	/* anchor="start": the leg's ARRIVAL end just moved, so destination_starttime
	   must land exactly there too. anchor="end" needs no such update: the
	   caller that set destination_starttime already used this same $new_time
	   as the leg's target, so the two already agree. */
	$dest_start_sql=$anchor==="start" ? ", destination_starttime='".$e($new_end)."'" : "";
	fetchValue_query("update $table set travel_starttime='".$e($new_start)."', travel_endtime='".$e($new_end)."'$dest_start_sql where id='".(int)$owner_stop_id."'","");
}

/* Read-only check of the rules an itinerary is meant to follow, shared by a
   booking's own itinerary and a package template. Most of what could go
   wrong here (a missing travel step, pickup or drop-off sitting on the
   wrong day) is already fixed automatically every time the page loads, by
   itinerary_align_travel_steps()/itinerary_sync_following_origins() running
   before this is ever called - so checking for those again would only ever
   report violations that were already corrected before the check ran.
   What is left is what nothing currently repairs on its own:

   - day numbers that skip or do not start at 1 (fixed only by the
     "Realign days" button, never automatically)
   - a "Travel to X" step whose stop is gone, was never linked, or is a
     second step for a stop another step already claims - the auto-repair
     deletes a step whose stop is truly gone, but a duplicate that still
     points at a real stop looks legitimate to it and is left alone
   - more than one pickup or drop-off anchor
   - two game park visits back to back, nothing in between

   Returns a list of array("type"=>...,"label"=>...,"row_id"=>int|null). A
   "row_id" is set only where there is a specific row to act on; the rest
   are itinerary-wide. */
function itinerary_rule_violations($scope_id,$table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	$scope=string_sanitize((string)$scope_id);
	$violations=array();
	if($scope===""){ return $violations; }

	$days=array();
	foreach(fetchValue_array("select distinct day from $table where $scope_column='$scope' order by day+0 asc") as $r){ $days[]=(int)$r[0]; }
	$expected=1; $day_gap=false;
	foreach($days as $d){ if($d!==$expected){ $day_gap=true; break; } $expected++; }
	if($day_gap){ $violations[]=array("type"=>"day_gap","label"=>"Day numbers skip or do not start at Day 1 - use Realign days.","row_id"=>null); }

	$pickup_count=(int)fetchValue_query("select count(1) from $table where $scope_column='$scope' and booking_details like '%\"auto_kind\":\"pickup\"%'",0);
	$dropoff_count=(int)fetchValue_query("select count(1) from $table where $scope_column='$scope' and booking_details like '%\"auto_kind\":\"dropoff\"%'",0);
	if($pickup_count>1){ $violations[]=array("type"=>"multiple_pickup","label"=>"$pickup_count pickup anchors found - there should be one.","row_id"=>null); }
	if($dropoff_count>1){ $violations[]=array("type"=>"multiple_dropoff","label"=>"$dropoff_count drop-off anchors found - there should be one.","row_id"=>null); }

	/* A site visited right after another site, nothing else in between, is
	   a normal itinerary (a second stop the same day) - not flagged on its
	   own. Two GAME PARK visits back to back is worth a second look: it is
	   usually a long, tiring drive between two similar game drives that a
	   hotel or a different kind of stop would normally break up. A hotel or
	   a non-park stop anywhere in between clears the run. */
	$real_stops=fetchValue_array("select id,day,destination_type,destinationid,destination from $table
		where $scope_column='$scope' and coalesce(booking_details,'') not like '%\"auto_kind\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	$prev_park=null;
	foreach($real_stops as $rs){
		$is_park=false;
		if((string)$rs[2]==='Site'){
			$sub_type=amenity_entity_subtype('Site',(string)$rs[3]);
			$is_park=itinerary_is_park('Site',$sub_type,(string)$rs[4]);
		}
		if($is_park && $prev_park!==null){
			$violations[]=array("type"=>"consecutive_game_park","row_id"=>(int)$rs[0],
				"label"=>"\"".$rs[4]."\" (day ".$rs[1].") is a game park visit right after another one (\"".$prev_park."\") with nothing in between - consider a hotel or a different stop.");
		}
		$prev_park=$is_park ? (string)$rs[4] : null;
	}

	return $violations;
}

/* Keep every travel step attached to its stop: on the stop's day, immediately
   before it, and gone when the stop is gone. Called wherever the itinerary's
   order can change. Steps the app planned are linked to their stop the first
   time they are seen here. */
/* A visit the app sent as one item covering several days ("days":N) is N days
   at that place: the app keeps each day as its own card and only folds a run of
   consecutive days into one item on the way out. The itinerary must show the
   place on every day it covers - and the entry fee, or the vehicle's daily
   rate, is charged per day it appears - so each later day gets its own stop, a
   copy of the first with a day of its own. A vehicle is driven every day of
   its hire the same way a site is visited every day of its pass, so it is
   expanded here too. Hotels are stays, one check-in over several nights, and
   are left as they are (see itinerary_expand_multiday_stays). Returns the
   days that gained a stop. */
function itinerary_expand_multiday_sites($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return array(); }
	$stays=fetchValue_array("select id,day,destinationid,destination,booking_details,day_description,dated,destination_starttime,destination_type
		from package_reservation_destination
		where reservationid='$rid' and packageid='custom' and destination_type in ('Site','Vehicle')
		and booking_details like '%\"days\":%' and coalesce(booking_details,'') not like '%\"auto_kind\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	if(sizeof($stays)==0){ return array(); }
	$cols=array();
	foreach(fetchValue_array("show columns from package_reservation_destination") as $c){ if($c[0]!=="id"){ $cols[]=$c[0]; } }
	$copy_cols="`".implode("`,`",$cols)."`";
	$touched=array();
	foreach($stays as $st){
		$meta=json_decode((string)$st[4],true);
		if(!is_array($meta)){ continue; }
		$n=(int)@$meta["days"];
		if($n<2){ continue; }
		$first_day=(int)$st[1]; $name=(string)$st[3];
		$sid=(int)$st[0]; $siteid=string_sanitize((string)$st[2]); $type=string_sanitize((string)$st[8]);
		/* The first day is now one day of the visit. */
		$meta["days"]=1;
		$one=string_sanitize(json_encode($meta));
		$old_title="Day $first_day - $name ($n days)";
		$new_title=string_sanitize("Day $first_day - $name (1 day)");
		if((string)$st[5]===$old_title){
			fetchValue_query("update package_reservation_destination set day_description='$new_title' where reservationid='$rid' and day='$first_day' and day_description='".string_sanitize($old_title)."'","");
		}
		fetchValue_query("update package_reservation_destination set booking_details='$one' where id='$sid'","");
		$start=trim((string)$st[7]);
		for($k=1;$k<$n;$k++){
			$d=$first_day+$k;
			if((int)fetchValue_query("select count(1) from package_reservation_destination where reservationid='$rid' and day='$d' and destination_type='$type' and destinationid='$siteid' and coalesce(booking_details,'') not like '%\"auto_kind\"%'",0)>0){ continue; }
			$title=(string)fetchValue_query("select day_description from package_reservation_destination where reservationid='$rid' and day='$d' and day_description<>'' order by id asc limit 1",0);
			if($title===""){ $title="Day $d - $name (1 day)"; }
			$dated=(string)fetchValue_query("select dated from package_reservation_destination where reservationid='$rid' and day='$d' and dated<>'' limit 1",0);
			if($dated==="" && trim((string)$st[6])!=="" && strtotime((string)$st[6])!==false){ $dated=date("Y-m-d",strtotime("+$k day",strtotime((string)$st[6]))); }
			/* In its place in the day: before the first stop that begins later. */
			$position=null; $last=null;
			foreach(fetchValue_array("select id,destination_index,destination_starttime from package_reservation_destination
				where reservationid='$rid' and day='$d' and destination_type in ('Hotel','Site','Vehicle')
				and coalesce(booking_details,'') not like '%\"auto_kind\"%' order by destination_index+0 asc,id+0 asc") as $other){
				$last=(float)$other[1];
				if($start!=="" && trim((string)$other[2])!=="" && trim((string)$other[2])>$start){
					$position=(float)$other[1]-0.5; break;
				}
			}
			if($position===null){
				$position=$last!==null ? $last+0.5 : (float)fetchValue_query("select coalesce(max(destination_index+0),0)+1 from package_reservation_destination where reservationid='$rid' and day='$d' and destination_index+0 < 900000",0);
			}
			fetchValue_query("insert into package_reservation_destination ($copy_cols) select $copy_cols from package_reservation_destination where id='$sid'","");
			$new=(int)fetchValue_query("select max(id) from package_reservation_destination where reservationid='$rid' and destination_type='$type' and destinationid='$siteid' and day='$first_day'",0);
			fetchValue_query("update package_reservation_destination set day='$d',day_description='".string_sanitize($title)."',dated='".string_sanitize($dated)."',
				destination_index='$position',booking_details='$one',transport_details='' where id='$new'","");
			$touched[(string)$d]=true;
		}
	}
	return array_keys($touched);
}

/* A hotel booked for several nights is the place on every one of those days.

   The stay is one check-in over N nights and keeps its row as it is - the
   nights, the rooms and the price hang on it. Each further night gets a row of
   its own, on its own day, so the itinerary, the guide and the traveller see
   where they sleep every night, with the way there worked out from what came
   before it on that day: the journey back from a site, or nothing at all when
   the traveller has stayed put (see itinerary_sync_travel_step).

   A row like this is the same stay seen again, not more nights: it carries
   "span_of" (the stay it belongs to) and no check-in, no check-out, no nights
   and no activities, so nothing is priced twice. A hotel that already has a row
   on that day - put there by hand or by an earlier pass - is left alone.
   Returns the days that gained a row. */
/* Earlier itinerary versions wrote one visible row for every night, but did not
   mark the later rows as continuations. Their inherited "days" value then made
   each night a new multi-night stay, so a deleted generated future night returned
   during the next itinerary synchronisation. Where a later row plainly belongs
   to an explicit multi-night stay at the same hotel, retain it as a continuation. */
function itinerary_normalise_legacy_hotel_continuations($id,$table='package_reservation_destination')
{
	if($table!=='package_reservation_destination'){ return array(); }
	$rid=string_sanitize((string)$id);
	if($rid===''){ return array(); }
	$touched=array();
	$parents=fetchValue_array("select id,day,destinationid,stay_nights from $table
		where reservationid='$rid' and destination_type='Hotel'
		and coalesce(booking_details,'') not like '%\"auto_kind\"%'
		and coalesce(booking_details,'') not like '%\"span_of\"%'
		and cast(coalesce(nullif(stay_nights,''),'0') as unsigned)>=2
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	foreach($parents as $parent){
		$parent_id=(int)$parent[0]; $first_day=(int)$parent[1];
		$hotelid=string_sanitize((string)$parent[2]); $n=(int)$parent[3];
		if($parent_id<=0 || $hotelid==='' || $n<2){ continue; }
		for($k=1;$k<$n;$k++){
			$day=$first_day+$k;
			$children=fetchValue_array("select id,booking_details from $table
				where reservationid='$rid' and day='$day' and destination_type='Hotel'
				and destinationid='$hotelid' and id<>'$parent_id'
				and coalesce(booking_details,'') not like '%\"auto_kind\"%'
				and coalesce(booking_details,'') not like '%\"span_of\"%'
				and coalesce(stay_nights,'')='' and coalesce(check_in_date,'')=''
				and coalesce(check_out_date,'')=''");
			foreach($children as $child){
				$details=json_decode((string)$child[1],true);
				if(!is_array($details)){ continue; }
				$multi=isset($details[0]) && is_array($details[0]);
				$rooms=$multi ? $details : array($details);
				foreach($rooms as &$room){
					if(!is_array($room)){ continue; }
					$room['days']=1; $room['span_of']=(string)$parent_id; $room['night']=$k+1;
				}
				unset($room);
				$encoded=string_sanitize(json_encode($multi ? $rooms : $rooms[0]));
				fetchValue_query("update $table set booking_details='$encoded' where id='".(int)$child[0]."' and reservationid='$rid'",'');
				$touched[(string)$day]=true;
			}
		}
	}
	return array_keys($touched);
}
function itinerary_expand_multiday_stays($id,$table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	$rid=string_sanitize((string)$id);
	if($rid===""){ return array(); }
	$touched=itinerary_normalise_legacy_hotel_continuations($rid,$table);
	/* A booking's nights live in their own column, filled in by the app or a
	   custom booking. A package template has no such column - staff say the
	   nights with a "nights" hint inside booking_details instead (see the
	   package itinerary editor), which this reads the same way the "days" hint
	   on a multi-day site visit already works. */
	$is_booking=$table==='package_reservation_destination';
	$nights_col=$is_booking ? "stay_nights" : "'0'";
	$stays=fetchValue_array("select id,day,destinationid,destination,booking_details,dated,$nights_col
		from $table
		where $scope_column='$rid' and destination_type='Hotel'".($is_booking ? " and packageid='custom'" : "")."
		and coalesce(booking_details,'') not like '%\"auto_kind\"%' and coalesce(booking_details,'') not like '%\"span_of\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	if(sizeof($stays)==0){ return array_keys($touched); }
	$cols=array();
	foreach(fetchValue_array("show columns from $table") as $c){ if($c[0]!=="id"){ $cols[]=$c[0]; } }
	$copy_cols="`".implode("`,`",$cols)."`";
	foreach($stays as $st){
		$meta=json_decode((string)$st[4],true);
		$first=is_array($meta) && isset($meta[0]) && is_array($meta[0]) ? $meta[0] : (is_array($meta) ? $meta : array());
		$n=(int)$st[6];
		if($n<1){ $n=(int)@$first["days"]; }
		if($n<1){ $n=(int)@$meta["nights"]; }
		if($n<2){ continue; }
		$first_day=(int)$st[1]; $name=(string)$st[3]; $sid=(int)$st[0];
		$hotelid=string_sanitize((string)$st[2]);
		$started=trim((string)$st[5]);
		for($k=1;$k<$n;$k++){
			$d=$first_day+$k;
			if((int)fetchValue_query("select count(1) from $table where $scope_column='$rid' and day='$d'
				and destination_type='Hotel' and destinationid='$hotelid' and coalesce(booking_details,'') not like '%\"auto_kind\"%'",0)>0){ continue; }
			$dated="";
			if($is_booking){
				$dated=(string)fetchValue_query("select dated from $table where $scope_column='$rid' and day='$d' and dated<>'' limit 1",0);
				if($dated==="" && $started!=="" && strtotime($started)!==false){ $dated=date("Y-m-d",strtotime("+$k day",strtotime($started))); }
			}
			/* The night ends the day: after whatever else was done that day. */
			$last=fetchValue_query("select max(destination_index+0) from $table
				where $scope_column='$rid' and day='$d' and destination_index+0<900000
				and destination_type in ('Hotel','Site') and coalesce(booking_details,'') not like '%\"auto_kind\"%'",0);
			$position=($last!=="" && $last!==null) ? (float)$last+0.5 : 1.0;
			/* Every room of the stay, so the night reads the same as the first. */
			$each=is_array($meta) && isset($meta[0]) && is_array($meta[0]) ? $meta : array($first);
			$again=array();
			foreach($each as $room){
				if(!is_array($room)){ continue; }
				$room["days"]=1; $room["activities"]=array(); $room["notes"]=""; unset($room["nights"]);
				$room["span_of"]=(string)$sid; $room["night"]=$k+1;
				$again[]=$room;
			}
			$again=string_sanitize(json_encode($again));
			$title=string_sanitize("Day $d - $name (night ".($k+1)." of $n)");
			fetchValue_query("insert into $table ($copy_cols) select $copy_cols from $table where id='$sid'","");
			$new=(int)fetchValue_query("select max(id) from $table where $scope_column='$rid' and destination_type='Hotel' and destinationid='$hotelid'",0);
			$extra_cols=$is_booking ? ",is_accommodation='1',stay_nights='',check_in_date='',check_out_date=''" : "";
			/* At its own place, not arriving from wherever the first night came from. */
			fetchValue_query("update $table set day='$d',day_description='$title',dated='".string_sanitize($dated)."',
				destination_index='$position',booking_details='$again',transport_details='',destination_activities='[]'$extra_cols,
				origin_type=destination_type,origin=destination,origin_latlng=destination_latlng,originid=destinationid,
				travel_mode='',travel_starttime='',travel_endtime='',travel_duration='',destination_transport_mode=''
				where id='$new' and $scope_column='$rid'","");
			$touched[(string)$d]=true;
		}
	}
	return array_keys($touched);
}

/* Two rows for the same place on one day become one.

   Dragging a stop onto a day that already holds the same destination does not
   put a second row there: the moved row is dropped, and whatever it carried -
   its activities, its note - goes into the row already on that day, so the day
   reads as if it had always been one visit. Nothing is asked and nothing is
   said on the page; the merge is written to the booking's log. The dropped row's
   journey goes with it the next time the travel steps are aligned.
   Returns true when merged. */
function itinerary_merge_stop_into($reservationid,$dropped_id,$kept_id)
{
	$rid=string_sanitize((string)$reservationid); $a=(int)$dropped_id; $b=(int)$kept_id;
	if($rid==="" || $a<=0 || $b<=0 || $a===$b){ return false; }
	$drop=fetchValue_array("select destination_type,destinationid,destination,itinerary,destination_activities,booking_details,day
		from package_reservation_destination where id='$a' and reservationid='$rid'");
	$keep=fetchValue_array("select destination_type,destinationid,itinerary,destination_activities,booking_details,day
		from package_reservation_destination where id='$b' and reservationid='$rid'");
	if(sizeof($drop)==0 || sizeof($keep)==0){ return false; }
	$kind=strtolower((string)$keep[0][0])==="site" ? "site" : "hotel";

	/* Activities: the kept row's own first, then any the dropped one had that it did not. */
	$have=normalise_stop_activities($keep[0][3],$kind,$keep[0][1]);
	$known=array();
	foreach($have as $one){ $known[strtolower((string)$one["name"])]=true; if((string)$one["id"]!==""){ $known["#".(string)$one["id"]]=true; } }
	foreach(normalise_stop_activities($drop[0][4],$kind,$drop[0][1]) as $one){
		if(isset($known[strtolower((string)$one["name"])]) || ((string)$one["id"]!=="" && isset($known["#".(string)$one["id"]]))){ continue; }
		$have[]=$one;
	}
	/* The names the app keeps inside the booking details, kept in step. */
	$names=array(); foreach($have as $one){ if((string)$one["name"]!==""){ $names[]=(string)$one["name"]; } }
	$bd=json_decode((string)$keep[0][4],true);
	if(is_array($bd)){
		if(isset($bd[0]) && is_array($bd[0])){ $bd[0]["activities"]=$names; }
		else if(array_key_exists("activities",$bd)){ $bd["activities"]=$names; }
	}
	$note=trim((string)$keep[0][2]); $moved_note=trim((string)$drop[0][3]);
	if($moved_note!=="" && stripos($note,$moved_note)===false){ $note=trim($note.($note!=="" ? " / " : "").$moved_note); }

	fetchValue_query("update package_reservation_destination set itinerary='".string_sanitize($note)."',
		destination_activities='".string_sanitize(json_encode($have))."'".(is_array($bd) ? ",booking_details='".string_sanitize(json_encode($bd))."'" : "")."
		where id='$b' and reservationid='$rid'","");
	fetchValue_query("delete from package_reservation_destination where id='$a' and reservationid='$rid'","");
	proc_log("package_reservation",$rid,"Merged ".(string)$drop[0][2]." from day ".(string)$drop[0][6]." into day ".(string)$keep[0][5],"Itinerary");
	return true;
}

/* Keeps a template or booking's day structure in shape: every multi-day
   visit expanded across the days it covers, a hotel night ordered after
   everything else done that day, and each day's own rows numbered
   consecutively. No longer concerned with any separate "Travel to X" row -
   a stop's own travel_starttime/endtime already say the same thing a
   second row used to (see itinerary_sync_travel_step()) - so this is purely
   about where each REAL row sits, never about a travel row's own placement
   or orphaning. */
function itinerary_align_travel_steps($reservationid,$table='package_reservation_destination')
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return; }
	$scope_column=itinerary_scope_column($table);
	/* A package template has no per-day collapsed row to expand for a
	   multi-day site visit - staff add one row per day directly - so that
	   part stays booking-only. A hotel stay's nights, though, expand the
	   same way on both: see itinerary_expand_multiday_stays(). */
	$expanded=array();
	if($table==='package_reservation_destination'){
		/* Every day of a multi-day visit shows the place. */
		$expanded=itinerary_expand_multiday_sites($rid);
	}
	/* And every night of a hotel stay shows where they sleep. */
	$expanded=array_merge($expanded,itinerary_expand_multiday_stays($rid,$table));
	$days=array();
	foreach($expanded as $d){ $days[(string)$d]=true; }
	/* The night ends the day. A row that only shows where they sleep stays after
	   everything else done that day, however it got there - a visit added or
	   dragged in later goes before it. */
	foreach(fetchValue_array("select id,day,destination_index from $table
		where $scope_column='$rid' and destination_type='Hotel' and booking_details like '%\"span_of\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc") as $night){
		$last=fetchValue_query("select max(destination_index+0) from $table
			where $scope_column='$rid' and day='".string_sanitize((string)$night[1])."' and id<>'".(int)$night[0]."'
			and destination_index+0<900000",0);
		if($last!=="" && $last!==null && (float)$last>=(float)$night[2]){
			fetchValue_query("update $table set destination_index='".((float)$last+0.5)."' where id='".(int)$night[0]."'","");
			$days[(string)$night[1]]=true;
		}
	}
	/* And every hotel, site, airport or SGR station still missing its own
	   travel fields gets them worked out from where the itinerary stood
	   before it. */
	$stops=fetchValue_array("select id,day,travel_starttime from $table
		where $scope_column='$rid' and destination_type in ('Hotel','Site','Airport','SGR Station') and coalesce(booking_details,'') not like '%\"auto_kind\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	foreach($stops as $stop){
		if(trim((string)$stop[2])!==""){ continue; }
		itinerary_sync_travel_step((int)$stop[0],$table,false);
		$days[(string)$stop[1]]=true;
	}
	foreach(array_keys($days) as $d){
		$rows=fetchValue_array("select id from $table where $scope_column='$rid' and day='".string_sanitize((string)$d)."'
			order by destination_index+0 asc,id+0 asc");
		foreach($rows as $pos=>$row){ fetchValue_query("update $table set destination_index='".(10000+$pos)."' where id='".(int)$row[0]."'",""); }
		foreach($rows as $pos=>$row){ fetchValue_query("update $table set destination_index='".($pos+1)."' where id='".(int)$row[0]."'",""); }
	}
	/* The days that gained a stop need their clock rebuilt around it. */
	if(sizeof($expanded)>0){ itinerary_retime_scope($table,$scope_column,$rid); }
}

/* How many nights a hotel is booked for in this reservation, all of its stays
   together. A stay of several nights may be one itinerary row ("days":N) or one
   row a night, and a hotel can be returned to later, so the nights are added up
   rather than the rows counted - which is what lets the confirmation list a
   hotel once. 0 when the hotel is not in the itinerary.

   A row that only shows the hotel on another day of a stay already held by
   another row - a two-night stay checking in on the 23rd with a second row on the
   24th that repeats the booking - is that same stay seen again, not more nights,
   so it adds none. Counted as a stay of its own it doubled the nights, and the
   payment with them. */
function reservation_hotel_nights($reservationid,$hotelid,$activity="")
{
	$rid=string_sanitize((string)$reservationid); $hid=string_sanitize((string)$hotelid);
	if($rid==="" || $hid===""){ return 0; }
	$rows=fetchValue_array("select stay_nights,booking_details,dated,check_in_date,check_out_date,destination_activities
		from package_reservation_destination
		where reservationid='$rid' and destination_type='Hotel' and destinationid='$hid'
		and coalesce(booking_details,'') not like '%\"auto_kind\"%' and coalesce(booking_details,'') not like '%\"span_of\"%'");
	/* The nights each dated stay covers: from check-in up to, not including, check-out. */
	$windows=array();
	foreach($rows as $r){
		$in=trim((string)$r[3]); $out=trim((string)$r[4]);
		if($in!=="" && $out!=="" && strtotime($in)!==false && strtotime($out)!==false && strtotime($out)>strtotime($in)){
			$windows[]=array(strtotime($in),strtotime($out));
		}
	}
	$activity=trim((string)$activity);
	$total=0;
	foreach($rows as $r){
		/* Only the nights an activity applies to, when one is named. */
		if($activity!=="" && stripos((string)$r[5],$activity)===false){ continue; }
		$in=trim((string)$r[3]); $out=trim((string)$r[4]);
		$own_window=($in!=="" && $out!=="");
		if(!$own_window){
			$dated=trim((string)$r[2]);
			$at=($dated!=="" && strtotime($dated)!==false) ? strtotime($dated) : false;
			$inside=false;
			if($at!==false){ foreach($windows as $w){ if($at>=$w[0] && $at<$w[1]){ $inside=true; break; } } }
			if($inside){ continue; }
		}
		$n=(int)$r[0];
		if($n<1){ $b=json_decode((string)$r[1],true); $n=(int)@$b[0]["days"]; }
		$total+=max(1,$n);
	}
	return $total;
}

function reservation_site_days($reservationid,$siteid,$activity="")
{
	$rid=string_sanitize((string)$reservationid); $sid=string_sanitize((string)$siteid);
	if($rid==="" || $sid===""){ return 0; }
	$only=trim((string)$activity)!=="" ? " and destination_activities like '%".string_sanitize(trim((string)$activity))."%'" : "";
	$rows=fetchValue_array("select dated,booking_details from package_reservation_destination
		where reservationid='$rid' and destination_type='Site' and destinationid='$sid'
		and coalesce(booking_details,'') not like '%\"auto_kind\"%'".$only);
	$dates=array(); $extra=0;
	foreach($rows as $r){
		$dates[(string)$r[0]]=1;
		$b=json_decode((string)$r[1],true);
		if(is_array($b) && isset($b["days"])){ $extra+=max(0,(int)$b["days"]-1); }
	}
	return sizeof($dates)+$extra;
}

/* The activities chosen for a hotel or a site, as a list of maps that each carry
   an id and a name. The package flow writes maps ({"id":..,"name":..}); the app
   writes the activity names on their own (["Gym Classes"]) and older rows hold
   a bare id. Read as they were, a bare name has no id to look the description up
   by - the confirmation showed the activity blank - so each is completed from the
   hotel's or site's own activity list. */
function normalise_stop_activities($raw,$kind,$entityid)
{
	$table=($kind==="site") ? "site_activity" : "hotel_activity";
	$owner=($kind==="site") ? "siteid" : "hotelid";
	$eid=string_sanitize((string)$entityid);
	$list=is_array($raw) ? $raw : json_decode((string)$raw,true);
	if(!is_array($list)){ return array(); }
	$out=array();
	foreach($list as $one){
		if(!is_array($one)){
			$v=trim((string)$one);
			if($v===""){ continue; }
			$one=ctype_digit($v) ? array("id"=>$v) : array("name"=>$v);
		}
		$id=trim((string)@$one["id"]); $name=trim((string)@$one["name"]);
		if($name==="" && $id!==""){ $name=(string)fetchValue_query("select name from $table where id='".string_sanitize($id)."'",0); }
		if($id==="" && $name!==""){ $id=(string)fetchValue_query("select id from $table where $owner='$eid' and name='".string_sanitize($name)."' limit 1",0); }
		$one["id"]=$id; $one["name"]=$name;
		$out[]=$one;
	}
	return $out;
}

/* Every activity chosen for a hotel or site across all of its stays, each once,
   in the order they first appear. What one stay lacks (a fee, the people) is
   taken from another that has it. */
function reservation_stop_activities($reservationid,$kind,$entityid)
{
	$rid=string_sanitize((string)$reservationid); $eid=string_sanitize((string)$entityid);
	$type=($kind==="site") ? "Site" : "Hotel";
	$merged=array(); $where=array();
	foreach(fetchValue_array("select destination_activities from package_reservation_destination
		where reservationid='$rid' and destination_type='$type' and destinationid='$eid'
		and coalesce(booking_details,'') not like '%\"auto_kind\"%' order by day+0 asc,destination_index+0 asc,id+0 asc") as $row){
		foreach(normalise_stop_activities($row[0],$kind,$eid) as $one){
			$key=$one["id"]!=="" ? "id:".$one["id"] : "name:".strtolower($one["name"]);
			if(!isset($where[$key])){ $where[$key]=sizeof($merged); $merged[]=$one; continue; }
			foreach($one as $k=>$v){
				$have=$merged[$where[$key]];
				if(!isset($have[$k]) || $have[$k]==="" || $have[$k]===array()){ $merged[$where[$key]][$k]=$v; }
			}
		}
	}
	return $merged;
}

/* Save one charge line of the payment confirmation - the same row the "save" icon
   writes, replacing any earlier one for the same item. Done for the office when a
   line is fully priced (the fee came from the hotel or site confirmation) so the
   figures do not have to be saved one by one; the amounts are the ones the page
   shows, and any of them can still be changed and saved by hand. Only while the
   booking is still a reservation: once money has been paid against it, its
   charges are not quietly rewritten by looking at the page. Returns whether it
   saved. */
function payment_charge_autosave($reservationid,$entity_type,$itemid,$item_type,$formid,$details,$days,$unit,$total,$facilitation,$amount,$currency)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid==="" || booking_source_table($rid)!=="package_reservation"){ return false; }
	$e=function($v){ return string_sanitize((string)$v); };
	fetchValue_query("delete from package_reservation_charges where indexed='".$e($formid)."' and entity_type='".$e($entity_type)."' and item_type='".$e($item_type)."' and reservationid='$rid' and itemid='".$e($itemid)."'","");
	fetchValue_query("INSERT INTO `package_reservation_charges` (`id`, `reservationid`, `entity_type`, `itemid`,`item_type`, `details`, `days`, `unit_price`, `total_amount`, `facilitation_fee`, `amount_due`, `amount_paid`, `balance`, `indexed`, `currency`)
		VALUES (NULL, '$rid', '".$e($entity_type)."', '".$e($itemid)."','".$e($item_type)."', '".$e($details)."', '".$e($days)."', '".$e($unit)."', '".$e($total)."', '".$e($facilitation)."', '".$e($amount)."', '0', '".$e($amount)."', '".$e($formid)."', '".$e($currency)."');","");
	return true;
}

/* What the hotel's own price book charges for a room a night: its residence, its
   currency, its room type and board. This is the figure the hotels confirmation
   offers before anyone types one, so a room nobody priced by hand is priced the
   same way here rather than left unpriced. 0 when the book has no such room. */
function hotel_room_default_fee($hotelid,$residence,$currency,$room_type,$boarding_type)
{
	$book=seasonal_charges("hotel room",$hotelid);
	$rates=is_array(@$book["charges_array"]) ? $book["charges_array"] : array();
	foreach((array)@$rates[$residence] as $room){
		if(!is_array($room) || strcasecmp(trim((string)@$room["room_type"]),trim((string)$room_type))!==0){ continue; }
		foreach((array)@$room["charges"] as $charge){
			if(!is_array($charge) || (string)@$charge["currency"]!==(string)$currency){ continue; }
			foreach((array)@$charge["room"] as $priced){
				if(is_array($priced) && strcasecmp(trim((string)@$priced["boarding_type"]),trim((string)$boarding_type))===0){
					return (float)@$priced["amount"];
				}
			}
		}
	}
	return 0.0;
}

/* Record a guide's progress on one stop of a running booking.

   $occurred is when the guide actually did it, in seconds since 1970 (UTC), for an
   update that was made with no signal and sent later; it is used for the stamp
   when it is sane - not in the future, not more than two weeks old - and the
   stamp is the moment of receipt otherwise. It is a number, not a date, so the
   phone's time zone and the server's cannot disagree about it.

   Safe to repeat: saying the same thing again keeps the first stamp (a note is
   still taken), and an update that has been waiting cannot move a stop back from
   done to in progress. Returns "recorded", "already", "stale" or "ignored". */
function itinerary_progress_apply($reservationid,$destination_id,$destination_index,$status,$notes,$occurred="")
{
	if(!in_array($status,array("in_progress","done"),true)){ return "ignored"; }
	$rid=string_sanitize((string)$reservationid); $did=(int)$destination_id; $idx=(int)$destination_index;
	$notes=string_sanitize((string)$notes);
	$column=$status=="in_progress" ? "started_at" : "completed_at";

	$replayed=trim((string)$occurred)!=="" && ctype_digit(trim((string)$occurred));
	$when="NOW()";
	if($replayed){
		$ts=(int)trim((string)$occurred);
		if($ts>=time()-14*86400 && $ts<=time()+300){ $when="FROM_UNIXTIME($ts)"; }
	}

	$row=fetchValue_array("select id,status from package_booking_itinerary_progress where reservationid='$rid' and destination_id='$did'");
	if(sizeof($row)==0){
		fetchValue_query("INSERT INTO package_booking_itinerary_progress
			(reservationid, destination_id, destination_index, status, $column, notes)
			VALUES ('$rid', '$did', '$idx', '$status', $when, '$notes')","");
		return "recorded";
	}
	$have=(string)$row[0][1];
	if($have===$status){
		if($notes!==""){
			fetchValue_query("UPDATE package_booking_itinerary_progress SET notes='$notes' WHERE reservationid='$rid' AND destination_id='$did'","");
		}
		return "already";
	}
	if($replayed && $have==="done" && $status==="in_progress"){ return "stale"; }
	fetchValue_query("UPDATE package_booking_itinerary_progress
		SET status='$status', $column=$when, destination_index='$idx', notes='$notes'
		WHERE reservationid='$rid' AND destination_id='$did'","");
	return "recorded";
}

function reservation_vehicle_days($reservationid,$vehicle)
{
	$rid=string_sanitize((string)$reservationid);
	$vehicle=trim((string)$vehicle);
	if($rid==="" || $vehicle===""){ return 0; }
	$v=string_sanitize($vehicle);
	$days=array();
	$rows=fetchValue_array("select day from package_reservation_destination
		where reservationid='$rid' and (travel_mode in ('Vehicle','Tour vehicle') or destination_transport_mode in ('Vehicle','Tour vehicle'))
		and transport_details like '%".$v."%'");
	foreach($rows as $r){ $days[trim((string)$r[0])]=1; }
	foreach(array("pickup","dropoff") as $kind){
		if(!in_array($vehicle,reservation_handover_vehicle($rid,$kind),true)){ continue; }
		$auto=fetchValue_array("select day from package_reservation_destination
			where reservationid='$rid' and booking_details like '%\"auto_kind\":\"$kind\"%' limit 1");
		if(sizeof($auto)>0){ $days[trim((string)$auto[0][0])]=1; }
	}
	return sizeof($days);
}

/* "4 hours", "1 hour 30 minutes", "45 minutes" - never "240 min".

   The app spells durations out in ItineraryPlanner.spell(); this is the same
   sentence for the tourist site and the portal, so a traveller reading their
   booking on the web sees what they saw in the app. */
function itinerary_spell_duration($minutes)
{
	$m=(int)$minutes;
	if($m<=0){ return ""; }
	$h=intdiv($m,60); $rest=$m%60;
	if($h===0){ return $rest." minutes"; }
	$hours = $h===1 ? "1 hour" : $h." hours";
	return $rest===0 ? $hours : $hours." ".$rest." minutes";
}

/* "14:30" as "2:30 PM". Travellers do not read a 24-hour clock. */
function itinerary_clock_12h($hhmm)
{
	$m=itinerary_time_minutes($hhmm);
	if($m<0){ return ""; }
	$h=intdiv($m,60)%24; $mi=$m%60;
	$suffix = $h<12 ? "AM" : "PM";
	$display = $h%12===0 ? 12 : $h%12;
	return $display.":".str_pad((string)$mi,2,"0",STR_PAD_LEFT)." ".$suffix;
}

/* Build the schedule.

   $stops is the traveller's list, in the order they gave it. Each entry:
     entity_type  "hotel" | "site"
     entityid, entity_name, sub_type, latlng
     day          which day of the trip it falls on (1-based)
     days         how many days it runs for
     start_time   "HH:MM" if the traveller said, "" if not
     travel_mode                 how they get to it
     destination_transport_mode  what carries them about once there
     notes, activities, room_type, boarding_type

   $context carries the trip-level facts:
     total_days, pickup_required, pickup_point, dropoff_required, dropoff_point,
     arrival_mode, departure_mode

   Returns a flat list of rows in order, each with day, index, times, and - for
   the ones this function invented - auto => the kind of step it is. */
function itinerary_schedule($stops,$context=array(),&$warnings=null)
{
	$t=itinerary_timings();
	$rows=array();
	$warnings=array();

	/* One site on its own means the day, not three hours of it. Counted across
	   the whole trip, because a single park with a lodge beside it is still a
	   single day's sightseeing. */
	$site_count=0;
	foreach($stops as $s){
		if(!itinerary_is_accommodation(@$s["entity_type"]) && !itinerary_is_transit_point(@$s["entity_type"])){ $site_count++; }
	}
	$only_site = $site_count===1;

	/* Where the party currently is, so the next leg can be measured rather
	   than assumed. Carried across days: you begin a day where you ended the
	   one before it. */
	$prev_latlng="";
	$prev_name="";
	$previous_transport_mode="";

	/* Dates, when the caller knows them, so a stay can say which nights. */
	$trip_start=trim((string)@$context["start_date"]);
	$trip_start=$trip_start!=="" ? strtotime($trip_start) : 0;

	$total_days=(int)@$context["total_days"];
	if($total_days<1){
		foreach($stops as $s){
			$last=(int)@$s["day"] + max(1,(int)@$s["days"]) - 1;
			if($last>$total_days){ $total_days=$last; }
		}
	}
	if($total_days<1){ $total_days=1; }

	/* Group by day, keeping the order the traveller gave. */
	$by_day=array();
	foreach($stops as $s){
		$d=(int)@$s["day"];
		if($d<1){ $d=1; }
		$by_day[$d][]=$s;
	}
	ksort($by_day);

	for($day=1; $day<=$total_days; $day++){
		$today = isset($by_day[$day]) ? $by_day[$day] : array();
		$clock = $t["day_start"];
		if($day==1){
			$pickup_clock=itinerary_time_minutes(@$context["pickup_time"]);
			if($pickup_clock>=0){ $clock=$pickup_clock; }
		}
		$index = 0;

		/* The pick-up opens the first day, when we are the ones collecting
		   them. It has to come before anything else, because everything else
		   depends on the party being here. */
		if($day==1 && @$context["pickup_required"]){
			$point=trim((string)@$context["pickup_point"]);
			if($point===""){ $point="the agreed pick-up point"; }
			$index++;
			$rows[]=array(
				"day"=>$day, "index"=>$index, "auto"=>"pickup",
				"entity_type"=>"Arrival", "entityid"=>"", "entity_name"=>$point,
				"itinerary"=>"Pick up from ".$point,
				"start"=>itinerary_time_str($clock),
				"end"=>itinerary_time_str($clock+$t["transfer"]),
				"travel_mode"=>(string)@$context["arrival_mode"],
				"destination_transport_mode"=>"",
				"latlng"=>"", "notes"=>"", "activities"=>array(),
			);
			$clock += $t["transfer"] + $t["gap"];
			$prev_name=$point;
		}

		/* A stay is not part of the day's running order - it does not consume
		   daytime hours and it carries on after the day ends - so the day is
		   scheduled first and the stays are added underneath it. */
		$stays=array();
		$visits=array();
		foreach($today as $s){
			if(itinerary_is_accommodation(@$s["entity_type"])){ $stays[]=$s; } else { $visits[]=$s; }
		}
		$today=$visits;

		foreach($today as $s){
			$kind      = strtolower((string)@$s["entity_type"]);
			$name      = (string)@$s["entity_name"];
			$given     = itinerary_time_minutes(@$s["start_time"]);
			/* The first visit of a day nobody has timed opens the day: sites start
			   at the day's start and the drive to them is placed before it. Every
			   later visit follows the one before. */
			$opens_day = ($given<0 && $index===0);
			/* The trip's very first stop, with nothing before it at all - no
			   pick-up, no earlier stop - so it is not "the day's default
			   hour" that applies, but a sensible opening one for its own
			   kind. $given is left unset (rather than forced, as below) so
			   the travel leg just below starts here directly instead of
			   being worked backwards from a target arrival; it is set once
			   that leg's own arrival is known, landing the visit exactly
			   there rather than the usual gap after it - the same "no gap
			   in the chain" rule the engine itself follows. */
			$trip_bootstrap = ($opens_day && empty($rows));
			if($trip_bootstrap){
				$clock=itinerary_is_accommodation($kind) ? 600 : 360;
			}else if($opens_day){
				$given=$t["day_start"];
			}
			$arrives   = null;
			$journey=itinerary_route_metadata($s);
			$target_latlng=$journey ? (string)$journey["transit_route_origin_latlng"] : (string)@$s["latlng"];
			$route_minutes=$journey ? 0 : (int)@$s["transit_route_duration"];
			$route_type=$journey ? "" : trim((string)@$s["transit_route_type"]);
			$travel_on = $route_minutes>0 || itinerary_needs_travel(@$s["travel_mode"]);
			if(trim((string)@$s["travel_mode"])!==""){ $previous_transport_mode=(string)@$s["travel_mode"]; }

			/* Getting there is its own step when we are moving them. It is
			   scheduled backwards from the stop when the traveller fixed the
			   stop's time - being told to arrive at ten and leave at ten is the
			   sort of schedule that makes an itinerary useless. */
			if($travel_on){
				/* Measured from the coordinates when we hold both, which is
				   nearly always; the flat allowance is only a fallback. */
				$leg = $route_minutes>0 ? $route_minutes : itinerary_travel_minutes($prev_latlng,$target_latlng);
				$leg_km = $route_minutes>0 ? -1 : itinerary_distance_km($prev_latlng,$target_latlng);
				if($leg<=0){ $leg=$t["travel"]; $leg_km=-1; }
				$travel_start = $given>=0 ? max(0,$given-$leg) : $clock;
				if($opens_day && $travel_start<$t["earliest_departure"]){ $travel_start=$t["earliest_departure"]; }
				$travel_end   = $travel_start + $leg;
				$arrives      = $travel_end;
				$index++;
				$rows[]=array(
					"day"=>$day, "index"=>$index, "auto"=>"travel",
					"entity_type"=>$kind, "entityid"=>(string)@$s["entityid"],
					"entity_name"=>$name,
					"itinerary"=>($prev_name!=="" ? "Travel from ".$prev_name." to ".$name : "Travel to ".$name),
					/* Worked out from how far apart the two places are, not
					   measured along a road. Marked an estimate so nothing ever
					   shows it to a traveller as a fact. */
					"category"=>"travel",
					"is_estimate"=>$route_minutes>0 ? 0 : 1,
					"duration_minutes"=>$leg,
					"travel_distance"=>$leg_km>=0 ? (int)round($leg_km) : "",
					"start_minutes"=>$travel_start,
					"end_minutes"=>$travel_end,
					"start"=>itinerary_time_str($travel_start),
					"end"=>itinerary_time_str($travel_end),
					"travel_mode"=>$route_type!=="" ? $route_type : (string)@$s["travel_mode"],
					"destination_transport_mode"=>"",
					"latlng"=>(string)@$s["latlng"], "notes"=>"", "activities"=>array(),
				);
				$clock = $travel_end + $t["gap"];
			}
			if($trip_bootstrap && $arrives!==null){ $given=$arrives; }

			/* When the stop itself happens. A time the traveller gave always
			   wins; otherwise the shape of the thing decides. */
			if($given>=0){
				/* A requested clock time is honoured where it fits. When it clashes
				   with travel or the preceding activity, retain the booking but move
				   the stop to the first feasible minute instead of persisting two
				   activities in the same time slot. */
				$floor=$arrives!==null ? $arrives : $clock; /* after a drive they are simply there; the gap only separates activities */
				if($given<$floor){
					$warnings[]=array(
						"kind"=>"overlap", "day"=>$day,
						"requested"=>itinerary_time_str($given),
						"available"=>itinerary_time_str($floor),
						"entity_name"=>$name
					);
				}
				$start=max($floor,$given);
			}else{
				/* Everything follows the stop before it.

				   A park used to be shifted to a morning or an evening drive
				   when no time was given, which opened a two-and-a-half hour
				   hole in the middle of an afternoon and - worse - disagreed
				   with the app, whose preview runs stops one after another. A
				   park is already given a park's length; it does not also need
				   a park's hour imposed on it. Somebody who wants the evening
				   drive can still say so, and their time is honoured above. */
				$start = $clock;
			}

			/* The traveller's own length always wins, and is never recomputed -
			   recalculation moves what comes after it, it does not undo it. */
			$asked=(int)@$s["duration_minutes"];
			$edited=$asked>0 && !empty(@$s["is_user_modified"]);
			if(itinerary_is_transit_point($kind)){
				/* A terminal is an endpoint for a journey, not a sightseeing visit. */
				$duration=$journey ? (int)$journey["transit_route_duration"] : 0; $edited=$journey ? 1 : 0;
			}else if($asked>0){
				$duration=$asked;
			}else{
				$duration=itinerary_suggested_duration($kind,@$s["sub_type"],$name,$only_site);
			}
			$end = $start + $duration;
			/* A length nobody chose is kept inside the site day rather than left to
			   run into the night, when enough of the day remains to be worth it. */
			if(!$edited && $end>$t["site_day_end"]){
				$room=$t["site_day_end"]-$start;
				if($room>=$t["min_visit"]){ $duration=$room-($room%15); $end=$start+$duration; }
			}

			/* Reported, never trimmed. A day that ends at seven is the
			   traveller's to fix - silently making it end at six loses the
			   thing they just asked for. */
			if($end > $t["site_day_end"]){
				$warnings[]=array(
					"kind"=>"overflow", "day"=>$day,
					"ends"=>itinerary_time_str($end),
					"ends_minutes"=>$end,
					"past_midnight"=>$end>=24*60?1:0,
					"recommended"=>itinerary_time_str($t["site_day_end"]),
					"entity_name"=>$name,
				);
			}

			$index++;
			$rows[]=array(
				"day"=>$day, "index"=>$index, "auto"=>"",
				"entity_type"=>$kind, "entityid"=>(string)@$s["entityid"],
				"entity_name"=>$name,
				"itinerary"=>(string)@$s["notes"]!=="" ? (string)$s["notes"] : $name,
				"start"=>itinerary_time_str($start),
				"end"=>itinerary_time_str($end),
				"travel_mode"=>(string)@$s["travel_mode"],
				"destination_transport_mode"=>(string)@$s["destination_transport_mode"],
				"latlng"=>(string)@$s["latlng"],
				"notes"=>(string)@$s["notes"],
				"activities"=>is_array(@$s["activities"]) ? $s["activities"] : array(),
				"room_type"=>(string)@$s["room_type"],
				"boarding_type"=>(string)@$s["boarding_type"],
				"rooms"=>is_array(@$s["rooms"]) ? $s["rooms"] : array(),
				"days"=>max(1,(int)@$s["days"]),
				"category"=>itinerary_category($kind,@$s["sub_type"],$name),
				"start_minutes"=>$start,
				"end_minutes"=>$end,
				"duration_minutes"=>$duration,
				"is_accommodation"=>0,
				"is_default_duration"=>$edited?0:1,
				"is_user_modified"=>$edited?1:0,
				"transit_route_id"=>(int)@$s["transit_route_id"],
				"transit_route_type"=>$route_type,
				"transit_route_duration"=>$route_minutes,
			);
			if($journey){ $rows[sizeof($rows)-1]=array_merge($rows[sizeof($rows)-1],$journey); }
			$clock = $end + $t["gap"];
			$prev_latlng = (string)@$s["latlng"]!=="" ? (string)$s["latlng"] : $prev_latlng;
			$prev_name = $name;
		}

		/* The stays, under the day they begin. A stay spans nights rather than
		   hours: it checks in on its first afternoon and checks out on the
		   morning after its last night, and it never touches the clock the
		   day's visits are running on. */
		foreach($stays as $s){
			$nights = max(1,(int)@$s["days"]);
			$name   = (string)@$s["entity_name"];
			$given  = itinerary_time_minutes(@$s["start_time"]);
			/* A hotel as the trip's very first stop (no visits, no pick-up):
			   nothing before it to chain from, so it opens at a sensible
			   hour for its own kind rather than the day's default one. */
			if(empty($rows) && $given<0){ $clock=600; }

			if(itinerary_needs_travel(@$s["travel_mode"])){
				/* Measured from the coordinates when we hold both, which is
				   nearly always; the flat allowance is only a fallback. */
				$leg = itinerary_travel_minutes($prev_latlng,(string)@$s["latlng"]);
				$leg_km = itinerary_distance_km($prev_latlng,(string)@$s["latlng"]);
				if($leg<=0){ $leg=$t["travel"]; $leg_km=-1; }
				$travel_start = $given>=0 ? max(0,$given-$leg) : $clock;
				$travel_end   = $travel_start + $leg;
				$index++;
				$rows[]=array(
					"day"=>$day, "index"=>$index, "auto"=>"travel",
					"entity_type"=>strtolower((string)@$s["entity_type"]),
					"entityid"=>(string)@$s["entityid"], "entity_name"=>$name,
					"itinerary"=>($prev_name!=="" ? "Travel from ".$prev_name." to ".$name : "Travel to ".$name),
					/* Worked out from how far apart the two places are, not
					   measured along a road. Marked an estimate so nothing ever
					   shows it to a traveller as a fact. */
					"category"=>"travel",
					"is_estimate"=>1,
					"duration_minutes"=>$leg,
					"travel_distance"=>$leg_km>=0 ? (int)round($leg_km) : "",
					"start_minutes"=>$travel_start,
					"end_minutes"=>$travel_end,
					"start"=>itinerary_time_str($travel_start),
					"end"=>itinerary_time_str($travel_end),
					"travel_mode"=>(string)@$s["travel_mode"],
					"destination_transport_mode"=>"",
					"latlng"=>(string)@$s["latlng"], "notes"=>"", "activities"=>array(),
				);
				$clock = $travel_end + $t["gap"];
			}

			/* Check-in is the later of the standard hour and the hour they
			   actually get there - nobody checks in at two while still out. */
			$in  = $given>=0 ? $given : max($clock,$t["hotel_checkin"]);
			$out = $t["hotel_checkout"];

			$check_in_date=""; $check_out_date="";
			if($trip_start>0){
				$check_in_date  = date("Y-m-d",strtotime("+".($day-1)." day",$trip_start));
				$check_out_date = date("Y-m-d",strtotime("+".($day-1+$nights)." day",$trip_start));
			}

			$index++;
			$rows[]=array(
				"day"=>$day, "index"=>$index, "auto"=>"",
				"entity_type"=>strtolower((string)@$s["entity_type"]),
				"entityid"=>(string)@$s["entityid"],
				"entity_name"=>$name,
				"itinerary"=>(string)@$s["notes"]!=="" ? (string)$s["notes"] : $name,
				"start"=>itinerary_time_str($in),
				"end"=>itinerary_time_str($out),
				"travel_mode"=>(string)@$s["travel_mode"],
				"destination_transport_mode"=>(string)@$s["destination_transport_mode"],
				"latlng"=>(string)@$s["latlng"],
				"notes"=>(string)@$s["notes"],
				"activities"=>is_array(@$s["activities"]) ? $s["activities"] : array(),
				"room_type"=>(string)@$s["room_type"],
				"boarding_type"=>(string)@$s["boarding_type"],
				"rooms"=>is_array(@$s["rooms"]) ? $s["rooms"] : array(),
				"days"=>$nights,
				"category"=>"accommodation",
				"start_minutes"=>$in,
				"end_minutes"=>$out,
				"duration_minutes"=>0,
				"is_accommodation"=>1,
				"is_default_duration"=>$given>=0?0:1,
				"is_user_modified"=>$given>=0?1:0,
				"stay_nights"=>$nights,
				"check_in_date"=>$check_in_date,
				"check_out_date"=>$check_out_date,
			);
			$prev_latlng = (string)@$s["latlng"]!=="" ? (string)$s["latlng"] : $prev_latlng;
			$prev_name = $name;
		}

		/* The drop-off closes the last day, for the same reason the pick-up
		   opens the first. */
		if($day==$total_days && @$context["dropoff_required"]){
			$point=trim((string)@$context["dropoff_point"]);
			if($point===""){ $point="the agreed drop-off point"; }
			$start = $index==0 ? $t["day_start"] : $clock;
			$index++;
			$rows[]=array(
				"day"=>$day, "index"=>$index, "auto"=>"dropoff",
				"entity_type"=>"Departure", "entityid"=>"", "entity_name"=>$point,
				"itinerary"=>"Drop off at ".$point,
				"start"=>itinerary_time_str($start),
				"end"=>itinerary_time_str($start+$t["transfer"]),
				"travel_mode"=>($previous_transport_mode!=="" ? $previous_transport_mode : (string)@$context["departure_mode"]),
				"destination_transport_mode"=>"",
				"latlng"=>"", "notes"=>"", "activities"=>array(),
			);
		}
	}

	return $rows;
}

/* ---------------------------------------------------------------------------
   The seat plan, drawn.

   `vehicle.seating` is a character grid, one row per line: '0' a passenger
   seat, 'x' the space between seats, '3' the driver. Three surfaces show it -
   the app in Dart, the traveller site, and now the portal - and they have to
   agree about which seat is number 7 or the picture stops being useful.

   This is the PHP half, in one place rather than one copy per site. The two
   callers differ only in where they serve the icons from and whether they
   translate the labels, so those are parameters.
   --------------------------------------------------------------------------- */

/* Rows, cleaned up. The column stores CRLF, so a stray carriage return would
   become a phantom cell at the end of every row. A field holding only spacing
   describes no vehicle and counts as no plan at all. */
function seat_plan_rows($plan)
{
	$plan=str_replace(array("\r\n","\r"),"\n",(string)$plan);
	$rows=array();
	foreach(explode("\n",$plan) as $line){
		$line=rtrim($line);
		if(trim($line)===""){ continue; }
		$rows[]=$line;
	}
	foreach($rows as $line){
		if(strpos($line,"0")!==false||strpos($line,"3")!==false){ return $rows; }
	}
	return array();
}

function seat_plan_has($plan){ return sizeof(seat_plan_rows($plan))>0; }

/* Draw it.

   $status maps seat number to 'booked' | 'occupied' | 'reserved'; seats absent
   from it are free. $img_base is where the four seat icons are served from for
   the calling site. $tr is an optional translator for the labels. */
function seat_plan_html($plan,$status=array(),$capacity="",$img_base="images/",$tr=null)
{
	$rows=seat_plan_rows($plan);
	if(sizeof($rows)==0){ return ""; }

	$t = is_callable($tr) ? $tr : function($x){ return $x; };
	$e = function($x){ return htmlspecialchars((string)$x,ENT_QUOTES,"UTF-8"); };

	$art=array(
		"empty"    =>array("seat_empty.png","Available"),
		"booked"   =>array("seat_booked.png","Booked"),
		"reserved" =>array("seat_reserved.png","Reserved"),
		"occupied" =>array("seat_occupied.png","Occupied"),
	);

	$columns=0;
	foreach($rows as $line){ if(strlen($line)>$columns){ $columns=strlen($line); } }

	/* Cells shrink to fit the widest row rather than scrolling sideways - a
	   plan you have to pan across is no easier to read than the string was. */
	$size=(int)floor(300/max($columns,1));
	if($size>40){ $size=40; }
	if($size<18){ $size=18; }

	$seat=0; $shown=array(); $has_driver=false;
	$out ='<div style="display:inline-block;background:#f6f6f6;border:1px solid #e2e2e2;'
	     .'border-radius:22px 22px 10px 10px;padding:12px 14px;">';
	$out.='<div style="text-align:center;font-size:10.5px;letter-spacing:.5px;color:#999;'
	     .'margin-bottom:8px;">&uarr; '.$e($t('Front of vehicle')).'</div>';

	foreach($rows as $line){
		$out.='<div style="white-space:nowrap;line-height:0;margin-bottom:5px;">';
		for($i=0;$i<$columns;$i++){
			/* Rows may be short; the missing tail is space, not an error. */
			$c = $i<strlen($line) ? substr($line,$i,1) : " ";
			if($c==="0"){
				$seat++;
				$state=isset($status[$seat]) ? (string)$status[$seat] : "empty";
				if(!isset($art[$state])){ $state="empty"; }
				$shown[$state]=true;
				$colour = $state==="empty" ? "#222" : "#fff";
				$out.='<span style="position:relative;display:inline-block;width:'.$size.'px;height:'.$size.'px;margin-right:5px;vertical-align:top;">'
				     .'<img src="'.$e($img_base.$art[$state][0]).'" alt="" style="width:'.$size.'px;height:'.$size.'px;" />'
				     .'<span style="position:absolute;left:0;right:0;top:'.(int)($size*0.24).'px;text-align:center;'
				     .'font-size:'.max(9,(int)($size*0.34)).'px;font-weight:700;line-height:1;color:'.$colour.';">'.$seat.'</span>'
				     .'</span>';
			}else if($c==="3"){
				$has_driver=true;
				/* Apart from the four sellable states on purpose: the driver's
				   seat is not one anybody can be sold. */
				$out.='<span style="display:inline-block;width:'.$size.'px;height:'.$size.'px;margin-right:5px;'
				     .'background:#3f3f3f;border-radius:'.(int)($size*0.22).'px;vertical-align:top;'
				     .'text-align:center;line-height:'.$size.'px;color:#fff;font-size:'.(int)($size*0.5).'px;">&#9679;</span>';
			}else{
				$out.='<span style="display:inline-block;width:'.$size.'px;height:'.$size.'px;margin-right:5px;vertical-align:top;"></span>';
			}
		}
		$out.='</div>';
	}
	$out.='</div>';

	/* Only the states on screen get a key: a legend listing four colours when
	   every seat is the same one invents distinctions the data cannot make. */
	$out.='<div style="margin-top:10px;font-size:11.5px;color:#666;">';
	foreach($art as $state=>$a){
		if(!isset($shown[$state])){ continue; }
		$out.='<span style="display:inline-block;margin-right:16px;white-space:nowrap;">'
		     .'<img src="'.$e($img_base.$a[0]).'" alt="" style="width:16px;height:16px;vertical-align:middle;" /> '
		     .$e($t($a[1])).'</span>';
	}
	if($has_driver){
		$out.='<span style="display:inline-block;margin-right:16px;white-space:nowrap;">'
		     .'<span style="display:inline-block;width:16px;height:16px;background:#3f3f3f;border-radius:4px;'
		     .'vertical-align:middle;"></span> '.$e($t('Driver')).'</span>';
	}
	$out.='</div>';

	$total=vehicle_plan_seats($plan);
	$out.='<p style="font-size:12px;color:#777;margin:8px 0 0;">'.$total.' '.$e($t('seats'));
	if(trim((string)$capacity)!==""){ $out.=' &middot; '.$e($t('Capacity')).' '.$e($capacity); }
	$out.='</p>';

	return $out;
}

/* ---------------------------------------------------------------------------
   The vehicle register.

   Which vehicle a booking uses lives inside the transport_details JSON on each
   itinerary leg. That is fine for one booking and hopeless across a month: to
   ask "is KCW099E free next Tuesday?" you had to read every leg of every
   booking and decode each one in PHP, which is why there has never been a
   vehicle calendar.

   So the answer is written down when the booking is confirmed, and rewritten
   at every stage change. The itinerary still decides which vehicle is
   assigned; this is a register of that decision, not a rival to it.
   --------------------------------------------------------------------------- */

/* Whether migration 023 has run. Everything below is guarded by it, so a
   portal running ahead of its migrations loses the calendar rather than the
   booking flow. */
function vehicle_register_ready()
{
	static $ready=null;
	if($ready===null){
		$ready=(int)fetchValue_query("select count(1) from information_schema.tables
			where table_schema=database() and table_name='vehicle_booking_register'","0")>0;
	}
	return $ready;
}

/* Write this booking's vehicles into the register at the given stage.

   $status is 'booked' or 'active'. Rebuilt from the itinerary each time rather
   than patched, so a vehicle swapped out during planning does not linger in the
   register holding dates it no longer needs. */
function booking_register_vehicles($reservationid,$status="booked")
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return 0; }
	if(!in_array($status,array("booked","active"),true)){ return 0; }
	if(!vehicle_register_ready()){ return 0; }

	$window=booking_travel_window($r);
	if($window["from"]===""||$window["to"]===""){ return 0; }
	$from=string_sanitize($window["from"]);
	$to  =string_sanitize($window["to"]);

	$vehicles=booking_vehicles($r);
	if(sizeof($vehicles)==0){
		/* The itinerary names no vehicle any more; the register should not
		   either. */
		fetchValue_query("delete from `vehicle_booking_register` where reservationid='$r'","");
		return 0;
	}

	$package=""; $clientid="";
	foreach(array("package_booking","package_reservation") as $tbl){
		$package =(string)fetchValue_query("select package  from `$tbl` where id='$r'","0");
		$clientid=(string)fetchValue_query("select clientid from `$tbl` where id='$r'","0");
		if(trim($package)!==""||trim($clientid)!==""){ break; }
	}
	$package =string_sanitize($package);
	$clientid=string_sanitize($clientid);
	$people  =(int)booking_traveller_count($r);
	$dated   =date("Y-m-d H:i:s");
	$st      =string_sanitize($status);

	/* Anything no longer on the itinerary goes. */
	$keep="'".implode("','",array_map('string_sanitize',$vehicles))."'";
	fetchValue_query("delete from `vehicle_booking_register`
		where reservationid='$r' and regno not in ($keep)","");

	$n=0;
	foreach($vehicles as $regno){
		$reg=string_sanitize(trim((string)$regno));
		if($reg===""){ continue; }
		$have=(int)fetchValue_query("select count(1) from `vehicle_booking_register`
			where regno='$reg' and reservationid='$r'","0");
		if($have>0){
			fetchValue_query("update `vehicle_booking_register`
				set status='$st', travel_from='$from', travel_to='$to',
				    package='$package', clientid='$clientid', travellers='$people'
				where regno='$reg' and reservationid='$r'","");
		}else{
			fetchValue_query("insert into `vehicle_booking_register`
				(regno,reservationid,status,travel_from,travel_to,package,clientid,travellers,dated)
				values ('$reg','$r','$st','$from','$to','$package','$clientid','$people','$dated')","");
		}
		$n++;
	}

	proc_log("vehicle_booking_register",$r,
		"Registered ".$n." vehicle(s) as ".$status." for ".$window["from"]." to ".$window["to"],"Booking");
	return $n;
}

/* Take this booking out of the register. */
function booking_release_vehicles($reservationid,$why="")
{
	$r=string_sanitize((string)$reservationid);
	if(!preg_match('/^[0-9]+$/',$r)){ return 0; }
	if(!vehicle_register_ready()){ return 0; }

	$n=(int)fetchValue_query("select count(1) from `vehicle_booking_register`
		where reservationid='$r'","0");
	if($n==0){ return 0; }

	fetchValue_query("delete from `vehicle_booking_register` where reservationid='$r'","");
	proc_log("vehicle_booking_register",$r,
		"Released ".$n." vehicle(s)".($why!==""?" - ".$why:""),"Booking");
	return $n;
}

/* The registrations that are busy at any point in a window.

   Overlap, not containment: a vehicle out from the 3rd to the 7th is
   unavailable to someone travelling the 6th to the 9th. An open-ended window
   means "busy at all", which is what an availability question with no dates
   should not be asked - callers pass dates. */
function vehicles_busy_between($from,$to)
{
	$out=array();
	if(!vehicle_register_ready()){ return $out; }
	$f=string_sanitize((string)$from);
	$t=string_sanitize((string)$to);
	if($f===""||$t===""){ return $out; }

	$rs=fetchValue_array("select distinct regno from `vehicle_booking_register`
		where travel_from<>'' and travel_to<>''
		  and travel_from<='$t' and travel_to>='$f'");
	foreach($rs as $row){ $out[]=(string)$row[0]; }
	return $out;
}

/* Everything booked in a window, for the calendar.

   Returned as rows of regno, from, to, status, package, travellers and booking
   id, ordered so a vehicle's year reads top to bottom. */
function vehicle_calendar_rows($from,$to,$regno="")
{
	$out=array();
	if(!vehicle_register_ready()){ return $out; }
	$f=string_sanitize((string)$from);
	$t=string_sanitize((string)$to);
	if($f===""||$t===""){ return $out; }

	$only = trim((string)$regno)!==""
		? " and regno='".string_sanitize(trim((string)$regno))."' "
		: "";

	$rs=fetchValue_array("select regno,travel_from,travel_to,status,package,travellers,reservationid
		from `vehicle_booking_register`
		where travel_from<>'' and travel_to<>''
		  and travel_from<='$t' and travel_to>='$f' $only
		order by regno asc, travel_from asc");
	foreach($rs as $row){
		$out[]=array(
			"regno"      =>(string)$row[0],
			"from"       =>(string)$row[1],
			"to"         =>(string)$row[2],
			"status"     =>(string)$row[3],
			"package"    =>(string)$row[4],
			"travellers" =>(int)$row[5],
			"reservationid"=>(string)$row[6],
		);
	}
	return $out;
}

/* ---------------------------------------------------------------------------
   Passwords.

   Every password in this system was a bare sha256 of the plaintext - no salt,
   no work factor. Two people who chose the same password had the same hash, and
   the whole table is answerable to any of the rainbow tables that exist for
   exactly this construction.

   Changing the scheme cannot mean invalidating everyone's password, so this
   verifies either form and quietly upgrades a legacy hash the next time its
   owner signs in successfully. Nobody is locked out, and the table converts
   itself as people use it.
   --------------------------------------------------------------------------- */

/* Hash a new password. */
function password_make($plain)
{
	return password_hash((string)$plain, PASSWORD_DEFAULT);
}

/* A stored value in the old scheme: 64 hex characters and nothing else.
   A modern hash starts with $2y$ or $argon2, so the two cannot be confused. */
function password_is_legacy($stored)
{
	return preg_match('/^[a-f0-9]{64}$/i', (string)$stored) === 1;
}

/* Check a password against what is stored, upgrading the old form in place.

   $clientid is what makes the upgrade possible; without it the check still
   works and the row simply stays on the old scheme until next time. */
function password_check($plain, $stored, $clientid = "")
{
	$stored = (string)$stored;
	$plain  = (string)$plain;
	if($stored === "" || $plain === ""){ return false; }

	if(password_is_legacy($stored)){
		if(!hash_equals($stored, hash('sha256', $plain))){ return false; }

		$cid = string_sanitize(trim((string)$clientid));
		if($cid !== ""){
			$fresh = string_sanitize(password_make($plain));
			fetchValue_query("update `client` set password='$fresh' where id='$cid'", "");
			proc_log("client", $cid, "Password rehashed to the current scheme on sign-in", "Security");
		}
		return true;
	}

	return password_verify($plain, $stored);
}

/* ---------------------------------------------------------------------------
   Rights administration.

   The five screens that manage users, roles and rights took their ids and
   field values straight from the URL and dropped them into SQL. A single GET -
   ?id=' or '1'='1 - emptied whichever table the page deleted from, the rights
   table included. They also wrote nothing to the log, so a grant, a deletion or
   a password reset left no trace in the one part of the portal where "who
   changed this?" matters most.

   These three helpers are what those screens now go through.
   --------------------------------------------------------------------------- */

/* A row id, or "" if it is not one.

   Every write on these screens is scoped by an id from the URL. Digits are the
   only thing a row id can be, so anything else is refused outright rather than
   escaped and hoped for. */
function row_id($value)
{
	$v = trim((string)$value);
	return preg_match('/^[0-9]+$/',$v) ? $v : "";
}

/* Whether the caller may administer rights.

   Defining rights and roles is not the same job as using the portal: a member
   of staff who could open the rights screen could rewrite the free-text value
   of any right to contain every act, then assign it to themselves. The per-user
   rights screen was already director-only; this puts the two screens that
   define rights on the same footing.

   Prints the refusal itself, so a caller is one if-statement:

       if(!rights_admin_ok("Rights settings")){ return; }   */
function rights_admin_ok($what="This screen")
{
	if(@$_SESSION['roleid']=="director"){ return true; }

	proc_log("users_rights",0,
		"Blocked non-director access to ".$what." by user ".(int)@$_SESSION["myid"],"Security");
	echo '<div class="panel-body"><h4>Not available</h4>'
		.'<p>'.htmlspecialchars($what).' may only be changed by a director.</p>'
		.'<p><a href="home.php?'.encryptGET("act=dashboard").'">Back to dashboard</a></p></div>';
	return false;
}

/* Record a change to who can do what.

   Kept separate from a bare proc_log call so every one of these lines lands in
   the same category and reads the same way in the log. */
function rights_audit($table,$id,$what)
{
	proc_log($table,$id,$what." (by user ".(int)@$_SESSION["myid"].")","Rights");
}

/* A destructive action as a POST button rather than a link.

   Deleting a right, a role or a user was a plain <a href> carrying do=del.
   Anything that fetches a URL could therefore perform it - an <img> on any page
   a signed-in director happened to visit - and csrf_guard() never saw it,
   because the guard checks POST and these were GET.

   As a form it is a POST, which means the delegated handler in dashboard.php
   attaches this session's CSRF token to it, and it cannot be triggered by
   fetching a URL. Rendered inline so a row of actions still reads as a row. */
function post_action($act,$params,$label,$confirm="",$style="")
{
	$onsubmit = $confirm!="" ? ' onsubmit="return confirm(\''.addslashes($confirm).'\');"' : '';
	echo '<form method="post" action="home.php?'.encryptGET("act=".$act).'" style="display:inline;margin:0;"'.$onsubmit.'>';
	foreach($params as $k=>$v){
		echo '<input type="hidden" name="'.htmlspecialchars($k).'" value="'.htmlspecialchars((string)$v).'">';
	}
	echo '<button type="submit" style="background:none;border:0;padding:0;cursor:pointer;'
		.'color:inherit;font:inherit;'.$style.'">'.$label.'</button></form>';
}

/* ---------------------------------------------------------------------------
   Invoices as a list of their own.

   Until now an invoice could only be reached through the reservation that
   raised it, so there was no way to ask "what is waiting to be verified?" or
   "what have we cancelled?" without opening bookings one by one. These four
   queues are the invoice lifecycle, in order, plus the archive.

   The status codes are the ones every payment path already writes:

     0        raised, not yet approved     -> pending verification
     1        approved, awaiting payment   -> pending payment
     2, 99    settled                      -> paid
     97, 98   voided                       -> cancelled

   97 is what the PayPal callback writes when an order is abandoned; 98 is the
   code the rest of the system uses for a cancelled record. Both mean the same
   thing to somebody reading a list, so they share a queue.
   --------------------------------------------------------------------------- */
function invoice_queues()
{
	return array(
		"verification" => array(
			"act"      => "view-invoices-verification",
			"label"    => "Pending verification",
			"title"    => "INVOICES PENDING VERIFICATION",
			"blurb"    => "Raised by an officer and waiting for approval.",
			"statuses" => array("0")
		),
		"payment" => array(
			"act"      => "view-invoices-payment",
			"label"    => "Pending payment",
			"title"    => "INVOICES PENDING PAYMENT",
			"blurb"    => "Approved and sent to the traveller. Money is owed.",
			"statuses" => array("1")
		),
		"paid" => array(
			"act"      => "view-invoices-paid",
			"label"    => "Paid",
			"title"    => "PAID INVOICES",
			"blurb"    => "Settled in full, by card, M-Pesa or at the counter.",
			"statuses" => array("2","99")
		),
		"cancelled" => array(
			"act"      => "view-invoices-cancelled",
			"label"    => "Cancelled",
			"title"    => "CANCELLED INVOICES",
			"blurb"    => "Voided before payment. Kept for the record.",
			"statuses" => array("97","98")
		),
		"archived" => array(
			"act"      => "view-invoices-archived",
			"label"    => "Archived",
			"title"    => "ARCHIVED INVOICES",
			"blurb"    => "Put away to keep the working queues clear. Nothing is deleted.",
			"statuses" => array()
		)
	);
}

/* Which queue an act belongs to, or "" if it is not an invoice queue. */
function invoice_queue_of($act)
{
	foreach(invoice_queues() as $key=>$q){
		if($q["act"]===$act){ return $key; }
	}
	return "";
}

/* Whether migration 021 has run.

   The pages have to work either way: a portal that fatals on a missing column
   is worse than one that cannot archive yet. Everything archive-related is
   guarded by this, so the four status queues stand on their own until the
   migration is applied. Cached per request - it is asked once per queue while
   drawing the menu. */
function invoice_archive_ready()
{
	static $ready=null;
	if($ready===null){
		$ready = (int)fetchValue_query("select count(1) from information_schema.columns
			where table_schema=database() and table_name='package_booking_invoice'
			  and column_name='archived'","0") > 0;
	}
	return $ready;
}

/* The where-clause for one queue, archive filter included.

   Archived invoices are hidden from the four working queues and are the whole
   of the fifth, so the archive flag comes first and the status list second. */
function invoice_queue_where($key)
{
	$queues = invoice_queues();
	if(!isset($queues[$key])){ return " where 1=0 "; }

	if(!invoice_archive_ready()){
		/* Before the migration there is nothing to archive and nothing to
		   hide, so the archive queue is simply empty. */
		if($key==="archived"){ return " where 1=0 "; }
		$arch="";
	}else{
		$arch = $key==="archived"
			? " and coalesce(archived,'0')='1' "
			: " and coalesce(archived,'0')<>'1' ";
	}

	if($key==="archived"){ return " where 1=1 ".$arch; }

	$in = "'".implode("','",$queues[$key]["statuses"])."'";
	return " where status in ($in) ".$arch;
}

/* What each queue would show, for the sidebar badges. One query per queue on
   an indexed pair of columns. */
function invoice_queue_counts()
{
	$out=array();
	foreach(invoice_queues() as $key=>$q){
		$out[$key]=(int)fetchValue_query(
			"select count(1) from `package_booking_invoice` ".invoice_queue_where($key),"0");
	}
	return $out;
}

/* Archive an invoice, or put it back.

   Archiving is a filing decision, not an accounting one: the row is untouched
   apart from the flag, the totals it feeds still include it, and it can always
   be restored. That is deliberately different from booking_invoice_delete(),
   which removes the row and refuses once money has touched it.

   Returns "" on success, or the reason it was refused. */
function invoice_archive($invoiceid,$archive=true)
{
	$invoiceid = string_sanitize(trim((string)$invoiceid));
	if(!preg_match('/^[0-9]+$/',$invoiceid)){ return "Invalid invoice reference"; }
	if(!invoice_archive_ready()){ return "Archiving is not available until the database is updated"; }

	$inv = fetchValue_array("select id,invoice_no,currency,amount_due,status
		from `package_booking_invoice` where id='$invoiceid'");
	if(sizeof($inv)==0){ return "That invoice no longer exists"; }
	$inv=$inv[0];

	/* An invoice still asking for money should be settled or cancelled, not
	   filed away - archiving it would hide a debt from the only queue that
	   shows it. Paid and cancelled invoices are exactly what the archive is
	   for. */
	if($archive && in_array((string)$inv[4],array("0","1"),true)){
		return "Only paid or cancelled invoices can be archived";
	}

	$flag = $archive ? "1" : "0";
	$when = $archive ? date("Y-m-d H:i:s") : "";
	$who  = $archive ? string_sanitize((string)@$_SESSION["myid"]) : "";

	fetchValue_query("update `package_booking_invoice`
		set archived='$flag', archived_at='$when', archived_by='$who'
		where id='$invoiceid'","");

	proc_log("package_booking_invoice",$invoiceid,
		($archive?"Archived":"Restored")." invoice ".$inv[1]." (".$inv[2]." ".$inv[3].")","Invoice");
	return "";
}

function booking_invoice_delete($invoiceid)
{
	$invoiceid = string_sanitize(trim((string)$invoiceid));
	if(!preg_match('/^[0-9]+$/',$invoiceid)){ return "Invalid invoice reference"; }

	$rs = fetchValue_array("select id,invoice_no,reservationid,currency,amount_due,status,amount_paid,clientid
		from `package_booking_invoice` where id='$invoiceid'");
	if(sizeof($rs)==0){ return "Invoice not found"; }

	$inv = $rs[0];
	/* '99' is the legacy paid code older portal rows carry. */
	if((string)$inv[5]=="2" || (string)$inv[5]=="99"){ return "That invoice is paid and cannot be deleted"; }
	if((float)$inv[6] > 0){ return "That invoice has ".$inv[3]." ".$inv[6]." paid against it"; }

	/* The ledger is checked separately: a payment can be recorded before the
	   invoice row is stamped, and either one is money. */
	$ledger_ready = (int)fetchValue_query("select count(1) from information_schema.tables
		where table_schema=database() and table_name='package_invoice_payment'","0") > 0;
	if($ledger_ready){
		$paid = (int)fetchValue_query("select count(1) from `package_invoice_payment`
			where invoiceid='$invoiceid'","0");
		if($paid>0){ return "That invoice has payments recorded against it"; }
	}

	/* Scoped to an unpaid row, so a payment landing between the check and the
	   delete leaves the invoice standing. */
	fetchValue_query("delete from `package_booking_invoice`
		where id='$invoiceid' and status not in ('2','99') and (amount_paid is null or amount_paid<=0)","");

	$gone = (int)fetchValue_query("select count(1) from `package_booking_invoice` where id='$invoiceid'","0")==0;
	if(!$gone){ return "That invoice could not be deleted"; }

	proc_log("package_booking_invoice",$invoiceid,
		"Deleted unpaid invoice ".$inv[1]." (".$inv[3]." ".$inv[4].")","Invoice");

	/* Told, and emailed, for the same reason raising one is: it was a request
	   for money, and somebody who saw it may already be arranging to pay.
	   Withdrawing it quietly is how a traveller pays an invoice that no
	   longer exists. The invoice id is deliberately not attached - the row
	   is gone, and a notification that opens nothing is worse than one that
	   simply explains itself. */
	notify_client($inv[7],"invoice","An invoice was cancelled",
		"Invoice ".$inv[1]." for ".$inv[3]." ".format_money($inv[4],$inv[3])
		." has been removed from your booking. You do not need to pay it. "
		."Please contact us if you have already paid or have any question.",
		$inv[2],"",true);

	return "";
}

/* Money is stored to the minor unit for most currencies but quoted whole for
   KES, so format to the convention the currency actually uses. */
function format_money($amount,$currency)
{
	$dp = strtoupper(trim((string)$currency))=="KES" ? 0 : 2;
	return number_format((float)$amount,$dp,'.','');
}

/* Present an invoice figure in the currency the client chose in the app.

   Display only. The invoice keeps its own currency and amount, which is what
   PayPal is charged and what M-Pesa checks against - converting the payable
   figure would let a rate change alter what somebody owes. This exists so a
   client who reads prices in KES is not shown a USD total labelled "KES".

   Returns array(currency, amount, rate). When no conversion applies, or no
   rate is configured for the pair, the original currency and amount come back
   with rate 1, so callers can always render these fields unconditionally. */
function invoice_display_amount($amount,$invoice_currency,$clientid)
{
	$invoice_currency=strtoupper(trim((string)$invoice_currency));
	$original=array(
		"currency"=>$invoice_currency,
		"amount"=>format_money($amount,$invoice_currency),
		"rate"=>"1"
	);
	if($invoice_currency=="" || trim((string)$clientid)==""){ return $original; }

	$wanted=strtoupper(trim((string)fetchValue_query("select currency from `client_currency` where clientid='$clientid'",0)));
	if($wanted=="" || $wanted==$invoice_currency){ return $original; }

	$rate=exchange_rate($invoice_currency,$wanted);
	if($rate<=0){
		/* No rate on file. Showing an unconverted number under the other
		   currency's name would be worse than showing no conversion. */
		return $original;
	}

	return array(
		"currency"=>$wanted,
		"amount"=>format_money((float)$amount*$rate,$wanted),
		"rate"=>rtrim(rtrim(number_format($rate,6,'.',''),'0'),'.')
	);
}

/* Load a booking invoice, but only if it belongs to this client.

   An invoice hangs off either package_booking (already promoted) or
   package_reservation (not yet), so both are tried. Returns the invoice row
   (same column order as the callers expect) or array() when the invoice does
   not exist or belongs to somebody else. An empty $clientid never matches -
   an unrecognised device must not reach anyone's invoice.

   Columns: 0 id, 1 reservationid, 2 invoice_no, 3 dated, 4 currency,
            5 amount_due, 6 status, 7 amount_paid, 8 tourist, 9 payer_names,
            10 date_paid, 11 method, 12 invoiced_amount, 13 tax_amount */
function booking_invoice_for_client($invoiceid,$clientid)
{
	$invoiceid=trim((string)$invoiceid);
	$clientid=trim((string)$clientid);
	if(!preg_match('/^[0-9]+$/',$invoiceid) || $clientid==""){ return array(); }

	$cols="i.id,i.reservationid,i.invoice_no,i.dated,i.currency,i.amount_due,i.status,i.amount_paid,
	       i.tourist,i.payer_names,i.date_paid,i.method,i.invoiced_amount,i.tax_amount";

	$rs=fetchValue_array("SELECT $cols FROM `package_booking_invoice` i
		INNER JOIN `package_booking` pb ON pb.id=i.reservationid
		WHERE i.id='$invoiceid' AND pb.clientid='$clientid'");
	if(sizeof($rs)>0){ return $rs; }

	return fetchValue_array("SELECT $cols FROM `package_booking_invoice` i
		INNER JOIN `package_reservation` pr ON pr.id=i.reservationid
		WHERE i.id='$invoiceid' AND pr.clientid='$clientid'");
}

/* One call against the PayPal Orders API with a bearer token.
   Returns the decoded body, or array() when the call could not be made. */
function paypal_orders_api($baseurl,$method,$path,$token,$body="")
{
	$curl = curl_init();
	$opts = array(
		CURLOPT_URL => $baseurl . $path,
		CURLOPT_RETURNTRANSFER => true,
		CURLOPT_TIMEOUT => 30,
		CURLOPT_HTTPHEADER => array(
			"Authorization: Bearer $token",
			"Content-Type: application/json"
		)
	);
	if($method=="POST"){
		$opts[CURLOPT_POST]=true;
		$opts[CURLOPT_POSTFIELDS]= $body!="" ? $body : "{}";
	}
	curl_setopt_array($curl,$opts);
	$response = curl_exec($curl);
	/* Kept, because a refused call returns a perfectly valid JSON error body and
	   without the code there is no way to tell it from a successful one. */
	$http = (int)curl_getinfo($curl,CURLINFO_HTTP_CODE);
	$err  = curl_error($curl);
	curl_close($curl);
	if($response===false){ return array("_http"=>$http,"_curl"=>$err); }
	$decoded = @json_decode($response,true);
	if(!is_array($decoded)){ return array("_http"=>$http); }
	$decoded["_http"] = $http;
	return $decoded;
}

/* What PayPal said went wrong, in one line fit for a log and a support call. */
function paypal_api_problem($resp)
{
	$bits = array();
	if(@$resp["name"]!=""){ $bits[] = (string)$resp["name"]; }
	if(@$resp["details"][0]["issue"]!=""){ $bits[] = (string)$resp["details"][0]["issue"]; }
	if(@$resp["details"][0]["description"]!=""){ $bits[] = (string)$resp["details"][0]["description"]; }
	elseif(@$resp["message"]!=""){ $bits[] = (string)$resp["message"]; }
	if(@$resp["_curl"]!=""){ $bits[] = "curl: ".(string)$resp["_curl"]; }
	if(@$resp["_http"]!=""){ $bits[] = "HTTP ".(string)$resp["_http"]; }
	if(sizeof($bits)==0){ return "no response from PayPal"; }
	return implode(" - ", $bits);
}

/* Settle a PayPal order and prove it actually paid for this invoice.

   The payer's browser returns to us with ?token=<order id> once they approve,
   but approval is not payment - the order still has to be captured server
   side, and the captured figure checked against the invoice, before anything
   is marked paid. Nothing in the incoming request is trusted: a caller who
   invents a token, replays another invoice's order, or underpays fails one of
   the checks below.

   Returns array(ok, reason, amount, currency, capture_id). */
/* The currencies PayPal will settle in.

   KES is deliberately absent - PayPal does not support it, and an order raised
   in it comes back 422 CURRENCY_NOT_SUPPORTED. Kenyan-shilling invoices are an
   M-Pesa job. Source: developer.paypal.com currency-codes. */
/* Whether migration 016 has been run here.

   Under PHP 8 a query against a missing table is a fatal, not an empty result,
   so every read below is gated on this. Without it an install that has the code
   but not the migration answers the app with an HTML stack trace, which it can
   only read as "closed" - which is exactly how this hid the first time. */
function trip_talk_tables_ready()
{
	static $ready = null;
	if($ready !== null){ return $ready; }
	$n = (int)fetchValue_query("select count(1) from information_schema.tables
		where table_schema=database()
		  and table_name in ('trip_talk','client_position')","0");
	$ready = ($n >= 2);
	return $ready;
}

/* Wildlife sightings shared between guides in the same park. */

function park_sighting_tables_ready()
{
	static $ready = null;
	if($ready !== null){ return $ready; }
	$n = (int)fetchValue_query("select count(1) from information_schema.tables
		where table_schema=database()
		  and table_name in ('park_sighting','park_sighting_photo')","0");
	$ready = ($n >= 2);
	return $ready;
}

/* The Ant Media signalling endpoint for the walkie-talkie.

   Ant Media runs on this same host; 5443 is its TLS port. Defined here rather
   than in the app so the address can move without shipping a new build. */
if(!defined("WALKIE_WS_URL")){
	define("WALKIE_WS_URL", "wss://supersoko.co.ke:5443/LiveApp/websocket");
}

/* Whether migration 019 has been run. */
function park_sighting_has_title()
{
	static $has = null;
	if($has !== null){ return $has; }
	$has = (int)fetchValue_query("select count(1) from information_schema.columns
		where table_schema=database() and table_name='park_sighting'
		  and column_name='title'","0") > 0;
	return $has;
}

/* The booking a guide is currently out on, or "" if they are not.

   Announcing is limited to guides actually working a trip: the board is a
   working tool for vehicles in the park that day, and a guide sitting at home
   has nothing to contribute to it. Status 3 is a trip that has started. */
function guide_active_booking($clientid)
{
	$cid = string_sanitize((string)$clientid);
	if($cid===""){ return ""; }
	return (string)fetchValue_query("select id from `package_booking`
		where hostid='$cid' and status='3' order by id desc",0);
}

/* Straight-line kilometres between two points.

   Haversine rather than a bounding box, because the feed sorts by distance and
   a box gives a guide a sighting 40km east ahead of one 5km north. */
function park_sighting_distance_km($lat1,$lng1,$lat2,$lng2)
{
	$earth = 6371.0;
	$dLat = deg2rad((float)$lat2 - (float)$lat1);
	$dLng = deg2rad((float)$lng2 - (float)$lng1);
	$a = sin($dLat/2) * sin($dLat/2)
	   + cos(deg2rad((float)$lat1)) * cos(deg2rad((float)$lat2))
	   * sin($dLng/2) * sin($dLng/2);
	return $earth * 2 * atan2(sqrt($a), sqrt(1-$a));
}

/* The nearest known site, purely as a label a guide will recognise.

   `site.latlng` is a "lat,lng" string. Anything further than 60km away is not
   the park they are in, so the label is left empty rather than guessed. */
function park_sighting_nearest_park($lat,$lng)
{
	$rows = @fetchValue_array("select name,latlng from `site` where latlng<>''");
	$best = ""; $bestKm = 60.0;
	foreach($rows as $row){
		$parts = explode(",", (string)$row[1]);
		if(sizeof($parts) < 2){ continue; }
		$km = park_sighting_distance_km($lat,$lng,trim($parts[0]),trim($parts[1]));
		if($km < $bestKm){ $bestKm = $km; $best = (string)$row[0]; }
	}
	return trim($best);
}

/* Removes one sighting: its photo rows and the files behind them.

   Shared, so a guide deleting from the app and staff deleting from the portal
   leave the same nothing behind - the alternative is orphaned files that only
   the nightly purge would have caught, and only if the row were still there. */
function park_sighting_delete($sightingid)
{
	$sid = string_sanitize((string)$sightingid);
	if(!preg_match('/^[0-9]+$/',$sid)){ return false; }
	if(!park_sighting_tables_ready()){ return false; }

	$photos = fetchValue_array("select file_path from `park_sighting_photo`
		where sightingid='$sid'");
	foreach($photos as $photo){
		/* basename, so a stored path can only ever name a file inside the
		   sightings folder. */
		$path = __DIR__."/../media/sightings/".basename((string)$photo[0]);
		if(is_file($path)){ @unlink($path); }
	}
	fetchValue_query("delete from `park_sighting_photo` where sightingid='$sid'","");
	fetchValue_query("delete from `park_sighting` where id='$sid'","");
	return true;
}

/* Drops everything from a previous day, photos and files included.

   Done on read rather than on a schedule: there is no cron on this host, and a
   sighting board that quietly keeps yesterday's leopard is worse than one that
   spends a moment tidying when somebody opens it. */
function park_sighting_purge_old()
{
	if(!park_sighting_tables_ready()){ return; }

	$stale = fetchValue_array("select id from `park_sighting`
		where sighting_date < curdate()");
	if(sizeof($stale)==0){ return; }

	foreach($stale as $row){
		$sid = string_sanitize((string)$row[0]);
		$photos = fetchValue_array("select file_path from `park_sighting_photo`
			where sightingid='$sid'");
		foreach($photos as $photo){
			$path = __DIR__."/../media/sightings/".basename((string)$photo[0]);
			if(is_file($path)){ @unlink($path); }
		}
		fetchValue_query("delete from `park_sighting_photo` where sightingid='$sid'","");
	}
	fetchValue_query("delete from `park_sighting` where sighting_date < curdate()","");
}

/* Whether migration 017 has been run - the column that separates a van
   announcement from a turn addressed to one traveller. Checked rather than
   assumed, for the same reason as the tables above. */
function trip_talk_has_kind()
{
	static $has = null;
	if($has !== null){ return $has; }
	$has = (int)fetchValue_query("select count(1) from information_schema.columns
		where table_schema=database() and table_name='trip_talk'
		  and column_name='kind'","0") > 0;
	return $has;
}

/* Is translated push-to-talk open on this booking right now?

   Three things have to hold, and the caller is told which one failed so the
   app can say something useful rather than greying out a button:

     - the booking is active (status 3), not merely confirmed or finished
     - a leg of its itinerary is actually in progress
     - the traveller's last reported position is inside Kenya

   Returns array("ok"=>bool, "reason"=>string, "reservationid"=>..,
                 "clientid"=>.., "guideid"=>..). */
function trip_talk_eligibility($reservationid,$check_position=true)
{
	$rid = string_sanitize((string)$reservationid);
	$deny = function($reason) use ($rid){
		return array("ok"=>false,"reason"=>$reason,"reservationid"=>$rid,
		             "clientid"=>"","guideid"=>"");
	};

	if(!preg_match('/^[0-9]+$/',$rid)){ return $deny("Booking not found"); }
	if(!trip_talk_tables_ready()){ return $deny("Not set up on this server yet"); }

	$rs = fetchValue_array("select id,clientid,status,coalesce(hostid,'')
		from `package_booking` where id='$rid' limit 1");
	if(sizeof($rs)==0){ return $deny("Booking not found"); }

	$clientid = (string)$rs[0][1];
	$status   = (string)$rs[0][2];
	$guideid  = (string)$rs[0][3];

	/* 3 is a trip that has started. Before that there is nothing to talk
	   about on the road, and after it the guide has moved on. */
	if($status!=="3"){
		return $deny("This is only available while the trip is running");
	}

	$legs = (int)fetchValue_query("select count(1)
		from `package_booking_itinerary_progress`
		where reservationid='$rid' and status='in_progress'","0");
	if($legs<1){
		return $deny("Available once the guide starts a stop on the itinerary");
	}

	if($check_position && !client_is_in_kenya($clientid)){
		return $deny("Available while the traveller is in Kenya");
	}

	return array("ok"=>true,"reason"=>"","reservationid"=>$rid,
	             "clientid"=>$clientid,"guideid"=>$guideid);
}

/* Whether the traveller's last reported position sits inside Kenya.

   A bounding box, not a border: it takes in slivers of the neighbouring
   countries. That is the right trade for this - the check exists to stop the
   feature running up someone's roaming bill from another continent, not to
   adjudicate a frontier. A position older than a day is not trusted, and a
   client who has never reported one fails closed. */
function client_is_in_kenya($clientid)
{
	$cid = string_sanitize((string)$clientid);
	if($cid===""){ return false; }
	if(!trip_talk_tables_ready()){ return false; }

	$rs = fetchValue_array("select latitude,longitude,reported_at
		from `client_position` where clientid='$cid' limit 1");
	if(sizeof($rs)==0){ return false; }

	$lat = (float)$rs[0][0];
	$lng = (float)$rs[0][1];
	$at  = strtotime((string)$rs[0][2]);

	if($at===false || $at < strtotime("-1 day")){ return false; }
	if($lat==0.0 && $lng==0.0){ return false; }

	return ($lat >= -4.72 && $lat <= 5.51 && $lng >= 33.90 && $lng <= 41.92);
}

/* Translate one line for the reader.

   Talk is stored in the language it was spoken in and translated on the way
   out, so a reader who switches language sees the whole thread in the new one.
   LibreTranslate runs on this host; if it is down or slow the original text is
   returned rather than nothing - a message in the wrong language beats a blank
   bubble. */
function trip_talk_translate($text, $from, $to)
{
	$text = (string)$text;
	$from = strtolower(substr(trim((string)$from),0,5));
	$to   = strtolower(substr(trim((string)$to),0,5));

	if(trim($text)==="" || $from===$to || $to===""){ return $text; }

	$payload = json_encode(array("q"=>$text,"source"=>$from,"target"=>$to,"format"=>"text"));

	$curl = curl_init();
	curl_setopt_array($curl, array(
		CURLOPT_URL            => "http://127.0.0.1:5000/translate",
		CURLOPT_RETURNTRANSFER => true,
		CURLOPT_POST           => true,
		CURLOPT_HTTPHEADER     => array("Content-Type: application/json"),
		CURLOPT_POSTFIELDS     => $payload,
		/* Short, because a guide is holding a phone waiting for this. */
		CURLOPT_TIMEOUT        => 6,
		CURLOPT_CONNECTTIMEOUT => 2,
	));
	$response = curl_exec($curl);
	$code     = (int)curl_getinfo($curl,CURLINFO_HTTP_CODE);
	curl_close($curl);

	if($code!==200){ return $text; }
	$decoded = @json_decode($response,true);
	$out = (string)@$decoded["translatedText"];
	return trim($out)==="" ? $text : $out;
}

/* The language a client reads in, defaulting to English. */
function client_language($clientid)
{
	$cid = string_sanitize((string)$clientid);
	if($cid===""){ return "en"; }
	$has = (int)fetchValue_query("select count(1) from information_schema.tables
		where table_schema=database() and table_name='client_language'","0");
	if($has<1){ return "en"; }
	$lang = (string)fetchValue_query("select language from `client_language`
		where clientid='$cid' limit 1",0);
	return trim($lang)==="" ? "en" : $lang;
}

/* Activity names for one itinerary leg.

   `destination_activities` is stored as a JSON list of {id,name} - and the name
   is written as the id, so a row reads [{"id":"16","name":"16"}]. The guide app
   printed that JSON verbatim. The real names live in `hotel_activity` or
   `site_activity`, chosen by what the destination is. */
function itinerary_activity_names($raw, $destination_type)
{
	$raw = trim((string)$raw);
	if($raw==="" || $raw==="[]"){ return ""; }

	$list = @json_decode($raw, true);
	/* Older rows hold a plain comma separated string rather than JSON - it is
	   already readable, so it is passed through untouched. */
	if(!is_array($list)){ return $raw; }

	$table = strtolower(trim((string)$destination_type))==="hotel"
		? "hotel_activity" : "site_activity";

	$names = array();
	foreach($list as $entry){
		if(is_array($entry)){
			$id   = trim((string)@$entry["id"]);
			$name = trim((string)@$entry["name"]);
		}else{
			$id   = trim((string)$entry);
			$name = "";
		}

		$resolved = "";
		if(preg_match('/^[0-9]+$/',$id)){
			$resolved = (string)fetchValue_query(
				"select name from `$table` where id='".string_sanitize($id)."'",0);
		}
		/* The stored name is the id on every current row, so it is a fallback
		   only when the lookup found nothing and it says something else. */
		if($resolved==="" && $name!=="" && $name!==$id){ $resolved = $name; }
		if($resolved!==""){ $names[$resolved] = $resolved; }
	}
	return implode(", ", array_values($names));
}

function paypal_supported_currencies()
{
	return array(
		"AUD","BRL","CAD","CNY","CZK","DKK","EUR","HKD","HUF","ILS","JPY","MYR",
		"MXN","TWD","NZD","NOK","PHP","PLN","GBP","RUB","SGD","SEK","CHF","THB","USD"
	);
}

function paypal_settle_order($baseurl,$clientid,$secret,$orderid,$invoiceid,$expected_amount,$expected_currency)
{
	$fail = function($reason){
		return array("ok"=>false,"reason"=>$reason,"amount"=>"","currency"=>"","capture_id"=>"");
	};

	if(!preg_match('/^[A-Za-z0-9_-]{5,64}$/',(string)$orderid)){
		return $fail("Malformed order token");
	}

	$token = getPaypalAccessToken($baseurl,$clientid,$secret);
	if(trim((string)$token)==""){
		return $fail("Could not authenticate with PayPal");
	}

	$order = paypal_orders_api($baseurl,"GET","/v2/checkout/orders/".rawurlencode($orderid),$token);
	if(!isset($order["status"])){
		return $fail("Order not found at PayPal");
	}

	/* APPROVED means the payer said yes and the money has not moved yet.
	   COMPLETED means an earlier run of this callback already captured it. */
	if($order["status"]=="APPROVED"){
		$captured = paypal_orders_api($baseurl,"POST","/v2/checkout/orders/".rawurlencode($orderid)."/capture",$token);
		/* A refused capture answers with PayPal's error object, which carries no
		   "status" at all. Overwriting $order with it reported "Payment not
		   completed ()" - empty brackets, naming neither the problem nor the
		   fix, and reading as though the payer had walked away when in fact
		   they had approved and it was the capture that failed. */
		if(!isset($captured["status"])){
			return $fail("PayPal refused the capture: ".paypal_api_problem($captured));
		}
		$order = $captured;
	}
	if(@$order["status"]!="COMPLETED"){
		return $fail("Payment not completed (".@$order["status"].")");
	}

	$unit = @$order["purchase_units"][0];
	if(!is_array($unit)){
		return $fail("Order carries no purchase unit");
	}

	/* create_paypal_order stamps our invoice id onto the purchase unit, so this
	   is the check that stops an order raised for one invoice settling another. */
	/* PayPal echoes our reference in more than one place, and which of them
	   a capture response carries is not guaranteed - reading only the unit
	   invoice_id refused captures that had in fact succeeded, taking the
	   money and leaving the invoice unpaid. invoice_id is now unique per
	   attempt (see create_paypal_order) so it matches on the part before
	   the dash; custom_id holds the invoice id outright; and an order
	   raised before that change carries the bare id, which still passes. */
	$cap = @$unit["payments"]["captures"][0];
	$matched = false;
	$seen = array();
	foreach(array(@$unit["custom_id"],@$cap["custom_id"],
		@$unit["invoice_id"],@$cap["invoice_id"]) as $ref){
		$ref = (string)$ref;
		if($ref==""){ continue; }
		$seen[] = $ref;
		$dash = strpos($ref,"-");
		$base = $dash!==false ? substr($ref,0,$dash) : $ref;
		if($base === (string)$invoiceid){ $matched = true; break; }
	}
	if(!$matched){
		/* Naming what was found: "different invoice" alone gave no way to
		   tell a real mismatch from PayPal not echoing the field at all. */
		return $fail("Order belongs to a different invoice (found: "
			.(sizeof($seen)>0 ? implode(", ",$seen) : "no reference on the order").")");
	}

	$capture = @$unit["payments"]["captures"][0];
	if(!is_array($capture) || @$capture["status"]!="COMPLETED"){
		return $fail("No completed capture on the order");
	}

	$paid_amount   = (float)@$capture["amount"]["value"];
	$paid_currency = (string)@$capture["amount"]["currency_code"];

	if($expected_currency!="" && strtoupper($paid_currency)!==strtoupper($expected_currency)){
		return $fail("Paid in $paid_currency, invoiced in $expected_currency");
	}
	/* Tolerance absorbs the cent of rounding number_format can introduce when
	   the order is raised. */
	if($paid_amount + 0.01 < (float)$expected_amount){
		return $fail("Paid $paid_amount against $expected_amount due");
	}

	return array(
		"ok"=>true,
		"reason"=>"",
		"amount"=>number_format($paid_amount,2,'.',''),
		"currency"=>$paid_currency,
		"capture_id"=>(string)@$capture["id"]
	);
}


/* Which parts of a reservation were actually requested.

   Decided by what the booking asked for rather than by the kind of booking:
   a package with no hotel in its itinerary has no hotel to price, just as a
   hotel amenity has no transport. confirmation_status cannot answer this on
   its own, because an amenity is saved with the package-only steps already
   set to "1" so the can-book gate passes.

   The reservation details page and the payment confirmation page both ask
   this question, and they must not drift apart - a section priced on one
   page and dashed on the other is worse than either answer alone. */
/* Keep the route chain internally consistent after an editor save or reorder.
   The next stop must start where the prior Hotel/Site stop ends; copying all
   four location fields prevents a valid name being paired with a stale id or
   map coordinate. Arrival is the only deliberate external origin. */
function itinerary_sync_following_origins($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return; }
	itinerary_align_travel_steps($rid);
	/* Generated handovers are trip anchors: pickup always starts the itinerary
	   and drop-off always closes it, even after a day or activity is moved.

	   Both follow the day of a REAL stop, not of any anchor or travel step -
	   pickup included. Anchoring pickup to the earliest day with anything on
	   it at all (the old rule) left it stranded alone on a day of its own the
	   moment the day's one stop was moved or deleted elsewhere: itinerary_
	   align_travel_steps had just dropped that stop's now-orphaned "Travel
	   to" step, so pickup was all that was left. It now lands on the day the
	   trip's first real stop is actually on, and destination_index=-1000
	   below already sorts it before that stop's own "Travel to" line. */
	$stop_filter="coalesce(booking_details,'') not like '%\"auto_kind\"%'";
	$first_real_day=(int)fetchValue_query("select min(day+0) from package_reservation_destination where reservationid='$rid' and $stop_filter",0);
	$first_day=$first_real_day>0 ? $first_real_day
		: (int)fetchValue_query("select min(day+0) from package_reservation_destination where reservationid='$rid' and coalesce(booking_details,'') not like '%\"auto_kind\":\"dropoff\"%'",0);
	/* The day of the last real stop - not of the anchors and travel steps around it. */
	$last_day=(int)fetchValue_query("select max(day+0) from package_reservation_destination where reservationid='$rid' and $stop_filter",0);
	$last_stop=fetchValue_array("select destination_type from package_reservation_destination where reservationid='$rid' and $stop_filter order by day+0 desc,destination_index+0 desc,id+0 desc limit 1");
	if($first_day<1){ $first_day=1; }
	if($last_day<$first_day){ $last_day=$first_day; }
	/* Where the traveller leaves from decides when they leave. After a hotel the
	   night has been slept, so the drop-off and the departure are the next day -
	   unless staff have pulled the drop-off back onto the last day, and the
	   departure, which follows the drop-off, goes with it. After a site there is
	   no night in between and both belong to the same day. */
	$hotel_last=(sizeof($last_stop)>0 && (string)$last_stop[0][0]==="Hotel");
	$dropoffs=fetchValue_array("select id,booking_details from package_reservation_destination where reservationid='$rid' and booking_details like '%\"auto_kind\":\"dropoff\"%'");
	$same_day=false;
	foreach($dropoffs as $drop){
		$d=json_decode((string)$drop[1],true);
		if(is_array($d) && (string)@$d["same_day"]==="1"){
			if($hotel_last){ $same_day=true; }
			else{
				/* A choice that only made sense after a hotel does not outlive it. */
				unset($d["same_day"]);
				fetchValue_query("update package_reservation_destination set booking_details='".string_sanitize(json_encode($d))."' where id='".(int)$drop[0]."'","");
			}
		}
	}
	$drop_day=($hotel_last && !$same_day) ? $last_day+1 : $last_day;
	$start_date=trim((string)fetchValue_query("select start_date from package_reservation where id='$rid'",0));
	$pickup_date=$start_date!=='' ? date('Y-m-d',strtotime('+'.($first_day-1).' day',strtotime($start_date))) : '';
	$dropoff_date=$start_date!=='' ? date('Y-m-d',strtotime('+'.($drop_day-1).' day',strtotime($start_date))) : '';
	fetchValue_query("update package_reservation_destination set day='$first_day',day_description='Day $first_day - arrival',destination_index='-1000'".($pickup_date!=='' ? ",dated='$pickup_date'" : "")." where reservationid='$rid' and booking_details like '%\"auto_kind\":\"pickup\"%'","");
	fetchValue_query("update package_reservation_destination set day='$drop_day',day_description='Day $drop_day - departure',destination_index='999999'".($dropoff_date!=='' ? ",dated='$dropoff_date'" : "")." where reservationid='$rid' and booking_details like '%\"auto_kind\":\"dropoff\"%'","");
	/* A reservation whose itinerary predates the twin-row removal can still
	   carry old "Travel to X" rows nobody deletes anymore - excluded here so
	   they are never read back in as if they were a real stop in the chain. */
	$rows=fetchValue_array("select id,origin_type,origin,origin_latlng,originid,destination_type,destination,destination_latlng,destinationid,booking_details
		from package_reservation_destination where reservationid='$rid' and coalesce(booking_details,'') not like '%\"auto_kind\":\"travel\"%'
		order by day+0 asc,destination_index+0 asc,id+0 asc");
	$previous=null; $pickup_origin=null;
	foreach($rows as $row){
		$rowid=string_sanitize((string)@$row[0]);
		$destination_type=trim((string)@$row[5]);
		$auto=json_decode((string)@$row[9],true);
		if(is_array($auto) && @$auto['auto_kind']==='pickup'){
			$pickup_origin=(string)@$row[6]; $point=string_sanitize($pickup_origin);
			fetchValue_query("update package_reservation_destination set origin_type='Arrival',origin='$point',origin_latlng='',originid='',destination_type='Arrival' where id='$rowid' and reservationid='$rid'","");
			$previous=null; continue;
		}
		if(is_array($auto) && @$auto['auto_kind']==='dropoff'){
			$point=string_sanitize((string)@$row[6]);
			fetchValue_query("update package_reservation_destination set destination_type='Departure',destination='$point',destination_latlng='',destinationid='' where id='$rowid' and reservationid='$rid'","");
			$destination_type='Departure';
		}
		if($pickup_origin!==null && $destination_type!=="Departure"){
			$point=string_sanitize($pickup_origin);
			fetchValue_query("update package_reservation_destination set origin_type='Arrival',origin='$point',origin_latlng='',originid='' where id='$rowid' and reservationid='$rid'","");
			$pickup_origin=null;
		}
		if($previous!==null && ($previous[0]==="Hotel" || $previous[0]==="Site" || itinerary_is_transit_point($previous[0]))){
			$previous_type=string_sanitize($previous[0]);
			$previous_name=string_sanitize($previous[1]);
			$previous_latlng=string_sanitize($previous[2]);
			$previous_id=string_sanitize($previous[3]);
			if((string)@$row[1]!==$previous[0] || (string)@$row[2]!==$previous[1] || (string)@$row[3]!==$previous[2] || (string)@$row[4]!==$previous[3]){
				fetchValue_query("update package_reservation_destination set origin_type='$previous_type',origin='$previous_name',origin_latlng='$previous_latlng',originid='$previous_id' where id='$rowid' and reservationid='$rid'","");
			}
		}
		if($destination_type==="Hotel" || $destination_type==="Site" || itinerary_is_transit_point($destination_type)){
			$previous=array($destination_type,(string)@$row[6],(string)@$row[7],(string)@$row[8]);
		}else{
			$previous=null;
		}
	}
}

/* Renumber the itinerary's days to run 1, 2, 3... with no gap - a day is the
   nth day of the trip, and a missing one (day 1 deleted, or its only stop
   moved away and the pickup anchor with it - see itinerary_sync_following_
   origins above) leaves the itinerary reading "Day 2" first, or jumping from
   Day 2 to Day 4, with nothing to say why. Returns true if anything moved. */
/* Works the same for a booking's own itinerary or a package template. A
   template has no start_date to date its days from, so it renumbers day
   and day_description only and skips dated entirely - a reservation's own
   dated still follows the day number as before. */
function itinerary_realign_days($reservationid,$table='package_reservation_destination')
{
	$scope_column=itinerary_scope_column($table);
	$rid=string_sanitize((string)$reservationid);
	if($rid===""){ return false; }
	$days=array();
	foreach(fetchValue_array("select distinct day from $table where $scope_column='$rid' order by day+0 asc") as $row){
		$days[]=(int)$row[0];
	}
	if(sizeof($days)===0){ return false; }
	$map=array(); $next=1; $changed=false;
	foreach($days as $old){
		if($old!==$next){ $changed=true; }
		$map[$old]=$next; $next++;
	}
	if(!$changed){ return false; }

	/* Park every row on a day number nothing in this reservation uses, so the
	   renumbering below can never collide with a day it has not reached yet -
	   the same trick moveday uses for a single swap, generalised to however
	   many days are shifting at once. */
	fetchValue_query("update $table set day=day+100000 where $scope_column='$rid'","");

	$start_date=$table==='package_reservation_destination' ? trim((string)fetchValue_query("select start_date from package_reservation where id='$rid'",0)) : '';
	foreach($map as $old=>$new){
		$parked=(string)($old+100000);
		if($old===$new){
			fetchValue_query("update $table set day='$new' where $scope_column='$rid' and day='$parked'","");
			continue;
		}
		$dated='';
		if($start_date!==''){ $off=($new<=1)?0:($new-1); $dated=date('Y-m-d',strtotime("+$off day",strtotime($start_date))); }
		fetchValue_query("update $table set day='$new'".($dated!=='' ? ",dated='$dated'" : "")." where $scope_column='$rid' and day='$parked'","");
		/* A title that opens "Day 3 - ..." follows its row to "Day 2 - ...";
		   nothing else in the text is touched, so a stay's own "(2 nights)"
		   is never mistaken for the day number. */
		foreach(fetchValue_array("select id,day_description from $table where $scope_column='$rid' and day='$new' and day_description like 'Day $old %'") as $r){
			$new_desc=string_sanitize(preg_replace('/^Day '.$old.' /','Day '.$new.' ',(string)$r[1],1));
			fetchValue_query("update $table set day_description='$new_desc' where id='".(int)$r[0]."'","");
		}
	}
	if($table==='package_reservation_destination'){ itinerary_sync_following_origins($rid); }
	else{ package_itinerary_sync_following_origins($rid); }
	return true;
}

/* The package template editor stores the same route columns under packageid.
   Keep its connected itinerary rules identical to confirmed bookings - this
   is also where a template's own "Travel to X" steps get created and
   repaired, via the same itinerary_align_travel_steps() a confirmed
   booking's itinerary runs on every save. A template has no start_date, so
   unlike itinerary_sync_following_origins() this never touches dated - only
   day numbers and the route itself. */
function package_itinerary_sync_following_origins($packageid)
{
	$pid=string_sanitize((string)$packageid);
	if($pid===""){ return; }
	itinerary_align_travel_steps($pid,'package_destination');
	/* A template whose itinerary predates the twin-row removal can still
	   carry old "Travel to X" rows nobody deletes anymore - excluded here so
	   they are never read back in as if they were a real stop in the chain. */
	$rows=fetchValue_array("select id,origin_type,origin,origin_latlng,originid,destination_type,destination,destination_latlng,destinationid,booking_details
		from package_destination where packageid='$pid' and coalesce(booking_details,'') not like '%\"auto_kind\":\"travel\"%' order by day+0 asc,destination_index+0 asc,id+0 asc");
	$previous=null;
	foreach($rows as $row){
		$rowid=string_sanitize((string)@$row[0]);
		if($previous!==null && trim((string)@$row[1])!=="Arrival" && ($previous[0]==="Hotel" || $previous[0]==="Site" || itinerary_is_transit_point($previous[0]))){
			$type=string_sanitize($previous[0]); $name=string_sanitize($previous[1]);
			$latlng=string_sanitize($previous[2]); $entityid=string_sanitize($previous[3]);
			if((string)@$row[1]!==$previous[0] || (string)@$row[2]!==$previous[1] || (string)@$row[3]!==$previous[2] || (string)@$row[4]!==$previous[3]){
				fetchValue_query("update package_destination set origin_type='$type',origin='$name',origin_latlng='$latlng',originid='$entityid' where id='$rowid' and packageid='$pid'","");
			}
		}
		$destination_type=trim((string)@$row[5]);
		$previous=($destination_type==="Hotel" || $destination_type==="Site" || itinerary_is_transit_point($destination_type))
			? array($destination_type,(string)@$row[6],(string)@$row[7],(string)@$row[8]) : null;
	}
}

/* A hotel's checkout is the configured default, unless the very next,
   different destination already has its own travel start time on record -
   set by hand through the time editor, or left over from an earlier pass of
   this same function - in which case checkout matches that instead of
   silently contradicting a departure the itinerary already asks for. Nights
   of the same stay still to come are skipped; whatever a stop after them
   needs travel-wise belongs to the last night, not any of the others. */
function itinerary_next_hotel_departure_hint($rows,$from_index,$hotel_destid)
{
	$n=sizeof($rows);
	for($j=$from_index+1;$j<$n;$j++){
		$r=$rows[$j];
		$kind=trim((string)@$r[2]); $destid=(string)@$r[10];
		if($kind==="Hotel" && $destid===$hotel_destid){ continue; }
		$mins=itinerary_time_minutes((string)@$r[4]);
		return $mins>=0 ? $mins : null;
	}
	return null;
}

/* Rebuild the clock after itinerary order changes. This deliberately uses the
   stored leg durations, falling back to the configured rules only when a row
   has none, so moving a stop cannot leave overlapping travel or activities.

   One clock, run straight through from pickup to drop-off with no gap
   inserted anywhere and no per-day reset: every leg's start is exactly the
   one before it's end - pickup's own end is the first stop's travel start,
   a stop's travel end is its own destination start, a stop's destination
   end is the next leg's travel start, and so on to drop-off. A day number
   is a label for which calendar date a row falls on (see
   reservation_sync_itinerary_dates()), not a reset point for this clock -
   the clock crossing midnight on a long day is correct, not a bug.

   The one break in that chain is a continuing night at the same hotel: it
   has no journey of its own to chain from (see itinerary_sync_travel_step()'s
   "same place" branch, the only thing that produces it), so its own start
   just carries the clock straight through unchanged rather than chaining
   off a travel time that does not exist. */
function itinerary_retime_scope($table,$scope_column,$scope_id)
{
	if(($table!=="package_reservation_destination" && $table!=="package_destination") || ($scope_column!=="reservationid" && $scope_column!=="packageid")){ return; }
	$scope=string_sanitize((string)$scope_id); if($scope===""){ return; }
	/* Generated handovers are anchors, never mergeable ordinary activities:
	   pickup opens the itinerary and drop-off closes it. */
	fetchValue_query("update $table set destination_index='-1000' where $scope_column='$scope' and booking_details like '%\"auto_kind\":\"pickup\"%'","");
	fetchValue_query("update $table set destination_index='999999' where $scope_column='$scope' and booking_details like '%\"auto_kind\":\"dropoff\"%'","");
	$timing=itinerary_timings();
	/* Column order kept exactly as itinerary_next_hotel_departure_hint()
	   already expects (id,day,destination_type,travel_mode,travel_starttime,
	   travel_endtime,destination_starttime,destination_endtime,destination,
	   booking_details,destinationid) - origin_type/origin/originid appended
	   after, so that helper's own indices still read right. */
	/* An itinerary that predates the twin-row removal can still carry old
	   "Travel to X" rows nobody deletes anymore - excluded here so they are
	   never timed as if they were a real stop of their own. */
	$rows=fetchValue_array("select id,day,destination_type,travel_mode,travel_starttime,travel_endtime,destination_starttime,destination_endtime,destination,booking_details,destinationid,
		origin_type,origin,originid
		from $table where $scope_column='$scope' and coalesce(booking_details,'') not like '%\"auto_kind\":\"travel\"%' order by day+0 asc,destination_index+0 asc,id+0 asc");
	$clock=null;
	foreach($rows as $i=>$row){
		$id=string_sanitize((string)@$row[0]); $kind=trim((string)@$row[2]); $destid=(string)@$row[10];
		$auto=json_decode((string)@$row[9],true);
		if(is_array($auto) && @$auto["auto_kind"]==="pickup"){
			$start=itinerary_time_minutes(@$row[6]); if($start<0){ $start=$timing["day_start"]; }
			$duration=itinerary_time_minutes(@$row[7])-$start; if($duration<=0){ $duration=$timing["transfer"]; }
			$end=$start+$duration;
			fetchValue_query("update $table set travel_starttime='',travel_endtime='',travel_duration='0',destination_starttime='".itinerary_time_str($start)."',destination_endtime='".itinerary_time_str($end)."' where id='$id' and $scope_column='$scope'","");
			$clock=$end; continue;
		}
		if(is_array($auto) && @$auto["auto_kind"]==="dropoff"){
			/* The final generated stop is the leg from the last real stop to
			   Departure - its start is exactly where the clock already stands,
			   unless a confirmed drop-off time was set later than that. */
			$requested=itinerary_time_minutes(@$row[6]);
			$arrival=$clock!==null ? $clock : $timing["day_start"];
			if($requested>=0 && $requested>=$arrival){ $arrival=$requested; }
			fetchValue_query("update $table set travel_starttime='".itinerary_time_str($arrival)."',travel_endtime='".itinerary_time_str($arrival)."',travel_duration='0',destination_starttime='".itinerary_time_str($arrival)."',destination_endtime='".itinerary_time_str($arrival)."' where id='$id' and $scope_column='$scope'","");
			$clock=$arrival; continue;
		}
		/* Origin equals destination: a continuing night at the same hotel
		   (see the function comment) - no journey, so no travel leg here. */
		$origin_same=!itinerary_route_metadata(@$row[9]) && ((string)@$row[11]===$kind && (string)@$row[12]===(string)@$row[8] && (string)@$row[13]===$destid && $destid!=="");
		$travel_start=""; $travel_end=""; $travel_minutes=0;
		if(!$origin_same && itinerary_needs_travel((string)@$row[3])){
			$duration=itinerary_time_minutes(@$row[5])-itinerary_time_minutes(@$row[4]);
			if($duration<=0){ $duration=$timing["travel"]; }
			/* With no pickup anchor, the first stop still has its own journey.
			   Keep its scheduled departure when supplied instead of dropping the
			   leg and starting the destination at the day clock. */
			if($clock===null){
				$stored_start=itinerary_time_minutes(@$row[4]);
				$clock=$stored_start>=0 ? $stored_start : $timing["day_start"];
			}
			$travel_start=itinerary_time_str($clock); $clock+=$duration; $travel_end=itinerary_time_str($clock); $travel_minutes=$duration;
		}
		if($clock===null){ $clock=$timing["day_start"]; }
		if(itinerary_is_accommodation($kind)){
			$start=$clock;
			$hint=itinerary_next_hotel_departure_hint($rows,$i,$destid);
			$end=$hint!==null ? $hint : $timing["hotel_checkout"];
		}else{
			$journey=itinerary_route_metadata(@$row[9]);
			$old_start=itinerary_time_minutes(@$row[6]); $old_end=itinerary_time_minutes(@$row[7]); $duration=$old_end-$old_start;
			if($journey){ $duration=(int)$journey["transit_route_duration"]; }
			if($duration<=0){ $duration=itinerary_suggested_duration($kind,"",(string)@$row[8],false); }
			$start=$clock; $end=$start+$duration;
		}
		$clock=$end;
		fetchValue_query("update $table set travel_starttime='$travel_start',travel_endtime='$travel_end',travel_duration='$travel_minutes',destination_starttime='".itinerary_time_str($start)."',destination_endtime='".itinerary_time_str($end)."' where id='$id' and $scope_column='$scope'","");
	}
}

/* A flight is the only arrival/departure mode represented as a separate
   itinerary entry. Road, SGR and personal arrangements remain booking
   logistics and must not block itinerary confirmation. */
function reservation_mode_is_flight($mode)
{
	$mode=strtolower(trim((string)$mode));
	return in_array($mode,array('flight','plane','air transport'),true);
}
function reservation_requested_steps($reservationid)
{
	$rid=string_sanitize((string)$reservationid);

	$hotel_stops=(int)fetchValue_query("select count(1) from package_reservation_destination
		where reservationid='$rid' and destination_type='Hotel'","0");
	$site_stops=(int)fetchValue_query("select count(1) from package_reservation_destination
		where reservationid='$rid' and destination_type='Site'","0");
	$wanted_vehicle=trim((string)fetchValue_query("select prefered_vehicle_type
		from `".booking_table_for($rid)."` where id='$rid'","0"));
	/* A preference recorded before any leg was actually assigned a vehicle is
	   one signal; a custom booking never has that field filled in at all, so
	   the itinerary itself - whether any leg actually runs on a vehicle - is
	   the other. Either one means there is a transport step to confirm. */
	$vehicle_legs=(int)fetchValue_query("select count(1) from package_reservation_destination
		where reservationid='$rid' and (travel_mode in ('Vehicle','Tour vehicle','Plane','Flight','SGR')
		or destination_transport_mode in ('Vehicle','Tour vehicle','Plane','Flight','SGR'))","0");

	/* Travelling under their own steam is an answer, not a gap: there is no
	   transfer for anyone to arrange, price, or confirm. */
	$booked_arrival=strtolower(trim((string)fetchValue_query("select arrival_mode
		from `".booking_table_for($rid)."` where id='$rid'","0")));
	$booked_departure=strtolower(trim((string)fetchValue_query("select departure_mode
		from `".booking_table_for($rid)."` where id='$rid'","0")));

	return array(
		"hotel"     => ($hotel_stops>0),
		"site"      => ($site_stops>0),
		"transport" => ($wanted_vehicle!=="" || $vehicle_legs>0),
		"arrival"   => ($booked_arrival!=="" && $booked_arrival!=="personal means")
		            || ($booked_departure!=="" && $booked_departure!=="personal means")
	);
}

/* Whether a confirmation step is part of this booking at all.

   Decided by what was requested rather than by the kind of booking: a
   package with no hotel in its itinerary has no hotel to confirm, just as
   a hotel amenity has no transport. A step nobody asked for is skipped
   rather than demanded. */
function step_applies($step,$needs_hotel,$needs_site,$needs_transport,$needs_arrival)
{
	switch($step){
		case "hotels":                return $needs_hotel;
		case "sites":                 return $needs_site;
		case "transport":             return $needs_transport;
		case "arrival_and_departure": return $needs_arrival;
		default:                      return true;
	}
}

/* The one place that decides whether a reservation has actually finished the
   eight-step confirmation wizard, so the office screen (which greys out its
   Submit button on this) and the two handlers that used to skip it
   (book-reservation, and the invoice screen) all answer the same question
   instead of the screen enforcing a rule the server never checked. Returns
   array($can_book, $pending_step_labels). */
function reservation_confirmation_complete($reservationid)
{
	$rid=string_sanitize((string)$reservationid);
	$table=booking_table_for($rid);
	$confirmation_status=json_decode((string)fetchValue_query("select confirmation_status from `$table` where id='$rid'","0"),true);
	if(!is_array($confirmation_status)){ $confirmation_status=array(); }

	$requested=reservation_requested_steps($rid);
	$step_labels=array(
		"manifest"             => "Manifest",
		"itinerary"            => "Itinerary",
		"additional_info"      => "Additional information",
		"hotels"               => "Hotels",
		"sites"                => "Sites",
		"transport"            => "Transport",
		"arrival_and_departure"=> "Arrival and departure",
		"amount_payable"       => "Payable amount",
	);
	$can_book=true; $pending_steps=array();
	foreach($step_labels as $step=>$step_label){
		if(!step_applies($step,$requested["hotel"],$requested["site"],$requested["transport"],$requested["arrival"])){ continue; }
		if((string)@$confirmation_status[$step]!=="1"){ $can_book=false; $pending_steps[]=$step_label; }
	}
	return array($can_book,$pending_steps);
}

/* A traveller as a booking stores them: only the fields a manifest carries, each
   cleaned. Used wherever a person is named inside a booking - a room's guests,
   for one - so they read exactly like the manifest's own entries. An entry with
   no name is not a person. */
function booking_person_clean($person)
{
	if(!is_array($person)){ return array(); }
	$out=array();
	foreach(array("names","nationality","agegroup","age","passport","document_type") as $key){
		$out[$key]=string_sanitize(trim((string)@$person[$key]));
	}
	return trim($out["names"])==="" ? array() : $out;
}

/* ---------------------------------------------------------------------------
   Where a flying traveller goes when they leave

   The arrival records where they came FROM (country and home airport) and which
   Kenyan airport they land at. The departure has the Kenyan airport they leave
   from, and the country and airport they are going TO. The app and the web site
   both write "Kenya" as the departure's country - the place they are leaving -
   which the office then read as the destination: "To Kenya". Kenya is where the
   traveller arrived, not where they are going.

   Until somebody says otherwise the way out leads back where they came from, so a
   departure whose country is empty or Kenya takes the arrival's country and home
   airport. A destination that was really entered is left alone.
   --------------------------------------------------------------------------- */
function departure_destination($arrival_details,$departure_details)
{
	$a=is_array($arrival_details) ? $arrival_details : array();
	$d=is_array($departure_details) ? $departure_details : array();
	$country=trim((string)@$d["country"]);
	$home=trim((string)@$d["home_airport"]);
	if($country==="" || strtolower($country)==="kenya"){
		$from=trim((string)@$a["country"]);
		if($from!=="" && strtolower($from)!=="kenya"){
			$country=$from;
			if($home===""){ $home=trim((string)@$a["home_airport"]); }
		}else{
			$country="";
		}
	}
	return array("country"=>$country,"home_airport"=>$home);
}

/* The departure details as they should be stored: for a flight, the destination
   above rather than Kenya. Anything else is returned untouched. */
function departure_details_normalise($arrival_mode,$arrival_details,$departure_mode,$departure_details)
{
	if($departure_mode!=="Flight" || !is_array($departure_details)){ return $departure_details; }
	$to=departure_destination($arrival_details,$departure_details);
	$departure_details["country"]=$to["country"];
	$departure_details["home_airport"]=$to["home_airport"];
	return $departure_details;
}

/* One line saying how somebody arrives or leaves, for the office to read.
   $arrival_details is only needed for a departure. */
function booking_leg_text($mode,$details,$is_departure,$arrival_details=array())
{
	$mode=trim((string)$mode);
	if($mode===""){ return ""; }
	$d=is_array($details) ? $details : array();
	$local=trim((string)@$d["local_airport"]);
	$home=trim((string)@$d["home_airport"]);
	$country=trim((string)@$d["country"]);
	if($mode==="Flight"){
		$parts=array();
		if($is_departure){
			$to=departure_destination($arrival_details,$d);
			if($local!==""){ $parts[]="from ".$local; }
			$dest=trim($to["home_airport"].($to["home_airport"]!=="" && $to["country"]!=="" ? ", " : "").$to["country"]);
			if($dest!==""){ $parts[]="to ".$dest; }
		}else{
			$origin=trim($home.($home!=="" && $country!=="" ? ", " : "").$country);
			if($origin!==""){ $parts[]="from ".$origin; }
			if($local!==""){ $parts[]="landing at ".$local; }
		}
		return $mode.(sizeof($parts)>0 ? ", ".implode(", ",$parts) : "");
	}
	if($mode==="Personal means"){ return $mode; }
	/* A tour vehicle: the place is where it collects or drops them, which the app
	   and the web site keep in local_airport. */
	$place=$local!=="" ? $local : $home;
	return $mode.($place!=="" ? ($is_departure ? ", drop at " : ", pick up at ").$place : "");
}

/* ---------------------------------------------------------------------------
   Keeping the guests in each room in step with the manifest.

   A room carries its own copy of the people in it (room_order.persons, and the
   same again in each hotel's booking_details). The copy is taken when the
   booking is made and was never touched again, so editing the manifest at the
   confirm step - adding a child, correcting an age - left every room showing
   the travellers as they were first entered: "adults only" beside a manifest
   that now listed an adult and a child.

   reservation_sync_room_guests() refreshes those copies from the manifest. It
   only ever changes who is listed in a room: room types, boarding and fees are
   left exactly as they were.
     - a guest still on the manifest is replaced by the manifest's record, so a
       corrected age or age group shows up in the room;
     - a guest no longer on the manifest is taken out;
     - a traveller on the manifest who is in no room goes into the room when
       there is only one. With several rooms who sleeps where is the operator's
       call, so those travellers are reported, not placed.
   Guests are recognised by passport/ID number first, then by name.
   --------------------------------------------------------------------------- */
function room_guest_find($person,$manifest,$taken)
{
	$pp=strtolower(trim((string)@$person["passport"])); $pn=strtolower(trim((string)@$person["names"]));
	if($pp!==""){
		foreach($manifest as $i=>$m){ if(!isset($taken[$i]) && strtolower(trim((string)@$m["passport"]))===$pp){ return $i; } }
	}
	if($pn!==""){
		foreach($manifest as $i=>$m){ if(!isset($taken[$i]) && strtolower(trim((string)@$m["names"]))===$pn){ return $i; } }
	}
	return -1;
}

/* Is this decoded booking_details/room_order a list of rooms (and not, say, the
   {"auto_kind":"travel"} note that sits on a hotel's travel step)? */
function room_list_is_rooms($list)
{
	if(!is_array($list) || sizeof($list)==0 || array_keys($list)!==range(0,sizeof($list)-1)){ return false; }
	foreach($list as $room){ if(!is_array($room) || (!array_key_exists("room_type",$room) && !array_key_exists("code",$room))){ return false; } }
	return true;
}

/* How many rooms a list stands for: one per entry, or "qty" for a priced line. */
function room_list_count($rooms)
{
	$n=0;
	foreach($rooms as $room){
		if(!isset($room["room_type"]) && isset($room["code"])){ $q=(int)@$room["qty"]; $n+=($q<1 ? 1 : $q); }
		else{ $n++; }
	}
	return $n;
}

/* Refresh the guests in one list of rooms from the manifest.
   Returns array(new rooms, changed, manifest rows that are in none of the rooms). */
function room_list_sync($rooms,$manifest)
{
	$before=json_encode($rooms);
	$taken=array(); $lists=array();
	$total=room_list_count($rooms);

	/* Take each room's guest list out in a uniform shape: $lists[k] = array(ref to the list) */
	foreach($rooms as $ri=>$room){
		if(!isset($room["room_type"]) && isset($room["code"])){
			if(!isset($room["occupants"]) || !is_array($room["occupants"])){ continue; }
			$q=(int)@$room["qty"]; if($q<1){ $q=1; }
			for($k=0;$k<$q;$k++){
				$g=isset($room["occupants"][$k]) && is_array($room["occupants"][$k]) ? $room["occupants"][$k] : array();
				$lists[]=array($ri,"occupants",$k,$g);
			}
		}else{
			$g=@$room["persons"];
			if(is_string($g) && $g!==""){ $g=json_decode($g,true); }
			$lists[]=array($ri,"persons",0,is_array($g) ? $g : array());
		}
	}
	foreach($lists as $li=>$entry){
		$fresh=array();
		foreach($entry[3] as $guest){
			if(!is_array($guest)){ continue; }
			$mi=room_guest_find($guest,$manifest,$taken);
			if($mi>=0){ $taken[$mi]=true; $fresh[]=$manifest[$mi]; }
		}
		$lists[$li][3]=$fresh;
	}
	$unassigned=array();
	foreach($manifest as $i=>$m){ if(!isset($taken[$i])){ $unassigned[]=$i; } }

	/* One room and somebody missing from it: they can only be in that room. */
	if($total==1 && sizeof($unassigned)>0 && sizeof($lists)==1){
		foreach($unassigned as $i){ $lists[0][3][]=$manifest[$i]; }
		$unassigned=array();
	}

	foreach($lists as $entry){
		if($entry[1]==="persons"){ $rooms[$entry[0]]["persons"]=$entry[3]; }
		else{
			$occ=isset($rooms[$entry[0]]["occupants"]) && is_array($rooms[$entry[0]]["occupants"]) ? $rooms[$entry[0]]["occupants"] : array();
			$occ[$entry[2]]=$entry[3];
			ksort($occ);
			$rooms[$entry[0]]["occupants"]=array_values($occ);
		}
	}
	return array($rooms,json_encode($rooms)!==$before,$unassigned);
}

/* A JSON value as it goes into a SQL string. */
function room_json_sql($value)
{
	return str_replace(array("\\","'"),array("\\\\","''"),json_encode($value,JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES));
}

/* Bring every room list of one reservation/booking in line with its manifest.
   Returns array("changed"=>bool, "unassigned"=>manifest rows in no room of the reservation's own room list). */
function reservation_sync_room_guests($id)
{
	$id=string_sanitize((string)$id);
	$result=array("changed"=>false,"unassigned"=>array());
	if($id===""){ return $result; }
	$table=booking_table_for($id);
	$manifest=json_decode((string)fetchValue_query("select tourist_manifest from `$table` where id='$id'",0),true);
	if(!is_array($manifest)){ return $result; }
	$manifest=array_values(array_filter($manifest,"is_array"));
	if(sizeof($manifest)==0){ return $result; }

	$room_order=json_decode((string)fetchValue_query("select room_order from `$table` where id='$id'",0),true);
	if(room_list_is_rooms($room_order)){
		$r=room_list_sync($room_order,$manifest);
		$result["unassigned"]=$r[2];
		if($r[1]){
			fetchValue_query("update `$table` set room_order='".room_json_sql($r[0])."' where id='$id'","");
			$result["changed"]=true;
		}
	}
	$hotels=fetchValue_array("select id,booking_details from package_reservation_destination where reservationid='$id' and destination_type='Hotel'");
	foreach($hotels as $hotel){
		$booked=json_decode((string)@$hotel[1],true);
		if(!room_list_is_rooms($booked)){ continue; }
		$r=room_list_sync($booked,$manifest);
		if($r[1]){
			fetchValue_query("update package_reservation_destination set booking_details='".room_json_sql($r[0])."' where id='".(int)$hotel[0]."'","");
			$result["changed"]=true;
		}
	}
	if($result["changed"]){
		proc_log($table,$id,"Room guests updated to match the manifest","Booking");
	}
	return $result;
}

/* Put one manifest traveller into room number $room_index (counting from 0, as the
   confirm page lists them) - in the reservation's room list and in every hotel that has that room. */
function reservation_place_guest($id,$manifest_index,$room_index)
{
	$id=string_sanitize((string)$id); $manifest_index=(int)$manifest_index; $room_index=(int)$room_index;
	$table=booking_table_for($id);
	$manifest=json_decode((string)fetchValue_query("select tourist_manifest from `$table` where id='$id'",0),true);
	if(!is_array($manifest)){ return false; }
	$manifest=array_values(array_filter($manifest,"is_array"));
	if(!isset($manifest[$manifest_index]) || $room_index<0){ return false; }
	$guest=$manifest[$manifest_index];

	$place=function($rooms) use ($guest,$room_index,$manifest){
		if(!room_list_is_rooms($rooms) || $room_index>=room_list_count($rooms)){ return array($rooms,false); }
		/* nobody may be in two rooms of one list: skip if already placed anywhere here */
		foreach($rooms as $room){
			$here=(!isset($room["room_type"]) && isset($room["code"])) ? (array)@$room["occupants"] : array(@$room["persons"]);
			foreach($here as $group){
				if(is_string($group) && $group!==""){ $group=json_decode($group,true); }
				foreach((array)$group as $person){
					if(is_array($person) && room_guest_find($person,array($guest),array())===0){ return array($rooms,false); }
				}
			}
		}
		$flat=0;
		foreach($rooms as $ri=>$room){
			$slots=(!isset($room["room_type"]) && isset($room["code"])) ? max(1,(int)@$room["qty"]) : 1;
			if($room_index<$flat+$slots){
				$k=$room_index-$flat;
				if(!isset($room["room_type"]) && isset($room["code"])){
					$occ=isset($room["occupants"]) && is_array($room["occupants"]) ? $room["occupants"] : array();
					for($n=0;$n<$slots;$n++){ if(!isset($occ[$n]) || !is_array($occ[$n])){ $occ[$n]=array(); } }
					$occ[$k][]=$guest; $rooms[$ri]["occupants"]=array_values($occ);
				}else{
					$g=@$room["persons"]; if(is_string($g) && $g!==""){ $g=json_decode($g,true); }
					if(!is_array($g)){ $g=array(); }
					$g[]=$guest; $rooms[$ri]["persons"]=$g;
				}
				return array($rooms,true);
			}
			$flat+=$slots;
		}
		return array($rooms,false);
	};

	$done=false;
	$room_order=json_decode((string)fetchValue_query("select room_order from `$table` where id='$id'",0),true);
	if(room_list_is_rooms($room_order)){
		$r=$place($room_order);
		if($r[1]){ fetchValue_query("update `$table` set room_order='".room_json_sql($r[0])."' where id='$id'",""); $done=true; }
	}
	foreach(fetchValue_array("select id,booking_details from package_reservation_destination where reservationid='$id' and destination_type='Hotel'") as $hotel){
		$booked=json_decode((string)@$hotel[1],true);
		if(!room_list_is_rooms($booked)){ continue; }
		$r=$place($booked);
		if($r[1]){ fetchValue_query("update package_reservation_destination set booking_details='".room_json_sql($r[0])."' where id='".(int)$hotel[0]."'",""); $done=true; }
	}
	if($done){ proc_log($table,$id,"Traveller ".string_sanitize((string)@$guest["names"])." placed in room ".($room_index+1),"Booking"); }
	return $done;
}

?>

