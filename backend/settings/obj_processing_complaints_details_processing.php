<?php
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints_processing where id='$id' "); 
	$complaints=@$rs_complaints[0]; 
	$rs_action = fetchValue_array("select * from  complaints_action where ticket_no='$complaints[1]' and status='0' and issued_to='".@$_SESSION["myid"]."' ");
	$actions=@$rs_action[0]; 
	 
	 
?>	
 <div class="obj_details"   >
 	<div style="overflow:visible; ">
		<div  class="obj_details_title" ><h2  >Ticket Number : <font color="#008800"><?php echo $complaints[1]; ?></font></h2></div> 
		<div class="obj_details_title_action" style=" text-align:right;"  ><a href="home.php?act=process-complaints-details&cid=<?php echo @$id; ?>"  ><i class="fa fa-arrow-left awesome-box" aria-hidden="true" ></i>Back</a></div> 
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Process complaint
	</div>
  
	
	<div  style="width:100%; " align="center"   >  
	 
		 <form action="#" name="frmApp" method="post" enctype="multipart/form-data" >
			<input type="hidden" value="<?php echo @$complaints[0]; ?>" id="cid" name="cid" />  
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Actions expected</div>
			 	<div style="width:100%; margin-bottom:10px; margin-left:20px;" ><textarea name="txtActionExpected" id="txtActionExpected" rows="5" style="width:100%; background-color:#EFEFEF" readonly="readonly"><?php echo $actions[10]; ?></textarea></div> 
			</div> 
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Resolution</div>
			 	<div style="width:100%; margin-bottom:10px; margin-left:20px;" ><textarea name="txtAction" id="txtAction" rows="5" style="width:100%"  placeholder="Capture taken action here" ><?php echo @$_POST["txtAction"]; ?></textarea></div> 
			</div> 
			<script language="javascript">
				function cloneAttachment()
				{   
					var file=document.getElementById("attachment").cloneNode(true);
					file.value = "";
					document.getElementById("supplier_attachment_cont").appendChild(file) 
				}
			</script>
			<div   style="width:100%; margin-bottom:10px;" align="left">
				<div   style="position:relative; "  >
					<div  >Attachment</div>
					<div style="width:100%; margin-bottom:10px; margin-left:20px;" >
						<input class=" form-control" id="attachment" name="attachment[]" type="file" style="margin-bottom:10px;" onchange="if(this.files[0].name ==''){document.getElementById('add_attachment').style.visibility='hidden';}else{if(document.getElementById('supplier_attachment_cont').childElementCount<=1)
					{document.getElementById('add_attachment').style.visibility='visible';}}"  >
						<div id="supplier_attachment_cont">  
						</div>
					</div>
					  
					<a href="#" id="add_attachment" style=" visibility:hidden" onclick="this.style.visibility='hidden';cloneAttachment()"> <img class="zoomicon"  src= "images/add.png" alt= "Add more attachments"  title= "Add more attachments"> </a>
				</div> 
				
			</div>
			
			<div  style="width:100%; margin-bottom:10px;" align="left">
				<div  >Next action</div>
			 	<div style="width:100%; margin-bottom:10px; padding-top:10px " > 
					<select name ="nxtaction" onchange="if(this.value=='resolved'){document.getElementById('btnComplete').style.display='block';document.getElementById('btnForward').style.display='none';document.getElementById('forwardingControls').style.display='none';}else{document.getElementById('btnComplete').style.display='none';document.getElementById('btnForward').style.display='block'; document.getElementById('forwardingControls').style.display='block';}" >   
						 <option value="resolved" <?php if(@$_POST["nxtaction"]=="" || @$_POST["nxtaction"]=="resolved" ){echo "selected=\"selected\""; }?>     >Mark as resolved</option>  
						 <option value="forward"  <?php if( @$_POST["nxtaction"]=="forward" ){echo "selected=\"selected\""; }?> >Forward for further action</option>  
					</select>
				</div> 
			</div>
			<div id="forwardingControls" style=" <?php if( @$_POST["nxtaction"]=="forward" ){echo "display:block;"; }else{echo "display:none;"; }?>">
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
					<div style="width:100%; margin-bottom:10px; margin-left:20px;" ><textarea name="txtAction_required" id="txtAction_required" rows="5" style="width:100%; " ><?php echo @$_POST["txtAction_required"]; ?></textarea></div> 
				</div> 
			</div>
			<hr  />
			<div style="width:100%; margin-bottom:10px;max-width:400px;">  
				<button class="btn btn-primary" style="width:100%; <?php if(@$_POST["nxtaction"]=="" || @$_POST["nxtaction"]=="resolved" ){echo "display:block;"; }else{echo "display:none;"; }?> " name="btnComplete" id="btnComplete" type="submit" onClick="if(confirm('Are you sure you want to mark this complaint as complete?')==false){return false;}"  >Mark as Resolved</button>
				<button class="btn btn-primary"  style="width:100%; <?php if( @$_POST["nxtaction"]=="forward" ){echo "display:block;"; }else{echo "display:none;"; }?> " name="btnForward" id="btnForward" type="submit" onClick="if(confirm('Are you sure you want to forward this complaint?')==false){return false;}"  >Forward</button>  
			</div>  
		</form>
		<style>
			.ck-editor__editable {min-height: 300px;}
		</style> 
	</div> 
	 
 </div>
