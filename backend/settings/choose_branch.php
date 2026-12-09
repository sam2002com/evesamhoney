<link href="css/style_advert.css?<?php echo "r=".time();?>" rel='stylesheet' type='text/css' />
<section class="wrapper"> 
<div class="gallery">
	<h2 class="w3ls_head">CHOOSE BRANCH</h2>
	<div class="gallery-grids">
    	<div>
	<?php 
	
	 
	if(@$_REQUEST['bid'] != '')
	{
		$_SESSION["branchid"]=fetchValue_query("select id from branch where id='".(int)@$_REQUEST["bid"]."' and clientid= '".@$_SESSION["ownerid"]."'",0); 
		$_SESSION["companyid"]=fetchValue_query("select companyid from branch where id='".$_SESSION["branchid"]."'",0); 
		$act=@$_REQUEST["act"]; 
		header("location:home.php?". encryptGET("act=$act"));	
		exit;	  
	}   
	else
	{   
		include("obj_choose_branch.php"); 
	}
	?> 
		</span>
	</div> 
</div>


</section>