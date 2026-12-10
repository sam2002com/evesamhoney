<?php
if ((string)@$_REQUEST['do'] === 'view') { $accessKind = 'role'; include(__DIR__ . '/access_pages.php'); return; }
?>
<role class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">VIEW ROLES</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	$entity_type= "users_roles"; 
	/* Roles decide what a member of staff can reach, so composing them is a
	   director's job - the same gate the per-user rights screen already had. */
	if(!rights_admin_ok("Roles settings")){ return; }

	if(@$_REQUEST['do'] == 'del')
	{
		$id = row_id(@$_REQUEST['id']);
		$role_row = $id=="" ? array() : fetchValue_array("select role,role_name from users_roles where id='$id'");
		if(sizeof($role_row)==0){
			?>
				<script language="javascript">
					alert("That role no longer exists");
					document.location="home.php?<?php echo encryptGET("act=view-roles"); ?>";
				</script>
			<?php
			exit;
		}
		/* Staff are rows in `client` - that is what login.php authenticates
		   against and what add_user.php writes. This guard counted in `users`,
		   a table left over from the system this portal was built from, so it
		   was always zero and a role with people on it deleted cleanly. Their
		   copied rights survived, pointing at a role that no longer existed.

		   client.role holds the role's id: that is what the dropdown on the
		   user screen posts, and what the two places that display a user's role
		   read back. */
		$dup=(int)fetchValue_query("select count(1) from client where role='$id'","0");

		if($dup==0)
		{	
			fetchValue_query("delete from users_roles where id='$id' ","");
			rights_audit("users_roles",$id,"Deleted role ".$role_row[0][1]." (".$role_row[0][0].")");
			?>
				<script language="javascript">
					alert("This role has been deleted");
					document.location="home.php?<?php echo encryptGET("act=view-roles"); ?>";
				</script>
			<?php
			exit;
		}else
		{
			?>
				<script language="javascript">
					alert("This role has <?php echo $dup; ?> user(s) attached, move them to another role first");
					document.location="home.php?<?php echo encryptGET("act=view-roles"); ?>";
				</script>
			<?php
			exit;
		}
	}  
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = row_id(@$_REQUEST['id']);
		$rs_users_roles = $id=="" ? array() : fetchValue_array("select * from users_roles where id='$id' ");
		if(sizeof($rs_users_roles)==0){
			echo '<div class="panel-body"><h4>Not found</h4><p>That role no longer exists.</p>'
				.'<p><a href="home.php?'.encryptGET("act=view-roles").'">Back</a></p></div>';
			return;
		}
		$users_roles=$rs_users_roles[0];
		if(isset($_POST['updaterole']))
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
			
			$rights = string_sanitize($rights);
			fetchValue_query("update users_roles set role='$role', role_name='$role_name',
				rights='$rights', sectionid='$sectionid' where id='$id' ","");
			rights_audit("users_roles",$id,"Edited role ".$role_name." (".$role."); "
				.substr_count($rights,"#")." right markers, was ".substr_count((string)@$users_roles[3],"#"));

			/* Carry the change to the people already on this role, if asked.

			   A user's rights are a copy taken when they were put on the role,
			   so editing a role changed nothing for anyone already on it - the
			   new permission simply never arrived, and there was no indication
			   of that anywhere on the screen.

			   It is a choice rather than automatic because a director can also
			   grant rights to one person on top of their role, and those grants
			   live in the same field. Overwriting them silently every time
			   somebody tidied a role would be its own quiet bug. The checkbox
			   says how many people it will affect. */
			if(@$_POST['propagate']=="1"){
				$moved=(int)fetchValue_query("select count(1) from client where role='$id'","0");
				fetchValue_query("update client set rights='$rights' where role='$id'","");
				rights_audit("users_roles",$id,"Reissued role rights to ".$moved." user(s) on ".$role_name);
			}

			header("location:home.php?".encryptGET("act=view-roles"));
			exit;
		}
	?>
	<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-roles"); ?>'">Back</button> 
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit role</span></h4>
    <p>&nbsp;</p>
	 
	<form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data"> 
		<div class="form-group ">
						<label for="role" class="control-label col-lg-3">Role number</label>
						<div class="col-lg-6">
							<input class=" form-control" id="role" name="role" value="<?php echo @$users_roles[1];?>" type="text" required="">
						</div>
					</div>	 
					<div class="form-group ">
						<label for="directorate" class="control-label col-lg-3">Role name</label>
						<div class="col-lg-6">
							<input class=" form-control" id="role_name" name="role_name" value="<?php echo @$users_roles[2]; ?>" type="text" required="">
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
									<option value="<?php echo $section[0]; ?>" <?php if(@$users_roles[4]==$section[0]){?> selected="selected" <?php } ?> ><?php echo $section[1]; ?></option> 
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
											<input style="vertical-align:middle; font-size:16px"  id="<?php echo $i; ?>" name="<?php echo $i; ?>" value="<?php echo $right[2]; ?>" type="checkbox" <?php if($right[1]=="dashboard" || is_allowed_role($right[1],@$users_roles[0])==true){echo "checked=\"checked\"";}?> >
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
			  
		
		<?php
		/* Only worth offering when somebody is actually on this role. */
		$on_this_role=(int)fetchValue_query("select count(1) from client where role='".row_id($id)."'","0");
		if($on_this_role>0){
		?>
		<div class="form-group ">
			<label for="propagate" class="control-label col-lg-3">Apply to existing users</label>
			<div class="col-lg-6">
				<input style="vertical-align:middle; font-size:16px" id="propagate" name="propagate" value="1" type="checkbox">
				<span style="color:#777;">
					Also give these rights to the <?php echo $on_this_role; ?>
					user<?php echo $on_this_role==1?"":"s"; ?> already on this role.
					Leave it unticked and they keep the rights they have now,
					including anything granted to them individually.
				</span>
			</div>
		</div>
		<?php } ?>

		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="updaterole" type="submit">Update role</button>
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
			<button class="btn btn-primary" name="addrole" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=add-role"); ?>'">Add role</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	
	if($search_str!="")
	{
		$where=" where (role like '%$search_str%' or  department like '%$search_str%'  or  directorate like '%$search_str%') ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="roles ";
	}
	
	$counts=fetchValue_query("select count(1) from users_roles $where","0");
	echo "$title_str ($counts)";
	?></span></h4>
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
		  <th data-breakpoints="xs">Index</th>
            <th >role</th> 
			<th >Section</th>
			<th>Staff</th>   
			<th >Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
		
		$max=50;
		$start=(int)@$_REQUEST['index'];
		$act=@$_REQUEST['act'];
		$first="First";
		$last="Last";
		$next="Next";
		$prev="Previous";
		$url="home.php";
		$index=0;
		
		if($start>0)
		{	
			$index=0;			
			$first="<a href=\"$url?act=$act&index=$index\" >First</a>";
			$index=$start-$max;
			if($index<0){$index=0;}			
			$prev="<a href=\"$url?act=$act&index=$index\" >Previous</a>";
		}				
		if($counts>$start+$max)
		{	
			$index=$counts-$max;			
			$last="<a href=\"$url?act=$act&index=$index\" >Last</a>";
			$index=$start+$max;			
			$next="<a href=\"$url?act=$act&index=$index\" >Next</a>";
		}else
		{
			$max=$counts-$start;
		}
		$x=0;
		
		$color="#FFFFFF";
		$end=$start+$max;
		
		
		$get_users_roles = fetchValue_array("select * from users_roles $where  limit $start,$max");
		foreach($get_users_roles as $users_roles)
		{ 			 
			 $x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			} 
			/* Count the people actually on this role, in the table staff live in,
			   keyed the way client.role is written - by role id. */
			$role_id_l=row_id($users_roles[0]);
			$users_count=(int)fetchValue_query("select count(1) from client where role='$role_id_l'","0"); 
			$section=fetchValue_query("select section from users_sections where id='$users_roles[4]'","0");
			 
		?>
          <tr data-expanded="true" class="um-open" data-href="<?php echo 'home.php?' . encryptGET("act=view-roles&do=view&id=" . (int)$users_roles[0]); ?>">
		  	<td><?php echo ($x+$start); ?></td>
            <td><a href="<?php echo 'home.php?' . encryptGET("act=view-roles&do=view&id=" . (int)$users_roles[0]); ?>"><b><?php echo $users_roles[2]; ?></b></a></td>
			<td><?php echo @$section; ?></td> 
			<td><?php echo $users_count; ?></td>     
			 <td>
			 	<?php if($users_roles[1]!="1") {?>
			 	<a href="home.php?<?php echo encryptGET("act=view-roles&do=edit&id=".$users_roles[0]); ?>"><i class="fa fa-edit zoomicon "> Edit</i></a> 
				<?php } ?> | <?php if($users_roles[1]!="1") {
					post_action("view-roles",array("do"=>"del","id"=>$users_roles[0]),
						'<i class="fa fa-remove zoomicon" style="color:#FF0000"> Delete</i>',
						"Delete this role?");
				} ?>
			</td>
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php echo "Dispalying ".((int)$start+1)." to ".((int)$start +sizeof($get_users_roles))." of $counts roles " ;?></td>
            <td height="36" style="width:80%; min-width:20px;" colspan="8" valign="top" align="center"><?php echo "$first | $prev | $next | $last"; ?></td>
         </tr>
	  </table>
	  <?php
	  
	}
	  ?>
    
</div>

	</div>
</div>


</role>