<?php

	$pid=@$_GET["pid"];
	$id=@$_GET["id"];
	$companyname=fetchValue_query("select name from company where id='$pid' ",0);
?>

<productitem class="wrapper">

<script language="javascript">
	var expanded = true;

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
	
	#checkboxes { display: block; border: 1px #dadada solid; } 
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
	<h2 class="w3ls_head">VIEW BRANCH IN [<?php echo $companyname; ?>]</h2>
	<div class="gallery-grids">
    <div >
	<?php
	 
	$entity_type= "branch"; 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];	
		$dup=0; 

		if(@$dup=="0" || @$dup=="" )
		{	
			$rs_update = fetchValue_query("delete from branch where id='$id' ",""); 
			?>
				<script language="javascript">
					alert("This branch has been deleted");
					document.location="home.php?<?php echo encryptGET("act=view-branch&pid=$pid"); ?>";
				</script>
			<?php
			exit;
		}else
		{
			?>
				<script language="javascript">
					alert("This branch has pending bookings, remove all bookings");
					document.location="home.php?<?php echo encryptGET("act=view-branch&pid=$pid"); ?>";
				</script>
			<?php
			exit;
		}
		header("location:home.php?".encryptGET("act=view-branch&pid=$pid"));	
		exit;	
	}  
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$pid = @$_REQUEST['pid'];
		$rs_branch = fetchValue_array("select * from branch where id='$id' and companyid='$pid' ");
		$branch=$rs_branch[0];
		if(isset($_POST['updatebranch']))
		{ 
			$branchname  = @$_POST['branch'];	 
			$rs_update = fetchValue_query("update branch set name='$branchname' where id='$id' ",""); 
			header("location:home.php?".encryptGET("act=view-branch&pid=$pid"));	
			exit;	 
		}
		if(@$_REQUEST["branch"]==""){
			$_REQUEST["branch"]=$branch[5]; 
		}
		
	?>
	<div class="form-group ">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-branch&pid=$pid"); ?>'">Back</button></div>
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit Branch</span></h4>
    <p>&nbsp;</p>
	<div class="panel-body" style="padding-top:100px;padding-bottom:100px;"> 
		<form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
			<div class="form-group ">
				<label for="item" class="control-label col-lg-3">Name</label>
				<div class="col-lg-6">
					<input class=" form-control" id="pid" name="pid" value="<?php echo @$pid; ?>" type="hidden" required="">
					<input class=" form-control" id="branch" name="branch" value="<?php echo @$_REQUEST["branch"]; ?>" type="text" required="">
				</div>
			</div>	   
			<div class="form-group">
				<div class="col-lg-offset-3 col-lg-6">
					<button class="btn btn-primary" name="updatebranch" type="submit">Update Branch</button>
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
			<button class="btn btn-primary" name="addproductitem" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=add-branch&pid=$pid"); ?>'">Add Branch</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	if($search_str!="")
	{
		$where=" where companyid='$pid' and (name like '%$search_str%' or area like '%$search_str%'  ) ";
		$title_str="Search results";
	}else
	{
		$where=" where companyid='$pid' ";
		$title_str="Branches ";
	}
	 
	
	$counts=fetchValue_query("select count(1) from branch $where ","0");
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
            <th >Branch</th> 
			<th >Bookings</th> 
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
		
		
		$get_branch = fetchValue_array("select * from branch $where limit $start,$max" );
		foreach($get_branch as $branch)
		{ 			 
			 $x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			}  
			//$bookings_count=@fetchValue_query("select count(1) from bookings where branchid='$branch[0]'",0); 
			  $bookings_count=0; 
			$branchname="$branch[5]";
			$bookings_count="<a href=\"home.php?".encryptGET("act=view-production-line&pid=$branch[0]")."\">$bookings_count</a>";
		?>
          <tr data-expanded="true"   >
		  	<td><?php echo ($x+$start); ?></td>
            <td><?php echo $branchname; ?></td> 
			<td><?php echo $bookings_count; ?></td>      
			 <td><a href="home.php?<?php echo encryptGET("act=view-branch&do=edit&pid=$pid&id=$branch[0]"); ?>"><i class="fa fa-edit zoomicon " title="edit"></i></a> | <a href="home.php?<?php echo encryptGET("act=view-branch&do=del&pid=$pid&id=$branch[0]"); ?>" onclick="return confirm('Are you sure you want to delete?')"><i class="fa fa-remove zoomicon " style="color:#FF0000" title="delete"></i></a></td>
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="  min-width:20px;"><?php echo "Dispalying ".(sizeof($get_branch)==0?0:((int)$start+1))." to ".((int)$start + sizeof($get_branch))." of $counts branches " ;?></td>
            <td height="36" style="width:20%; min-width:20px;" align="right" colspan="8" valign="top" align="center"><?php echo "$first | $prev | $next | $last"; ?></td>
         </tr>
	  </table>
	  <?php
	  
	}
	  ?>
    
</div>

	</div>
</div>


</productitem>
