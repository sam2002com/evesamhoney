<?php
	include "globalfunc.php";
	
	if (!isset($_SERVER['PHP_AUTH_USER'])) {
		header('WWW-Authenticate: Basic realm="My Realm"');
		header('HTTP/1.0 401 Unauthorized');
		echo "{\"Status\":\"Error\",\"Details\":\"Unauthorized access\"}";
		exit;
	}else
	{
		if (@$_SERVER['PHP_AUTH_USER']=="superride" && $_SERVER['PHP_AUTH_PW']=="superride123" )
		{
		 
			$url="https://bulk.bongatech.co.ke/api/v1/send-sms";	 
			$msisdn=trim($_POST["txtMobile"]);
			$msg=trim($_POST["txtMsg"]);

			
			$cansend=true; 
			
			if($msisdn!="" && $msg!="" && $cansend==true)
			{
				$sms_sendid=date("YmdHis").substr($msisdn,strlen($msisdn)-9,9);
				$dated=date("d/m/Y");
				$time=date("H:i:s");
				$send_status="1";
				$send_message="Success";
				$response_status="";
				$response_message="";
				$vendor="syncit";
		
				fetchValue_query_tims("insert into ruser.sms_send (sms_sendid,msisdn,message,dated,time,send_status,send_message,response_status,response_message,vendor) values('$sms_sendid','$msisdn','$msg','$dated','$time','$send_status','$send_message','$response_status','$response_message','$vendor')","");
				
				$param= '[{"sender": "22847_NTSA","message": "'.$msg.'","phone": "'.$msisdn.'","correlator":'.$sms_sendid.'}]'; 		
				$post=curl_init();
				curl_setopt($post,CURLOPT_URL,$url);
				curl_setopt($post,CURLOPT_RETURNTRANSFER,1);
				curl_setopt($post,CURLOPT_CONNECTTIMEOUT ,60);
				curl_setopt($post, CURLOPT_SSL_VERIFYHOST, 0);
				curl_setopt($post, CURLOPT_SSL_VERIFYPEER, 0);
				curl_setopt($post,CURLOPT_POSTFIELDS,$param);
				$headers = array('Content-type: application/json','Accept: application/json','Authorization: Bearer eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9.eyJhdWQiOiIxIiwianRpIjoiZGRiYjJiY2QzMzk4Yjc5MzI0ZThiZDgyNDJmNGRlOWFhMjg3ODc3ZjQ2ZGU5NTU3ODE1ZGI4NzA0Y2RhMWJjZjA4MzQyZjIyM2I1ZDdhNTYiLCJpYXQiOjE1ODQ3MDQ4NTYsIm5iZiI6MTU4NDcwNDg1NiwiZXhwIjoxNjE2MjQwODU2LCJzdWIiOiIzNSIsInNjb3BlcyI6W119.ZEeWgL3brkp-UgA5WvEmUwkQxTra9GcA8IFSZdgSOh3kCmR_1UBsev4AlBmTjZlpo3D57kKiMhthrU0t1CHsg9PfrF6DCSr4jpJEVywHr2kNwsuIKzHmVdmSuEwj4vIHQPq4elHPTV9XQK1crxmMX_lArSva_L7TAU_zpvMA9BSwMecRniFDGzUSkEgz6R6awr62sK0vPhO7FHR2cVfjIEFOUnB9FxIdRQ1YRL3He_08Ek7IOcHFVQSb_wIyyaXwgS-KRRQtCd83c7QJgQUKle04F_liAQmxixz-gyRvlcxeQuvPjPFEVyI3XjqW9n4NDNvZf9Uqw8LjN_prKOljvOlnGyeUc8iv1lyF3iiahmLbBnVzinp6STqNeaRECcQeWgRCSZ_UP3bi40iJs2ThQDBiiKfgrbJEf-7PFMF94uj5pKj8jfWSGBoRntB3AAN98yJTOlpiToTGn7q5HUcvSwqOoNj-a4CGtaG-Iv8hvaOXrPdA_8eroAfmWoAYTeYH7lspJzhptJe5xTP8-MZypBTk1Kg10CmAb9FhN0efOzZZbZoVFlJAserQB07HcS26zltEnRr8fNaWJhzWT__pDgf5dSSX4LlEqk7A6mVsAzr8iGv8QB0R-hU0ICJkT5ZdxR94GBlF8Z_5U9Loh5-G9ZiW4MzE6kvFU9jLgntswfE');
				curl_setopt($post, CURLOPT_HTTPHEADER, $headers);
				$result=curl_exec($post);
				//echo curl_error($post);
				curl_close($post);
				$data = json_decode($result,true);
				if($data[0]["status"]==true)
				{
					$result_status="1";
				}else
				{
					$result_status="0";
				}
				$sms_sendid=$data[$i]["data"]["correlator"];
				$response=$data[$i]["message"];
				fetchValue_query_tims("update ruser.sms_send set response_status='$result_status',response_message='$response' where sms_sendid='$sms_sendid'","");
				echo $result;
				
			}else
			{
				$sms_sendid=date("YmdHis").substr($msisdn,strlen($msisdn)-9,9);
				$dated=date("d/m/Y");
				$time=date("H:i:s");
				$send_status="0";
				$send_message="Error, Invalid parameters";
				$response_status="";
				$response_message="";
				$vendor="syncit";
		
				fetchValue_query_tims("insert into ruser.sms_send (sms_send,msisdn,message,dated,time,send_status,send_message,response_status,response_message,vendor) values('$sms_sendid','$msisdn','$msg','$dated','$time','$send_status','$send_message','$response_status','$response_message','$vendor')","");
			
				echo '[{"status":false,"message":"Error, Invalid parameters","data":""}]';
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
