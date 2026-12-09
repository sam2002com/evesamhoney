<?php

/* Pure helpers for the M-Pesa booking flow - no database, no network, so they
   can be exercised on their own. Used by booking_stk_push.php. */

if(!function_exists("mpesa_normalise_msisdn"))
{
	/* Daraja wants a 2547XXXXXXXX / 2541XXXXXXXX msisdn. Accepts the forms a
	   user actually types - 0712345678, +254 712 345 678, 712345678 - and
	   returns "" when the number cannot be one. */
	function mpesa_normalise_msisdn($raw)
	{
		$phone=preg_replace('/[^0-9]/','',(string)$raw);
		if(strlen($phone)==12 && substr($phone,0,3)=="254"){ return $phone; }
		if(strlen($phone)==10 && (substr($phone,0,2)=="07" || substr($phone,0,2)=="01")){
			return "254".substr($phone,1);
		}
		if(strlen($phone)==9 && (substr($phone,0,1)=="7" || substr($phone,0,1)=="1")){
			return "254".$phone;
		}
		return "";
	}
}

if(!function_exists("mpesa_chargeable_amount"))
{
	/* Daraja rejects fractional amounts, so the charge is the invoice rounded
	   up to the next whole shilling. Computed the same way at push and at
	   check so the settled figure always matches what was requested. */
	function mpesa_chargeable_amount($amount_due)
	{
		return (int)ceil((float)$amount_due);
	}
}

if(!function_exists("mpesa_failure_advice"))
{
	/* What a traveller should do about a Safaricom failure, and what to tell them.

	   Daraja reports why a push did not complete, and the answers are not the
	   same: a cancelled prompt or a wrong PIN is finished and needs a new
	   request, while another transaction being in progress just needs a
	   moment. Collapsing both into "payment not detected" left the traveller
	   guessing.

	   Only codes that mean no money moved return "reset". Anything unrecognised
	   returns "wait", because a push whose outcome we cannot read might still
	   have been paid, and inviting a second one would take the money twice.

	   Returns array("action"=>"reset"|"wait", "message"=>text). */
	function mpesa_failure_advice($code,$desc)
	{
		$code = trim((string)$code);
		$desc = trim((string)$desc);

		$dead = array(
			"1032" => "You cancelled the request on your phone.",
			"1037" => "Your phone did not respond in time.",
			"1"    => "There was not enough money in the M-Pesa account.",
			"2001" => "The M-Pesa PIN entered was wrong.",
			"1019" => "The request expired before it was completed.",
			"1050" => "M-Pesa could not process the request."
		);

		if(isset($dead[$code])){
			return array("action"=>"reset","message"=>$dead[$code]." Send a new request to try again.");
		}

		/* 1001 is another transaction already running on that phone - a wait, not
		   a restart, because the push is still live. */
		if($code=="1001"){
			return array("action"=>"wait",
				"message"=>"Another M-Pesa transaction is in progress on that phone. Wait a moment and confirm again.");
		}

		return array("action"=>"wait",
			/* Safaricom's own wording rarely ends in a full stop. */
			"message"=>($desc!="" ? rtrim($desc,". ")."." : "We could not confirm the payment yet.")
			." If you were not prompted, confirm again in a moment.");
	}
}

