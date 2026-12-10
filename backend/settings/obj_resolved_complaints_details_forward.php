<?php
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints_processing where id='$id' ");
	$complaints=@$rs_complaints[0]; 
	 
?>	
 <div class="obj_details"   >
 	<div style="overflow:visible; ">
		<div  class="obj_details_title" ><h2  >Ticket Number : <font color="#008800"><?php echo $complaints[1]; ?></font></h2></div> 
		<div class="obj_details_title_action" style=" text-align:right;"  ><a href="home.php?act=resolved-complaints-details&cid=<?php echo @$id; ?>"  ><i class="fa fa-arrow-left awesome-box" aria-hidden="true" ></i>Back</a></div> 
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Forward complaint for action
	</div>
  
	
	<div  style="width:100%; " align="center"   >  
	 
		 <form action="#" name="frmApp" method="post" enctype="multipart/form-data" >
			<input type="hidden" value="<?php echo @$complaints[0]; ?>" id="cid" name="cid" />  
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Section</div>
			 	<div style="width:100%; margin-bottom:10px; margin-left:20px;" >
					<select class="form-control " name ="sectionid" onchange="document.frmApp.submit();"   >   
						<?php
						$rs_sections=fetchValue_array("select * from users_sections");
						foreach($rs_sections as $section)
						{ 
							?>
							<option value="<?php echo $section[0]; ?>" <?php if(@$_REQUEST["sectionid"]==$section[0]){?> selected="selected" <?php } ?> ><?php echo $section[1]; ?></option> 
							<?php
						}
						?>
					</select>
				</div> 
			</div>
			<?php
				if(@$_REQUEST["sectionid"]==""){ $_REQUEST["sectionid"]=@$rs_sections[0][0];}
			?>
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Allocated staff</div>
			 	<div style="width:100%; margin-bottom:10px; margin-left:20px;" >
					<select class="form-control " name ="staffid" onchange="document.frmApp.submit();"   >
						<option value="" <?php if(@$_REQUEST["staffid"]==""){echo "selected=\"selected\""; }?>>Any Staff</option>  
						<?php
						$rs_staff=fetchValue_array("select * from users where sectionid='".(int)@$_REQUEST["sectionid"]."'");
						foreach($rs_staff as $staff)
						{
						 
							?>
							<option value="<?php echo $staff[0]; ?>" <?php if(@$_REQUEST["staffid"]==$staff[0]){?> selected="selected" <?php } ?> ><?php echo $staff[1]; ?></option> 
							<?php
						}
						?>
					</select>
				</div> 
			</div>
			
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Actions required</div>
			 	<div style="width:100%; margin-bottom:10px; margin-left:20px;" ><textarea name="txtAction" id="txtAction" rows="5" style="width:100%">Resolve the complaint</textarea></div> 
			</div> 
			<hr  />
			<div style="width:100%; margin-bottom:10px;max-width:400px;">
			<?php if(is_allowed("view-shortlist-staff")==true)  
				{ ?>
				<button class="btn btn-primary" style="width:100%" name="btnForward" type="submit" onClick="if(confirm('Are you sure you want to forward this complaint to selected section?')==false){return false;}"  >Forward</button> 
				<?php } ?> 
			</div>  
		</form>
		<style>
			.ck-editor__editable {min-height: 300px;}
		</style> 
	</div> 
	 
 </div>
