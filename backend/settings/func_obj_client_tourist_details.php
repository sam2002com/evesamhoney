<?php
	/* The tourist details page. func_client_tourist_details.php has always
	   included this file, but it did not exist - so staff clicking a traveller
	   in View Tourists got the page heading and nothing under it, and every
	   action that page offers (reset password, disconnect, disable, agency)
	   had no button to reach it from.

	   Built from func_obj_client_host_details.php so it reads and behaves like
	   the other client pages. `client` is read positionally: [0] id, [1] names,
	   [2] deviceid, [3] mobile, [4] date_created, [5] email, [7] client_type,
	   [9] status - no column may be added to that table mid-way. */

	$id = @$_REQUEST['cid'];
	$rs_client = fetchValue_array("select * from client where id='$id' ");
	$client=@$rs_client[0];

	/* Reached without a cid, or with one that no longer exists - say so rather
	   than rendering a page of blanks against a null row. */
	if(sizeof($rs_client)==0){
		echo "<div class=\"obj_details\"><p>That traveller could not be found. "
		    ."<a href=\"home.php?act=view-tourist\">Back to tourists</a></p></div>";
		return;
	}

	/* Under PHP 8 a query against a table that is not there is a fatal, not an
	   empty result - and `client_tourist_settings` is absent on this install
	   while the two migration 015 tables are absent until it has been run. So
	   every one of them is checked for first rather than guarded with @. */
	function tourist_table_exists($name){
		return (int)fetchValue_query("select count(1) from information_schema.tables
			where table_schema=database() and table_name='".string_sanitize($name)."'",0) > 0;
	}

	$agency_status=""; $agentid="";
	if(tourist_table_exists("client_tourist_settings")){
		$agency_status = (string)fetchValue_query("select agency_status from client_tourist_settings where clientid='$id'",0);
		$agentid       = (string)fetchValue_query("select agentid from client_tourist_settings where clientid='$id'",0);
	}

	$rs_docs=array();
	if(tourist_table_exists("client_document")){
		$rs_docs = fetchValue_array("select doc_type,doc_number,issuing_country,expires_on,file_path,uploaded_at
			from `client_document` where clientid='$id' and status='1' order by id desc");
	}

	$rs_kin=array();
	if(tourist_table_exists("client_next_of_kin")){
		$rs_kin = fetchValue_array("select names,relationship,mobile,email
			from `client_next_of_kin` where clientid='$id' limit 1");
	}

	$doc_labels = array(
		"passport"    => "Passport",
		"national_id" => "National ID",
		"visa"        => "Visa",
		"other"       => "Other",
	);
?>
 <div class="obj_details">
 	<div style="overflow:visible; height:40px;">
		<div style=" float:left; width:60%" ><h1 style="font-size:36px;"> <?php echo $client[1] ; ?></h1></div>
		<div style=" float:right; width:100px; text-align:right;"  ><a href="home.php?act=view-tourist"><i class="fa fa-left-arrow awesome-box" aria-hidden="true" ></i>Back</a></div>
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Details
	</div>
	<?php if(@$_REQUEST["reset_password_shown"]!=""){ ?>
	<div style="border:1px solid #00AA00; border-left:4px solid #00AA00; background:#f2fbf2; padding:12px 15px; margin-bottom:15px;">
		<b style="color:#00AA00;">Password reset.</b>
		Temporary password: <b style="font-size:16px; letter-spacing:1px;"><?php echo htmlspecialchars(@$_REQUEST["reset_password_shown"]); ?></b>
		<div style="font-size:11.5px; color:#666; margin-top:5px;">Shown once. Also sent to the client by SMS and email. They should change it after signing in.</div>
	</div>
	<?php } ?>
	<div  class="obj_container">
		<div class="obj_container_row">
			<div class="obj-col-1"  >Mobile :</div>
			<div class="obj-col-2">
				<?php  echo $client[3]; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"   >Email :</div>
			<div class="obj-col-2">
				<?php echo $client[5]; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Date Created :</div>
			<div class="obj-col-2">
				<?php echo $client[4] ; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Status :</div>
			<div class="obj-col-2">
				<?php echo $client[9]=="1"?"Enabled":"Disabled" ; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >App connected :</div>
			<div class="obj-col-2">
				<?php echo $client[2]!=""?"Yes":"No" ;
				if($client[2]!=""){
				?>
				| <a href="home.php?act=client-tourist-details&cid=<?php echo $client[0];?>&do=cd" style="color:#FF0000" > Disconnect </a>
				<?php
				}
				?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Agent :</div>
			<div class="obj-col-2">
				<?php echo $agency_status=="1" ? "Yes | $agentid" : "No" ; ?>
			</div>
		</div>

		<div class="obj_container_row">
			<div class="obj-col-1"   >ID documents:</div>
			<div class="obj-col-2" style="width:80%; padding:10px;">
			<?php if(sizeof($rs_docs)==0){ ?>
				<span style="color:#888;">None uploaded.</span>
			<?php }else{ ?>
			<table style="width:100%;"  class="table"  >
				<thead class="thead">
					<tr>
						<th>Type</th>
						<th>Number</th>
						<th>Issued by</th>
						<th>Expires</th>
						<th>Document</th>
					 </tr>
				 </thead>
				  <tbody>
			<?php foreach($rs_docs as $doc){
				/* Ninety days is the window most parks and airlines care about -
				   flagged here so staff catch it while the booking can still be
				   changed, rather than at a gate. */
				$expiring = trim((string)$doc[3])!=="" && strtotime((string)$doc[3])!==false
				            && strtotime((string)$doc[3]) < strtotime("+90 day");
				?>
				<tr>
					<td><?php echo htmlspecialchars(@$doc_labels[$doc[0]] ? $doc_labels[$doc[0]] : $doc[0]); ?></td>
					<td><?php echo htmlspecialchars((string)$doc[1]); ?></td>
					<td><?php echo htmlspecialchars((string)$doc[2]); ?></td>
					<td>
						<?php echo htmlspecialchars((string)$doc[3]); ?>
						<?php if($expiring){ ?><b style="color:#FF0000;"> expiring soon</b><?php } ?>
					</td>
					<td><a href="<?php echo htmlspecialchars(preg_replace('/^\.\.\//','',(string)$doc[4])); ?>" target="_blank" rel="noopener">Open</a></td>
				 </tr>
			<?php } ?>
			 	</tbody>
			 </table>
			<?php } ?>
			</div>
		</div>

		<div class="obj_container_row">
			<div class="obj-col-1"  >Emergency contact :</div>
			<div class="obj-col-2">
				<?php
				if(sizeof($rs_kin)==0 || trim((string)$rs_kin[0][0])==""){
					echo "<span style=\"color:#888;\">Not set.</span>";
				}else{
					echo htmlspecialchars((string)$rs_kin[0][0]);
					if(trim((string)$rs_kin[0][1])!=""){ echo " (".htmlspecialchars((string)$rs_kin[0][1]).")"; }
					echo " &middot; ".htmlspecialchars((string)$rs_kin[0][2]);
					if(trim((string)$rs_kin[0][3])!=""){ echo " &middot; ".htmlspecialchars((string)$rs_kin[0][3]); }
				}
				?>
			</div>
		</div>

		<div class="obj_container_row">
			<div class="obj-col-1"   >Bookings:</div>
			<div class="obj-col-2" style="width:80%; padding:10px;">
			<table style="width:100%;"  class="table"  >
				<thead class="thead">
					<tr>
						<th>Index</th>
						<th>Booking</th>
						<th>Travel dates</th>
						<th>Status</th>
						<th>Payment</th>
						<th>Action</th>
					 </tr>
				 </thead>
				  <tbody>
			<?php
			/* Named columns rather than `select *`: this table is read positionally
			   elsewhere and [3]/[4] are residence and currency, not the dates. */
			$rs_booking=array(); /* no bookings in the honey system */
			$x=0;
			foreach($rs_booking as $booking)
			{
				/* What has actually reached us, not what is owed - amount_due is
				   the bill, so it says nothing about whether anybody has paid. */
				$paid=(float)fetchValue_query("select coalesce(sum(amount_paid),0) from `package_booking_invoice`
					where reservationid='$booking[0]'",0);
				$due=(float)$booking[7];
				$payment_status = $paid<=0 ? "Unpaid" : ($paid+0.01 < $due ? "Part paid" : "Paid");
				$trip_status=((string)$booking[4]=="99" || strtolower((string)$booking[5])=="completed") ? "Completed" : "Open";
				?>
				<tr>
					<td><?php echo ($x+1); ?></td>
					<td><a href="home.php?act=new-booking-details&rid=<?php echo $booking[0]; ?>"><?php echo $booking[1]; ?></a></td>
					<td><?php echo $booking[2]; ?> - <?php echo $booking[3]; ?></td>
					<td><?php echo $trip_status; ?></td>
					<td><?php echo $payment_status; ?></td>
					<td><a href="home.php?act=new-booking-details&rid=<?php echo $booking[0]; ?>">View booking details</a></td>
				 </tr>
				<?php
				$x+=1;
			 } ?>
			 	</tbody>
			 </table>
			</div>
		</div>
	</div>

	<div  class="control_container"  >
			<div style="width:100%; margin-bottom:10px;">
				<button class="btn btn-primary" name="cmdResetPassword" type="button" style="width:100%; background-color:#000099;" onclick="if(confirm('Reset this account\'s password? A new temporary password will be generated and sent to them.')==true){document.location='home.php?act=client-tourist-details&cid=<?php echo $client[0]; ?>&do=rp';}"> <i class="fa fa-key"></i> Reset password</button>
			</div>
			<div style="width:100%; margin-bottom:10px;">
			<?php if($agency_status=="1"){ ?>
				<button class="btn btn-primary" name="cmdRevokeAgency" type="button" style="width:100%; background-color:#996600;" onclick="if(confirm('Revoke this traveller\'s agency?')==true){document.location='home.php?act=client-tourist-details&cid=<?php echo $client[0]; ?>&do=rmag';}">Revoke agency</button>
			<?php }else{ ?>
				<button class="btn btn-primary" name="cmdMakeAgency" type="button" style="width:100%; background-color:#006633;" onclick="if(confirm('Upgrade this traveller to an agent?')==true){document.location='home.php?act=client-tourist-details&cid=<?php echo $client[0]; ?>&do=mkag';}">Make agent</button>
			<?php } ?>
			</div>
			<div style="width:100%; margin-bottom:10px; margin-top:20px;">
			<?php if($client[9]=="1"){ ?>
				<button class="btn btn-primary" name="cmddisregard" type="button" style="width:100%; background-color:#FF0000" onclick="if(confirm('Disable this traveller?')==true){document.location='home.php?act=client-tourist-details&cid=<?php echo $client[0]; ?>&do=d';}">Disable</button>
			<?php }else{ ?>
				<button class="btn btn-primary" name="cmdenable" type="button" style="width:100%; background-color:#006633;" onclick="document.location='home.php?act=client-tourist-details&cid=<?php echo $client[0]; ?>&do=e';">Enable</button>
			<?php } ?>
			</div>
	</div>

  </div>