if(!function_exists("mpesa_parse_callback"))
{
	/* Safaricom's own word on how a push ended, posted to the CallBackURL:

	     {"Body":{"stkCallback":{"MerchantRequestID":..,"CheckoutRequestID":..,
	       "ResultCode":0,"ResultDesc":"..",
	       "CallbackMetadata":{"Item":[{"Name":"Amount","Value":1},
	         {"Name":"MpesaReceiptNumber","Value":"NLJ7RT61SV"},
	         {"Name":"TransactionDate","Value":20191219102115},
	         {"Name":"PhoneNumber","Value":254708374149}]}}}}

	   The STK Query API answers only "processed successfully" - it carries no
	   receipt and no amount - so this callback is the one place the real M-Pesa
	   receipt number and the amount Safaricom actually collected are told.

	   Returns null for anything that is not a callback, else the parts:
	   checkout, merchant, code, desc, success, receipt, amount, phone, date.
	   The receipt, amount, phone and date are empty on a failed push. */
	function mpesa_parse_callback($raw)
	{
		$body=json_decode((string)$raw,true);
		$cb=is_array($body) ? @$body["Body"]["stkCallback"] : null;
		if(!is_array($cb) || trim((string)@$cb["CheckoutRequestID"])===""){ return null; }

		$out=array(
			"checkout"=>trim((string)$cb["CheckoutRequestID"]),
			"merchant"=>trim((string)@$cb["MerchantRequestID"]),
			"code"=>(string)@$cb["ResultCode"],
			"desc"=>trim((string)@$cb["ResultDesc"]),
			"receipt"=>"","amount"=>"","phone"=>"","date"=>""
		);
		$out["success"]=($out["code"]==="0");

		$items=@$cb["CallbackMetadata"]["Item"];
		if(is_array($items)){
			foreach($items as $item){
				if(!is_array($item)){ continue; }
				$name=(string)@$item["Name"]; $value=@$item["Value"];
				if($name==="MpesaReceiptNumber"){ $out["receipt"]=strtoupper(trim((string)$value)); }
				else if($name==="Amount"){ $out["amount"]=is_numeric($value) ? (string)($value+0) : ""; }
				else if($name==="PhoneNumber"){ $out["phone"]=preg_replace('/[^0-9]/','',(string)$value); }
				else if($name==="TransactionDate"){ $out["date"]=preg_replace('/[^0-9]/','',(string)$value); }
			}
		}
		return $out;
	}
}

if(!function_exists("mpesa_valid_receipt"))
{
	/* An M-Pesa receipt is ten letters and digits (NLJ7RT61SV). Anything else
	   in that field is not a receipt and is never recorded as one. */
	function mpesa_valid_receipt($receipt)
	{
		return (bool)preg_match('/^[A-Z0-9]{8,14}$/',strtoupper(trim((string)$receipt)));
	}
}

if(!function_exists("mpesa_amount_verdict"))
{
	/* What Safaricom collected against what was asked for, both in whole KES:
	   "ok" when they agree, "over" when more came in, "short" when less did. A
	   short payment does not settle the invoice. */
	function mpesa_amount_verdict($paid,$expected)
	{
		$paid=(float)$paid; $expected=(float)$expected;
		if($paid<$expected){ return "short"; }
		return $paid>$expected ? "over" : "ok";
	}
}

if(!function_exists("mpesa_is_safaricom_ip"))
{
	/* The addresses Safaricom publishes for Daraja callbacks. A callback from
	   anywhere else may be anyone's, so its receipt and amount are not taken on
	   trust - the payment is still settled by asking Daraja directly. */
	function mpesa_is_safaricom_ip($ip)
	{
		static $known=array("196.201.214.200","196.201.214.206","196.201.213.114","196.201.214.207",
			"196.201.214.208","196.201.213.44","196.201.212.127","196.201.212.138","196.201.212.129",
			"196.201.212.136","196.201.212.74","196.201.212.69");
		return in_array(trim((string)$ip),$known,true);
	}
}

if(!function_exists("mpesa_callback_url"))
{
	/* Where Safaricom should post the result of a booking push: the callback that
	   sits beside this file, on this server - wherever the push is made from (the
	   app's script or the web site's). */
	function mpesa_callback_url()
	{
		$host=trim((string)@$_SERVER["HTTP_HOST"]);
		$root=rtrim(str_replace("\\","/",(string)@$_SERVER["DOCUMENT_ROOT"]),"/");
		$here=str_replace("\\","/",__DIR__);
		$dir=($root!=="" && strpos($here,$root)===0) ? substr($here,strlen($root))
			: rtrim(str_replace("\\","/",dirname((string)@$_SERVER["SCRIPT_NAME"])),"/");
		return "https://".$host.$dir."/booking_stk_callback.php";
	}
}

?>
