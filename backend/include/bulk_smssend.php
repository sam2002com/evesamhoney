<?php
	include "admin.func.php";
	include "dbinfo.inc.php";
	if (!isset($_SERVER['PHP_AUTH_USER'])) {
		header('WWW-Authenticate: Basic realm="My Realm"');
		header('HTTP/1.0 401 Unauthorized');
		echo "{\"Status\":\"Error\",\"Details\":\"Unauthorized access\"}";
		exit;
	}else
	{		 
		if (@$_SERVER['PHP_AUTH_USER']=="superride" && $_SERVER['PHP_AUTH_PW']=="ABCDEFGHHABCD123456D" )
		{	  
			$url="https://sms.textsms.co.ke/api/services/sendbulk/";	 
			$msisdn=$_POST["txtMobile"];
			$msg=$_POST["txtMsg"];  
			$ownerid=@$_POST["ownerid"];
			  
			if($msisdn!="" && $msg!="" )
			{
				$msisdn=str_replace(" ","",$msisdn);
				$msisdn=str_replace(";",",",$msisdn);
				$mobiles=explode(",",$msisdn);
				$buffer_count=0;
				$param_count=0;
				$inner_bulk="";
				$param=array();					 
				
				for($x=0;$x<sizeof($mobiles);$x++)
				{			
					$sms_sendid=date("YmdHis").substr($mobiles[$x],strlen($mobiles[$x])-9,9);
					$dated=date("d/m/Y");
					$time=date("H:i:s");
					$send_status="1";
					$send_message="Success";
					$response_status="";
					$response_message="";
					$vendor="textsms";
				
					fetchValue_query("insert into sms_send (id,msisdn,message,dated,time,send_status,send_message,response_status,response_message,vendor,clientid) values(NULL,'$mobiles[$x]','$msg','$dated','$time','$send_status','$send_message','$response_status','$response_message','$vendor','$ownerid')","");
				
					if($inner_bulk=="")
					{
						$inner_bulk='{"shortcode": "TextSMS","message": "'.$msg.'","mobile": "'.trim($mobiles[$x]).'","clientsmsid": "'.$sms_sendid.'","partnerID": "12275", "apikey": "7d167f0afb1bcca51be217ecabf202c7","pass_type": "plain"}';
					}else
					{
						$inner_bulk.=',{"shortcode": "TextSMS","message": "'.$msg.'","mobile": "'.trim($mobiles[$x]).'","clientsmsid": "'.$sms_sendid.'","partnerID": "12275", "apikey": "7d167f0afb1bcca51be217ecabf202c7","pass_type": "plain"}';	
					}
					$buffer_count+=1;
					if($buffer_count==19)
					{
						$param[$param_count]= "[$inner_bulk]";
						$param_count+=1;
						$buffer_count=0;
						$inner_bulk="";
					}			
				}
				if($inner_bulk!="")
				{
					$param[$param_count]= "[$inner_bulk]";
					$buffer_count=0;
					$inner_bulk="";
				}
				
				  
				
				for($x=0;$x<sizeof($param);$x++)
				{
					$bulksms='{"count":'.sizeof($param).', "smslist":'.$param[$x].'}';
					$post=curl_init();
					curl_setopt($post,CURLOPT_URL,$url);
					curl_setopt($post,CURLOPT_RETURNTRANSFER,1);
					curl_setopt($post,CURLOPT_CONNECTTIMEOUT ,60);
					curl_setopt($post, CURLOPT_SSL_VERIFYHOST, 0);
					curl_setopt($post, CURLOPT_SSL_VERIFYPEER, 0);
					curl_setopt($post,CURLOPT_POSTFIELDS,$bulksms);
					$headers = array('Content-type: application/json','Accept: application/json');
					curl_setopt($post, CURLOPT_HTTPHEADER, $headers);
					$result=curl_exec($post);
					//echo curl_error($post);
					echo $result."<<<<";
					curl_close($post);
					$data = json_decode($result,true);
					for($i=0;$i<sizeof(@$data["responses"]);$i++)
					{
						if($data[$i]["response-description"]=="Success")
						{
							$result_status="1";
						}else
						{
							$result_status="0";
						}
						$sms_sendid=$data["responses"][$i]["clientsmsid"];
						$response=$data["responses"][$i]["response-description"];
						fetchValue_query("update sms_send set response_status='$result_status',response_message='$response' where id='$sms_sendid'","");				
					}	
					echo $result;
				}
			}else{
				echo '[{"status":"Error","message":"Error, Invalid parameters","data":""}]';
			} 
			
		}else
		{
			header('WWW-Authenticate: Basic realm="My Realm"');
			header('HTTP/1.0 401 Unauthorized');
			echo "{\"Status\":\"Error\",\"Details\":\"Unauthorized access\"}";
			exit;
		}
		
	}
?>