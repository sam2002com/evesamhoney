<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">DISREGARDED COMPLAINT DETAILS</h2>
	<div class="gallery-grids">
    	<div>
	<?php 
	
	
	
	if(@$_REQUEST['do'] == 'pub')
	{
		 	 
	}
	else if(@$_REQUEST['do'] == 'del')
	{
		 	 
	}
	else if(@$_REQUEST['do'] == 'res' )  
	{
		 if(isset($_POST['btnRestore']))
		 {
		 	//move complaints
			$id = @$_REQUEST['cid'];
			$ticket_no=fetchValue_query("select ticket_no from  complaints_closed  where id='$id' ","0");
			$dated=date("Y-m-d H:i:s");
			$timed=date("H:i:s");
			$reason= str_replace("'","''", @$_POST['txtReason']);
			$rs_=fetchValue_query("update  complaints_action
			set  
			action_taken='restored complaint: $reason',
			resolution_date='$dated',
			resolution_time='$timed',
			status='99' 
			where ticket_no='$ticket_no' and status='0'" ,""); 
			$rs_=fetchValue_query("update  complaints_closed
			set   
			status='2' 
			where id='$id'" ,"");
			
			$notification= str_replace("'","''", @$_POST['txtNotification']);
			$message="your complaint has been restored, reason: $notification";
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
			proc_log("complaints",$ticket_no,"Restored complaint for action","Restored");
			header("location:home.php?act=disregarded-complaints");
		 }else
		 { 
			  include("obj_disregarded_complaints_details_restore.php");
		 }
	}   else if(@$_REQUEST['do'] == 'cht' )  
	{
		 
	  
		include("obj_disregarded_complaints_chat.php"); 
	}
	else
	{    
		include("obj_disregarded_complaints_details.php"); 
		 
	}
	?> 
		</span>
	</div> 
</div>


</section>