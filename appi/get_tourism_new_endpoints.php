<?php
// New endpoints for booking workflow
// Add these endpoints to get_tourism.php before the closing brace

/* ============================================
   1. LOAD_MY_BOOKINGS - Get client's bookings by status
   ============================================ */
else if(@$authdata['do']=="load_my_bookings"){
	$filter_status = @$authdata['filter_status']; // pending|active|past|all
	$limit = @$authdata['limit'] ? (int)@$authdata['limit'] : 50;
	$offset = @$authdata['offset'] ? (int)@$authdata['offset'] : 0;
	
	$where = "WHERE pb.clientid='$clientid'";
	
	if($filter_status == "pending"){
		$where .= " AND pb.status IN (0,1,2,'0','1','2','pending','confirmed')";
	} else if($filter_status == "active"){
		$where .= " AND pb.status IN (3,'3','active')";
	} else if($filter_status == "past"){
		$where .= " AND pb.status IN (98,99,'98','99','completed','cancelled')";
	}
	
	$rs_reservations = fetchValue_array(
		"SELECT pb.id, pb.packageid, pb.package, pb.start_date, pb.end_date, pb.tourist_manifest,
		        pb.status AS booking_status, COALESCE(pr.payment_deposit_confirmed, 0) AS payment_deposit_confirmed, pb.dated 
		 FROM package_booking pb
		 LEFT JOIN package_reservation pr ON pr.id=pb.id
		 $where 
		 ORDER BY pb.dated DESC 
		 LIMIT $limit OFFSET $offset"
	);
	
	$res = array();
	$x = 0;
	if(sizeof($rs_reservations) > 0){
		foreach($rs_reservations as $reservation){
			$res[$x][0] = $reservation[0]; // id
			$res[$x][1] = $reservation[2]; // package name
			$res[$x][2] = $reservation[3]; // start_date
			$res[$x][3] = $reservation[4]; // end_date
			$res[$x][4] = $reservation[6]; // booking_status
			$res[$x][5] = $reservation[7]; // payment_deposit_confirmed
			
			$temp = @json_decode($reservation[5], true);
			$res[$x][6] = "" . sizeof($temp); // tourist count
			
			$rs_img = fetchValue_array(
				"select path from gallery where entityid='$reservation[1]' and entity_type='package' order by profile_photo desc"
			);
			$images = array();
			foreach($rs_img as $img){
				if(is_file(__DIR__ . "/" . $img[0])){
					$images[sizeof($images)] = $img[0];
				}
			}
			$res[$x][7] = $images; // package images
			$x++;
		}
	}
	
	$data["res"] = "$act";
	$data["status"] = "Ok";
	$data["statusCode"] = "1";
	$data["data"] = $res;
	$data["statusMessage"] = "Success";
	echo json_encode($data);
}

/* ============================================
   2. GET_BOOKING_DETAILS - Full booking with itinerary + tickets + progress
   ============================================ */
