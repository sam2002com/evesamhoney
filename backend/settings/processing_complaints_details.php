<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">PROCESSING COMPLAINT DETAILS</h2>
	<div class="gallery-grids">
    	<div>
	<?php  
	
		$id = row_id(@$_REQUEST['cid']);
		
		if(@$_REQUEST['do'] == 'pub')
		{
				 
		}
		else if(@$_REQUEST['do'] == 'f')
		{
			if(isset($_POST['btnForward']))
			{
				//move complaints
				$id = row_id(@$_REQUEST['cid']);
				$ticket_no=fetchValue_query("select ticket_no from  complaints_processing  where id='$id' ","0");
				$dated=date("Y-m-d H:i:s");
				$timed=date("H:i:s");
				$action=string_sanitize(@$_POST['txtAction']);
				 
				$sectionid=string_sanitize(@$_POST['sectionid']);
				$support_channel=sql_escape(fetchValue_query("select section from  users_sections where id='$sectionid'" ,"0"));
				$previous_action= fetchValue_query("select id from  complaints_action where ticket_no='$ticket_no' and status='0'" ,"0");
				
				$rs_=fetchValue_query("update  complaints_action
				set  
				action_taken='$action',
				resolution_date='$dated',
				resolution_time='$timed',
				status='99',
				complaint_after_status='3'
				where ticket_no='$ticket_no' and status='0'" ,""); 
				 $rs_=fetchValue_query("update  complaints_processing
				set   
				status='3' 
				where id='$id'" ,""); 
				 
				$message="Your complaint has been forwarded to $support_channel for further action";
				$quoteid="";
				$remoteid="";
				$type="notification";
				$deviceid=fetchValue_query("select deviceid from  complaints_processing  where id='$id' ","0");
				sendMessage($ticket_no,$message,$quoteid,$type,$deviceid);
				
				proc_log("complaints",$ticket_no,"Complaint forwarded to $support_channel for further action","Forwarded");
				
				$staffid=row_id(@$_POST['staffid']);
				if($staffid=="")
				{	
					$issued_by="System";
					$staffid=fetchValue_query(" select id,(select count(1) as counter from .complaints_action t where t.status='0' and t.issued_to=u.id) as counter from users u where sectionid='$sectionid' and status ='1' order by counter asc " ,"0");
					 
				}else{
					$issued_by=@$_SESSION["myid"];
				} 
				
				
									//upload attachment
				for($x=0;$x<sizeof($_FILES['attachment']["name"]);$x++) 
				{   
					if(is_file($_FILES['attachment']['tmp_name'][$x]) && attachment_allowed($_FILES['attachment']['name'][$x]))
					{
						$entity_type="Evidence attachment for complaint with ticket_no: $ticket_no ";
						$entityid=$ticket_no;
						$imgid=date("Ymdhis").$x;
						$tag ="$ticket_no";
						$info = pathinfo($_FILES['attachment']['name'][$x]);
						$ext = pathinfo($_FILES['attachment']['name'][$x], PATHINFO_EXTENSION);  
						$newname = $entityid."_".$imgid.".".$ext;				
						$target =  '../media/attachments/'.$newname; 
						$uploaded_by=@$_SESSION["names"];
						$upload_date=date("Y-m-d");
						move_uploaded_file( $_FILES['attachment']['tmp_name'][$x], __DIR__ ."/".$target); 
						$rs_=fetchValue_query("insert into attachment  values (NULL,'$entityid','$entity_type','$target','$tag','$uploaded_by','$upload_date')",""); 
					}
				}
				
				
				$staff_names=sql_escape(fetchValue_query(" select names  from  users where id='$staffid'" ,"0"));
				$issued_to=$staffid;
				$action_expected=$action; 
				$action_type="main"; 
				$new_actionid = addAction($ticket_no,$support_channel,$issued_by,$issued_to,$previous_action,$action_expected,$action_type);
				$rs__=fetchValue_query("update  complaints_action set next_actionid='$new_actionid' where id='$previous_action'" ,"");
				 
				 
				if($issued_by=="System")
				{
					proc_log("",$ticket_no,"System auto allocated complaint to $staff_names ","Auto allocated"); 
				}else
				{
					proc_log("",$ticket_no,@$_SESSION["names"]." allocated complaint to $staff_names ","Allocated");
				}  
				 
				header("location:home.php?act=process-complaints");
				exit;
			}else if(isset($_POST['btnComplete']))
			{
				//move complaints
				$id = row_id(@$_REQUEST['cid']);
				$ticket_no=fetchValue_query("select ticket_no from  complaints_processing  where id='$id' ","0");
				$dated=date("Y-m-d H:i:s");
				$timed=date("H:i:s");
				$action=string_sanitize(@$_POST['txtAction']); 
				 
				$rs_=fetchValue_query("update  complaints_action
				set  
				action_taken='$action', 
				resolution_date='$dated',
				resolution_time='$timed',
				status='99',
				complaint_after_status='5'
				where ticket_no='$ticket_no' and status='0'" ,""); 
				
				 
				
				$rs_=fetchValue_query("update  complaints_processing 
				set   
				status='5' 
				where id='$id'" ,"");
				 
				$message="Your complaint has been as resolved";
				$quoteid="";
				$remoteid="";
				$type="notification";
				$deviceid=fetchValue_query("select deviceid from  complaints_processing  where id='$id' ","0");
				sendMessage($ticket_no,$message,$quoteid,$type,$deviceid); 
				proc_log("complaints",$ticket_no,"Complaint has been marked as resolved by ".@$_SESSION["names"]."","Resolved");
				
									//upload attachment
				for($x=0;$x<sizeof($_FILES['attachment']["name"]);$x++) 
				{   
					if(is_file($_FILES['attachment']['tmp_name'][$x]) && attachment_allowed($_FILES['attachment']['name'][$x]))
					{
						$entity_type="Evidence attachment for complaint with ticket_no: $ticket_no ";
						$entityid=$ticket_no;
						$imgid=date("Ymdhis").$x;
						$tag ="$ticket_no";
						$info = pathinfo($_FILES['attachment']['name'][$x]);
						$ext = pathinfo($_FILES['attachment']['name'][$x], PATHINFO_EXTENSION);  
						$newname = $entityid."_".$imgid.".".$ext;				
						$target =  '../media/attachments/'.$newname; 
						$uploaded_by=@$_SESSION["names"];
						$upload_date=date("Y-m-d");
						move_uploaded_file( $_FILES['attachment']['tmp_name'][$x], __DIR__ ."/".$target); 
						$rs_=fetchValue_query("insert into attachment  values (NULL,'$entityid','$entity_type','$target','$tag','$uploaded_by','$upload_date')",""); 
					}
				}
				 
				header("location:home.php?act=process-complaints");
				exit;
			}
			include("obj_processing_complaints_details_processing.php");	  
		}
		else if(@$_REQUEST['do'] == 'dis' )  
		{
			 if(isset($_POST['btnDisregard']))
			 {
				//move complaints
				$id = row_id(@$_REQUEST['cid']);
				$ticket_no=fetchValue_query("select ticket_no from  complaints  where id='$id' ","0");
				$dated=date("Y-m-d H:i:s");
				$timed=date("H:i:s");
				$reason= string_sanitize(@$_POST['txtReason']);
				$rs_=fetchValue_query("update  complaints_action
				set  
				action_taken='disregarded complaint: $reason',
				resolution_date='$dated',
				resolution_time='$timed',
				status='99' 
				where ticket_no='$ticket_no' and status='0'" ,""); 
				$rs_=fetchValue_query("update  complaints 
				set   
				status='97' 
				where id='$id'" ,"");
				
				$notification= string_sanitize(@$_POST['txtNotification']);
				$message="your complaint has been disregarded, reason: $notification";
				$quoteid="";
				$remoteid="";
				$type="notification";
				$deviceid=fetchValue_query("select deviceid from  complaints_processing  where id='$id' ","0");
				sendMessage($ticket_no,$message,$quoteid,$type,$deviceid);
				/* Was move_rows_into_table(). The queue a complaint is in is now derived
			   from its status - complaints_processing and complaints_closed are
			   views over `complaints` - so the stage change IS the status write
			   that already happens alongside this call. Moving rows would insert
			   into a view and duplicate them in the base table. */ 
				proc_log("complaints",$ticket_no,"Marked complaint as disregarded","Disregard");
				header("location:home.php?act=process-complaints");
			 }else
			 { 
				  include("obj_processing_complaints_details_disregard.php");
			 }
		} else if(@$_REQUEST['do'] == 'pfp' )  
		{ 
			$ticket_no=fetchValue_query("select ticket_no from  complaints_processing  where id='$id' ","0");
			$previous_actionid= fetchValue_query("select id from  complaints_action  where ticket_no='$ticket_no' and status='0' ","0"); 
			$prev_staffid= fetchValue_query("select issued_to from  complaints_action where status='0' and id='$previous_actionid'" ,"0");
			$rs_=fetchValue_query("update  complaints_action set status='97' where id='$previous_actionid'" ,""); 
			
			$sectionid=fetchValue_query("select sectionid from complaints_processing where ticket_no='$ticket_no'",0);
			$support_channel=sql_escape(fetchValue_query("select section from users_sections where id='$sectionid'",0));
			$issued_by="System";
			$issued_to=@$_SESSION["myid"];
			$action_expected= fetchValue_query("select action_required from  complaints_action  where id='$previous_actionid'","0");
			$action_type="main";
			 
			$actionid = addAction($ticket_no,$support_channel,$issued_by,$issued_to,$previous_actionid,$action_expected,$action_type); 
			 
			$dated=date("Y-m-d H:i:s");
			$timed=date("H:i:s");
			$rs_=fetchValue_query("update  complaints_action
			set 
			next_actionid='$actionid',
			action_taken='reallocate',
			resolution_date='$dated',
			resolution_time='$timed'  
			where id='$previous_actionid'" ,""); 
		 
			$staff_name=sql_escape(@fetchValue_query("select names from users where id='$prev_staffid'",0));
		 	 
			proc_log("complaints",$ticket_no,"Pulled unattended complaint from $staff_name in $support_channel","Pull");  
			include("obj_processing_complaints_details.php"); 
		
		}  else if(@$_REQUEST['do'] == 'cht' )  
		{  
			include("obj_processing_complaints_chat.php"); 
		}
		else
		{    
			 
			$ticket_no=fetchValue_query("select ticket_no from  complaints_processing  where id='$id' ","0");
			$message="Your complaint has been opened for resolution";
			$dup=fetchValue_query("select count(1) from  complaint_chat where ticket_no='$ticket_no' and message='$message'",0);
			if((int)$dup==0){ 
				$quoteid="";
				$remoteid="";
				$type="notification";
				$deviceid=fetchValue_query("select deviceid from  complaints_processing  where id='$id' ","0");
				sendMessage($ticket_no,$message,$quoteid,$type,$deviceid);
			}
			include("obj_processing_complaints_details.php"); 
			 
		}
	?> 
		</span>
	</div> 
</div>


</section>