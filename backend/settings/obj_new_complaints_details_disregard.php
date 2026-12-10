<?php
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints where id='$id' ");
	$complaints=@$rs_complaints[0]; 
	 
?>	
 <div class="obj_details"  style="background-color:#FFE0E0;" >
 	<div style="overflow:visible; ">
		<div  class="obj_details_title" ><h2  >Ticket Number : <font color="#FF0000"><?php echo $complaints[1]; ?></font></h2></div> 
		<div class="obj_details_title_action" style=" text-align:right;"  ><a href="home.php?act=new-complaints-details&cid=<?php echo @$id; ?>"  ><i class="fa fa-arrow-left awesome-box" aria-hidden="true" ></i>Back</a></div> 
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Disregard complaint
	</div>
	<!--<div  style="width:100%;"  >  
		<div class="obj_container_row">
			<div class="obj-col-1"  >Position :</div>
			<div class="obj-col-2">
				<?php //echo $obj[4]; ?>
			</div>
		</div> 
	</div> -->
	<hr />
	
	<div  style="width:100%; " align="center"   >  
	 
		 <form action="#" name="frmApp" method="post" enctype="multipart/form-data" >
			<input type="hidden" value="<?php echo @$complaints[0]; ?>" id="cid" name="cid" /> 
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Reasons for disregarding</div>
			 	<div style="width:100%; margin-bottom:10px;" ><textarea name="txtReason" id="txtReason" rows="5" style="width:100%"></textarea></div> 
			</div>
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Notification to complainant</div>
			 	<div style="width:100%; margin-bottom:10px;" ><textarea name="txtNotification" id="txtNotification" rows="3" style="width:100%"></textarea></div> 
			</div>
			<hr  />
			<div style="width:100%; margin-bottom:10px;max-width:400px;">
			<?php if(is_allowed("view-shortlist-staff")==true)  
				{ ?>
				<button class="btn btn-primary" style="width:100%" name="btnDisregard" type="submit" onClick="if(confirm('Are you sure you want to disregard this complaint?')==false){return false;}"  >Submit</button> 
				<?php } ?> 
			</div>  
		</form>
		<style>
			.ck-editor__editable {min-height: 300px;}
		</style> 
	</div> 
	 
 </div>
