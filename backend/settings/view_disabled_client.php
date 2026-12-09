<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">View disabled client</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];
		$rs_update = fetchValue_query("delete from client where id='$id' ","");	
		header("location:home.php?act=view-disabled-client");	
		exit;	
	}else if(@$_REQUEST['do'] == 'pub')
	{
		$status = 1; 
		$id = @$_REQUEST['id'];
		
		$rs_update = fetchValue_query("update client set status='$status' where id='$id' ","");

		header("location:home.php?act=view-disabled-client");	
		exit;	
		
		
	} 
	else if(@$_REQUEST['do'] == 'deactivate')
	{
		$status = 3;
		$id = @$_REQUEST['id'];		
		 
		$rs_update = fetchValue_query("update client set status='$status' where id='$id' ","");

		header("location:home.php?act=view-disabled-client");	
		exit;		
		
	} 
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$rs_client  = fetchValue_array("select * from client where id='$id' ");
		$profiles=$rs_client[0];
		$supplier=fetchValue_query("SELECT name FROM `suppliers` where id='".$profiles[7]."'","0");
		$quarry=fetchValue_query("SELECT name FROM `quarry` where id='".$profiles[8]."'","0");
		$transporter=fetchValue_query("SELECT name FROM `transporter` where id='".$profiles[9]."'","0");
		if(isset($_POST['updateclient']))
		{ 
			 
			$names = $_POST['names']; 							 
			$mobile = $_POST['mobile']; 
		 	$deviceid = $_POST['deviceid'];
			$status=(isset($_POST['status'])==true)?"1":"0"; 
			 
			$rs_update = fetchValue_query("update client set names ='$names' , mobile='$mobile',deviceid='$deviceid', status='$status' where id='$id' ","");	 
			 
			header("location:home.php?act=view-disabled-client");	
			exit;	 
		}
	?>
	<p>&nbsp;</p>
	<h4><span>Edit disabled client</span></h4>
    <p>&nbsp;</p>
	
	<form class="cmxform form-horizontal " id="signupForm" method="post" action="" enctype="multipart/form-data">
                                    <div class="form-group ">
										<label for="names" class="control-label col-lg-3">Names</label>
										<div class="col-lg-6">
											<input class=" form-control" id="names" name="names"  type="text" required="" value="<?php echo $profiles[1]; ?>">
										</div>
									</div>	
									<div class="form-group ">
										<label for="deviceid" class="control-label col-lg-3">Device ID</label>
										<div class="col-lg-6">
											<input class="form-control " id="deviceid" name="deviceid"   type="text" required=""  value="<?php echo $profiles[2]; ?>">
										</div>
									</div>				 
									<div class="form-group ">
										<label for="mobile" class="control-label col-lg-3">Mobile</label>
										<div class="col-lg-6">
											<input class="form-control " id="mobile" name="mobile"   type="text" required=""  value="<?php echo $profiles[3]; ?>">
										</div>
									</div>
									<div class="form-group ">
										<label for="supplier" class="control-label col-lg-3">Supplier</label>
										<div class="col-lg-6">
											<input class="form-control " id="supplier" name="supplier"   type="text"    value="<?php echo $supplier; ?>" readonly="1">
										</div>
									</div> 
									<div class="form-group ">
										<label for="quarry" class="control-label col-lg-3">Quarry</label>
										<div class="col-lg-6">
											<input class="form-control " id="quarry" name="quarry"   type="text"   value="<?php echo $quarry; ?>" readonly="1">
										</div>
									</div> 
									<div class="form-group ">
										<label for="transporter" class="control-label col-lg-3">Transporter</label>
										<div class="col-lg-6">
											<input class="form-control " id="transporter" name="transporter"   type="text"    value="<?php echo $transporter; ?>" readonly="1">
										</div>
									</div> 
									
									<div class="form-group ">
										<label for="status" class="control-label col-lg-3">Enabled</label>
										<div class="col-lg-6" align="left" >
											<input type="checkbox" class="form-control" style="width:20px" id="status" name="status"   <?php if($profiles[6]=="1"){echo "checked=\"checked\""; } ?> >
										</div>
									</div> 
									
									
                                    <div class="form-group">
                                        <div class="col-lg-offset-3 col-lg-6">
                                            <button class="btn btn-primary" name="updateclient" type="submit">Save member</button>
                                            <button class="btn btn-default" type="reset">Reset</button>
                                        </div>
                                    </div>
                                </form>
	
	
	<?php	
	}
	else
	{
	
	?>
	<p>&nbsp;</p>
	<h4><span><?php 
	if($search_str!="")
	{
		$where=" and (names like '%$search_str%' or mobile like '%$search_str%') ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="Disabled clients";
	}
	 
	
	$counts=fetchValue_query("select count(1) from client where status='3' $where","0");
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
            <th data-breakpoints="xs">Name</th>
            <th>Mobile</th>  
			 <th>device serial</th>  
			<th colspan="2">Action</th>
          </tr>
        </thead>
        <tbody>
		<?php
	 	$max=50;
		$start=(int)@$_REQUEST['index'];
		$act=@$_REQUEST['act'];
		$entity="clients";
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
		 
		
		$color="#FFFFFF";
		$end=$start+$max;
		
		
		$get_client = fetchValue_array("select * from (select * from client where status='3' $where order by names asc) t limit $start,$max");
		 
	  	$x=0;
		foreach($get_client as $client)
		{  
			$x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			}
			
			$status=($client[6]=="1")?"Enabled":"Disabled"; 
		?>
          <tr data-expanded="true">
            <td><?php echo $client[1]; ?></td>
            <td><?php echo $client[3]; ?></td>   
			 <td><?php echo $client[2]; ?></td>  
			<td><a href="home.php?act=view-disabled-client&do=edit&id=<?php echo $client[0]; ?>"><img class="zoomicon"  src="images/edit.png" alt="Edit"  title="Edit"></a></td> 		 
			<td><a href="home.php?act=view-disabled-client&do=del&id=<?php echo $client[0]; ?>" onclick="return confirm('Are you sure you want to delete?')"><img class="zoomicon"  src="images/del.png" alt="Delete"  title="Delete"></a></td>
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php $start_item=((int)$counts==0)?0:1; echo "Dispalying ".((int)$start+$start_item)." to ".((int)$start +sizeof($get_client))." of $counts $entity " ;?></td>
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