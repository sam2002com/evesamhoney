<section class="wrapper">

<div class="gallery">
	<h2 class="w3ls_head">ALL COMPLAINTS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	$myid=@$_SESSION["myid"];

	/* Every stage in one list, for a director who needs the whole picture
	   rather than one queue at a time. The per-stage queues each hide the
	   others by status; this one hides nothing and lets the stage be a filter
	   instead. Read-only - acting on a complaint still happens in its own
	   stage page, which is where the allocation and forwarding logic lives. */
	if(@$_SESSION['roleid']!='director')
	{
		echo "<p>Only a director can view complaints across all stages.</p>";
	}
	else
	{
	?>
	<div style="display:block; padding:10px;">
	<?php
		$filt_s=string_sanitize(trim(@$_REQUEST["filt_s"]));
		$param_search="filt_s=$filt_s";
	?>
	<div class="form-group">
		<div class="form-group">
			<div  style="float:right">
				<img src="images/complaints_avatar.png" height="100px;" />
			</div>
		</div>
		<form method="get" action="home.php">
			<input type="hidden" name="act" value="all-complaints" />
			<div style="float:left; padding-right:10px;">
				<select class="form-control" name="filt_s" onchange="this.form.submit();">
					<option value="">-- All stages --</option>
					<?php
					/* Group names, not status labels: each of these covers more
					   than one status, so they cannot carry the per-complaint
					   wording the Status column shows. */
					$stages=array("new"=>"New","processing"=>"Processing",
					              "resolved"=>"Resolved","disregarded"=>"Disregarded","closed"=>"Closed");
					foreach($stages as $key=>$label)
					{
						?>
						<option value="<?php echo $key; ?>" <?php if($filt_s==$key){echo "selected=\"selected\"";} ?>><?php echo $label; ?></option>
						<?php
					}
					?>
				</select>
			</div>
			<div style="float:left; padding-right:10px;">
				<input class="form-control" type="text" name="search" placeholder="Ticket or complaint" value="<?php echo htmlspecialchars(@$_REQUEST["search"]); ?>" />
			</div>
			<div style="float:left;">
				<button class="btn btn-primary" type="submit" style="background-color:#000099;"><i class="fa fa-search"></i> Search</button>
			</div>
		</form>
	</div>
	<div style="clear:both;"></div>
	</div>
	<h4><span>
	<?php
	$search_str=string_sanitize(trim(@$_REQUEST["search"]));

	/* No status clause at all unless a stage was picked - that is the point
	   of this screen. */
	$stage_statuses=complaint_stage_statuses($filt_s);
	if(sizeof($stage_statuses)>0)
	{
		$in_str="";
		foreach($stage_statuses as $one){ $in_str.=($in_str==""?"":",")."'".string_sanitize($one)."'"; }
		$where=" status in ($in_str) ";
	}else
	{
		$where=" 1=1 ";
	}

	if($search_str!="")
	{
		$where.=" and (ticket_no like '%$search_str%' or complaint like '%$search_str%' or complaint_details like '%$search_str%') ";
		$title_str="Search results ";
	}else
	{
		$title_str="Complaints ";
	}

	$counts= (int)@fetchValue_query("select count(1) from complaints where $where","0");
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
			<th >Status</th>
			<th  class="mobile_h_col">Channel</th>
			<th  class="mobile_h_col">Booking</th>
			<th class="mobile_h_col">Allocated to</th>
			<th class="mobile_h_col">Date</th>
			<th class="mobile_h_col">Time</th>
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

		$getcomplaints = @fetchValue_array("select * from complaints where $where order by indexed desc, timed desc limit $start,$max ");

		$x=0;
		foreach($getcomplaints as $complaints)
		{
			$x+=1;
			/* Each stage keeps its own details page - link into the right one
			   so a director lands where the actions for that stage live. */
			$stage=complaint_stage($complaints[14]);
			$complaints_name="<a href=\"home.php?act=".$stage["act"]."&cid=$complaints[0]\">$complaints[1]</a>";

			$staffid= @fetchValue_query("select issued_to from complaints_action where ticket_no='$complaints[1]' and status='0'",0);
			if($staffid!=""){
				$staffnames=@fetchValue_query("select names from users where id='$staffid'",0);
			}else{
				$staffnames="";
			}

			/* Complaints raised from the app against a trip carry the booking;
			   the rest legitimately have none. */
			if(@$complaints[17]!="")
			{
				$booking="<a href=\"home.php?".encryptGET("act=booking-reservation-details&rid=".$complaints[17])."\">".$complaints[17]."</a>";
			}else
			{
				$booking="-";
			}
		?>
          <tr  data-expanded="true"     >
		  <td  style="border-left: solid thick <?php echo $stage["colour"]; ?> "><?php echo ($x+$start); ?></td>
		    <td> <?php echo $complaints_name; ?> </td>
			<td  > <?php echo $complaints[7]; ?> </td>
			<td><font color="<?php echo $stage["colour"]; ?>"><?php echo complaint_status_label($complaints[14]); ?></font></td>
			<td class="mobile_h_col"><?php echo $complaints[15]; ?></td>
			<td class="mobile_h_col"><?php echo $booking; ?></td>
			<td  class="mobile_h_col"><?php echo $staffnames;   ?></td>
			<td  class="mobile_h_col"><?php echo $complaints[10];   ?></td>
			<td  class="mobile_h_col"><?php echo $complaints[11]; ?></td>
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
