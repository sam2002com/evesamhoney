<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">View Directors</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	 
	 
	if(@$_REQUEST['do'] == 'del')
	{
		$id = @$_REQUEST['id'];
		$rs_update = fetchValue_query("delete from client where id='$id' ","");	
		header("location:home.php?act=view-client-director");	
		exit;	
	}else if(@$_REQUEST['do'] == 'dis')
	{ 
		$id = @$_REQUEST['id']; 
		$rs_update = fetchValue_query("update client set status='0' where id='$id' ",""); 
		header("location:home.php?act=view-client-director");	
		exit; 
	} 
	else if(@$_REQUEST['do'] == 'en')
	{ 
		$id = @$_REQUEST['id'];	 
		$rs_update = fetchValue_query("update client set status='1' where id='$id' ",""); 
		header("location:home.php?act=view-client-director");	
		exit;	 
	} 
	else if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$rs_client  = fetchValue_array("select * from client where id='$id' ");
		$profiles=$rs_client[0]; 
		if(isset($_POST['updateclient']))
		{ 
			 
			$names = @$_POST['names']; 
			$deviceid="";
			$password = @$_POST['password'];
			$confirm_password = @$_POST['confirm_password'];								 
			$mobile = @$_POST['mobile']; 
			$email = @$_POST['email'];
			$dated=date("d/m/Y");
			$app_code ="";   
			$appcode=""; 
			$client_type= @$_POST['client_type'];
			if(@$_REQUEST["t"]=="d"){ 
			}else{ 
			} 
			if(empty($names)  || empty($email)  || empty($mobile) || empty($client_type)  )
			{
				echo "<center><font color=red>All fields are Mandatory</font></center>";
			}else{
				$check = fetchValue_query("select count(1) from client where email='$email' and id<>$id  ","0"); 
				if($check == 0)
				{ 						
					$rs_update = fetchValue_query("update client set names ='$names',email='$email', mobile='$mobile', client_type='$client_type' where id='$id' ","");	 
					?>
					<script language="javascript">
						alert("update of driver user was successful");
						document.location="home.php?act=view-client-director";
					</script>
					<?php 
					exit;
				}
				else
				{
					echo "<center><font color=red>A vehicle with similar account already exists</font></center>";
				}  
			} 
				 
		}
		if(@$_REQUEST["names"]==""){
			/* client is: 0 id, 1 names, 2 deviceid, 3 mobile, 4 date_created,
			   5 email, 6 password, 7 client_type, 8 pointqr, 9 status. */
			$_REQUEST["names"]=$profiles[1];
			$_REQUEST["mobile"]=$profiles[3];
			$_REQUEST["email"]=$profiles[5];
			$_REQUEST["client_type"]=$profiles[7];
		}
	?>
	<p>&nbsp;</p>
	<h4><span>Edit Director</span></h4>
    <p>&nbsp;</p>
	<div class="gallery-grids">
		<div class="panel-body">
			<div class="form">
				<div class="form-group">
					<div class="col-lg-offset-0 col-lg-1">
						<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=view-client-director'">Back</button></div>
					</div>
				</div>
				<br />   
				<p>&nbsp;</p>
				<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
					<div class="form-group ">
						<label for="names" class="control-label col-lg-3">Names</label>
						<div class="col-lg-6">
							<input class=" form-control" id="names" name="names" type="text" value="<?php echo @$_REQUEST["names"]; ?>" required=""   >
						</div>
					</div>
					<div class="form-group ">
						<label for="mobile" class="control-label col-lg-3">Mobile</label>
						<div class="col-lg-6">
							<input class="form-control " id="mobile" name="mobile" type="text"   value="<?php echo @$_REQUEST["mobile"]; ?>" required=""  >
						</div>
					</div>
					<div class="form-group ">
						<label for="email" class="control-label col-lg-3">E-Mail</label>
						<div class="col-lg-6">
							<input class="form-control " id="email" name="email" type="text"   value="<?php echo @$_REQUEST["email"]; ?>" required=""  >
						</div>
					</div>  
				  	<div class="form-group ">
						<label for="client_type" class="control-label col-lg-3">Client type</label>
							<div class="col-lg-6">
							<select class="form-control " name ="client_type"    >  
							 	<?php echo client_type_options(@$_REQUEST["client_type"]); ?>
							</select>
							 
						</div>
					</div>
		
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="updateclient" type="submit">Update</button>
							<button class="btn btn-default" type="reset">Reset</button>
						</div>
					</div> 
				</form>
	 		</div>
		</div>
	</div>
	
	
	<?php	
	}
	else
	{
	
	?> 
	<p>&nbsp;</p>
	<h4><span> <?php 
	
	 
	if($search_str!="")
	{
		$where=" and (names like '%$search_str%' or mobile like '%$search_str%') ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="Directors";
	}
	 
	 
	$counts=(int)fetchValue_query("select count(1) from client where client_type='director' and (status='0' or status='1') $where","0");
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
            <th >Name</th>
            <th>Mobile</th>    
			<th>Company</th>  
			<th>Wallet balance</th>   
			<th >Action</th>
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
			$first="<a href=\"#\" onClick=\"document.location='$url?act=$act&index=$index&opt='+document.frmStatus.profile.value\" >First</a>";
			$index=$start-$max;
			if($index<0){$index=0;}			
			$prev="<a  href=\"#\" onClick=\"document.location='$url?act=$act&index=$index&opt='+document.frmStatus.profile.value\" >Previous</a>";
		}				
		if($counts>$start+$max)
		{	
			$index=$counts-$max;			
			$last="<a href=\"#\" onClick=\"document.location='$url?act=$act&index=$index&opt='+document.frmStatus.profile.value\" >Last</a>";
			$index=$start+$max;			
			$next="<a href=\"#\" onClick=\"document.location='$url?act=$act&index=$index&opt='+document.frmStatus.profile.value\" >Next</a>"; 
		}else
		{
			$max=$counts-$start;
		}
		 
		
		$color="#FFFFFF";
		$end=$start+$max; 
		
		$get_client = fetchValue_array("select * from (select * from client where  client_type='director' and (status='0' or status='1')    $where order by names asc) t limit $start,$max");
		 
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
			$names="<a href=\"home.php?act=client-director-details&cid=$client[0]\" >$client[1]</a>";
			
			$status=($client[9]=="1")?"Enabled":"Disabled"; 
			if($client[9]=="1"){
				$enabled="<a href=\"home.php?act=view-client-director&do=dis&id=$client[0]\" onclick=\"return confirm('Are you sure you want to disable this account?')\"  style=\"color:#FF0000\">Disable</a>";
				$alert=""; 
				
			}else{
				$enabled="<a href=\"home.php?act=view-client-director&do=en&id=$client[0]\" onclick=\"return confirm('Are you sure you want to enable this account?')\"  style=\"color:#00AA00\">Enable</a>";
				$alert="alert"; 
			}
			$rs_company=fetchValue_array("SELECT id,name FROM `company` where clientid='$client[0]'");
			$i=0;
			$companies="";
			foreach($rs_company as $company ){
				$i+=1;
				$companies.=$i.". ".$company[1]."<br />";
				
			}
			$accbal=fetchValue_query("SELECT amount FROM `myacc` where clientid='$client[0]'",0);
		?>
          <tr data-expanded="true"   class="<?php echo $alert; ?>"   >
		  	<td  style="border-left: solid thick <?php echo $color_code; ?> "><?php echo ($x+$start); ?></td>
            <td><?php echo $names; ?></td>
            <td><?php echo $client[3]; ?></td>   
			<td><?php echo $companies; ?></td> 
			<td><?php echo (int)$accbal; ?></td>  
			<td><a href="home.php?act=view-client-director&do=edit&id=<?php echo $client[0]; ?>"> <i class="fa fa-edit zoomicon "> Edit</i>  </a> | <?php echo $enabled; ?>  | <a href="home.php?act=view-client-director&do=del&id=<?php echo $client[0]; ?>" onclick="return confirm('Are you sure you want to delete this account?')"> <i class="fa fa-remove zoomicon " style="color:#FF0000"> Delete</i>  </a> </td>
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