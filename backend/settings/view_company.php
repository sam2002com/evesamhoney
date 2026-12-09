<company class="wrapper">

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
	<h2 class="w3ls_head">VIEW COMPANY</h2>
	<div class="gallery-grids">
    <div >
	<?php
	 
	$entity_type= "company"; 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];	
		$dup=@fetchValue_query("select count(1)  FROM `branch` where companyid='$id'  ","0"); 

		if(@$dup=="0" || @$dup=="" )
		{	
			$rs_update = fetchValue_query("delete from company where id='$id' ",""); 
			?>
				<script language="javascript">
					alert("This company item has been deleted");
					document.location="home.php?<?php echo encryptGET("act=view-company"); ?>";
				</script>
			<?php
			exit;
		}else
		{
			?>
				<script language="javascript">
					alert("This company has branch attached, remove all branches first");
					document.location="home.php?<?php echo encryptGET("act=view-company"); ?>";
				</script>
			<?php
			exit;
		} 	
	}  
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$rs_company = fetchValue_array("select * from company where id='$id' ");
		$company=$rs_company[0];
		if(isset($_POST['updatecompany']))
		{ 
			$companyname  = @$_POST['company'];	 
			$rs_update = fetchValue_query("update company set name='$companyname' where id='$id' ",""); 
			header("location:home.php?". encryptGET("act=view-company"));	
			exit;	 
		}
		if(@$_REQUEST["branch"]==""){
			$_REQUEST["company"]=$company[1]; 
		}
		
	?>
	<div class="form-group ">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-company"); ?>'">Back</button></div>
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit Company</span></h4>
    <p>&nbsp;</p>
	<div class="panel-body" style="padding-top:100px;padding-bottom:100px;"> 
		<form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
			<div class="form-group ">
				<label for="item" class="control-label col-lg-3">Name</label>
				<div class="col-lg-6">
					<input class=" form-control" id="company" name="company" value="<?php echo @$_REQUEST["company"]; ?>" type="text" required="">
				</div>
			</div>	   
			<div class="form-group">
				<div class="col-lg-offset-3 col-lg-6">
					<button class="btn btn-primary" name="updatecompany" type="submit">Update Company</button>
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
			<button class="btn btn-primary" name="addcompany" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=add-company"); ?>'">Add Company</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	if($search_str!="")
	{
		$where=" where clientid='".@$_SESSION["ownerid"]."' and (name like '%$search_str%' or  id in (select companyid from branch where name like '%$search_str%' or area like '%$search_str%' ) ";
		$title_str="Search results";
	}else
	{
		$where=" where clientid='".@$_SESSION["ownerid"]."'";
		$title_str="Company ";
	}
	 
	
	$counts=fetchValue_query("select count(1) from company $where ","0");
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
            <th >Company</th> 
			<th >Branches</th> 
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
		
		
		$get_company = fetchValue_array("select * from company $where limit $start,$max" );
		foreach($get_company as $company)
		{ 			 
			 $x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			}  
			$branches_count=@fetchValue_query("select count(1) from branch where companyid='$company[0]'",0); 
			   
			$companyname="$company[1]";
			$branches="<a href=\"home.php?".encryptGET("act=view-branch&pid=$company[0]")."\">$branches_count</a>";
		?>
          <tr data-expanded="true"   >
		  	<td><?php echo ($x+$start); ?></td>
            <td><?php echo $companyname; ?></td> 
			<td><?php echo $branches; ?></td>      
			 <td><a href="home.php?<?php echo encryptGET("act=view-company&do=edit&id=$company[0]"); ?>"><i class="fa fa-edit zoomicon " title="edit"></i></a> | <a href="home.php?<?php echo encryptGET("act=view-company&do=del&id=$company[0]"); ?>" onclick="return confirm('Are you sure you want to delete?')"><i class="fa fa-remove zoomicon " style="color:#FF0000" title="delete"></i></a></td>
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="  min-width:20px;"><?php echo "Dispalying ".(sizeof($get_company)==0?0:((int)$start+1))." to ".((int)$start + sizeof($get_company))." of $counts companies " ;?></td>
            <td height="36" style="width:20%; min-width:20px;" align="right" colspan="8" valign="top" align="center"><?php echo "$first | $prev | $next | $last"; ?></td>
         </tr>
	  </table>
	  <?php
	  
	}
	  ?>
    
</div>

	</div>
</div>


</company>