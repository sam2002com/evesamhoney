<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">PENDING COMPLAINT DETAILS</h2>
	<div class="gallery-grids">
    	<div>
	<?php 
	
	$id = row_id(@$_REQUEST['cid']);
	
	if(@$_REQUEST['do'] == 'pub')
	{
		 	 
	} 
	else
	{   
		include("obj_pending_complaints_details.php"); 
		 
	}
	?> 
		</span>
	</div> 
</div>


</section>