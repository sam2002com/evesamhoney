<?php
set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

if($_GET["sessid"]=="ATTMAS55c3e945dc5e4b6aa03bba7c335db88a"){
	$data = json_decode(file_get_contents('php://input'), true); 
	
	/*$file = 'deposit_callback.txt';
	// Open the file to get existing content
	$current = @file_get_contents($file);
	// Append a new person to the file
	$current .="\n\n\n". file_get_contents('php://input');
	// Write the contents back to the file
	file_put_contents($file, $current);*/ 
	 
	 
	 
	if( @$data["TransactionCode"]!=""){
		$invoice_no=$data["BillRefNumber"];
		$clientid=@fetchValue_query("select clientid from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0");
		$processid=@fetchValue_query("select id from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0"); 
		proc_log_payment_gateway($clientid ,$processid , "Deposit callback", "-" ,file_get_contents('php://input'));
		
		if((int)@$data["TransAmount"]>0 ){
			$transid=$data["TransactionCode"];  
			$invoice_no=$data["BillRefNumber"];
			$amount_paid=$data["TransAmount"];
			$payer_name=""; //$data["FullName"];
			$payer_number=$data["CustomerMobile"]; 
			$payment_method=$data["SourceChannel"];
			$clientid=@fetchValue_query("select clientid from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0");  
			if($clientid!=""){
				$merchant_code= @fetchValue_query("SELECT merchantcode FROM `client_director_settings` where clientid='$clientid'" ,"0");//$data["MerchantCode"];
				$date_time=date("Y-m-d");  
				 
				 
				$dup= fetchValue_query("select count(1) from payments where payment_ref='$transid' " ,"0");
				
				if((int)$dup==0){   
					$clientid=fetchValue_query("select clientid from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0"); 
					$amount_due=fetchValue_query("select amount_due from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0");  
					$current_amount=fetchValue_query("select amount_paid from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0");  
					$current_acc_amount=fetchValue_query("select amount from myacc where clientid='$clientid'" ,"0");   
					$invoiceid=fetchValue_query("select id from myacc_debit_invoice where invoice_no='$invoice_no'" ,"0"); 
					$new_amount=(float)$current_amount+(float)$amount_paid;
					$new_acc_amount=(float)$current_acc_amount+(float)$amount_paid;
					
					if((float)$new_amount<(float)$amount_due){
						$payment_status="0"; 
					}else{ 
						$payment_status="99"; 
					}
					 
					$digsig=encrypt_str($new_acc_amount,"evesam@135");    
					$response=str_replace("'","''",file_get_contents('php://input'));
					$rs=fetchValue_query("insert into payments values(NULL,'Postapay Deposit' ,'$invoiceid','$transid','$amount_paid', '$date_time', '$payment_method', '$payer_name','$clientid','$payer_number','$response' )" ,""); 
					$rs=fetchValue_query("INSERT INTO `myacc_debit` (`id`, `debit_ref`, `type`, `clientid`, `amount_debited`, `old_acc_balance`, `new_acc_balance`, `dated`) VALUES (NULL, '$invoice_no', '$payment_method', '$clientid', '$amount_paid', '$current_acc_amount', '$new_acc_amount', '$date_time');" ,"");
					$rs_=fetchValue_query("update `myacc_debit_invoice` set payer_names='$payer_name',payer_phone='$payer_number', amount_paid='$new_amount',status='$payment_status', date_paid='$date_time'   where invoice_no='$invoice_no' ","");
					
					$dup_my_acc=fetchValue_query("select count(1) from `myacc` where clientid='$clientid' ","0");
					if((int)$dup_my_acc==0){
						$rs_=fetchValue_query("INSERT INTO `myacc` (`id`, `clientid`, `amount`, `digsig`) VALUES (NULL, '$clientid', '$new_acc_amount', '$digsig')","");
					}else{
						$rs_=fetchValue_query("update `myacc` set amount='$new_acc_amount',digsig='$digsig' where clientid='$clientid' ","");
					} 
					//Transfer amount to utility account
						$dated=date("Y-m-d");
						$rs_=fetchValue_query("INSERT INTO `acc_move_fund_To_utility` (`id`, `MerchantCode`, `amount`, `clientid`, `status`,`dated`,`debit_ref`) VALUES (NULL, '$merchant_code', '$amount_paid', '$clientid', '1','$dated','$invoice_no');","");
						$moveid= fetchValue_query("select id from `acc_move_fund_To_utility` where `MerchantCode`='$merchant_code' and `amount`='$amount_paid' and`clientid`='$clientid' and `status`='1' and `dated`='$dated' and `debit_ref`='$invoice_no'   order by id desc","0");
						
						
						//**************************
						
						sleep(5);
						
						$request='{ "MerchantCode": "'.$merchant_code.'" }'; 
						
						$business_code=encrypt_str($merchant_code,"xtremex!@#$%");
						$temp_passkey=@fetchValue_query("select passkey from mobile_postapay_account where business_code='$business_code' ","0");
						$passkey=decrypt_str($temp_passkey,"xtremex!@#$%");
						
									
														 
						$curl = curl_init(); 
							curl_setopt_array($curl, array(
							  CURLOPT_URL => 'https://smartswitch.foster.co.ke/get-sasapay-balance',
							  CURLOPT_RETURNTRANSFER => true,
							  CURLOPT_ENCODING => '',
							  CURLOPT_MAXREDIRS => 10,
							  CURLOPT_TIMEOUT => 0,
							  CURLOPT_FOLLOWLOCATION => true,
							  CURLOPT_HTTP_VERSION => CURL_HTTP_VERSION_1_1,
							  CURLOPT_CUSTOMREQUEST => 'POST',
							  CURLOPT_POSTFIELDS =>$request,
							  CURLOPT_HTTPHEADER => array(
								'api-key: '.$passkey,
								'Content-Type: application/json'
							  ),
							)); 
							$responsex = curl_exec($curl); 
							
						curl_close($curl); 
						
						//**************************
						$datax = json_decode($responsex,true); 
						if(sizeof(@$datax ["data"]["Accounts"])>0){
							foreach($datax ["data"]["Accounts"] as $accounts){  
								if($accounts["account_label"]=="Working Account"){
									$amount= $accounts["account_balance"];
									if((int)$amount>=(int)$amount_paid){  
										$request='{"Amount":'. (int)$amount_paid.',"MerchantCode": "'.$merchant_code.'"}'; 
										
										$business_code=encrypt_str($merchant_code,"xtremex!@#$%");
										$temp_passkey=@fetchValue_query("select passkey from mobile_postapay_account where business_code='$business_code' ","0");
										$passkey=decrypt_str($temp_passkey,"xtremex!@#$%"); 
									 
										$curl = curl_init(); 
										curl_setopt_array($curl, array(
										CURLOPT_URL => 'https://smartswitch.foster.co.ke/move-money-working-to-utility',
										CURLOPT_RETURNTRANSFER => true,
										CURLOPT_ENCODING => '',
										CURLOPT_MAXREDIRS => 10,
										CURLOPT_TIMEOUT => 0,
										CURLOPT_FOLLOWLOCATION => true,
										CURLOPT_HTTP_VERSION => CURL_HTTP_VERSION_1_1,
										CURLOPT_CUSTOMREQUEST => 'POST',
										CURLOPT_POSTFIELDS =>$request,
										CURLOPT_HTTPHEADER => array(
											'api-key: '.$passkey, 
											'Content-Type: application/json'
										  ),
										));
										
										$response = curl_exec($curl);
										
										/*$file = 'accbalance.txt';
										// Open the file to get existing content
										$current = @file_get_contents($file);
										// Append a new person to the file
										$current .="\n\n\n Move money --> $request --> $response" ;
										 // Write the contents back to the file
										file_put_contents($file, $current);*/
										
										proc_log_payment_gateway($clientid ,$moveid , "Move deposit to utility", $request ,$response); 
											
										curl_close($curl); 
										$datax = json_decode($response,true);
										if($datax["status"]==true){
											$rs_=fetchValue_query("update `acc_move_fund_To_utility` set status='99' where id='$moveid'","");
										}	
									}
									break;
								} 
							} 
						}		
					//end of transfer to utility  
					$msg = "Ok";
					$StatusCode = 200;
					$StatusMessage ="Successful";
					echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
					   
				}else{
					$msg = "Error";
					$StatusCode = 303;
					$StatusMessage ="Duplicate confirmation";
					echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
				}
			}else{
				$msg = "Error";
				$StatusCode = 304;
				$StatusMessage ="Payment reference not found";
				echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
			}
		}else{
			$msg = "Error";
			$StatusCode = 302;
			$StatusMessage ="Invalid amount";
			echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
		}
	}else{
		$msg = "Error";
		$StatusCode = 305;
		$StatusMessage ="Unauthorised request";
		echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
	}
}else{
	$msg = "Error";
	$StatusCode = 301;
	$StatusMessage ="Invalid token";
	echo  "{\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\"}";
}
?>