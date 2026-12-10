<?php
	$id = row_id(@$_REQUEST['cid']);
	$rs_complaints = fetchValue_array("select * from  complaints_processing where id='$id' ");
	$complaints=@$rs_complaints[0]; 
	$ticket_number=$complaints[1]; 
	$rs_ = fetchValue_query("update  complaints_processing set status='6' where id='$id' ","");
	if( @fetchValue_query("select count(1) from  complaints_action where ticket_no='$ticket_number' and (status='0' || status='')" ,"0")=="0" ){ 
		$support_channel=sql_escape(fetchValue_query("select section from users_sections where id='$complaints[16]'",0));
		$previous_actionid=fetchValue_query("select max(id)  from  complaints_action where ticket_no='$ticket_number' and status='99'" ,"0");
		$issued_by="System";
		$issued_to=@$_SESSION["myid"];
		$action_expected="Communicate to client and close the ticket"; 
		$action_type="main"; 
		$rs_ = addAction($ticket_number,$support_channel,$issued_by,$issued_to,$previous_actionid,$action_expected,$action_type);
		proc_log("",$ticket_number,"System auto allocated complaint to ". @$_SESSION["names"] ." in $support_channel","Auto allocated"); 
	}
	$userid=fetchValue_query("select issued_to from  complaints_action where ticket_no='$ticket_number' and status='0'" ,"0");
	 