else if(@$authdata['do']=="get_booking_details"){
	$reservationid = @$authdata['reservationid'];
	
	// Get booking details
	$rs_booking = fetchValue_array(
		"SELECT pb.id, pb.packageid, pb.package, pb.start_date, pb.end_date, pb.status AS booking_status,
		        COALESCE(pr.payment_deposit_confirmed, 0) AS payment_deposit_confirmed, 
		        pb.tourist_manifest, pb.additional_info, pb.amount_due, pb.confirmation_status 
		 FROM package_booking pb
		 LEFT JOIN package_reservation pr ON pr.id=pb.id
		 WHERE pb.id='$reservationid' AND pb.clientid='$clientid'"
	);
	
	if(sizeof($rs_booking) == 0){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "101";
		$data["statusMessage"] = "Booking not found";
		$data["data"] = "";
		echo json_encode($data);
		return;
	}
	
	$booking = $rs_booking[0];
	
	// Get itinerary items with progress
	$rs_itinerary = fetchValue_array(
		"SELECT prd.id, prd.day, prd.day_description, prd.destination_type, prd.destination, 
		        prd.destination_activities, prd.travel_starttime, prd.travel_endtime, 
		        prd.destination_starttime, prd.destination_endtime, prd.destination_index,
		        COALESCE(pbip.status, 'pending') as progress_status,
		        pbip.started_at, pbip.completed_at, pbip.notes
		 FROM package_reservation_destination prd
		 LEFT JOIN package_booking_itinerary_progress pbip ON pbip.reservationid='$reservationid' 
		                                                       AND pbip.destination_index=prd.destination_index
		 WHERE prd.reservationid='$reservationid'
		 ORDER BY CAST(prd.day as UNSIGNED) ASC, prd.destination_index ASC"
	);
	
	$itinerary = array();
	$y = 0;
	foreach($rs_itinerary as $item){
		$itinerary[$y][0] = $item[0]; // id
		$itinerary[$y][1] = $item[1]; // day
		$itinerary[$y][2] = $item[2]; // day_description
		$itinerary[$y][3] = $item[3]; // destination_type
		$itinerary[$y][4] = $item[4]; // destination
		$itinerary[$y][5] = $item[5]; // activities
		$itinerary[$y][6] = $item[6]; // travel_starttime
		$itinerary[$y][7] = $item[7]; // travel_endtime
		$itinerary[$y][8] = $item[8]; // destination_starttime
		$itinerary[$y][9] = $item[9]; // destination_endtime
		$itinerary[$y][10] = $item[11]; // progress_status
		$itinerary[$y][11] = $item[12]; // started_at
		$itinerary[$y][12] = $item[13]; // completed_at
		$itinerary[$y][13] = $item[14]; // notes
		$y++;
	}
	
	// Get uploaded tickets
	$rs_tickets = fetchValue_array(
		"SELECT id, file_path, original_filename, ticket_type, uploaded_at 
		 FROM package_booking_tickets 
		 WHERE reservationid='$reservationid'"
	);
	
	$tickets = array();
	$z = 0;
	foreach($rs_tickets as $ticket){
		$tickets[$z][0] = $ticket[0]; // id
		$tickets[$z][1] = $ticket[1]; // file_path
		$tickets[$z][2] = $ticket[2]; // original_filename
		$tickets[$z][3] = $ticket[3]; // ticket_type
		$tickets[$z][4] = $ticket[4]; // uploaded_at
		$z++;
	}
	
	$res = array();
	$res[0] = $booking[0]; // booking id
	$res[1] = $booking[1]; // packageid
	$res[2] = $booking[2]; // package name
	$res[3] = $booking[3]; // start_date
	$res[4] = $booking[4]; // end_date
	$res[5] = $booking[5]; // booking_status
	$res[6] = $booking[6]; // payment_deposit_confirmed
	$res[7] = @json_decode($booking[7], true); // tourist_manifest
	$res[8] = $itinerary; // itinerary with progress
	$res[9] = $tickets; // uploaded tickets
	$res[10] = $booking[9]; // amount_due
	
	$data["res"] = "$act";
	$data["status"] = "Ok";
	$data["statusCode"] = "1";
	$data["data"] = $res;
	$data["statusMessage"] = "Success";
	echo json_encode($data);
}

/* ============================================
   3. UPDATE_ITINERARY_PROGRESS - Guide marks destination as done
   ============================================ */
else if(@$authdata['do']=="update_itinerary_progress"){
	$reservationid = @$authdata['reservationid'];
	$destination_index = (int)@$authdata['destination_index'];
	$progress_status = @$authdata['status']; // in_progress|done
	$notes = string_sanitize(@$authdata['notes']);
	
	// Verify reservation exists
	$verify_res = fetchValue_query(
		"SELECT id FROM package_reservation WHERE id='$reservationid' AND clientid='$clientid'", 0
	);
	
	if($verify_res == ""){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "101";
		$data["statusMessage"] = "Booking not found";
		echo json_encode($data);
		return;
	}
	
	// Update or insert progress
	if($progress_status == "in_progress"){
		$query = "UPDATE package_booking_itinerary_progress 
		         SET status='in_progress', started_at=NOW(), notes='$notes'
		         WHERE reservationid='$reservationid' AND destination_index='$destination_index'";
		fetchValue_query($query, "");
		
		// If no rows affected, insert new record
		$check = fetchValue_query(
			"SELECT id FROM package_booking_itinerary_progress 
			 WHERE reservationid='$reservationid' AND destination_index='$destination_index'", 0
		);
		
		if($check == ""){
			fetchValue_query(
				"INSERT INTO package_booking_itinerary_progress 
				 (reservationid, destination_index, status, started_at, notes) 
				 VALUES ('$reservationid', '$destination_index', 'in_progress', NOW(), '$notes')", ""
			);
		}
	} else if($progress_status == "done"){
		$query = "UPDATE package_booking_itinerary_progress 
		         SET status='done', completed_at=NOW(), notes='$notes'
		         WHERE reservationid='$reservationid' AND destination_index='$destination_index'";
		fetchValue_query($query, "");
		
		// If no rows affected, insert new record
		$check = fetchValue_query(
			"SELECT id FROM package_booking_itinerary_progress 
			 WHERE reservationid='$reservationid' AND destination_index='$destination_index'", 0
		);
		
		if($check == ""){
			fetchValue_query(
				"INSERT INTO package_booking_itinerary_progress 
				 (reservationid, destination_index, status, completed_at, notes) 
				 VALUES ('$reservationid', '$destination_index', 'done', NOW(), '$notes')", ""
			);
		}
	}
	
	$data["res"] = "$act";
	$data["status"] = "Ok";
	$data["statusCode"] = "1";
	$data["data"] = "";
	$data["statusMessage"] = "Progress updated successfully";
	echo json_encode($data);
}

