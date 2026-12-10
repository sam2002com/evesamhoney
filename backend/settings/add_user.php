<?php
	$userid=row_id(@$_REQUEST['sid']);
	$temp=array();
	$temp=fetchValue_array("select names,mobile from client where id='$userid'");
	if(sizeof($temp)>0)
	{
	 	$usernames=$temp[0];
		$usermobile=$temp[1];
	}else
	{
		$usernames="";
		$usermobile="";
	}
	//$usermobile=fetchValue_query("select mobile from user where id='$userid'","0");
?>
<section class="wrapper"> 
	<div class="gallery">
		<h2 class="w3ls_head">ADD USER</h2>
		<div class="gallery-grids">
			<div class="panel-body">
				<div class="form">
					<?php
					if(isset($_POST['addStaff']))
					{
						
						$names = string_sanitize(@$_POST['names']);
						$username = string_sanitize(@$_POST['username']);
						$password = (string)@$_POST['password'];
						$confirm_password = (string)@$_POST['confirm_password'];
						$phone = string_sanitize(@$_POST['phone']);
						$mobile=$phone;
						$role = row_id(@$_POST['role']);
						$client_type = string_sanitize(@$_POST['client_type']);
						$extension = string_sanitize(@$_POST['extension']);
						/* The role dropdown posts users_roles.id. This looked the
						   role up by its *code* instead, never matched, and so
						   every user created here fell through to the bare
						   dashboard right - which is why nobody has ever had
						   working permissions in this portal. */
						$rights=string_sanitize((string)fetchValue_query(
							"select rights from users_roles where id='$role'",0));
						if($rights==""){
							$rights="#dashboard#";
						}
						$dated=date("d/m/Y");
						$app_code ="";
						$sectionid = string_sanitize(@$_POST['sectionid']); 
						
						if(empty($names)  || empty($username) || empty($password) || empty($phone))
						{
							echo "<center><font color=red>All fields are Mandatory</font></center>";
						}
						else if($password != $confirm_password)
						{
							echo "<center><font color=red>The two entered password inputs do not Match</font></center>";
						}
						else
						{
							$check = fetchValue_query("select count(1) from client where email='$username'","0");  
							if((int)$check == 0  )
							{
								$password = string_sanitize(password_make($password));
								$companyid= string_sanitize((string)@$_SESSION["companyid"]);
								$branchid="";
								/* Named columns, not a positional VALUES list. The
								   old form supplied sixteen values against a
								   sixteen-column table: correct only until anybody
								   adds a column, which is the same hazard this
								   codebase already documents for `select *`.

								   deviceid is left out deliberately rather than
								   written as ''. A blank device id is the row shape
								   the app's authentication treats as unclaimed, and
								   minting new ones here undoes the cleanup that
								   closed that hole. Portal staff sign in with an
								   email and password; they have no device to link
								   until they use the app, which sets it then. */
								$devicelessid = "NODEV-".strtoupper(bin2hex(random_bytes(16)));
								fetchValue_query("insert into client
									(names,deviceid,mobile,date_created,email,password,client_type,
									 pointqr,status,companyid,branchid,rights,sectionid,extension,role)
									values ('$names','$devicelessid','$phone','$dated','$username','$password',
									 '$client_type','','1','$companyid','$branchid','$rights',
									 '$sectionid','$extension','$role')","");
								$new_user_id = fetchValue_query("select id from client where email='$username'",0);
								rights_audit("client",$new_user_id,"Created user ".$names." (".$username.") as ".$client_type." on role id ".$role);

								/* The password is not in the message. It used to be,
								   and it stayed in the handset, the gateway's logs
								   and its delivery reports for good. */
								sendSMS($mobile,"Your Evesam Honey portal account has been created. Your sign-in name is $username. Your administrator will give you your password separately.","".@$_SESSION["ownerid"]."");  
								
								 
								//$temp=@json_decode($curl_response,true); 
								header("location:home.php?act=view-user");
								exit;
								
							}
							else
							{
								echo "<center><font color=red>The user already exist</font></center>";
							}
							
							
						}
					}
					
					?>
					<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
						<div class="form-group ">
							<label for="names" class="control-label col-lg-3">Names</label>
							<div class="col-lg-6">
								<input class=" form-control" id="names" name="names" type="text" value="<?php if(@$usernames!=""){echo @$usernames;}?>" required="" <?php if(@$usernames!=""){echo "readonly=\"1\"";}?> >
							</div>
						</div>
						 
						<div class="form-group ">
							<label for="username" class="control-label col-lg-3">Username</label>
							<div class="col-lg-6">
								<input class="form-control " id="username" name="username" type="text" required="">
							</div>
						</div>
						<div class="form-group ">
							<label for="password" class="control-label col-lg-3">password</label>
							<div class="col-lg-6">
								<input class="form-control " id="password" name="password" type="password" required="">
							</div>
						</div>
						<div class="form-group ">
							<label for="confirm_password" class="control-label col-lg-3">Confirm password</label>
							<div class="col-lg-6">
								<input class="form-control " id="confirm_password" name="confirm_password" type="password" required="">
							</div>
						</div>
						 
						<div class="form-group ">
							<label for="phone" class="control-label col-lg-3">Mobile</label>
							<div class="col-lg-6">
								<input class="form-control " id="phone" name="phone" type="text"   value="<?php if(@$usermobile!=""){echo @$usermobile;}?>" required="" <?php if(@$usermobile!=""){echo "readonly=\"1\"";}?>>
							</div>
						</div>
						<div class="form-group ">
							<label for="extension" class="control-label col-lg-3">Extension</label>
							<div class="col-lg-6">
								<input class="form-control " id="extension" name="extension" type="text"   value="<?php if(@$extension!=""){echo @$extension;}?>" required=""  >
							</div>
						</div> 
						<div class="form-group">
							<label class="col-sm-3 control-label col-lg-3" for="role">Account Type</label>
							<div class="col-lg-6">
								<select class="form-control " name ="client_type"   >
									<option value="staff" <?php if(@$profile[7]=="staff" || @$profile[7]=="" ){?> selected="selected" <?php } ?> >Staff</option>    
									<option value="director" <?php if(@$profile[7]=="director"){?> selected="selected" <?php } ?> >Director</option> 
								</select>	 
							</div>
						</div>
						<div class="form-group">
							<label class="col-sm-3 control-label col-lg-3" for="role">Section</label>
							<div class="col-lg-6">
								<select class="form-control " name ="sectionid"     >
									<option value=""  selected="selected" >All</option>    
									<?php
									$rs_sections=fetchValue_array("select * from users_sections");
									foreach($rs_sections as $section)
									{ 
										?>
										<option value="<?php echo $section[0]; ?>"  ><?php echo $section[1]; ?></option> 
										<?php
									}
									?>
								</select>	 
							</div>
						</div>
						 <div class="form-group">
							<label class="col-sm-3 control-label col-lg-3" for="role">User role</label>
							<div class="col-lg-6">
								<select class="form-control " name ="role" onchange=""   >   
									<?php
									$rs_roles=fetchValue_array("select * from users_roles");
									foreach($rs_roles as $role)
									{ 
										?>
										<option value="<?php echo $role[0]; ?>"   ><?php echo $role[2]; ?></option> 
										<?php
									}
									?>
								</select>	 
							</div>
						</div>
					  
	
						<div class="form-group">
							<div class="col-lg-offset-3 col-lg-6">
								<button class="btn btn-primary" name="addStaff" type="submit">Save</button>
								<button class="btn btn-default" type="reset">Reset</button>
							</div>
						</div>
						<input class="form-control " id="userid" name="userid" type="hidden" required="" value="<?php echo $userid; ?>">
					</form>
				</div>
			</div>
		</div>
	</div> 
</section>