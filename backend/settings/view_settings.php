<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">View Settings</h2>
	<div class="gallery-grids">
    <div>
	<?php
	 
	$entity_type= "settings"; 
	 if(@$_REQUEST['do'] == 'edit')
	{
		$id = @$_REQUEST['id'];
		$rs_settingss = fetchValue_array("select * from settings where id='$id' ");
		$settings=$rs_settingss[0];
		if(isset($_POST['updatesettings']))
		{
			   
			$settingsvalue  = $_POST['settingsvalue']; 
			$rs_update = fetchValue_query("update settings set  value='$settingsvalue'  where id='$id' ",""); 
			header("location:home.php?act=view-settings");	
			exit;	 
		}
	?>
	
		<div class="panel-body">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=view-settings'">Back</button> 
			</div>
		 
		<br />   
	<p>&nbsp;</p>
	<h4><span>Edit Settings</span></h4>
    <p>&nbsp;</p>
	 
	<form class="cmxform form-horizontal " id="frmApp" method="post" action="" enctype="multipart/form-data">
		<div class="form-group ">
			<label for="settings" class="control-label col-lg-3">Settings</label>
			<div class="col-lg-6">
				<input class=" form-control" id="settings" name="settings" value="<?php echo $settings[1]; ?>" type="text" required="" readonly="">
			</div>
		</div>	 
		<div class="form-group ">
			<label for="settingsvalue" class="control-label col-lg-3">Value</label>
			<div class="col-lg-6">
				<textarea  class="form-control "  rows="10" id="settingsvalue" name="settingsvalue"><?php echo $settings[2]; ?></textarea>
			</div>
		</div>  
		
		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="updatesettings" type="submit">Update Settings</button>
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
	<h4><span> <?php 
	if($search_str!="")
	{
		$where=" where (settings like '%$search_str%' or  value like '%$search_str%'   ) ";
		$title_str="Search results";
	}else
	{
		$where="";
		$title_str="Settings ";
	}
	
	$counts=fetchValue_query("select count(1) from settings $where","0");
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
            <th >Settings</th>
			<th >Value</th>   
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
		
		
		$get_settings = fetchValue_array("select * from settings $where  limit $start,$max");
		foreach($get_settings as $settings)
		{ 			 
			 $x+=1;		 
			if($x%2==0)
			{
				$color="#F9FCFF";
			}else
			{
				$color="#FFFFFF";
			}  
		?>
          <tr data-expanded="true"   >
		  	<td><?php echo ($x+$start); ?></td>
            <td><?php echo $settings[1]; ?></td> 
			<td><?php echo $settings[2]; ?></td>    
			 <td><a href="home.php?act=view-settings&do=edit&id=<?php echo $settings[0]; ?>"><i class="fa fa-edit zoomicon "> Edit</i> </a></td>  
                             
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table>	   <table  class="table_footer"  style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php echo "Dispalying ".((int)$start+1)." to ".((int)$start +sizeof($get_settings))." of $counts settingss " ;?></td>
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