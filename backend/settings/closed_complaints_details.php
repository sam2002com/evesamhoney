<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">CLOSED COMPLAINT DETAILS</h2>
	<div class="gallery-grids">
    	<div>
	<?php 
	
	$id = row_id(@$_REQUEST['cid']);
	
	if(@$_REQUEST['do'] == 'pub')
	{
		 	 
	} else if(@$_REQUEST['do'] == 're' )  
	{
		 if(isset($_POST['btnReopen']))
		 {
		 	//move complaints
			$id = row_id(@$_REQUEST['cid']);
			$ticket_no=fetchValue_query("select ticket_no from  complaints_closed where id='$id' ","0");
			$dated=date("Y-m-d H:i:s");
			$timed=date("H:i:s");
			$reason= string_sanitize(@$_POST['txtReason']);
			$previous_actionid=fetchValue_query("select id from  complaints_action where ticket_no='$ticket_no' and complaint_after_status ='99' order by id desc" ,"0");  
		 
			$support_channel="Customer care";
			$issued_by="System";
			$issued_to=@$_SESSION["myid"];
			$action_expected="Forward to the right support team";
			$previous_action="";
			$action_type="main";  
			$new_actionid = addAction($ticket_no,$support_channel,$issued_by,$issued_to,$previous_actionid,$action_expected,$action_type);
			$rs__=fetchValue_query("update  complaints_action set next_actionid='$new_actionid' where id='$previous_action'" ,"");
			
			
			$rs_=fetchValue_query("update  complaints_closed
			set   
			status='2' 
			where id='$id'" ,"");
			
			$notification= string_sanitize(@$_POST['txtNotification']);
			$message="your complaint has been re-opened, reason: $notification";
			$quoteid="";
			$remoteid="";
			$type="notification";
			$deviceid=fetchValue_query("select deviceid from  complaints_closed  where id='$id' ","0");
			sendMessage($ticket_no,$message,$quoteid,$type,$deviceid);
			/* Was move_rows_into_table(). The queue a complaint is in is now derived
			   from its status - complaints_processing and complaints_closed are
			   views over `complaints` - so the stage change IS the status write
			   that already happens alongside this call. Moving rows would insert
			   into a view and duplicate them in the base table. */ 
			proc_log("complaints",$ticket_no,"Re-opened complaint for action","Re-opened");
			header("location:home.php?act=closed-complaints");
		 }else
		 { 
			  include("obj_closed_complaints_details_reopen.php");
		 }
	}
	else
	{   
		include("obj_closed_complaints_details.php"); 
		 
	}
	?> 
		</span>
	</div> 
</div>


</section>