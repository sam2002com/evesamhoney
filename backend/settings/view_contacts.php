<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">VIEW CONTACTS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	$entity_type= "contact_us"; 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];	
		$rs_update = fetchValue_query("delete from contact_us where id='$id' ",""); 
		header("location:home.php?".encryptGET("act=view-contacts"));	
		exit;	
	}  
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id']; 
		$rs_contact_us=fetchValue_array("select * from contact_us  where id='$id'");
		$contact_us=$rs_contact_us[0];
		if(isset($_POST['updatecontact_us']))
		{  
			$name = $_POST['name'];	 
			$contacts = str_replace(" ","", $_POST['contacts']);  
			$branchid= $_POST['branchid'];	
			$companyid= $_POST['companyid'];
			$function= $_POST['function'];	   
	 
			if(empty($name) || empty($contacts)  )
			{
				echo "<center><font color=red>All fields with red asterix are Mandatory</font></center>";
			}
			else
			{
				$check = fetchValue_query("select count(1) from contact_us where name='$name'  and clientid='".@$_SESSION["ownerid"]."' and branchid='$branchid' and companyid='$companyid' and id<>$id  ","0"); 
				if($check == 0)
				{ 						
					$rs_user=fetchValue_query("update contact_us set name='$name',contacts='$contacts', branchid='$branchid', companyid='$companyid', function='$function' where id='$id'  and clientid='".@$_SESSION["ownerid"]."'  ","");  
					?>
					<script language="javascript">
						alert("update of contacts was successful");
						document.location="home.php?<?php echo encryptGET("act=view-contacts"); ?>";
					</script>
					<?php 
					exit;
				}
				else
				{
					echo "<center><font color=red>Connection to this server is already set</font></center>";
				} 
				 
			}	 
		} 
		if(@$_REQUEST["name"]=="")
		{
			$_REQUEST["name"]=@$contact_us[1];
			$_REQUEST["contacts"]=@$contact_us[2];
			$_REQUEST["companyid"]=@$contact_us[5];
			$_REQUEST["branchid"]=@$contact_us[6];
		} 
	?>
	<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=view-contacts"); ?>'">Back</button></div>
			</div>
		</div>
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit Contacts</span></h4>
    <p>&nbsp;</p>
	 
	<form class="cmxform form-horizontal " id="frmApp" name="frmApp" method="post" action="" enctype="multipart/form-data">
		<div class="form-group ">
			<label for="name" class="control-label col-lg-3">Name</label>
			<div class="col-lg-6">
				<input class=" form-control" id="name" name="name" value="<?php echo @$_REQUEST["name"]; ?>" type="text" required="">
			</div>
		</div>	 
		<div class="form-group ">
			<label for="contacts" class="control-label col-lg-3">Contacts</label>
			<div class="col-lg-6"> 
				<input class=" form-control" id="contacts" name="contacts" value="<?php echo @$_REQUEST["contacts"]; ?>" type="text" required="">
			</div>
		</div> 
		<div class="form-group ">
			<label for="item" class="control-label col-lg-3">Company</label>
			<div class="col-lg-6">
				<select class=" form-control" id="companyid" name="companyid" onchange="document.frmApp.submit();" > 
					<option value="" >All</option>
					<?php
					$rs_company=fetchValue_array("select * from company where clientid='".@$_SESSION["ownerid"]."'");
					foreach($rs_company as $company){ 
					?>   
						<option value="<?php echo $company[0]; ?>" <?php if(@$_REQUEST["companyid"]==$company[0]){echo "selected=\"selected\"";}?>   ><?php echo $company[1]; ?></option>  
					<?php
					}
					?>
			 </select>
			</div>
		</div>
		<div class="form-group " style="display:<?php echo @$_REQUEST["companyid"]==""?"none":"block"; ?>">
			<label for="item" class="control-label col-lg-3">Branch</label>
			<div class="col-lg-6">
				<select class=" form-control" id="branchid" name="branchid" > 
					<option value="" >All</option>
					<?php
					$companyid=@$_REQUEST["companyid"];
					$rs_branches=fetchValue_array("select * from branch where clientid='".@$_SESSION["ownerid"]."' and companyid='$companyid'");
					foreach($rs_branches as $branch){ 
					?>   
						<option value="<?php echo $branch[0]; ?>"  <?php if(@$_REQUEST["branchid"]==$branch[0]){echo "selected=\"selected\"";}?>   ><?php echo $branch[5]; ?></option>  
					<?php
					}
					?>
			 </select>
			</div>
		</div>
		<div class="form-group " style="">
			<label for="item" class="control-label col-lg-3">Contact function</label>
			<div class="col-lg-6">
				<select class=" form-control" id="function" name="function" >  
					<?php 
					$str_data=fetchValue_query("select value from settings where settings='contact_function'",0);
					$rs_functions=json_decode($str_data,true);
					foreach($rs_functions as $function){ 
					?>   
						<option value="<?php echo $function ; ?>" ><?php echo $function ; ?></option>  
					<?php
					}
					?>
			 </select>
			</div>
		</div>   
		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="updatecontact_us" type="submit">Save Contacts</button>
				<button class="btn btn-default" type="reset">Reset</button>
			</div>
		</div>
	</form> 
	
	<?php	
	}
	else
	{
	
	?>
	<div class="form-group">
		<div class="col-lg-offset-0 col-lg-1">
			<button class="btn btn-primary" name="addcontact_us" type="button" onclick="document.location='home.php?<?php echo encryptGET("act=add-contacts"); ?>'">Add Contacts</button> 
		</div>
	</div>
		<br /> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	if($search_str!="")
	{
		$where=" where (name like '%$search_str%' or  contacts like '%$search_str%'  ) ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="Contacts ";
	}
	
	$counts=fetchValue_query("select count(1) from contact_us $where","0");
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
            <th>Name</th>
			<th>Function</th> 
			<th>Contacts</th> 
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
			$first="<a href=\"$url?". encryptGET("act=$act&index=$index") ."\" >First</a>";
			$index=$start-$max;
			if($index<0){$index=0;}			
			$prev="<a href=\"$url?". encryptGET("act=$act&index=$index") ."\" >Previous</a>";
		}				
		if($counts>$start+$max)
		{	
			$index=$counts-$max;			
			$last="<a href=\"$url?". encryptGET("act=$act&index=$index") ."\" >Last</a>";
			$index=$start+$max;			
			$next="<a href=\"$url?". encryptGET("act=$act&index=$index") ."\" >Next</a>";
		}else
		{
			$max=$counts-$start;
		}
		$x=0;
		
		$color="#FFFFFF";
		$end=$start+$max;
		
		
		$get_contact_us = fetchValue_array("select * from contact_us $where  limit $start,$max");
		foreach($get_contact_us as $contact_us)
		{ 			 
			 $x+=1;
			  $contact_us[2]=str_replace("\r\n","<br />", $contact_us[2]);	 
		?>
          <tr data-expanded="true"   >
		  	<td><?php echo ($x+$start); ?></td>
            <td><?php echo $contact_us[1]; ?></td> 
			<td><?php echo $contact_us[7]; ?></td> 
			<td><?php echo $contact_us[2]; ?></td>     
			 <td><a href="home.php?<?php echo encryptGET("act=view-contacts&do=edit&id=$contact_us[0]"); ?>"><i class="fa fa-edit zoomicon " title="edit"></i></a> | <a href="<?php echo "home.php?".encryptGET("act=view-contacts&do=del&id=$contact_us[0]"); ?>" onclick="return confirm('Are you sure you want to delete?')"><i class="fa fa-remove zoomicon " style="color:#FF0000" title="delete"></i></a></td>
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php echo "Dispalying ".((int)$start+1)." to ".((int)$start +sizeof($get_contact_us))." of $counts contacts " ;?></td>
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