
<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">RIGHTS SETTINGS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	/* Defining rights is a director's job. Anyone who can reach this screen can
	   put every act into a single right's value and then assign it, so the
	   screen that defines rights is gated the same way the screen that issues
	   them already was. */
	if(!rights_admin_ok("Rights settings")){ return; }

	/* A "phantom" right is only an entry: no menu item or page leads to its act,
	   so granting it changes nothing a user can see. Found by reading the source,
	   so a link assembled at run time would not be seen. */
	if(!function_exists("right_is_phantom")){
		function right_is_phantom($act)
		{
			static $src = null;
			if($src===null){
				$src = array();
				foreach(array_merge(array("dashboard.php"), glob("settings/*.php"), glob("include/*.php")) as $f){
					$src[$f] = file_get_contents($f);
				}
			}
			$q = preg_quote((string)$act, "/");
			$page = preg_match('/case\s+"'.$q.'"\s*:.*?include\(\'([^\']+)\'\)/s', $src["dashboard.php"], $m) ? $m[1] : "";
			if($page==="" || !is_file($page)){ return true; }
			foreach($src as $f=>$code){
				if($f!==$page && preg_match('/act='.$q.'(?![a-z0-9\-])/', $code)){ return false; }
			}
			return true;
		}
	}

 	if(@$_REQUEST['do'] == 'del')
	{
		/* Digits or nothing. This id used to go straight into the delete, so
		   ?id=' or '1'='1 emptied the rights table in one request. */
		$id = row_id(@$_REQUEST['id']);
		if($id!=""){
			$gone = fetchValue_array("select act,title from users_rights where id='$id'");
			fetchValue_query("delete from users_rights where id='$id'","");
			if(sizeof($gone)>0){
				rights_audit("users_rights",$id,"Deleted right ".$gone[0][0]." (".$gone[0][1].")");
			}
		}
		header("location:home.php?".encryptGET("act=view-rights"));
		exit;	
		
		
	} else if(@$_REQUEST['do'] == 'add')
	{ 
		if(isset($_POST['saveRights']))
		{
			
			$grouptitle = string_sanitize(@$_POST['grouptitle']);
			$title      = string_sanitize(@$_POST['title']);
			$acts       = string_sanitize(@$_POST['acts']);
			$value      = string_sanitize(@$_POST['value']);
			$indexed    = string_sanitize(@$_POST['indexed']);
			/* Named columns, not a positional VALUES list - this table gains a
			   column the same way every other one does. */
			fetchValue_query("insert into users_rights (group_title,title,act,value,indexed)
				values ('$grouptitle','$title','$acts','$value','$indexed')","");
			rights_audit("users_rights",0,"Added right ".$acts." (".$title.") to group ".$grouptitle);
			header("location:home.php?".encryptGET("act=view-rights"));
			exit;
		}
		if(@$_GET["s"]=="")
		{
			$s="-------";
		}else{
			$s=string_sanitize(strip_tags(@$_GET["s"]));
		}
		$temp_str=explode("-",$s);
	?>
	<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-rights"); ?>'">Back</button> 
			</div>
			<br /> 
	<p>&nbsp;</p>
	<h4><span>Add Rights</span></h4>
    <p>&nbsp;</p>
	
	<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
		<div class="form-group ">
			<label for="grouptitle" class="control-label col-lg-3">Group Title</label>
			<div class="col-lg-6">
				<input list="grouptitle_list" class=" form-control" id="grouptitle" name="grouptitle" value="<?php echo $temp_str[0]?>" type="text" required=""> 
				<datalist id="grouptitle_list">
				<?php
				$rs_gt = fetchValue_array("select distinct(group_title) from users_rights"); 
				 
				foreach($rs_gt as $gt)
				{  
					echo "<option value=\"$gt[0]\"> "; 
				}
				?>
				</datalist>
			</div>
		</div>					 
		<div class="form-group ">
			<label for="title" class="control-label col-lg-3">Title</label>
			<div class="col-lg-6">
				<input class="form-control " id="title" name="title"  value="<?php echo $temp_str[1]?>" type="text" required="">
			</div>
		</div> 
		<div class="form-group ">
			<label for="acts" class="control-label col-lg-3">Action</label>
			<div class="col-lg-6">
				<input class="form-control " id="acts" name="acts" value="<?php echo @$_REQUEST['ract']; ?>"  type="text" required="">
			</div>
		</div> 
		<div class="form-group ">
			<label for="value" class="control-label col-lg-3">Value</label>
			<div class="col-lg-6">
				<input class="form-control " id="value" name="value" value="<?php echo "#". $temp_str[2] ."#".@$_REQUEST['ract']."#"; ?>"  type="text" required="">
			</div>
		</div> 
		<div class="form-group ">
			<label for="indexed" class="control-label col-lg-3">Index</label>
			<div class="col-lg-6">
				<input class="form-control " id="indexed" name="indexed" value="<?php echo $temp_str[3]?>"  type="text" required="">
			</div>
		</div> 

		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="saveRights" type="submit">Save Right</button> 
				<button class="btn btn-default" type="reset">Reset</button>
			</div>
		</div>
	</form>
	</div>
	
	<?php	
	}
	else if(@$_REQUEST['do'] == 'edit')
	{
	 
		$id = row_id(@$_REQUEST['id']);
		$rs_users = $id=="" ? array() : fetchValue_array("select * from users_rights where id='$id' ");
		if(sizeof($rs_users)==0){
			echo '<div class="panel-body"><h4>Not found</h4><p>That right no longer exists.</p>'
				.'<p><a href="home.php?'.encryptGET("act=view-rights").'">Back</a></p></div>';
			return;
		}
		$profiles=$rs_users[0];
		if(isset($_POST['updateRights']))
		{
			$grouptitle = string_sanitize(@$_POST['grouptitle']);
			$title      = string_sanitize(@$_POST['title']);
			$acts       = string_sanitize(@$_POST['acts']);
			$value      = string_sanitize(@$_POST['value']);
			$indexed    = string_sanitize(@$_POST['indexed']);
			fetchValue_query("update users_rights set title='$title', group_title='$grouptitle',
				act='$acts', value='$value', indexed='$indexed' where id='$id' ","");
			/* The old value is worth recording: this field is free text, and
			   widening it is how a right quietly comes to grant more than its
			   name suggests. */
			rights_audit("users_rights",$id,"Edited right ".$acts.": value '".$profiles[4]."' -> '".$value."'");
			header("location:home.php?".encryptGET("act=view-rights"));
			exit;
		}
	?>
	<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-rights"); ?>'">Back</button> 
			</div>
			<br /> 
	<p>&nbsp;</p>
	<h4><span>Edit Rights</span></h4>
    <p>&nbsp;</p>
	
	<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
					<div class="form-group ">
						<label for="grouptitle" class="control-label col-lg-3">Group Title</label>
						<div class="col-lg-6">
							<input class=" form-control" id="grouptitle" name="grouptitle" value="<?php echo $profiles[1]; ?>" type="text" required="">
						</div>
					</div>					 
					<div class="form-group ">
						<label for="title" class="control-label col-lg-3">Title</label>
						<div class="col-lg-6">
							<input class="form-control " id="title" name="title"  value="<?php echo $profiles[2]; ?>" type="text" required="">
						</div>
					</div> 
					<div class="form-group ">
						<label for="acts" class="control-label col-lg-3">Action</label>
						<div class="col-lg-6">
							<input class="form-control " id="acts" name="acts" readonly value="<?php echo $profiles[3]; ?>"  type="text" required="">
						</div>
					</div> 
				  	<div class="form-group ">
						<label for="value" class="control-label col-lg-3">Value</label>
						<div class="col-lg-6">
							<input class="form-control " id="value" name="value" value="<?php echo $profiles[4]; ?>"  type="text" required="">
						</div>
					</div> 
					<div class="form-group ">
						<label for="indexed" class="control-label col-lg-3">Index</label>
						<div class="col-lg-6">
							<input class="form-control " id="indexed" name="indexed" value="<?php echo $profiles[5]; ?>"  type="text" required="">
						</div>
					</div> 

					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="updateRights" type="submit">Update Right</button> 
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
	<p>&nbsp;</p>
	<div class="um-note"><span class="um-phantom-chip">Phantom</span> No menu item or page leads here. Granting the right has no visible effect. Type "phantom" in a filter box to list them.</div>
	<h4><span>Set Rights</span></h4>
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
            <th  >Title</th> 
            <th  >Group Title</th> 
			<th  >Rights</th> 
            <th class="mobile_h_col">Order</th>
			<th >Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
		$getrights = fetchValue_array("select * from users_rights order by group_title asc, indexed asc");
		$x=0;
		$title="";
		$color="#FFFFFF";
		$disptitle=$title;
		foreach($getrights as $rights)
		{
			$x+=1;		 
			if($title!=$rights[1])
			{
				if($color!="#F9FCFF")
				{
					$color="#F9FCFF";
				}else
				{
					$color="#FFFFFF";
				}
				$title=$rights[1];
				$disptitle=$rights[1];
					 
				 
			} else
			{
				$disptitle="";
			}
			 
		?>
          <tr data-expanded="true"<?php $phantom = right_is_phantom($rights[3]); if($phantom){ echo ' class="um-phantom"'; } ?>>
			<td> <?php echo $disptitle; ?> </td>
            <td><?php echo $rights[2]; ?></td>
			<td  ><?php echo $rights[3]; ?><?php if($phantom){ echo ' <span class="um-phantom-chip">Phantom</span>'; } ?></td> 
            <td  class="mobile_h_col"><?php echo $rights[5]; ?></td>  
			 
			<td ><a href="home.php?<?php echo encryptGET("act=view-rights&do=edit&id=".$rights[0]); ?>"><i class="fa fa-edit zoomicon "> Edit</i></a> | <?php
				/* Deleting is a POST now. As a link it could be fired by
				   anything that fetches a URL, and csrf_guard() - which checks
				   POST - never saw it. */
				post_action("view-rights",array("do"=>"del","id"=>$rights[0]),
					'<i class="fa fa-remove zoomicon" style="color:#FF0000"> Delete</i>',
					"Delete this right? Any role or user holding it keeps the text until it is reissued.");
			?></td> 
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>  
	  <p>&nbsp;</p>
	<h4><span>Auto Detected Unset rights</span></h4>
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
            <th data-breakpoints="xs">Right</th> 
			<th colspan="1">Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
		
		$str=file_get_contents("dashboard.php");
		$rights_list=array();
		$rights_list_det=array();
		$temp_rights=explode("//#rights section",$str);
		$x=-1;
		if(sizeof($temp_rights)==3){
			$rights_data=$temp_rights[1];
			$temp1=explode("(",$rights_data);
			foreach($temp1 as $temp1_str)
			{
				
				if( strpos( $temp1_str,"\$_REQUEST['act'] =='")>0)
				{
					$temp2=explode(")",$temp1_str);
					$temp2_exp=explode("<!Settings ",$temp1_str);
					
					$settings_r="";
					if(sizeof($temp2_exp)>1)
					{
						$temp2_exp1=explode(" !>",$temp2_exp[1]);
						$settings_r=$temp2_exp1[0]; 
					}
					 
					foreach($temp2 as $temp2_str)
					{ 
						$temp2_str =str_replace("'","",$temp2_str ); 
						$temp3=explode("==",$temp2_str );  
						if(sizeof($temp3)==2)
						{
							$x+=1;
							$rights_list[$x]=$temp3[1];
							$rights_list_det[$x]=trim($settings_r);
						}  
					}
				}
			} 
		}
		/* Everything the switch actually routes, whether or not the if/else
		   chain above yielded it.

		   That chain is parsed one comparison at a time, so an act written as
		   part of a combined condition produced nothing and the act simply
		   never appeared here - it could not be granted to anybody, and the
		   only clue was a menu item that worked for directors and for nobody
		   else. The switch is the authoritative list of what this portal
		   serves, so it is the backstop.

		   Acts found only this way have no <!Settings !> hint, so the Add form
		   opens with blank group and title rather than prefilled ones. */
		if(preg_match_all('/case\s+"([a-z0-9\-]+)"\s*:\s*include\(\'([^\']+)\'\)/i',$str,$switch_acts)){
			foreach($switch_acts[1] as $n=>$switch_act){
				/* Routes whose page no longer exists have nothing to permit. */
				if(!is_file($switch_acts[2][$n])){ continue; }
				if(!in_array($switch_act,$rights_list,true)){
					$x+=1;
					$rights_list[$x]=$switch_act;
					$rights_list_det[$x]="";
				}
			}
		}

		/* Acts that are always permitted answer to no right, so listing them as
		   "unset" only invites somebody to create a right that does nothing. */
		$always_allowed=array("dashboard","profile","");
		foreach($rights_list as $k=>$v){
			if(in_array(trim($v),$always_allowed,true)){ unset($rights_list[$k]); }
		}

		foreach($rights_list as $x=>$rights)
		{
			 $dup= fetchValue_query("select count(1) from  users_rights where act='$rights'","0");
			 if( $dup=="0")
			 { 
			 	if(@$rights_list_det[$x]!="")
				{
					$s="&s=$rights_list_det[$x]";
				}else
				{
					$s="";
				}
			 	 
		?>
          <tr data-expanded="true"<?php $phantom = right_is_phantom(trim($rights)); if($phantom){ echo ' class="um-phantom"'; } ?>>
            <td> <font color='#A19999'><?php echo $rights; ?></font><?php if($phantom){ echo ' <span class="um-phantom-chip">Phantom</span>'; } ?></td> 
			<td colspan="2"><a href="home.php?<?php echo encryptGET("act=view-rights&do=add&ract=".$rights.$s); ?>">Add</a></td>   
          </tr>
		  <?php
		  	}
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