/* ============================================
   4. UPLOAD_AIR_TICKET - Admin uploads ticket file
   ============================================ */
else if(@$authdata['do']=="upload_air_ticket"){
	$reservationid = @$authdata['reservationid'];
	$ticket_type = @$authdata['ticket_type'] ? @$authdata['ticket_type'] : 'air';
	
	// Verify reservation exists
	$verify_res = fetchValue_query(
		"SELECT id FROM package_reservation WHERE id='$reservationid'", 0
	);
	
	if($verify_res == ""){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "101";
		$data["statusMessage"] = "Booking not found";
		echo json_encode($data);
		return;
	}
	
	// Check if file was uploaded
	if(!isset($_FILES['ticket_file'])){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "100";
		$data["statusMessage"] = "No file uploaded";
		echo json_encode($data);
		return;
	}
	
	$file = $_FILES['ticket_file'];
	$allowed_types = ['pdf', 'jpg', 'jpeg', 'png'];
	$file_ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
	
	if(!in_array($file_ext, $allowed_types)){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "100";
		$data["statusMessage"] = "Invalid file type. Allowed: PDF, JPG, PNG";
		echo json_encode($data);
		return;
	}
	
	// Create directory if not exists
	$ticket_dir = __DIR__ . "/tickets/booking_" . $reservationid;
	if(!is_dir($ticket_dir)){
		mkdir($ticket_dir, 0755, true);
	}
	
	// Generate unique filename
	$timestamp = date('YmdHis');
	$file_name = "ticket_" . $reservationid . "_" . $timestamp . "." . $file_ext;
	$file_path = "tickets/booking_" . $reservationid . "/" . $file_name;
	$full_path = $ticket_dir . "/" . $file_name;
	
	// Move uploaded file
	if(move_uploaded_file($file['tmp_name'], $full_path)){
		// Insert into database
		$file_size = filesize($full_path);
		$original_filename = string_sanitize($file['name']);
		
		fetchValue_query(
			"INSERT INTO package_booking_tickets 
			 (reservationid, file_path, original_filename, ticket_type, file_size, uploaded_by) 
			 VALUES ('$reservationid', '$file_path', '$original_filename', '$ticket_type', '$file_size', '$clientid')", ""
		);
		
		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = array("file_path" => $file_path, "file_name" => $file_name);
		$data["statusMessage"] = "Ticket uploaded successfully";
	} else {
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "100";
		$data["statusMessage"] = "Failed to upload file";
	}
	
	echo json_encode($data);
}

/* ============================================
   5. GET_ITINERARY_PROGRESS - Real-time progress updates
   ============================================ */
else if(@$authdata['do']=="get_itinerary_progress"){
	$reservationid = @$authdata['reservationid'];
	
	// Verify reservation exists and belongs to client
	$verify_res = fetchValue_query(
		"SELECT id FROM package_reservation WHERE id='$reservationid' AND clientid='$clientid'", 0
	);
	
	if($verify_res == ""){
		$data["res"] = "$act";
		$data["status"] = "Error";
		$data["statusCode"] = "101";
		$data["statusMessage"] = "Booking not found";
		echo json_encode($data);
		return;
	}
	
	// Get progress for all itinerary items
	$rs_progress = fetchValue_array(
		"SELECT destination_index, status, started_at, completed_at, notes 
		 FROM package_booking_itinerary_progress 
		 WHERE reservationid='$reservationid'
		 ORDER BY destination_index ASC"
	);
	
	$progress = array();
	$x = 0;
	foreach($rs_progress as $item){
		$progress[$x][0] = $item[0]; // destination_index
		$progress[$x][1] = $item[1]; // status
		$progress[$x][2] = $item[2]; // started_at
		$progress[$x][3] = $item[3]; // completed_at
		$progress[$x][4] = $item[4]; // notes
		$x++;
	}
	
	$data["res"] = "$act";
	$data["status"] = "Ok";
	$data["statusCode"] = "1";
	$data["data"] = $progress;
	$data["statusMessage"] = "Success";
	echo json_encode($data);
}

?>
