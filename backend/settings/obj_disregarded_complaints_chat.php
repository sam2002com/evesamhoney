<?php
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints_closed where id='$id' ");
	$complaints=@$rs_complaints[0]; 
	$_SESSION["cht_tkt"]=$complaints[1];
	$_SESSION["complaint_status"]=$complaints[14]; 
	$_SESSION["container"]=true; 
	 
?>	
 <div class="obj_details"  >
 	<div style="overflow:visible;   ">
		<div  class="obj_details_title" ><h2  >Ticket Number : <font color="#FF0000"><?php echo $complaints[1]; ?></font></h2></div> 
		<div class="obj_details_title_action" style=" text-align:right;"  ><a href="home.php?act=new-complaints-details&cid=<?php echo @$id; ?>"  ><i class="fa fa-arrow-left awesome-box" aria-hidden="true" ></i>Back</a></div> 
	</div>
	<hr />
	<div  align="center" >
		<div style="overflow:visible; height:40px;">
			<font color="#0066FF" style="size:18px; font-weight:bold"><?php echo $complaints[7] ." - [".  $complaints[10] ."]"; ?> </font>
		</div>
		 <div  style="width:100%; height:100%;  max-width:700px;"  >  
			 
				 <iframe src="https://intranet.kebs.org/kebs_app/cht_bx/_.php"   style="width:100%; height:100%; min-height:500px;" ></iframe>
			  
		</div> 
	</div> 
		
		<div  style="width:100%; " align="center"   >  
		 
			 <form action="#" name="frmApp" method="post" enctype="multipart/form-data" >
				<input type="hidden" value="<?php echo @$complaints[0]; ?>" id="cid" name="cid" />  
				<div style="width:100%; margin-bottom:10px;max-width:400px;">
					<button class="btn btn-primary" style="width:100%" name="btnCloseStaff" type="button" onClick="document.location='home.php?act=new-complaints-details&cid=<?php echo @$complaints[0]; ?>'"   >Exit</button>  
			</div>
		  
		</form>
		<style>
			.ck-editor__editable {min-height: 300px;}
		</style> 
	</div> 
	 
 </div>
