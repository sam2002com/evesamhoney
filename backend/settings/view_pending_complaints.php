<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">PENDING COMPLAINTS</h2>
	<div class="gallery-grids">
    <div>
	<?php 
	$myid=@$_SESSION["myid"]; 
	
	
	if(@$_REQUEST['do'] == 'pub')
	{
		  
	}
	else if(@$_REQUEST['do'] == 'del')
	{
		 	 
	}  
	else
	{
		
	?>
	<div style="display:block; padding:10px;"> 	
	<?php
		$is_searching=false; 
		$filt_c="";
		$a_c=@$_REQUEST["a_c"];
		$param_search=""; 
	?>
	<div class="form-group">
	 
		 
		<div class="form-group">
			<div  style="float:right">
				<img src="images/complaints_avatar.png" height="100px;" />
			</div>
		</div> 
		
	
		<style>
	.switch_label {  
	  height: 34px;
	}
.switch {
  position: relative;
  display: inline-block;
  width: 60px;
  height: 34px;
}

.switch input { 
  opacity: 0;
  width: 0;
  height: 0;
}

.slider {
  position: absolute;
  cursor: pointer;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background-color: #ccc;
  -webkit-transition: .4s;
  transition: .4s;
}

.slider:before {
  position: absolute;
  content: "";
  height: 26px;
  width: 26px;
  left: 4px;
  bottom: 4px;
  background-color: white;
  -webkit-transition: .4s;
  transition: .4s;
}

input:checked + .slider {
  background-color: #005656;
}
 

input:focus + .slider {
  box-shadow: 0 0 1px #005656;
}

input:checked + .slider:before {
  -webkit-transform: translateX(26px);
  -ms-transform: translateX(26px);
  transform: translateX(26px);
}

/* Rounded sliders */
.slider.round {
  border-radius: 34px;
}

.slider.round:before {
  border-radius: 50%;
}
 
 
</style>
<form name="frmApp" method="post" action="#" enctype="multipart/form-data"> 
	<div class="form-group">
		<i class="fa fa-filter awesome-box  col-lg-offset-0 col-lg-1" aria-hidden="true" ></i>
	</div> 
	 
	<div class="form-group">
		<div class="col-lg-offset-0 col-lg-1" >Allocation</div>
		<div class="col-lg-offset-0 col-lg-3" > 
			<select class="form-control " name ="a_c" onchange="document.frmApp.submit();"   >
				<option value="my_complaints" <?php if(@$_REQUEST["a_c"]=="my_complaints"){echo "selected=\"selected\""; }?>>My Allocation</option> 
				<option value="" <?php if(@$_REQUEST["a_c"]==""){echo "selected=\"selected\""; }?>>All Complaints</option> 
				<?php
				$rs_allocations=fetchValue_array("select distinct(issued_to) from complaints_action where issued_to <>'".@$_SESSION["myid"]."' and issued_to <>'' and status ='0'  and ticket_no in (select ticket_no from complaints)");
				foreach($rs_allocations as $allocation)
				{
					$staff_names=sql_escape(fetchValue_query("select names from users where id = '".$allocation[0]."' ",0));
					?>
					<option value="<?php echo $allocation[0]; ?>" <?php if(@$_REQUEST["a_c"]==$allocation[0]){?> selected="selected" <?php } ?> ><?php echo $staff_names; ?></option> 
					<?php
				}
				?>
			</select>
		</div>
	</div>
</form>
	<br />  
	<br />  
	<p>&nbsp;</p>
	<h4><span><?php 
	  
	/* County is no longer captured on a complaint. */
	$filt_c="";
	
	if(@$_REQUEST["a_c"]!="")
	{
		if(@$_REQUEST["a_c"]=="my_complaints"){
			$filt_a_c=" and (ticket_no in (select ticket_no from complaints_action where issued_to = '')  or  ticket_no in (select ticket_no from complaints_action where issued_to = '". @$_SESSION["myid"]."' and status = '0') ) ";
		}else {
			$filt_a_c=" and ticket_no in (select ticket_no from complaints_action where issued_to = '". string_sanitize(trim(@$_REQUEST["a_c"]))."'  and status = '0') ";	 
		}
	}else{
		$filt_a_c="";	
	}
	 if(@$_SESSION["sectionid"]!="")
	{
		$sectionid_str=" and sectionid='".@$_SESSION["sectionid"]."'";
	}else
	{
		$sectionid_str="";
	}  
	if($search_str!="")
	{ 
		$where=" status in ('0','','2','3','4','5','6') and (ticket_no like '%$search_str%' or complaint like '%$search_str%' or complaint_details like '%$search_str%'  )  $sectionid_str";
		$title_str="Search results ";
	}else
	{
		$where=" status in ('0','','2','3','4','5','6') $sectionid_str"; 
		$title_str="Complaints ";
	}
	/* complaints_processing is a view over complaints since 009, so adding the
	   two counts double-counted every in-progress complaint. */
	$counts= (int)@fetchValue_query("select count(1) from   complaints where $where $filt_c $filt_a_c","0"); 
	
	 
	 
	if($counts<(int)@$_REQUEST['index']) { $_REQUEST['index']="";  } 
	 
	
	echo "$title_str ($counts)"; ?></span></h4>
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
        <thead class="thead">
          <tr >
		  	<th data-breakpoints="xs">Index</th>
			<th>Ticket Number</th> 
			<th class="mobile_h_col">Complaint</th> 
			<th  class="mobile_h_col">Support Channel</th>
			<th class="mobile_h_col">Allocated to</th>
			<th class="mobile_h_col">Date</th>  
			<th class="mobile_h_col">Time</th> 
			<th class="mobile_h_col">Total time</th> 
          </tr>
        </thead>
		 
        <tbody>
		<?php
		$max=20;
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
			$first="<a href=\"$url?act=$act&index=$index&$param_search\" >First</a>";
			$index=$start-$max;
			if($index<0){$index=0;}			
			$prev="<a href=\"$url?act=$act&index=$index&$param_search\" >Previous</a>";
		}				
		if($counts>$start+$max)
		{	
			$index=$counts-$max;			
			$last="<a href=\"$url?act=$act&index=$index&$param_search\" >Last</a>";
			$index=$start+$max;			
			$next="<a href=\"$url?act=$act&index=$index&$param_search\" >Next</a>";
		}else
		{
			$max=$counts-$start;
		}
		$x=0;
		
		$color="#FFFFFF";
		$end=$start+$max;
		
		
		$getcomplaints = @fetchValue_array("select * from  complaints where $where $filt_c $filt_a_c order by indexed asc, timed asc limit $start,$max "); 
		
		
		 
		  
		$x=0;
		foreach($getcomplaints as $complaints)
		{
			$x+=1; 
			$complaints_name="<a href=\"home.php?act=pending-complaints-details&cid=$complaints[0]\">$complaints[1]</a>";
			
			$pin=$complaints[3];
			$staffid= @fetchValue_query("select issued_to from complaints_action where ticket_no='$complaints[1]' and status='0'",0); 
			if($staffid!=""){
				$staffnames=@fetchValue_query("select names from users where id='$staffid'",0);
			}else{
				$staffnames="";
			} 
			$support_channel=sql_escape(@fetchValue_query("select section from users_sections where id='$complaints[27]'",0));
			if($support_channel==""){
				$support_channel="Customer Care";
			}
			
			$today=date("Y-m-d");
			if($today==$complaints[10])
			{
			 
				$to_time =  $today." ".date("H:i:s") ;
				$from_time =  $today." ".$complaints[11]  ; 
				
				$now = new DateTime($to_time);
				$then = new DateTime($from_time); 
				$diff = $now->diff($then);
				$h= $diff->format('%h');
				if($h=="0"){
					$t= $diff->format('%i mins');
				}else
				{
					$t= $diff->format('%h hrs %i mins');
				}
				if($h>=1)
				{
					$color="red";
					$alert="alert";
				}else
				{
					$color="green";
					$alert="";
				}
				$timed= "<font color=$color> $t </font>";
			}else
			{
				$color="red";
				$timed= "<font color=$color>".days_to_expiry($complaints[10],$today)." days</font>";
				$alert="alert";
			}
			
			$rs_trail=fetchValue_array("select * from complaints_action where ticket_no='$complaints[1]' and status='0' order by id asc");
			if(sizeof($rs_trail)>0){
				$trail=$rs_trail[0];
				if($trail[10] !="")
				{ 
					if( $trail[8]=="")
					{	
						$from_time =$complaints[10]." ". $complaints[11]  ;
					}else
					{
						$from_time =$trail[3] ;
					}  
					
					if($trail[12]!="")
					{
						$to_time=$trail[12];
					}else
					{
						$to_time=date("Y-m-d H:i:s");
					}
					$temp_t1=explode(" ",$from_time);
					$temp_t2=explode(" ",$to_time); 
					if($temp_t1[0]==$temp_t2[0])
					{  
						$now = new DateTime($to_time);
						$then = new DateTime($from_time); 
						$diff = $now->diff($then);
						$h= $diff->format('%h');
						if($h=="0"){
							$t= $diff->format('%i mins');
						}else
						{
							$t= $diff->format('%h hrs %i mins');
						}
						
						if($h>=1)
						{
							$color_code="#FF0000";
						}else
						{ 
							$color_code="#FFCC00";
						} 
					}else
					{
						$color_code="red"; 					
					}
				}
			}else
			{
				$color_code=$color;
			} 
			
		?>
		<style>
			 tr.bold{
			 	font-weight:bold;  
			 }
		
		</style>
          <tr  data-expanded="true"  class="<?php echo $alert;  if($complaints[14]=='1'){ echo " bold"; } ?> "    >
		  <td style="border-left: solid thick <?php echo $color_code; ?> " ><?php echo ($x+$start); ?></td>
		    <td> <?php echo $complaints_name; ?> </td>
			<td  > <?php echo $complaints[7]; ?> </td> 
			<td class="mobile_h_col"><?php echo $support_channel; ?></td> 
			<td  class="mobile_h_col"><?php echo $staffnames;   ?></td> 
			<td  class="mobile_h_col"><?php echo $complaints[10];   ?></td> 
			<td  class="mobile_h_col"><?php echo $complaints[11]; ?></td> 
			<td  class="mobile_h_col"><?php echo $timed; ?></td> 
          </tr>
		  <?php
		}
		  ?>
          
        </tbody>
      </table> 
	  <table class="table_footer" style="width:100%;">
	  	<tr>
			<td align="left" style="width:20%; min-width:20px;"><?php echo "Dispalying ".((int)$start+1)." to ".((int)$start +sizeof($getcomplaints))." of $counts complaints " ;?></td>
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