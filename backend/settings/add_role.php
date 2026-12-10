<role class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">ADD ROLE</h2>
	<div class="gallery-grids">
		<div class="panel-body">
            <div class="form">
							<?php
							/* Same gate as the screen this one posts back to. */
							if(!rights_admin_ok("Adding a role")){ return; }

							if(isset($_POST['addrole']))
							{
								
								$role  = string_sanitize(@$_POST['role']);
								$role_name = string_sanitize(@$_POST['role_name']);
								$sectionid = string_sanitize(@$_POST['sectionid']);
								$rights_count=fetchValue_query("select count(1)  from users_rights  ",0);
								$rights="";
								for($x=0;$x<$rights_count;$x++)
								{
									
									if(@$_POST[$x]!="") 
									{
										$rights.=string_sanitize(@$_POST[$x]); 
									}
								} 	  
								 
								if(empty($role) || empty($role_name) || empty($rights) || empty($sectionid)  )
								{
									echo "<center><font color=red>All fields with red asterix are Mandatory</font></center>";
								}
								else
								{
									$check = fetchValue_query("select count(1) from users_roles where role='$role' ","0"); 
									if($check == 0)
									{ 	
										$check = fetchValue_query("select count(1) from users_roles where role_name='$role_name' ","0"); 
										if($check == 0)
										{ 						
											$rights = string_sanitize($rights);
											fetchValue_query("insert into users_roles (role,role_name,rights,sectionid)
												values ('$role','$role_name','$rights','$sectionid')","");
											rights_audit("users_roles",0,"Added role ".$role_name." (".$role.") with "
												.substr_count($rights,"#")." right markers");
											header("location:home.php?".encryptGET("act=view-roles"));
											exit;
										}
										else
										{
											echo "<center><font color=red>The role name already exist</font></center>";
										}
									}
									else
									{
										echo "<center><font color=red>The role number already exist</font></center>";
									}
									
									
								}
							}
							
							?>
	<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-roles"); ?>'">Back</button></div>
			</div>
		</div>
		<br />   
	<p>&nbsp;</p>		 
                  <form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
					<div class="form-group ">
						<label for="role" class="control-label col-lg-3">Role number</label>
						<div class="col-lg-6">
							<input class=" form-control" id="role" name="role" value="<?php echo @$_REQUEST["role"]?>" type="text" required="">
						</div>
					</div>	 
					<div class="form-group ">
						<label for="directorate" class="control-label col-lg-3">Role name</label>
						<div class="col-lg-6">
							<input class=" form-control" id="role_name" name="role_name" value="<?php echo @$_REQUEST["role_name"]?>" type="text" required="">
						</div>
					</div> 
					<div class="form-group ">
						<label for="directorate" class="control-label col-lg-3">Section</label>
						<div class="col-lg-6">
							<select class="form-control " name ="sectionid" onchange=""   >   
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
					<div class="form-group ">
						<label for="department" class="control-label col-lg-3">Rights</label>
						<div class="col-lg-6" style="background:#E0FFE0;">
							<?php 
								$group_titles=fetchValue_array("select distinct(group_title) from (select  indexed,group_title  from users_rights order by indexed asc) t");
								$x=-1;
								$i=-1;  
								foreach($group_titles  as $group_title)
								{  
									$x+=1;
									?>
									<div class="form-group ">
										<label for="names" class="control-label col-lg-3"><?php echo $group_title[0];?></label> 
									</div>
									<div class="form-group " style="border:thin dotted;">
									<?php 
									$rs_rights=fetchValue_array("select  title , act , value  from users_rights where group_title='$group_title[0]' order by indexed asc");
									$y=-1;
									foreach($rs_rights as $right)
									{
										$y+=1;
										$i+=1;  
										?>
									<div class="form-group ">
										<label for="names" class="control-label col-lg-3"><?php echo $right[0];?></label>
										<div class="col-lg-6">
											<input style="vertical-align:middle; font-size:16px"  id="<?php echo $i; ?>" name="<?php echo $i; ?>" value="<?php echo $right[2]; ?>" type="checkbox" <?php if($right[1]=="dashboard" || is_role_selected($right[1],@$rights)==true){echo "checked=\"checked\"";}?> >
										</div> 
									</div>
										<?php
									} 
									?>
									</div>
									<?php
								}
							?>
						</div>
					</div>	 
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="addrole" type="submit">Add role</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div>
				</form> 
				
				
			</div>
		</div>
	</div>
</div>


</role>