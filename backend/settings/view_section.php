<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">VIEW SECTIONS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	$entity_type= "users_sections"; 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];	
		$dup=fetchValue_query("select count(1) from users where sectionid='$id'  ","0"); 

		if(@$dup=="0" || @$dup=="" )
		{	
			$rs_update = fetchValue_query("delete from users_sections where id='$id' ","");
			?>
				<script language="javascript">
					alert("This section has been deleted");
					document.location="home.php?act=view-sections";
				</script>
			<?php
			exit;
		}else
		{
			?>
				<script language="javascript">
					alert("This section has users attached, remove all attachment first");
					document.location="home.php?act=view-section";
				</script>
			<?php
			exit;
		}
		header("location:home.php?act=view-sections");	
		exit;	
	}  
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$rs_users_sections = fetchValue_array("select * from users_sections where id='$id' ");
		$users_sections=$rs_users_sections[0];
		if(isset($_POST['updatesection']))
		{ 
			$section  = @$_POST['section'];		  
			$department = @$_POST['department'];	  
			$directorate = @$_POST['directorate']; 
			$contact_us = ""; 
			$rs_update = fetchValue_query("update users_sections set section='$section', department='$department',directorate='$directorate',contact_us='$contact_us'  where id='$id' ",""); 
			header("location:home.php?act=view-section");	
			exit;	 
		}
	?>
	<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=view-section'">Back</button> 
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit Section</span></h4>
    <p>&nbsp;</p>
	 
	<form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
		<div class="form-group ">
			<label for="section" class="control-label col-lg-3">Section</label>
			<div class="col-lg-6">
				<input class=" form-control" id="section" name="section" value="<?php echo $users_sections[1]; ?>" type="text" required="">
			</div>
		</div>	 
		<div class="form-group ">
			<label for="directorate" class="control-label col-lg-3">Directorate</label>
			<div class="col-lg-6">
				<input class=" form-control" id="directorate" name="directorate" value="<?php echo $users_sections[3]; ?>" type="text" required="">
			</div>
		</div>
		<div class="form-group ">
			<label for="department" class="control-label col-lg-3">Department</label>
			<div class="col-lg-6">
				<input class=" form-control" id="department" name="department" value="<?php echo $users_sections[2]; ?>" type="text" required="">
			</div>
		</div>	
		  
		
		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="updatesection" type="submit">Update Section</button>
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
			<button class="btn btn-primary" name="addsection" type="button" onclick="document.location='home.php?act=add-section'">Add Section</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	if($search_str!="")
	{
		$where=" where (section like '%$search_str%' or  department like '%$search_str%'  or  directorate like '%$search_str%') ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="Sections ";
	}
	
	$counts=fetchValue_query("select count(1) from users_sections $where","0");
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
            <th >Section</th> 
			<th >Department</th>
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
		
		
		$get_users_sections = fetchValue_array("select * from users_sections $where  limit $start,$max");
		foreach($get_users_sections as $users_sections)
		{ 			 
			 $x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			} 
			$users_count=fetchValue_query("select count(1) from users where sectionid='$users_sections[0]'","0");
			$attachments=str_replace("\n","<br />", $users_sections[2]);
			 
		?>
          <tr data-expanded="true"   >
		  	<td><?php echo ($x+$start); ?></td>
            <td><?php echo $users_sections[1]; ?></td> 
			<td><?php echo $users_sections[2]; ?></td> 
			<td><?php echo $users_count; ?></td>     
			 <td><a href="home.php?act=view-section&do=edit&id=<?php echo $users_sections[0]; ?>"><i class="fa fa-edit zoomicon "> Edit</i></a> | <a href="home.php?act=view-section&do=del&id=<?php echo $users_sections[0]; ?>" onclick="return confirm('Are you sure you want to delete?')"><i class="fa fa-remove zoomicon " style="color:#FF0000"> Delete</i></a></td>
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php echo "Dispalying ".((int)$start+1)." to ".((int)$start +sizeof($get_users_sections))." of $counts sections " ;?></td>
            <td height="36" style="width:80%; min-width:20px;" colspan="8" valign="top" align="center"><?php echo "$first | $prev | $next | $last"; ?></td>
         </tr>
	  </table>
	  <?php
	  
	}
	  ?>
    
</div>

	</div>
</div>


</section>