<?php
 
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints where id='$id' 
	union select * from  complaints_processing where id='$id'   ");
	$complaints=@$rs_complaints[0]; 
	$_SESSION["cht_tkt"]=$complaints[1]; 
	$_SESSION["complaint_status"]=$complaints[14]; 
	$_SESSION["container"]=true; 
	 
?>	
 <div class="obj_details"  >
 	<div style="overflow:visible; " >
		<div  class="obj_details_title" ><h2  >Ticket Number : <font color="#FF0000"><?php echo $complaints[1]; ?></font></h2></div> 
		<div class="obj_details_title_action" style=" text-align:right;"  ><a href="home.php?act=resolved-complaints-details&cid=<?php echo @$id; ?>"  ><i class="fa fa-arrow-left awesome-box" aria-hidden="true" ></i>Back</a></div> 
	</div>
	<hr />
	 <div align="center" >
		<div style="overflow:visible; height:40px;">
			<font color="#0066FF" style="size:18px; font-weight:bold"><?php echo $complaints[7] ." - [".  $complaints[10] ."]"; ?> </font>
		</div>
		 <div  style="width:100%; height:100%; max-width:700px; border:thin solid; background-image: url(<?php echo $complaints[14]!="99" && $complaints[14]!="98" && $complaints[14]!="97" ?  "images/chat_bg.png" :   "images/chat_bg_dis.png";   ?> ); background-repeat:repeat;"   >  
			 
				<!-- <iframe src="https://intranet.kebs.org/kebs_app/cht_bx/_.php"   style="width:100%; height:100%; min-height:500px;" ></iframe>-->
				<?php
					include "../cht_bx/_.php";  /* was ../supermetro/cht_bx/_.php - a path outside this project that does not exist, so the staff reply box never rendered */
				?>
			  
		</div> 
	</div> 
	
	<div  style="width:100%; " align="center"   >  
	 
		 
		<style>
			.ck-editor__editable {min-height: 300px;}
		</style> 
	</div> 
	 
 </div>