?>	
 <div class="obj_details">
 	<div style="overflow:visible; height:40px;">
		<div style=" float:left; width:60%" ><h1 style="font-size:36px;"> <?php echo $complaints[1].": ".$complaints[7]; ?></h1></div>  
		<div style=" float:right; width:100px; text-align:right;"  ><a href="home.php?act=resolved-complaints"><i class="fa fa-left-arrow awesome-box" aria-hidden="true" ></i>Back</a></div>
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Details
	</div>
	<div  class="obj_container">
		<div class="obj_container_row">
			<div class="obj-col-1"  >Ticket Number :</div>
			<div class="obj-col-2">
				<?php echo $complaints[1] ; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Report Channel :</div>
			<div class="obj-col-2">
				<?php 
				if(@$complaints[15]!=""){
					echo $complaints[15]  ;
				}else {
					echo "Unknown" ;
				} 
				?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Dated :</div>
			<div class="obj-col-2">
				<?php echo $complaints[10] ; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Time :</div>
			<div class="obj-col-2">
				<?php echo $complaints[11] ; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Waiting time :</div>
			<div class="obj-col-2">
				<?php 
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
					}else
					{
						$color="green";
					}
					echo "<font color=$color> $t </font>";
				}else
				{
					$color="red";
					echo "<font color=$color>".days_to_expiry($complaints[10],$today)." days</font>";
				}
				
				 ?>
			</div>
		</div> 
		 
		 
		
		<div class="obj_container_row">
			<div class="obj-col-1"   >Report type :</div>
			<div class="obj-col-2">
				<?php echo $complaints[3]; ?>
			</div>
		</div>
		 
		
		<div class="obj_container_row">
			<div class="obj-col-1"   >Complaint :</div>
			<div class="obj-col-2">
				<?php  
				echo $complaints[7]; 
				 ?>
			</div>
		</div>   
		<div class="obj_container_row">
			<div class="obj-col-1"   >Complaint details :</div>
			<div class="obj-col-2">
				<?php  
				echo $complaints[8]; 
				 ?>
			</div>
		</div> 
		
		<div class="obj_container_row">
			<div class="obj-col-1"   >Photos :</div>
			<div class="obj-col-2">
				<?php  
				 if($complaints[9]!="")
				 {
				 	$images=json_decode($complaints[9],true);
					$x=1;
					foreach($images as $image){
						echo "<a href=\"settings/$image\" target=\"_blank\">Photo $x</a> <br />";
						$x+=1;
					}
				 }else
				 {
				 	echo "None";
				 }
				 
				 ?>
			</div>
		</div>  
		
		
		<?php 
			$status="<font color=$color>".complaint_status_label($complaints[14])."</font>";
		?>
		<div class="obj_container_row">
			<div class="obj-col-1"   >Status :</div>
			<div class="obj-col-2">
				<?php echo $status;  ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"   >Action taken:</div>
			<div class="obj-col-2" style="width:80%; padding:10px;">
			<table style="width:100%;"  class="table"  >
				<thead class="thead">
					<tr  >
						<th>Action date</th>
						<th>Action by</th>
						<th>Time taken</th>
						<th>Expected action</th>
						<th>Action Taken</th>
						<th>Resulting status</th>
					 </tr>
				 </thead>
				  <tbody>
			<?php
			$rs_trail=fetchValue_array("select * from complaints_action where ticket_no='$complaints[1]' order by id asc");
			foreach($rs_trail as $trail)
			{
				/* Show the row if there is anything on it. This used to test only
				   action_required - the action that was *expected* - so an action
				   that was actually taken went missing from the trail whenever
				   nothing had been asked for. Rows with neither stay hidden. */
				if($trail[10]!="" || $trail[11]!="")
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
							$color="red";
						}else
						{
							$color="green";
						}
						$time_taken= "<font color=$color> $t </font>";
					}else
					{
						$color="red";
						$time_taken= "<font color=$color>".days_to_expiry($complaints[10],$today)." days</font>";
					}
					
					if($trail[16]==""){ $trail[16]=$trail[15]; }
					$new_status="<font color=$color>".complaint_status_label($trail[16])."</font>";
					$staffid= $trail[6];
					if($staffid!=""){
						$staffnames=@fetchValue_query("select names from users where id='$staffid'",0); 
					}else{
						$staffnames=""; 
					} 
					if($trail[12]==""){ $trail[12]="--Pending--"; }
					if( $trail[11]==""){  $trail[11]="--None--"; $new_status="unchanged";}
					
					
					?> 
					<tr>
						<td><?php echo $trail[12]; ?></td>
						<td><?php echo $staffnames."<br /><b>[".$trail[2]."]</b>"; ?></td>
						<td><?php echo $time_taken; ?></td>
						<td><?php echo $trail[10]; ?></td>
						<td><?php echo $trail[11]; ?></td>
						<td><?php echo $new_status; ?></td>
					 </tr>
					<?php
				}
			 } ?>
			 	</tbody>
			 </table>
			</div>
		</div> 
		 
	</div> 
	
	<div  class="control_container"  >   
	<?php if($userid==@$_SESSION["myid"]){?>
			<div style="width:100%; margin-bottom:10px;">
				<button class="btn btn-primary" name="cmdforward_consumer" type="button"    style="width:100%;" onclick="document.location='home.php?act=resolved-complaints-details&cid=<?php echo $complaints[0]; ?>&do=f'" > <i class="fa fa-share"></i> Forward for action </button>  
			</div> 
			<div style="width:100%; margin-bottom:10px;">
				<button class="btn btn-primary" name="btnClose" type="button"    style="width:100%;" onclick="document.location='home.php?act=resolved-complaints-details&cid=<?php echo $complaints[0]; ?>&do=c'" > <i class="fa fa-share"></i> Close complaint ticket </button>  
			</div> 
			<div style="width:100%; margin-bottom:10px;">
				<button <?php if($complaints[2]==""){echo "disabled=\"disabled\""; } ?>  class="btn btn-primary" name="cmdchat" type="button"    style="width:100%;" onclick="document.location='home.php?act=resolved-complaints-details&cid=<?php echo $complaints[0]; ?>&do=cht'" > <i class="fa fa-comments"></i> Chat</button>  
			</div> 
	<?php }else{?>
		<div style="width:100%; margin-bottom:10px; margin-top:20px;">
			<button class="btn btn-primary" name="cmdpull" type="button"    style="width:100%; " onclick="document.location='home.php?act=resolved-complaints-details&cid=<?php echo $complaints[0]; ?>&do=pfp'" > <i class="fa fa-trash"></i> Pull from peer</button>   
		</div> 
	<?php }?>
		 
	</div> 
	
		
		
		 
 </div>
