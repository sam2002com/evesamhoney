<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">CLOSED COMPLAINTS</h2>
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
</form>
	<br />  
	<br />  
	<p>&nbsp;</p>
	<h4><span><?php 
	  
	/* County is no longer captured on a complaint. */
	$filt_c="";
	if(@$_SESSION["sectionid"]!="")
	{
		$sectionid_str=" and sectionid='".@$_SESSION["sectionid"]."'";
	}else
	{
		$sectionid_str="";
	}
	if($search_str!="")
	{ 
		$where=" status=99 $sectionid_str";
		$title_str="Search results "; 
	}else
	{
		$where=" status=99 $sectionid_str"; 
		$title_str="Complaints ";
	}
	$counts= (int)@fetchValue_query("select count(1)  from   complaints_closed where $where $filt_c ","0"); 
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
			<th >Complaint</th> 
			<th class="mobile_h_col">Closed by</th> 
			<th class="mobile_h_col">Date Closed</th> 
			<th class="mobile_h_col">Rating</th> 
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
		
		
		$getcomplaints = @fetchValue_array("select * from  complaints_closed where $where $filt_c order by indexed asc, timed asc limit $start,$max "); 
		 
		  
		$x=0;
		foreach($getcomplaints as $complaints)
		{
			$x+=1; 
			$complaints_name="<a href=\"home.php?act=closed-complaints-details&cid=$complaints[0]\">$complaints[1]</a>";
			
			$pin=$complaints[3];
			$disregard_action=array();
			$rs_closed= fetchValue_array("select *  from complaints_action where ticket_no='$complaints[1]' and action_taken like 'Ticket closed reason:%'  order by id desc " ); 
			$staffnames="";
			if(@sizeof($rs_closed)>0)
			{
				$closed_action=$rs_closed[0];
				$staffid=$closed_action[6];
				if($staffid!=""){
					$staffnames=@fetchValue_query("select names from users where id='$staffid'",0);
				} 
			}
			if($complaints[13]=="1"){
			$rating='<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			';
			}else if($complaints[13]=="2"){
			$rating='<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			';
			}else if($complaints[13]=="3"){
			$rating='<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			';
			}else if($complaints[13]=="4"){
			$rating='<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			';
			}else if($complaints[13]=="5"){
			$rating='<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			<i class="fa fa-star" style="color:#FFCC00" aria-hidden="true"></i>
			';
			}else{
			$rating='<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			<i class="fa fa-star-o" aria-hidden="true"></i>
			';
			}
			
			 
		?>
		<style>
			 tr.bold{
			 	font-weight:bold;  
			 }
		
		</style>
          <tr  data-expanded="true"  class="<?php    if($complaints[14]=='1'){ echo " bold"; } ?> "    >
		  <td><?php echo ($x+$start); ?></td>
		    <td> <?php echo $complaints_name; ?> </td>
			<td  > <?php echo $complaints[7]; ?> </td> 
			<td  class="mobile_h_col"><?php echo $staffnames;   ?></td>  
			<td  class="mobile_h_col"><?php echo @$closed_action[12]; ?></td>
			<td  class="mobile_h_col" ><?php echo @$rating; ?></td> 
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