<?php

/* Proving a new web account's contact details before the account exists.

   The app does this with a four-digit code it makes itself and checks itself,
   which anyone can read out of the request. Here the code is made and kept on
   the server, in the visitor's session: only its hash is stored, it expires,
   it can be tried a few times, and it can be sent again only so often.

   A Kenyan mobile number gets its code by SMS, the same gateway the app uses.
   Any other number cannot be reached that way, so its code goes to the email
   address instead - either proves the traveller can be reached on what they
   typed. Needs admin.func.php. */

/* "0712345678", "712345678", "+254712345678", "254 712 345 678" and the 01xx
   numbers are Kenyan; anything else is not. */
function signup_sms_number($mobile)
{
	$n=preg_replace('/[\s\-()]/',"",(string)$mobile);
	if(preg_match('/^\+?254([17]\d{8})$/',$n,$m)){ return "0".$m[1]; }
	if(preg_match('/^[17]\d{8}$/',$n)){ return "0".$n; }
	if(preg_match('/^0[17]\d{8}$/',$n)){ return $n; }
	return "";
}

function signup_channel($mobile)
{
	return signup_sms_number($mobile)!=="" ? "sms" : "email";
}

/* Begin (or restart) a pending sign-up in $store. Returns the code to send. */
function signup_code_start(&$store,$fields,$channel,$now=null)
{
	$now = $now===null ? time() : $now;
	$code=(string)random_int(100000,999999);
	$salt=bin2hex(random_bytes(8));
	$sends=isset($store["sends"]) ? (int)$store["sends"] : 0;
	$store=array("fields"=>$fields,"channel"=>$channel,"salt"=>$salt,
		"hash"=>hash("sha256",$salt.$code),"expires"=>$now+600,"tries"=>0,
		"sent_at"=>$now,"sends"=>$sends+1);
	return $code;
}

/* Whether a resend is allowed now: not sooner than 30 seconds after the last
   one, and no more than three in all for one pending sign-up. */
function signup_can_resend($store,$now=null)
{
	$now = $now===null ? time() : $now;
	if(!is_array($store) || !isset($store["sent_at"])){ return false; }
	return ($now-(int)$store["sent_at"])>=30 && (int)@$store["sends"]<3;
}

/* "" when the code is right; otherwise why not: none, expired, locked, wrong. */
function signup_code_check(&$store,$input,$now=null)
{
	$now = $now===null ? time() : $now;
	if(!is_array($store) || !isset($store["hash"])){ return "none"; }
	if($now>(int)$store["expires"]){ return "expired"; }
	if((int)$store["tries"]>=5){ return "locked"; }
	$store["tries"]=(int)$store["tries"]+1;
	$input=preg_replace('/\D/',"",(string)$input);
	if($input==="" || !hash_equals((string)$store["hash"],hash("sha256",$store["salt"].$input))){ return "wrong"; }
	return "";
}

/* Send the code. True when the gateway or the mail system took it. */
function signup_code_deliver($channel,$mobile,$email,$code)
{
	if($channel==="sms"){
		$number=signup_sms_number($mobile);
		if($number===""){ return false; }
		$response=sendSMS($number,"Your LaQuete Safaris code is ".$code.". It expires in 10 minutes.");
		return strpos((string)$response,"Message successfully queued")>0;
	}
	return send_notification_email($email,"Your LaQuete Safaris code","Confirm your email",
		"Your code is ".$code.". It expires in 10 minutes. If you did not ask for it, ignore this message.");
}

?>
