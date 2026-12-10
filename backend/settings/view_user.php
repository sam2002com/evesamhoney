<?php
if ((string)@$_REQUEST['do'] === 'view') { $accessKind = 'user'; include(__DIR__ . '/access_pages.php'); return; }
?>
<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">VIEW USERS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	
	
	
	
	
	if(@$_REQUEST['do'] == 'pub')
	{
		$id = row_id(@$_REQUEST['id']);
		if($id!=""){
			fetchValue_query("update client set status='1' where id='$id'","");
			rights_audit("client",$id,"Activated user");
		}
		header("location:home.php?".encryptGET("act=view-user"));
		exit;


	}
	else if(@$_REQUEST['do'] == 'del')
	{
		/* Deactivate, never delete.

		   This was "delete from client where id='$id'". Nothing references
		   `client` by foreign key, and the same table holds travellers as well
		   as staff, so removing a row left every booking, invoice and payment
		   that named them pointing at an account that no longer existed - and
		   with the id taken straight from the URL, ?id=' or '1'='1 removed all
		   of them at once.

		   status 0 is what 'unpub' already used to suspend an account, and the
		   list below only shows status='1', so a deactivated user disappears
		   from this screen exactly as before while their history stays whole. */
		$id = row_id(@$_REQUEST['id']);
		if($id!="" && $id!==(string)@$_SESSION["myid"]){
			$who = fetchValue_array("select names,email from client where id='$id'");
			fetchValue_query("update client set status='0' where id='$id'","");
			if(sizeof($who)>0){
				rights_audit("client",$id,"Deactivated user ".$who[0][0]." (".$who[0][1].")");
			}
		}
		header("location:home.php?".encryptGET("act=view-user"));
		exit;


	}
	else if(@$_REQUEST['do'] == 'unpub')
	{
		$id = row_id(@$_REQUEST['id']);
		if($id!="" && $id!==(string)@$_SESSION["myid"]){
			fetchValue_query("update client set status='0' where id='$id'","");
			rights_audit("client",$id,"Suspended user");
		}
		header("location:home.php?".encryptGET("act=view-user"));
		exit;

	}
	else if(@$_REQUEST['do'] == 'deactivate')
	{
		$id = row_id(@$_REQUEST['id']);
		if($id!="" && $id!==(string)@$_SESSION["myid"]){
			fetchValue_query("update client set status='3' where id='$id'","");
			rights_audit("client",$id,"Deactivated user (status 3)");
		}
		header("location:home.php?".encryptGET("act=view-user"));
		exit;

	}
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = row_id(@$_REQUEST['id']);
		$rs_users = $id=="" ? array() : fetchValue_array("select * from client where id='$id' ");
		if(sizeof($rs_users)==0){
			echo '<div class="panel-body"><h4>Not found</h4><p>That user no longer exists.</p>'
				.'<p><a href="home.php?'.encryptGET("act=view-user").'">Back</a></p></div>';
			return;
		}
		$profiles=$rs_users[0];
		if(isset($_POST['updateUser']))
		{
			$names = string_sanitize(@$_POST['names']);
			$username = string_sanitize(@$_POST['username']);
			$phone = string_sanitize(@$_POST['phone']);
			$mobile= $phone;
			$sectionid = string_sanitize(@$_POST['sectionid']);
			$role = row_id(@$_POST['role']);
			$client_type = string_sanitize(@$_POST['client_type']);
			$extension = string_sanitize(@$_POST['extension']);
			$newpass = (string)@$_POST['newpass'];
			$confirmpass = (string)@$_POST['confirmpass'];
			$check1 = fetchValue_query("select count(1) from client where email='$username' and id<>'$id'","0");
			if( (int)$check1 == 0 )
			{
				/* Rights are no longer rewritten from the role on every save.

				   That line re-copied the role's rights each time this form was
				   submitted, so editing somebody's phone number silently revoked
				   any right a director had granted them individually. Rights
				   follow the role only when the role actually changes. */
				$role_changed = ((string)@$profiles[15] !== (string)$role);
				fetchValue_query("update client set names='$names', email='$username',
					mobile='$phone', client_type='$client_type', role='$role',
					sectionid='$sectionid', extension='$extension' where id='$id'","");
				rights_audit("client",$id,"Edited user ".$names." (".$username.")");

				if($role_changed){
					/* The old lookup matched users_roles.role - the role code -
					   against the value this dropdown posts, which is the role
					   id. It therefore never matched, and every user saved
					   through this screen came away with no rights at all. That
					   is why the rights system has never taken effect. */
					$new_rights = string_sanitize((string)fetchValue_query(
						"select rights from users_roles where id='$role'",0));
					fetchValue_query("update client set rights='$new_rights' where id='$id'","");
					rights_audit("client",$id,"Role changed to id ".$role.", rights reissued from the role");
				}
				if( empty($newpass) || empty($confirmpass))
				{
					 header("location:home.php?".encryptGET("act=view-user"));
					exit;
				}
				else
				{  
					 if($newpass != $confirmpass)
					{
					   echo "<center><font color=red>*New password and Confirm password do not match</font></center>";	
					}
					else
					{
						$newpassword =  string_sanitize(password_make($newpass));
						fetchValue_query("update client set password='$newpassword' where id='$id'","");
						rights_audit("client",$id,"Password reset for ".$username);
						/* The password itself is no longer in the message. It sat
						   in the phone's message store, in the gateway's logs and
						   in its delivery reports indefinitely. */
						sendSMS($mobile,"Your Evesam Honey portal password has been changed. If this was not you, contact your administrator immediately.","".@$_SESSION["ownerid"]."");
						header("location:home.php?".encryptGET("act=view-user"));
						exit;
					} 
				}
			}else{
				echo "<center><font color=red>The username already exist.</font></center>";
			}
				 
		}
		 
		/*if ($profiles[6]=="3"){ 
			$key =  _UniqueMachineID();
			$names=decrypt_str($profiles[1],$key);
			$phone=decrypt_str($profiles[4],$key);
			 
		}else{*/
			$names= $profiles[1] ;
			$phone= $profiles[3] ;
			$extension = $profiles[14] ;
			
		//}
		
		
	?>
	<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="btnBack" type="button" onclick="document.location='home.php?act=view-user'">Back</button> 
			</div>
		 
		<br /> 
	<p>&nbsp;</p>
	<h4><span>Edit User</span></h4>
    <p>&nbsp;</p>
	
	<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
					<div class="form-group ">
						<label for="names" class="control-label col-lg-3">Names</label>
						<div class="col-lg-6">
							<input class=" form-control" id="names" name="names" value="<?php echo $names; ?>" type="text" required=""  >
						</div>
					</div>					 
					<div class="form-group ">
						<label for="username" class="control-label col-lg-3">Email</label>
						<div class="col-lg-6">
							<input class="form-control " id="username" name="username" readonly value="<?php echo $profiles[5]; ?>" type="text" required="">
						</div>
					</div>
				
					 
					<div class="form-group ">
						<label for="email" class="control-label col-lg-3">Mobile</label>
						<div class="col-lg-6">
							<input class="form-control " id="phone" name="phone" value="<?php echo $phone; ?>"  type="text" required=""  >
						</div>
					</div>
					<div class="form-group ">
						<label for="extension" class="control-label col-lg-3">Extension</label>
						<div class="col-lg-6">
							<input class="form-control " id="extension" name="extension" value="<?php echo $extension; ?>"  type="text" >
						</div>
					</div>
					<div  class="form-group " >
						<label for="newpass" class="control-label col-lg-3">Change password</label>
						<div class="col-lg-6">
							<input  type="checkbox" onclick="if(this.checked==true){
								document.getElementById('p').style.display='block'; 
								document.getElementById('cp').style.display='block';  
							} else {
								document.getElementById('p').style.display='none'; 
								document.getElementById('cp').style.display='none';
							}" >
						</div>
					</div>
					<div id="p" class="form-group " style="display:none">
						<label for="newpass" class="control-label col-lg-3">New password</label>
						<div class="col-lg-6">
							<input class=" form-control" id="newpass" name="newpass" value="" type="password" >
						</div>
					</div>
					<div id="cp" class="form-group "  style="display:none">
						<label for="confirmpass" class="control-label col-lg-3">Confirm password</label>
						<div class="col-lg-6">
							<input class=" form-control" id="confirmpass" name="confirmpass" value="" type="password" >
						</div>
					</div>
					<div class="form-group">
						<label class="col-sm-3 control-label col-lg-3" for="role">Account Type</label>
						<div class="col-lg-6">
							<select class="form-control " name ="client_type"   >
								<option value="staff" <?php if(@$profiles[7]=="staff" || @$profiles[7]=="" ){?> selected="selected" <?php } ?> >Staff</option>    
								<option value="director" <?php if(@$profiles[7]=="director"){?> selected="selected" <?php } ?> >Director</option> 
							</select>	  
						</div>
					</div>
					<div class="form-group">
						<label class="col-sm-3 control-label col-lg-3" for="role">Section</label>
						<div class="col-lg-6">
							<select class="form-control " name ="sectionid" onchange="document.frmApp.submit();"   >  
								<option value="" <?php if(@$profiles[13]==""){?> selected="selected" <?php } ?> >All</option>  
								<?php
								$rs_sections=fetchValue_array("select * from users_sections");
								foreach($rs_sections as $section)
								{ 
									?>
									<option value="<?php echo $section[0]; ?>" <?php if(@$profiles[13]==$section[0]){?> selected="selected" <?php } ?> ><?php echo $section[1]; ?></option> 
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
								/* Without this, a user whose stored role matches nothing real -
								   blank, or garbage from before role ids were validated - left no
								   option marked selected, so the browser defaulted to the first
								   role in the list. That looked exactly like the user had been
								   assigned it, same as the user list looked blank for the role
								   below, and saving the form without touching this field would
								   have actually assigned that first role and reissued rights for
								   it - see the $role_changed check above. */
								$role_matches=false;
								foreach($rs_roles as $role){ if((string)@$profiles[15]===(string)$role[0]){ $role_matches=true; break; } }
								?>
								<option value="" <?php if(!$role_matches){?> selected="selected" <?php } ?> >-- No role assigned --</option>
								<?php
								foreach($rs_roles as $role)
								{
									?>
									<option value="<?php echo $role[0]; ?>" <?php if((string)@$profiles[15]===(string)$role[0]){?> selected="selected" <?php } ?> ><?php echo $role[2]; ?></option>
									<?php
								}
								?>
							</select>
						</div>
					</div>
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="updateUser" type="submit">Update user Details</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div>
				</form>
	</div>
	
	<?php	
	}else if(@$_REQUEST['do'] == 'rights' && @$_SESSION['roleid']=="director")
	{
		$id = row_id(@$_REQUEST['id']);
		$rs_users = $id=="" ? array() : fetchValue_array("select * from client where id='$id' ");
		if(sizeof($rs_users)==0){
			echo '<div class="panel-body"><h4>Not found</h4><p>That user no longer exists.</p>'
				.'<p><a href="home.php?'.encryptGET("act=view-user").'">Back</a></p></div>';
			return;
		}
		$profiles=$rs_users[0];
		if(isset($_POST['updateRights']))
		{
			$rights_count=(int)fetchValue_query("select count(1)  from users_rights  ",0);
			$rights="";
			for($x=0;$x<$rights_count;$x++)
			{

				if(@$_POST[$x]!="")
				{
					$rights.=string_sanitize((string)@$_POST[$x]);
				}
			}
			fetchValue_query("update client set rights='$rights' where id='$id'  ","");
			rights_audit("client",$id,"Rights reissued: "
				.substr_count((string)@$profiles[12],"#")." -> ".substr_count($rights,"#")." markers");
			header("location:home.php?".encryptGET("act=view-user&id=".$id));
			exit;
		}
	?>
		<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="btnBack" type="button" onclick="document.location='home.php?act=view-user'">Back</button> 
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Issue rights</span></h4>
    <p>&nbsp;</p>
	
	<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
										 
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
						$rights=fetchValue_array("select  title , act , value  from users_rights where group_title='$group_title[0]' order by indexed asc");
						$y=-1;
						foreach($rights as $right)
						{
							$y+=1;
							$i+=1;  
							?>
						<div class="form-group ">
							<label for="names" class="control-label col-lg-3"><?php echo $right[0];?></label>
							<div class="col-lg-6">
								<input style="vertical-align:middle; font-size:16px"  id="<?php echo $i; ?>" name="<?php echo $i; ?>" value="<?php echo $right[2]; ?>" type="checkbox" <?php if(is_allowed_user($right[1],$id)==true){echo "checked=\"checked\"";}?> >
							</div> 
						</div>
							<?php
						} 
						?>
						</div>
						<?php
					}
				?>
					 
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="updateRights" type="submit">Update user rights</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div>
				</form>
	</div>
	
	<?php	
	}
	else
	{
	
	?>
	<div class="form-group">
		<div class="col-lg-offset-0 col-lg-1">
			<button class="btn btn-primary" name="adduser" type="button" onclick="document.location='home.php?act=add-user'">Add User</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span>User</span></h4>
    <p>&nbsp;</p>
      <table class="table" ui-jq="footable" ui-options='{
        "paging": {
          "enabled": true
        },
        "filtering": {
          "enabled": true
        },
        "sorting": {
          "enabled": true
        }}'>
        <thead>
          <tr>
            <th data-breakpoints="xs">Names</th>
            <th  class="mobile_h_col">Username</th>
            <th  class="mobile_h_col">Phone</th> 
            <th data-breakpoints="xs sm md" data-title="DOB">Role</th>
			<th >Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
		 if(@$_SESSION["sectionid"]!="")
		{
			$sectionid_str=" and sectionid='".@$_SESSION["sectionid"]."'";
		}else
		{
			$sectionid_str="";
		} 
		
		$getuser = fetchValue_array("select * from client where status='1' $sectionid_str ");
		$x=0;
		foreach($getuser as $user)
		{
			$x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			}
			 
			 $status = $user[7];
			 if( $status == 1)
			 {
				  $status ='images/remove_user.png';
			 }
			 else
			 {
				 $status ='images/restore.png';
			 }  
			 
			 	$role=@fetchValue_query("select role_name from users_roles where id='".row_id(@$user[15])."'",0);
				if($role===""){ $role="No role assigned"; }
				$names=$user[1];
				$phone=$user[3];
			 
		?>
          <tr data-expanded="true" class="um-open" data-href="<?php echo 'home.php?' . encryptGET("act=view-user&do=view&id=" . (int)$user[0]); ?>">
				<td><a href="<?php echo 'home.php?' . encryptGET("act=view-user&do=view&id=" . (int)$user[0]); ?>"><?php echo $names; ?></a></td>
            <td  class="mobile_h_col"><?php echo $user[5]; ?></td>
            <td  class="mobile_h_col"><?php echo $phone; ?></td> 
            <td><?php echo $role; ?></td>
			
            <td>
				<?php if(  $user[0] ==@$_SESSION["myid"]) {}else{?>
					<a href="home.php?<?php echo encryptGET("act=view-user&do=rights&id=".$user[0]); ?>"   > Rights </a>
				<?php } ?>
			 
			<?php if( $user[0] ==@$_SESSION["myid"]) { }else{ 
				if($user[7] == 0)
				{
				?>
					| <?php post_action("view-user",array("do"=>"pub","id"=>$user[0]),"Activate","Activate this user?"); ?>    
				<?php
				}
				else 
				{
				?>
					| <?php post_action("view-user",array("do"=>"unpub","id"=>$user[0]),"De-activate","Suspend this user? They will not be able to sign in."); ?>     
				<?php	
				} 
			}
			?> 
			<?php if( $user[0] ==@$_SESSION["myid"]) {}else{?>
				| <a href="home.php?<?php echo encryptGET("act=view-user&do=edit&id=".$user[0]); ?>"><i class="fa fa-edit zoomicon "> Edit</i> </a> 
			<?php } ?>  <?php if( $user[0] ==@$_SESSION["myid"]) {}else{?>
				| <?php post_action("view-user",array("do"=>"del","id"=>$user[0]),
					'<i class="fa fa-remove zoomicon" style="color:#FF0000"> Deactivate</i>',
					"Deactivate this user? Their bookings and payment history stay on file."); ?>
			<?php } ?>
			</td>             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>
	  
	  
	  <p>&nbsp;</p>
	<h4><span>Deleted User</span></h4>
    <p>&nbsp;</p>
      <table class="table" ui-jq="footable" ui-options='{
        "paging": {
          "enabled": true
        },
        "filtering": {
          "enabled": true
        },
        "sorting": {
          "enabled": true
        }}'>
        <thead>
          <tr>
            <th data-breakpoints="xs">Names</th>
            <th class="mobile_h_col">Username</th>
            <th class="mobile_h_col">Phone</th>
            <th data-breakpoints="xs sm md" data-title="DOB">Role</th>
			<th colspan="2">Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
		$getuser = fetchValue_array("select * from client where status='0'  ");
		foreach($getuser as $user)
		{
			 $status = $user[7];
			 if( $status == 1)
			 {
				  $status ='images/absent.png';
			 }
			 else
			 {
				 $status ='images/present.png';				 
			 }
			 
			 
			 
			$role=@fetchValue_query("select role_name from users_roles where id='".row_id(@$user[15])."'",0);
			if($role===""){ $role="No role assigned"; }
			$names=$user[1];
			$phone=$user[3];  
			 
			 	 
		?>
          <tr data-expanded="true" class="um-open" data-href="<?php echo 'home.php?' . encryptGET("act=view-user&do=view&id=" . (int)$user[0]); ?>">
            <td><a href="<?php echo 'home.php?' . encryptGET("act=view-user&do=view&id=" . (int)$user[0]); ?>"><strike style='color:red'><font color='#A19999'><?php echo $names; ?></font></strike></a></td>
            <td class="mobile_h_col"><strike style='color:red'><font color='#A19999'><?php echo $user[5]; ?></font></strike></td>
            <td class="mobile_h_col"><strike style='color:red'><font color='#A19999'><?php echo $phone; ?></font></strike></td> 
            <td><strike style='color:red'><font color='#A19999'><?php echo $role; ?></font></strike></td>
			
			<td class="table-text"> 
					<?php post_action("view-user",array("do"=>"pub","id"=>$user[0]),"Restore","Restore this user?"); ?> 
			</td>   
			<td class="table-text"> 
					<?php post_action("view-user",array("do"=>"del","id"=>$user[0]),"Deactivate","Deactivate this user? Their bookings and payment history stay on file."); ?> 
			</td> 
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>
	  
	  <?php
	  
	}
	  ?>
    
</div>

	</div>
</div>


</section>