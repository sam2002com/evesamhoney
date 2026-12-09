 <?php
 $pid=@$_REQUEST["pid"];
 ?>
<productitem class="wrapper">

<script language="javascript">
	var expanded = false;

	function showCheckboxes() {
	  var checkboxes = document.getElementById("checkboxes");
	  if (!expanded) {
		checkboxes.style.display = "block";
		expanded = true;
	  } else {
		checkboxes.style.display = "none";
		expanded = false;
	  }
	} 
	
</script>
<style>
	.multiselect {
	  
	}
	
	.selectBox {
	  position: relative;
	  
	}
	
	.selectBox select {
	  width: 100%;
	  font-weight: bold;
	  
	}
	
	.overSelect {
	  position: absolute;
	  left: 0;
	  right: 0;
	  top: 0;
	  bottom: 0;
	}
	
	#checkboxes { display: none; border: 1px #dadada solid; } 
	#checkboxes label { display: block; } 
	#checkboxes label:hover { background-color: #1e90ff; }
	
	#checkboxes1 { display: none; border: 1px #dadada solid; } 
	#checkboxes1 label { display: block; } 
	#checkboxes1 label:hover { background-color: #1e90ff; }
	
	#checkboxes2 { display: none; border: 1px #dadada solid; } 
	#checkboxes2 label { display: block; } 
	#checkboxes2 label:hover { background-color: #1e90ff; }
	
	#checkboxes3 { display: none; border: 1px #dadada solid; } 
	#checkboxes3 label { display: block; } 
	#checkboxes3 label:hover { background-color: #1e90ff; }

	 
</style>
	
<div class="gallery">
	<h2 class="w3ls_head">ADD BRANCH</h2>
	<div class="gallery-grids">
		<div class="panel-body">
            <div class="form">
							<?php
							if(isset($_POST['addbranch']))
							{
								
								$branch = $_POST['branch'];	
								$location = $_POST['location'];	
								$starttime="8:00 AM";
								$endtime="17:00 PM";   
								 
								if(empty($branch)     )
								{
									echo "<center><font color=red>All fields with red asterix are Mandatory</font></center>";
								}
								else
								{
									$check = fetchValue_query("select count(1) from branch  where name='$branch' and clientid='".@$_SESSION["ownerid"]."' ","0"); 
									if($check == 0)
									{ 	  							
										$rs_ =fetchValue_query("INSERT INTO `branch` (`id`, `companyid`, `county`, `area`, `latlng`, `name`, `theme_color`, `status`, `clientid`, `iconindex`, `starttime`, `endtime`) VALUES (NULL, '$pid', '', '$location', '', '$branch', '', '1', '".@$_SESSION["ownerid"]."', '', '$starttime', '$endtime');","");  
										$id=fetchValue_query("select max(id) from branch  where name='$branch' and clientid='".@$_SESSION["ownerid"]."' ","0");
									 									
										?>											
										<script type="text/javascript">
											location.replace('home.php?<?php echo encryptGET("act=view-branch&pid=$pid");?>');
										</script>
										<?php 
										exit;
									}
									else
									{
										echo "<center><font color=red>The branch already exist</font></center>";
									}
									
									
								}
							}
							
							?>
	<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-branch"); ?>'">Back</button></div>
			</div>
		 
		<br />   
	<p>&nbsp;</p>		 
             <form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
				<div class="form-group ">
					<label for="item" class="control-label col-lg-3">Name</label>
					<div class="col-lg-6">
						<input class=" form-control" id="branch" name="branch" value="" type="text" required="">
					</div>
				</div>	   
				<div class="form-group ">
					<label for="item" class="control-label col-lg-3">Location</label>
					<div class="col-lg-6">
						<input class=" form-control" id="location" name="location" value="" type="text" required="">
					</div>
				</div>    
				<div class="form-group">
					<div class="col-lg-offset-3 col-lg-6">
						<button class="btn btn-primary" name="addbranch" type="submit">Add branch</button>
						<button class="btn btn-default" type="reset">Reset</button>
					</div>
				</div>
			</form>
				
				
			</div>
		</div>
	</div>
</div>


</productitem>