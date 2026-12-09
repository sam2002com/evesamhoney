<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">ADD SECTION</h2>
	<div class="gallery-grids">
		<div class="panel-body">
            <div class="form">
							<?php
							if(isset($_POST['addsection']))
							{
								
								$section = $_POST['section'];	  
								$department = $_POST['department'];	  
								$directorate = $_POST['directorate'];	  
								$contact_us = ""; 
								if(empty($section) || empty($department) || empty($directorate)  )
								{
									echo "<center><font color=red>All fields with red asterix are Mandatory</font></center>";
								}
								else
								{
									$check = fetchValue_query("select count(1) from users_sections where section='$section'  ","0"); 
									if($check == 0)
									{ 	  							
										$rs_user=fetchValue_query("insert into users_sections values(NULL, '$section','$department','$directorate','$contact_us' )","");  
										header("location:home.php?act=view-section");
										exit;
									}
									else
									{
										echo "<center><font color=red>The section already exist</font></center>";
									}
									
									
								}
							}
							
							?>
	<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=view-section'">Back</button></div>
			</div>
		</div>
		<br />   
	<p>&nbsp;</p>		 
                  <form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
					<div class="form-group ">
						<label for="section" class="control-label col-lg-3">Section</label>
						<div class="col-lg-6">
							<input class=" form-control" id="section" name="section" value="" type="text" required="">
						</div>
					</div>	 
					<div class="form-group ">
						<label for="directorate" class="control-label col-lg-3">Directorate</label>
						<div class="col-lg-6">
							<input class=" form-control" id="directorate" name="directorate" value="" type="text" required="">
						</div>
					</div>
					<div class="form-group ">
						<label for="department" class="control-label col-lg-3">Department</label>
						<div class="col-lg-6">
							<input class=" form-control" id="department" name="department" value="" type="text" required="">
						</div>
					</div>	
					 	  
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="addsection" type="submit">Add Section</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div>
				</form> 
				
				
			</div>
		</div>
	</div>
</div>


</section>