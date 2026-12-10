<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">ADD CONTACTS</h2>
	<div class="gallery-grids">
		<div class="panel-body">
            <div class="form">
				<?php
				if(isset($_POST['addcontact_us']))
				{
					
					 
					$name = $_POST['name'];	 
					$contacts = str_replace(" ","", $_POST['contacts']);  
					$branchid= $_POST['branchid'];	
					$companyid= $_POST['companyid'];
					$function= $_POST['function'];		 	 	   
					 
					if(empty($name) || empty($contacts)     )
					{
						echo "<center><font color=red>All fields with red asterix are Mandatory</font></center>";
					}
					else
					{
						$check = fetchValue_query("select count(1) from contact_us where name='$name' and clientid='".@$_SESSION["ownerid"]."' and branchid='$branchid' and companyid='$companyid'  ","0"); 
						if($check == 0)
						{  
														
							$rs_user=fetchValue_query("insert into contact_us values(NULL,'$name','$contacts','1','".@$_SESSION["ownerid"]."','$companyid','$branchid','$function' )","");  
							?>
							<script language="javascript">
								alert("New contacts added");
								document.location="home.php?<?php echo encryptGET("act=view-contacts"); ?>";
							</script>
							<?php 
							exit;
							 
						}
						else
						{
							echo "<center><font color=red>Connection to this server is already set</font></center>";
						}
						
						
					}
				}
				
				?>
	<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-contacts"); ?>'">Back</button></div>
			</div>
		</div>
		<br />   
	<p>&nbsp;</p>		 
                  <form class="cmxform form-horizontal " id="frmApp" name="frmApp" method="post" action="" enctype="multipart/form-data">
					<div class="form-group ">
						<label for="name" class="control-label col-lg-3">Name</label>
						<div class="col-lg-6">
							<input class=" form-control" id="name" name="name" value="<?php echo @$_REQUEST["name"]; ?>" type="text" required="">
						</div>
					</div>	 
					<div class="form-group ">
						<label for="contacts" class="control-label col-lg-3">Contacts</label>
						<div class="col-lg-6"> 
							<input class=" form-control" id="contacts" name="contacts" value="<?php echo @$_REQUEST["contacts"]; ?>" type="text" required="">
						</div>
					</div> 
					<div class="form-group ">
						<label for="item" class="control-label col-lg-3">Company</label>
						<div class="col-lg-6">
							<select class=" form-control" id="companyid" name="companyid" onchange="document.frmApp.submit();" > 
								<option value="" >All</option>
							 	<?php
								$rs_company=fetchValue_array("select * from company where clientid='".@$_SESSION["ownerid"]."'");
								foreach($rs_company as $company){ 
								?>   
									<option value="<?php echo $company[0]; ?>" <?php if(@$_POST["companyid"]==$company[0]){echo "selected=\"selected\"";}?>   ><?php echo $company[1]; ?></option>  
							 	<?php
								}
							 	?>
						 </select>
						</div>
					</div>
					<div class="form-group " style="display:<?php echo @$_REQUEST["companyid"]==""?"none":"block"; ?>">
						<label for="item" class="control-label col-lg-3">Branch</label>
						<div class="col-lg-6">
							<select class=" form-control" id="branchid" name="branchid" > 
								<option value="" >All</option>
							 	<?php
								$companyid=@$_POST["companyid"];
								$rs_branches=fetchValue_array("select * from branch where clientid='".@$_SESSION["ownerid"]."' and companyid='$companyid'");
								foreach($rs_branches as $branch){ 
								?>   
									<option value="<?php echo $branch[0]; ?>" ><?php echo $branch[5]; ?></option>  
							 	<?php
								}
							 	?>
						 </select>
						</div>
					</div> 
					<div class="form-group " style="">
						<label for="item" class="control-label col-lg-3">Contact function</label>
						<div class="col-lg-6">
							<select class=" form-control" id="function" name="function" >  
							 	<?php 
								$str_data=fetchValue_query("select value from settings where settings='contact_function'",0);
								$rs_functions=json_decode($str_data,true);
								foreach($rs_functions as $function){ 
								?>   
									<option value="<?php echo $function; ?>" ><?php echo $function; ?></option>  
							 	<?php
								}
							 	?>
						 </select>
						</div>
					</div>
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="addcontact_us" type="submit">Add Contacts</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div>
				</form> 
				
				
			</div>
		</div>
	</div>
</div>


</section>