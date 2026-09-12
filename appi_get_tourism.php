<?php
session_start();
set_time_limit(60*60); // set title limit
header('Content-Type: text/json');

require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");

$rid = @$_POST['rid']; 
$act="get_tourism";


$authdata = json_decode($rid, TRUE);  
$imei = string_sanitize(@$authdata['imei']);
//echo "!empty($rid) && $imei ==" . @$_SESSION['imei'];  
 
if(!empty($rid) )
{  
	$clientid=fetchValue_query("select id from client where deviceid='$imei'",0);  
	$clientnames=fetchValue_query("select names from client where deviceid='$imei'",0);
	$clienttype=fetchValue_query("select client_type from client where deviceid='$imei'",0);  
	if($clienttype=="director"){
		$ownerid=$clientid;
	}else{
		$thebranchid=fetchValue_query("select branchid from client where deviceid='$imei'",0);
		$ownerid=fetchValue_query("SELECT clientid FROM `branch` where id='$thebranchid'",0);
	}

	function first_non_empty_attachment($value){
		if(is_array($value)){
			foreach($value as $item){
				$item=trim((string)$item);
				if($item!=""){
					return $item;
				}
			}
			return "";
		}
		return trim((string)$value);
	}

	function extract_ticket_name_from_path($file_path){
		$clean_path=parse_url((string)$file_path, PHP_URL_PATH);
		$name=basename((string)$clean_path);
		return $name!="" ? $name : basename((string)$file_path);
	}

	function booking_mode_ticket_meta($mode_details){
		$meta=array("file_path"=>"", "original_filename"=>"", "uploaded_at"=>"");
		if(!is_array($mode_details)){
			return $meta;
		}
		$candidate_keys=array("mode_attachment","ticket_file","ticket_path","file_path","attachment","air_ticket_file");
		foreach($candidate_keys as $key){
			if(isset($mode_details[$key])){
				$meta["file_path"]=first_non_empty_attachment($mode_details[$key]);
				if($meta["file_path"]!=""){
					break;
				}
			}
		}
		if($meta["file_path"]==""){
			$charges=@$mode_details["charges"];
			if(is_array($charges)){
				foreach($charges as $charge){
					if(!is_array($charge)){ continue; }
					if(isset($charge["travel_details"]) && is_array($charge["travel_details"])){
						$candidate=booking_mode_ticket_meta($charge["travel_details"]);
						if($candidate["file_path"]!=""){
							$meta=$candidate;
							break;
						}
					}
					foreach($candidate_keys as $key){
						if(isset($charge[$key])){
							$meta["file_path"]=first_non_empty_attachment($charge[$key]);
							if($meta["file_path"]!=""){
								break 2;
							}
						}
					}
				}
			}
		}
		if($meta["file_path"]!=""){
			$meta["original_filename"]=trim((string)@$mode_details["mode_attachment_name"]);
			if($meta["original_filename"]==""){
				$meta["original_filename"]=trim((string)@$mode_details["ticket_name"]);
			}
			if($meta["original_filename"]==""){
				$meta["original_filename"]=extract_ticket_name_from_path($meta["file_path"]);
			}
			$meta["uploaded_at"]=trim((string)@$mode_details["mode_attachment_uploaded_at"]);
			if($meta["uploaded_at"]==""){
				$meta["uploaded_at"]=trim((string)@$mode_details["ticket_uploaded_at"]);
			}
			if($meta["uploaded_at"]==""){
				$meta["uploaded_at"]=trim((string)@$mode_details["uploaded_at"]);
			}
		}
		return $meta;
	}

	function itinerary_flight_ticket_meta($transport_details){
		$meta=array("file_path"=>"", "original_filename"=>"", "uploaded_at"=>"");
		if(!is_array($transport_details)){
			return $meta;
		}
		foreach(array("travel","destination_transport") as $section){
			if(!isset($transport_details[$section]) || !is_array($transport_details[$section])){
				continue;
			}
			$mode=strtolower(trim((string)@$transport_details[$section]["mode"]));
			if(!in_array($mode, array("flight","plane","air"))){
				continue;
			}
			$section_meta=booking_mode_ticket_meta($transport_details[$section]);
			if($section_meta["file_path"]!=""){
				return $section_meta;
			}
		}
		return $meta;
	}

	function legacy_itinerary_ticket_meta($reservationid,$destination_index){
		$meta=array("file_path"=>"", "original_filename"=>"", "uploaded_at"=>"");
		$destination_index=(int)$destination_index;
		if($destination_index<=0){
			return $meta;
		}
		$ticket_type="air_itinerary_".$destination_index;
		$rs_ticket=fetchValue_array(
			"SELECT file_path, original_filename, uploaded_at
			 FROM package_booking_tickets
			 WHERE reservationid='$reservationid' AND ticket_type='$ticket_type'
			 ORDER BY uploaded_at DESC, id DESC
			 LIMIT 1"
		);
		if(sizeof($rs_ticket)>0){
			$ticket=$rs_ticket[0];
			$meta["file_path"]=(string)@$ticket[0];
			$meta["original_filename"]=(string)@$ticket[1];
			$meta["uploaded_at"]=(string)@$ticket[2];
		}
		return $meta;
	}

	function booking_card_images($reservationid,$packageid,$entity_type){
		$images=array();
		$entity_type=strtolower(trim((string)$entity_type));
		$packageid=trim((string)$packageid);
		if($entity_type=="custom"){
			$rs_first_stop=fetchValue_array(
				"select destination_type,destinationid from package_reservation_destination
				 where reservationid='$reservationid'
				 order by cast(day as unsigned) asc, cast(destination_index as unsigned) asc
				 limit 1"
			);
			if(sizeof($rs_first_stop)>0){
				$first_stop=$rs_first_stop[0];
				$stop_type=strtolower(trim((string)@$first_stop[0]));
				$stop_id=trim((string)@$first_stop[1]);
				if($stop_type!="" && $stop_id!=""){
					$images=entity_gallery_images($stop_id,$stop_type);
				}
			}
		}else if($entity_type!=""){
			$images=entity_gallery_images($packageid,$entity_type);
		}
		if(sizeof($images)==0){
			$rs_first_package=fetchValue_array("select id from package order by id asc limit 1");
			if(sizeof($rs_first_package)>0){
				$first_package_id=$rs_first_package[0][0];
				$rs_pkg_img=fetchValue_array("select path from gallery where entityid='$first_package_id' and entity_type='package' order by profile_photo desc");
				foreach($rs_pkg_img as $img){
					if(is_file(__DIR__ ."/".$img[0])){
						$images[sizeof($images)]=$img[0];
						break;
					}
				}
			}
		}
		return $images;
	}
	if(@$authdata['do']=="load_package"){  
		
		
		$rs_packages=fetchValue_array("SELECT id,package,details,days,rating FROM `package`" );			 
				  	 
		$res=array();  
		$x=0; 
		foreach($rs_packages as $package){
			 
			$res[$x][0] = $package[0];
			$res[$x][1] = $package[1];
			$res[$x][2] = $package[2]; 
			$res[$x][3] = $package[3];
			$res[$x][4] = $package[4];
			$rs_img=fetchValue_array("select path from gallery where entityid='$package[0]' and entity_type='package' order by profile_photo desc" );
			 
			$images=array();
			foreach($rs_img as $img){ 
			 
				if(is_file( __DIR__ ."/".$img[0])){
					$images[sizeof($images)]=$img[0];
				}  
			}
			
			$res[$x][5] = $images;  
			$res[$x][6] = fetchValue_query("select count(1) from package_destination where destination_type='Site'  and  packageid='$package[0]'",0);
			$charges=fetchValue_query("select charges_low from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$charges_high=fetchValue_query("select charges_high from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$date=strtotime( date("Y-m-d"));
			$y=date("Y");
			$res_temphigh=$charges_high!=""? json_decode($charges_high, true):[];
			if(sizeof($res_temphigh)>0){
				if(@$res_temphigh["season"]!=""){
					$tempdated=explode("-",$res_temphigh["season"]); 
					$contractDateBegin = strtotime( "$y-".trim(str_replace('/', '-',$tempdated[0]))) ;
					$contractDateEnd = strtotime(  "$y-".trim(str_replace('/', '-',$tempdated[1])) ) ;
						
					if (($date >= $contractDateBegin) && ($date <= $contractDateEnd)){
						$charges =$charges_high; 
					}else{
						 //ignore 
						 
					}
				}
			}
			$charges_mid=fetchValue_query("select charges_mid from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$res_tempmid=$charges_mid!=""? json_decode($charges_mid, true):[];
			if(sizeof($res_tempmid)>0){
				if(@$res_tempmid["season"]!=""){
					$tempdated=explode("-",$res_tempmid["season"]);  
					$contractDateBegin = strtotime( "$y-".trim(str_replace('/', '-',$tempdated[0]))) ;
					$contractDateEnd = strtotime(  "$y-".trim(str_replace('/', '-',$tempdated[1])) ) ;
					 
					if (($date >= $contractDateBegin) && ($date <= $contractDateEnd)){
						$charges =$charges_mid;
					}else{
						 //ignore  
						 
					}
				}
			}
			$res[$x][7]=$charges!=""? json_decode($charges, true):[];
			
			$x++;
		}     
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res; 
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}else  if(@$authdata['do']=="load_package_details"){  
		
		$packageid=@$authdata['packageid'];
		$rs_packages=fetchValue_array("SELECT id,package,details,days,rating FROM `package` where id='$packageid'" );			 
				  	 
		$res=array();  
		$x=0; 
		if(sizeof($rs_packages)>0)
		{
			 $package=$rs_packages[0];
			 
			$res [0] = $package[0];
			$res [1] = $package[1];
			$res [2] = $package[2]; 
			$res [3] = $package[3];
			$res [4] = $package[4];
			$rs_img=fetchValue_array("select path from gallery where entityid='$package[0]' and entity_type='package' order by profile_photo desc" );
			 
			$images=array();
			foreach($rs_img as $img){ 
			 
				if(is_file( __DIR__ ."/".$img[0])){
					$images[sizeof($images)]=$img[0];
				}  
			}
			
			$res [5] = $images;  
			$res [6] = fetchValue_query("select count(1) from package_destination where destination_type='Site' and  packageid='$packageid'",0);
			$res [7] = fetchValue_array("select * from package_destination where packageid='$packageid' order by cast(day as UNSIGNED) asc, cast(destination_index as UNSIGNED) asc",0);
			$i=0;
			foreach($res [7] as $dest){
				$res [7][$i][17] = strtoupper(date('h:i a', strtotime($res [7][$i][17])));
				$res [7][$i][18] = strtoupper(date('h:i a', strtotime($res [7][$i][18])));
				$res [7][$i][19] = strtoupper(date('h:i a', strtotime($res [7][$i][19])));
				$res [7][$i][20] = strtoupper(date('h:i a', strtotime($res [7][$i][20])));
				
				$site_details=array();
				if($dest[10]=="Site"){
					$rs_img=fetchValue_array("select path from gallery where entityid='$dest[13]' and entity_type='site' order by profile_photo desc" );
					$rs_site_details=fetchValue_array("select * from site where id='$dest[13]'" );
					if(sizeof($rs_site_details)>0){
						$site_details =$rs_site_details[0];
						$site_details[5]=$site_details[5]!=""?explode(",",$site_details[5]):[];
						$site_details[6]=$site_details[6]!=""?json_decode($site_details[6],true):[]; 
					}else{
						$site_details =[];
					}
				} else if($dest[10]=="Hotel"){
					$rs_img=fetchValue_array("select path from gallery where entityid='$dest[13]' and entity_type='hotel' order by profile_photo desc" );
					$rs_site_details=fetchValue_array("select * from hotel where id='$dest[13]'" );
					if(sizeof($rs_site_details)>0){
						$site_details=$rs_site_details[0];
						$site_details[5]=$site_details[5]!=""?explode(",",$site_details[5]):[];
						$site_details[6]=$site_details[6]!=""?json_decode($site_details[6],true):[];
					}else{
						$site_details=[];
					}
				}
				$images=array();
				foreach($rs_img as $img){ 
				 
					if(is_file( __DIR__ ."/".$img[0])){
						$images[sizeof($images)]=$img[0];
					}  
				}
				$res [7][$i][24]=$images;
				 
				$rs_dest=@json_decode($res [7][$i][21],true);
				$res [7][$i][21]=[];
				$j=0;
				foreach($rs_dest as $dest_act){
					if($dest[10]=="Site"){
						$rs_img=fetchValue_array("select path from  `gallery` where entityid='".$dest_act["id"]."' and entity_type='site_activity' order by profile_photo desc" );
						$rs_dest_det=fetchValue_array("select id,name,county,details from  `site_activity` where siteid='".$dest[13]."' " );
					} else if($dest[10]=="Hotel"){
						$rs_img=fetchValue_array("select path from gallery where entityid='".$dest_act["id"]."' and entity_type='hotel_activity' order by profile_photo desc" );
						$rs_dest_det=fetchValue_array("select id,name,county,details from  `hotel_activity` where hotelid='".$dest[13]."' " );
					}
					$images=array();
					foreach($rs_img as $img){ 
					 
						if(is_file( __DIR__ ."/".$img[0])){
							$images[sizeof($images)]=$img[0];
						}  
					}
					if(sizeof($rs_dest_det)>0){
						$dest_act_data=$rs_dest_det[0];
						$dest_act_data[4]=$images;
					}else{
						$dest_act_data=[];
					}
					$res [7][$i][21][$j]=$dest_act_data;
					
					$j+=1;
				}
				$res [7][$i][25] =$site_details;
				$i+=1;
			}
		 	
			$charges=fetchValue_query("select charges_low from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$charges_high=fetchValue_query("select charges_high from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$date=strtotime( date("d-m-Y"));
			$y=date("Y");
			$res_temphigh=$charges_high!=""? json_decode($charges_high, true):[];
			if(sizeof($res_temphigh)>0){
				if(@$res_temphigh["season"]!=""){
					$tempdated=explode("-",$res_temphigh["season"]); 
					$contractDateBegin = strtotime( "$y-".trim(str_replace('/', '-',$tempdated[0]))) ;
					$contractDateEnd = strtotime(  "$y-".trim(str_replace('/', '-',$tempdated[1])) ) ;
						
					if (($date >= $contractDateBegin) && ($date <= $contractDateEnd)){
						$charges =$charges_high;
					}else{
						 //ignore  
					}
				}
			}
			$charges_mid=fetchValue_query("select charges_mid from charges_settings where entityid='$package[0]' and entity_type='package'",0);
			$res_tempmid=$charges_mid!=""? json_decode($charges_mid, true):[];
			if(sizeof($res_tempmid)>0){
				if(@$res_tempmid["season"]!=""){
					$tempdated=explode("-",$res_tempmid["season"]); 
					$contractDateBegin = strtotime( "$y-".trim(str_replace('/', '-',$tempdated[0]))) ;
					$contractDateEnd = strtotime(  "$y-".trim(str_replace('/', '-',$tempdated[1])) ) ;
						
					if (($date >= $contractDateBegin) && ($date <= $contractDateEnd)){
						$charges =$charges_mid;
					}else{
						 //ignore  
					}
				}
			}
			$res [8]=$charges!=""? json_decode($charges, true):[]; 
			
			$res [9][0]=["Low",(int)(date("Y")."0101"),(int)(date("Y")."1231")];
			if(@$res_tempmid["season"]!=""){
				$tempdated=explode("-",$res_tempmid["season"]); 
				$strstartdate=trim(str_replace('/', '',$tempdated[0]));
				$strenddate=trim(str_replace('/', '',$tempdated[1]));
				$res [9][1]=["Mid",(int)(date("Y").$strstartdate),(int)(date("Y").$strenddate)];
			}else{
				$res [9][1]=[];
			}
			if(@$res_temphigh["season"]!=""){
				$tempdated=explode("-",$res_temphigh["season"]); 
				$strstartdate=trim(str_replace('/', '',$tempdated[0]));
				$strenddate=trim(str_replace('/', '',$tempdated[1]));
				$res [9][2]=["High",(int)(date("Y").$strstartdate),(int)(date("Y").$strenddate)];
			}else{
				$res [9][2]=[];
			} 
			
			$x++;
		} 
		
		$res1=array();
		$rs_temp=fetchValue_array("select distinct(hotel_type) from hotel");
		if(sizeof($rs_temp)>0){
			$x=0;
			foreach($rs_temp as $temp){
				$res1[$x]=$temp[0];
				$x++;
			} 
		}else{
			$res1=[];
		}
		
		$res2=array();
		$rs_temp=fetchValue_array("select distinct(branding) from vehicle");
		if(sizeof($rs_temp)>0){
			$x=0;
			foreach($rs_temp as $temp){
				$res2[$x][0]=$temp[0];
				$rs_temp1=fetchValue_array("select distinct(vehicle_type) from vehicle where branding='$temp[0]'");
				$i=0;
				foreach($rs_temp1 as  $temp1){
					$res2[$x][1][$i]=$temp1[0];
					$i++;
				} 
				$x++;
			} 
		}else{
			$res2=[];
		}
		
		    
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res; 
		$data["timed"]=date("Ymd");
		$data["dated"]=date("Y-m-d");
		$data["hotel_type"]=$res1;
		$data["vehicle_type"]=$res2;
		$data["statusMessage"]="Success";
		echo json_encode($data);
	} else  if(@$authdata['do']=="reserve_package"){  
		
		$package =@$authdata['package'];
		$confirmation_status=json_encode(array("travel_dates"=>"0","additional_info"=>"0","contacts"=>"0","manifest"=>"0","itinerary"=>"0","hotels"=>"0","sites"=>"0","amount_payable"=>"0","transport"=>"0","arrival_and_departure"=>"0"));
		$package["additional_info"]=json_encode(array("additional_info"=>$package["additional_info"],"resolution"=>"")); 
		$package["arrival_mode_details"]= json_encode($package["arrival_mode_details"]);
	 	$package["departure_mode_details"]= json_encode($package["departure_mode_details"]);
		
		$dated=date("Y-m-d");
		$days=fetchValue_query("select days from package where id='".$package["packageid"]."'",0);
		$rs_=fetchValue_query("INSERT INTO `package_reservation` (`id`, `packageid`, `package`, `residence`, `currency`, `additional_info`, `amount_due`, `end_date`, `entity_type`, `start_date`, `room_order`, `tourist_manifest`,`status`,`clientid`,`contact`,`email`,`dated`,`prefered_vehicle_type`,`prefered_hotel_type`,`confirmation_status`,`days`,`arrival_mode`,`arrival_mode_details`,`departure_mode`,`departure_mode_details`) VALUES (NULL, '".$package["packageid"]."', '".$package["package"]."', '".$package["residence"]."', '".$package["currency"]."', '".$package["additional_info"]."', '".$package["amount_due"]."', '".$package["end_date"]."', '".$package["entity_type"]."', '".$package["start_date"]."', '".json_encode($package["room_order"])."', '".json_encode($package["tourist_manifest"])."','0','$clientid', '".$package["email"]."', '".$package["contact"]."','$dated','".$package["prefered_vehicle_type"]."','".$package["prefered_hotel_type"]."','$confirmation_status','$days','".$package["arrival_mode"]."','".$package["arrival_mode_details"]."','".$package["departure_mode"]."','".$package["departure_mode_details"]."' );","");
		$reservationid=fetchValue_query("select id from package_reservation where clientid='$clientid' and dated='$dated' order by id desc",0);
		$rs_destinations=fetchValue_array("select * from package_destination where packageid='".$package["packageid"]."'" );
		
		
		
		foreach($rs_destinations as $destination){
			$tour_day=(int)$destination[2]; 
			if($tour_day==0){ 
				$dated= date('Y-m-d', strtotime("+$tour_day day", strtotime($package["start_date"])));
			}else{
				$dated= date('Y-m-d', strtotime("+$tour_day days", strtotime($package["start_date"])));
			} 
			
			$rs_destinations=fetchValue_query("INSERT INTO `package_reservation_destination` (`id`, `packageid`, `day`, `day_description`, `itinerary`, `trip_type`, `origin_type`, `origin`, `origin_latlng`, `originid`, `destination_type`, `destination`, `destination_latlng`, `destinationid`, `travel_mode`, `travel_distance`, `travel_duration`, `travel_starttime`, `travel_endtime`, `destination_starttime`, `destination_endtime`, `destination_activities`, `destination_transport_mode`, `destination_index`, `booking_details`, `dated`, `transport_details`, `reservationid`) VALUES (NULL, '$destination[1]', '$destination[2]', '$destination[3]', '$destination[4]', '$destination[5]', '$destination[6]', '$destination[7]', '$destination[8]', '$destination[9]', '$destination[10]', '$destination[11]', '$destination[12]', '$destination[13]', '$destination[14]', '$destination[15]', '$destination[16]', '$destination[17]', '$destination[18]', '$destination[19]', '$destination[20]', '$destination[21]', '$destination[22]', '$destination[23]', '$destination[24]', '$dated', '$destination[26]', '$reservationid');","");
		}  
				  	 
		$res=array();  
		
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]="";  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	} else  if(@$authdata['do']=="load_reservation"){  
		
		
		$rs_reservations=fetchValue_array("SELECT id,package,entity_type,start_date,end_date,tourist_manifest,packageid FROM `package_reservation` where clientid='$clientid'" );			 
				  	 
		$res=array();  
		$x=0; 
		if(sizeof($rs_reservations)>0)
		{
			foreach($rs_reservations as $reservation){ 			 
				$res [$x][0] = $reservation[0];
				$res [$x][1] = $reservation[1];
				$res [$x][2] = $reservation[2]; 
				$res [$x][3] = $reservation[3];
				$res [$x][4] = $reservation[4];
				$temp=@json_decode($reservation[5],true);
				$res [$x][5] ="".sizeof($temp); 
				$rs_img=fetchValue_array("select path from gallery where entityid='$reservation[6]' and entity_type='".$reservation[2]."' order by profile_photo desc" ); 
				$images=array(); 
				foreach($rs_img as $img){  
					if(is_file( __DIR__ ."/".$img[0])){
						$images[sizeof($images)]=$img[0];
					}  
				}
				
				$res[$x][6] = $images;
				$x+=1;
			}
			 
		} 
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res;  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	} else  if(@$authdata['do']=="load_reservation_details"){  
		
		$reservationid=@$authdata['reservationid'];
		$rs_packages=fetchValue_array("SELECT id,amount_due,confirmation_status FROM `package_reservation` where id='$reservationid'" );			 
				  	 
		$res=array();  
		$x=0; 
		if(sizeof($rs_packages)>0)
		{
			$package=$rs_packages[0];
			 
			$res [0] = $package[0];
			$res [1] = $package[1];
				$res1=array(); 
				$rs_confirmation_status=json_decode($package[2],true);
				
				//manifest
				$i=0;
				if(@$rs_confirmation_status["manifest"]=="1"){ $i+=100; }
				$res1[0]="$i";
				
				//itenerary
				$i=0;
				if(@$rs_confirmation_status["additional_info"]=="1"){ $i+=10; }
				if(@$rs_confirmation_status["itinerary"]=="1"){ $i+=90; }
				$res1[1]="$i";
				
				//hotels and sites
				$i=0;
				if(@$rs_confirmation_status["hotels"]=="1"){ $i+=50; }
				if(@$rs_confirmation_status["sites"]=="1"){ $i+=50; }
				$res1[2]="$i";
				
				//logistics
				$i=0;
				if(@$rs_confirmation_status["arrival_and_departure"]=="1"){ $i+=50; }
				if(@$rs_confirmation_status["transport"]=="1"){ $i+=50; } 
				$res1[3]="$i";
				
				//logistics
				$i=0;
				if(@$rs_confirmation_status["amount_payable"]=="1"){ $i+=100; } 
				$res1[4]="$i";
				
				//logistics
				$i=0;
				$amount_due=(int)@fetchValue_query("SELECT sum(amount_due) FROM `package_reservation_charges` where reservationid='$reservationid'",0);
				$amount_paid=(int)@fetchValue_query("SELECT sum(amount_paid)-sum(tax_amount) FROM `package_booking_invoice` where reservationid='$reservationid'",0); 
				if($amount_due>0){
					$i =(int)(($amount_paid/$amount_due)*100); 
				}else{
					$i =0; 
				} 
				$res1[5]="$i";
				
			$res [2] =$res1; 
		} 	  
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res;   
		$data["statusMessage"]="Success";
		echo json_encode($data);
	} else  if(@$authdata['do']=="load_reservation_invoice"){  
		
		$reservationid=@$authdata['reservationid'];
		$rs_invoice=fetchValue_array("SELECT  id,reservationid,invoice_no,dated,currency,amount_due,status,amount_paid,tourist,payer_names,date_paid,method,invoiced_amount,tax_amount FROM `package_booking_invoice` where reservationid='$reservationid'" );  
				  	 
		$res=array();  
		$x=0; 
		if(sizeof($rs_invoice)>0)
		{
			 foreach($rs_invoice as $invoice){
			 	$res[$x][0]=$invoice[0];
			 	$res[$x][1]=$invoice[1];
			 	$res[$x][2]=$invoice[2];
			 	$res[$x][3]=$invoice[3];
			 	$res[$x][4]=$invoice[4];
			 	$res[$x][5]=$invoice[5];
			 	$res[$x][6]=$invoice[6];
			 	$res[$x][7]=$invoice[7];
			 	$res[$x][8]=$invoice[8];
			 	$res[$x][9]=$invoice[9];
			 	$res[$x][10]=$invoice[10];
			 	$res[$x][11]=$invoice[11];
			 	$res[$x][12]=$invoice[12];
			 	$res[$x][13]=$invoice[13];
				$x++;
			 } 
		} 	 
		 
		   
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res;  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}else  if(@$authdata['do']=="get_invoice"){ 
		
		 
		$invoiceid=@$authdata['invoiceid'];
			
		$rs_invoice=fetchValue_array("SELECT  id,reservationid,invoice_no,dated,currency,amount_due,status,amount_paid,tourist,payer_names,date_paid,method,invoiced_amount,tax_amount FROM `package_booking_invoice` where id='$invoiceid'" );  
			  	 
		$res=array(); 
		if(sizeof($rs_invoice)>0)
		{
			$invoice=$rs_invoice[0];
			 
			$res[0]=$invoice[0];
			$res[1]=$invoice[1];
			$res[2]=$invoice[2];
			$res[3]=$invoice[3];
			$res[4]=$invoice[4];
			$res[5]=$invoice[5];
			$res[6]=$invoice[6];
			$res[7]=$invoice[7];
			$res[8]=$invoice[8];
			$res[9]=$invoice[9];
			$res[10]=$invoice[10];
			$res[11]=$invoice[11];
			$res[12]=$invoice[12];
			$res[13]=$invoice[13];
				 
		} 	 
		 
		   
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res;  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}else  if(@$authdata['do']=="load_invoice_payments"){ 
		fetchValue_query(
			"CREATE TABLE IF NOT EXISTS package_booking_invoice_payments (
				id INT AUTO_INCREMENT PRIMARY KEY,
				invoiceid INT NOT NULL,
				reservationid INT NOT NULL,
				payment_ref VARCHAR(255),
				receipt_no VARCHAR(100),
				provider VARCHAR(50) DEFAULT 'paypal',
				method VARCHAR(50) DEFAULT 'card',
				currency VARCHAR(20) DEFAULT 'KES',
				amount_paid DECIMAL(12,2) NOT NULL DEFAULT 0,
				balance_before DECIMAL(12,2) NOT NULL DEFAULT 0,
				balance_after DECIMAL(12,2) NOT NULL DEFAULT 0,
				payment_status VARCHAR(20) DEFAULT 'paid',
				payer_names VARCHAR(255),
				response_payload LONGTEXT,
				paid_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
				INDEX idx_invoiceid (invoiceid),
				INDEX idx_reservationid (reservationid),
				INDEX idx_paid_at (paid_at)
			)",
			""
		);
		
		$invoiceid=@$authdata['invoiceid'];
		$reservationid=@$authdata['reservationid'];
		
		$where = "WHERE 1=1";
		if($invoiceid != ""){
			$where .= " AND invoiceid='$invoiceid'";
		}
		if($reservationid != ""){
			$where .= " AND reservationid='$reservationid'";
		}
		
		$rs_payments = fetchValue_array(
			"SELECT id, invoiceid, reservationid, payment_ref, receipt_no, provider, method, currency,
			        amount_paid, balance_before, balance_after, payment_status, payer_names, paid_at
			 FROM package_booking_invoice_payments
			 $where
			 ORDER BY paid_at DESC, id DESC"
		);
		
		$res = array();
		$x = 0;
		foreach($rs_payments as $payment){
			$res[$x][0] = $payment[0];
			$res[$x][1] = $payment[1];
			$res[$x][2] = $payment[2];
			$res[$x][3] = $payment[3];
			$res[$x][4] = $payment[4];
			$res[$x][5] = $payment[5];
			$res[$x][6] = $payment[6];
			$res[$x][7] = $payment[7];
			$res[$x][8] = $payment[8];
			$res[$x][9] = $payment[9];
			$res[$x][10] = $payment[10];
			$res[$x][11] = $payment[11];
			$res[$x][12] = $payment[12];
			$res[$x][13] = $payment[13];
			$x++;
		}
		
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$res;
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}else  if(@$authdata['do']=="record_invoice_payment"){ 
		fetchValue_query(
			"CREATE TABLE IF NOT EXISTS package_booking_invoice_payments (
				id INT AUTO_INCREMENT PRIMARY KEY,
				invoiceid INT NOT NULL,
				reservationid INT NOT NULL,
				payment_ref VARCHAR(255),
				receipt_no VARCHAR(100),
				provider VARCHAR(50) DEFAULT 'paypal',
				method VARCHAR(50) DEFAULT 'card',
				currency VARCHAR(20) DEFAULT 'KES',
				amount_paid DECIMAL(12,2) NOT NULL DEFAULT 0,
				balance_before DECIMAL(12,2) NOT NULL DEFAULT 0,
				balance_after DECIMAL(12,2) NOT NULL DEFAULT 0,
				payment_status VARCHAR(20) DEFAULT 'paid',
				payer_names VARCHAR(255),
				response_payload LONGTEXT,
				paid_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
				INDEX idx_invoiceid (invoiceid),
				INDEX idx_reservationid (reservationid),
				INDEX idx_paid_at (paid_at)
			)",
			""
		);
		
		$invoiceid=@$authdata['invoiceid'];
		$amount=(float)@$authdata['amount'];
		$provider=string_sanitize(@$authdata['provider'] ? @$authdata['provider'] : 'paypal');
		$method=string_sanitize(@$authdata['method'] ? @$authdata['method'] : $provider);
		$payment_ref=string_sanitize(@$authdata['payment_ref'] ? @$authdata['payment_ref'] : '');
		$payer_names=string_sanitize(@$authdata['payer_names'] ? @$authdata['payer_names'] : $clientnames);
		$response_payload=string_sanitize(@$authdata['response_payload'] ? @$authdata['response_payload'] : '');
		
		if($invoiceid == "" || $amount <= 0){
			$data["res"]="$act";
			$data["status"]="Error";
			$data["statusCode"]="100";
			$data["statusMessage"]="Invalid payment details";
			$data["data"]="";
			echo json_encode($data);
			return;
		}
		
		$rs_invoice=fetchValue_array(
			"SELECT id,reservationid,invoice_no,currency,amount_due,amount_paid FROM `package_booking_invoice` where id='$invoiceid'"
		);
		if(sizeof($rs_invoice) == 0){
			$data["res"]="$act";
			$data["status"]="Error";
			$data["statusCode"]="101";
			$data["statusMessage"]="Invoice not found";
			$data["data"]="";
			echo json_encode($data);
			return;
		}
		
		$invoice = $rs_invoice[0];
		$reservationid = $invoice[1];
		$currency = $invoice[3];
		$current_due = (float)$invoice[4];
		$current_paid = (float)$invoice[5];
		$amount_to_apply = min($amount, max($current_due, 0));
		$balance_after = max($current_due - $amount_to_apply, 0);
		$amount_paid_total = $current_paid + $amount_to_apply;
		$new_status = $balance_after <= 0 ? '1' : 'partial';
		$receipt_no = $payment_ref != "" ? $payment_ref : ("RCT-" . $invoiceid . "-" . date("YmdHis"));
		
		fetchValue_query(
			"UPDATE package_booking_invoice
			 SET amount_paid='$amount_paid_total',
			     amount_due='$balance_after',
			     status='$new_status',
			     payer_names='".string_sanitize($payer_names)."',
			     date_paid=NOW(),
			     method='$method'
			 WHERE id='$invoiceid'",
			""
		);
		
		fetchValue_query(
			"INSERT INTO package_booking_invoice_payments
			 (invoiceid, reservationid, payment_ref, receipt_no, provider, method, currency, amount_paid, balance_before, balance_after, payment_status, payer_names, response_payload, paid_at)
			 VALUES
			 ('$invoiceid', '$reservationid', '$payment_ref', '$receipt_no', '$provider', '$method', '$currency', '$amount_to_apply', '$current_due', '$balance_after', '$new_status', '$payer_names', '$response_payload', NOW())",
			""
		);
		
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=array(
			"invoiceid" => $invoiceid,
			"amount_applied" => $amount_to_apply,
			"balance_after" => $balance_after,
			"status" => $new_status,
			"receipt_no" => $receipt_no
		);
		$data["statusMessage"]="Payment recorded successfully";
		echo json_encode($data);
	}else  if(@$authdata['do']=="create_paypal_order"){ 
		
		require("../include/paypal_config.php"); 
		$invoiceid=@$authdata['invoiceid']; 
		$requested_amount = @$authdata['amount'] ? (float)@$authdata['amount'] : 0;
		$rs_invoice=fetchValue_array("SELECT  id,reservationid,invoice_no,dated,currency,amount_due,status,amount_paid,tourist,payer_names,date_paid,method,invoiced_amount,tax_amount FROM `package_booking_invoice` where id='$invoiceid'" ); 
		$pay_name=@$authdata['pay_name']; 
		$pay_desc=@$authdata['pay_desc']; 
		
		if(sizeof($rs_invoice) == 0){
			$data["res"]="$act";
			$data["status"]="Error";
			$data["statusCode"]="101";
			$data["statusMessage"]="Invoice not found";
			$data["data"]="";
			echo json_encode($data);
			return;
		}
		$invoice=$rs_invoice[0];
		$amount_to_charge = $requested_amount > 0 ? min($requested_amount, (float)$invoice[5]) : (float)$invoice[5];
		$token=getPaypalAccessToken(PAYPAL_BASE_URL,PAYPAL_CLIENT_ID,PAYPAL_SECRET);  
		  
		$curl = curl_init(); 
		curl_setopt_array(
			$curl, 
			[ 
				CURLOPT_URL => PAYPAL_BASE_URL."/v2/checkout/orders", 
				CURLOPT_RETURNTRANSFER=>true, 
				CURLOPT_POST=>true,
			
				CURLOPT_HTTPHEADER=>[
					"Authorization: Bearer $token",
					"Content-Type: application/json"
				],
				CURLOPT_POSTFIELDS => json_encode(
				[
					"intent" => "CAPTURE", 
					"payment_source" => [
						"paypal" => [
							"experience_context" => [
								"payment_method_preference" => "IMMEDIATE_PAYMENT_REQUIRED",
								"landing_page" => "LOGIN",
								"shipping_preference" => "GET_FROM_FILE",
								"user_action" => "PAY_NOW",
								"return_url" => "https://supersoko.co.ke/laquete_tours/appi/paypal/callback_paypal.php?act=callback&status=success&invoiceid=$invoiceid",
								"cancel_url" => "https://supersoko.co.ke/laquete_tours/appi/paypal/callback_paypal.php?act=callback&status=failed&invoiceid=$invoiceid"
							]
						]
					],
				
					"purchase_units" => [
						[
							"invoice_id" => (string)$invoiceid,
				
							"amount" => [
								"currency_code" => $invoice[4],
								"value" => number_format($amount_to_charge, 2, '.', ''),
								"breakdown" => [
									"item_total" => [
										"currency_code" => $invoice[4],
										"value" => number_format($amount_to_charge, 2, '.', '')
									]
								]
							],
				
							"items" => [
								[
									"name" => "$pay_name",
									"description" => "$pay_desc",
									"unit_amount" => [
										"currency_code" => $invoice[4],
										"value" => number_format($amount_to_charge, 2, '.', '')
									],
									"quantity" => "1",
									"category" => "DIGITAL_GOODS"
								]
							]
						]
					]
				])
			]
		);

		
		$response = curl_exec($curl); 
		curl_close($curl);  
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=json_decode($response,true);  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}/*else  if(@$authdata['do']=="create_paypal_order"){ 
		
		require("../include/paypal_config.php"); 
		$invoiceid=@$authdata['invoiceid']; 
		$rs_invoice=fetchValue_array("SELECT  id,reservationid,invoice_no,dated,currency,amount_due,status,amount_paid,tourist,payer_names,date_paid,method,invoiced_amount,tax_amount FROM `package_booking_invoice` where id='$invoiceid'" );  
		
		$token=getPaypalAccessToken(PAYPAL_BASE_URL,PAYPAL_CLIENT_ID,PAYPAL_SECRET);  
		$data = json_decode(file_get_contents("php://input"), true); 
		$amount = $data['amount']; 
		$curl = curl_init(); 
		curl_setopt_array(
			$curl, 
			[ 
				CURLOPT_URL => PAYPAL_BASE_URL."/v2/checkout/orders", 
				CURLOPT_RETURNTRANSFER=>true, 
				CURLOPT_POST=>true,
			
				CURLOPT_HTTPHEADER=>[
					"Authorization: Bearer $token",
					"Content-Type: application/json"
				],
			
				CURLOPT_POSTFIELDS=>json_encode(
				[			
					"intent"=>"CAPTURE",			
					"purchase_units"=>[
						[
							"amount"=>[
								"currency_code"=>"USD",
								"value"=>$amount
							]
						]
					],		
					"application_context"=>[
						"return_url"=>"https://supersoko.co.ke/laquete_tours/appi/pesa/callback_pesapal.php?act=createorder&status=success&invoiceid=$invoiceid",
						"cancel_url"=>"https://supersoko.co.ke/laquete_tours/appi/paypal/callback_pesapal.php?act=createorder&status=failed&invoiceid=$invoiceid"
					]
			
				]
			)
		
		]);
		
		$response = curl_exec($curl); 
		curl_close($curl);  
		 
		$data["res"]="$act";
		$data["status"]="Ok";
		$data["statusCode"]="1";
		$data["data"]=$response;  
		$data["statusMessage"]="Success";
		echo json_encode($data);
	}*/
	
	/* ============================================
	   1. LOAD_MY_BOOKINGS - Get client's bookings by status
	   ============================================ */
	else if(@$authdata['do']=="load_my_bookings"){
		$filter_status = @$authdata['filter_status'];
		$limit = @$authdata['limit'] ? (int)@$authdata['limit'] : 50;
		$offset = @$authdata['offset'] ? (int)@$authdata['offset'] : 0;
		
		$where = "WHERE pb.clientid='$clientid' AND pb.entity_type IN ('package','hotel','site','vehicle','custom')";
		
	if($filter_status == "pending"){
			$where .= " AND pb.status IN (0,1,2,'0','1','2','pending','confirmed')";
		} else if($filter_status == "active"){
			$where .= " AND pb.status IN (3,'3','active')";
		} else if($filter_status == "past"){
			$where .= " AND pb.status IN (98,99,'98','99','completed','cancelled')";
		}
		
		$rs_reservations = fetchValue_array(
			"SELECT pb.id, pb.packageid, pb.package, pb.start_date, pb.end_date, pb.tourist_manifest,
			        pb.status AS booking_status, COALESCE(pr.payment_deposit_confirmed, 0) AS payment_deposit_confirmed, pb.dated, pb.entity_type 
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
				$res[$x][0] = $reservation[0];
				$res[$x][1] = $reservation[2];
				$res[$x][2] = $reservation[3];
				$res[$x][3] = $reservation[4];
				$res[$x][4] = $reservation[6];
				$res[$x][5] = $reservation[7];
				
				$temp = @json_decode($reservation[5], true);
				$res[$x][6] = "" . sizeof($temp);
				$res[$x][7] = booking_card_images($reservation[0], $reservation[1], @$reservation[9]);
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
		$has_booking_arrival=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='package_booking' and column_name='arrival_mode_details'",0);
		$has_booking_departure=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='package_booking' and column_name='departure_mode_details'",0);
		$has_res_arrival=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='package_reservation' and column_name='arrival_mode_details'",0);
		$has_res_departure=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='package_reservation' and column_name='departure_mode_details'",0);
		$has_client_photo=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='client' and column_name='photo'",0);
		$client_photo_select=$has_client_photo>0 ? "c.photo" : "''";
		$arrival_mode_select=$has_booking_arrival>0 ? "COALESCE(pb.arrival_mode_details,'')" : ($has_res_arrival>0 ? "COALESCE(pr.arrival_mode_details,'')" : "''");
		$departure_mode_select=$has_booking_departure>0 ? "COALESCE(pb.departure_mode_details,'')" : ($has_res_departure>0 ? "COALESCE(pr.departure_mode_details,'')" : "''");
		
		$booking_where = "WHERE pb.id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND pb.clientid='$clientid'";
		}
		$rs_booking = fetchValue_array(
			"SELECT pb.id, pb.packageid, pb.package, pb.start_date, pb.end_date, pb.status AS booking_status,
			        COALESCE(pr.payment_deposit_confirmed, 0) AS payment_deposit_confirmed,
			        pb.tourist_manifest, pb.additional_info, pb.amount_due, pb.confirmation_status,
			        $arrival_mode_select AS arrival_mode_details,
			        $departure_mode_select AS departure_mode_details
			 FROM package_booking pb
			 LEFT JOIN package_reservation pr ON pr.id=pb.id
			 $booking_where"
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
		
		$rs_host = fetchValue_array(
			"SELECT c.id, c.names, c.mobile, $client_photo_select
			 FROM package_booking pb
			 LEFT JOIN client c ON c.id=pb.hostid
			 WHERE pb.id='$reservationid' LIMIT 1"
		);
		$host_id = "";
		$host_name = "";
		$host_mobile = "";
		$host_photo = "";
		if(sizeof($rs_host) > 0){
			$host_row = $rs_host[0];
			$host_id = @$host_row[0];
			$host_name = @$host_row[1];
			$host_mobile = @$host_row[2];
			$host_photo = @$host_row[3];
		}
		$primary_driver_id = "";
		$primary_driver_name = "";
		$primary_driver_mobile = "";
		$primary_driver_photo = "";
		$primary_vehicle_id = "";
		$primary_vehicle_name = "";
		$primary_vehicle_regno = "";
		$primary_vehicle_photos = array();
		$rs_itinerary = fetchValue_array(
			"SELECT prd.id, prd.day, prd.day_description, prd.destination_type, prd.destination,
			        prd.destination_activities, prd.travel_starttime, prd.travel_endtime,
			        prd.destination_starttime, prd.destination_endtime, prd.destination_index,
			        COALESCE(pbip.status, 'pending') as progress_status,
			        pbip.started_at, pbip.completed_at, pbip.notes,
			        COALESCE(prd.travel_mode,''), COALESCE(prd.destination_transport_mode,''), COALESCE(prd.transport_details,'')
			 FROM package_reservation_destination prd
			 LEFT JOIN package_booking_itinerary_progress pbip ON pbip.reservationid='$reservationid'
			                                                       AND pbip.destination_index=prd.destination_index
			 WHERE prd.reservationid='$reservationid'
			 ORDER BY CAST(prd.day as UNSIGNED) ASC, prd.destination_index ASC"
		);
		
		$tickets = array();
		$z = 0;
		$ticket_paths = array();
		$arrival_meta=booking_mode_ticket_meta(@json_decode($booking[11], true));
		if($arrival_meta["file_path"]!=""){
			$tickets[$z][0] = "arrival_".$reservationid;
			$tickets[$z][1] = $arrival_meta["file_path"];
			$tickets[$z][2] = $arrival_meta["original_filename"];
			$tickets[$z][3] = "arrival";
			$tickets[$z][4] = $arrival_meta["uploaded_at"];
			$ticket_paths[$arrival_meta["file_path"]]=true;
			$z++;
		}
		$departure_meta=booking_mode_ticket_meta(@json_decode($booking[12], true));
		if($departure_meta["file_path"]!=""){
			$tickets[$z][0] = "departure_".$reservationid;
			$tickets[$z][1] = $departure_meta["file_path"];
			$tickets[$z][2] = $departure_meta["original_filename"];
			$tickets[$z][3] = "departure";
			$tickets[$z][4] = $departure_meta["uploaded_at"];
			$ticket_paths[$departure_meta["file_path"]]=true;
			$z++;
		}
		if(sizeof($tickets)==0){
			$rs_legacy_tickets = fetchValue_array(
				"SELECT id, file_path, original_filename, ticket_type, uploaded_at
				 FROM package_booking_tickets
				 WHERE reservationid='$reservationid'
				   AND ticket_type IN ('arrival','departure','arrival_air','departure_air')"
			);
			foreach($rs_legacy_tickets as $ticket){
				$tickets[$z][0] = $ticket[0];
				$tickets[$z][1] = $ticket[1];
				$tickets[$z][2] = $ticket[2];
				$tickets[$z][3] = $ticket[3];
				$tickets[$z][4] = $ticket[4];
				$ticket_paths[(string)@$ticket[1]]=true;
				$z++;
			}
		}
		
		$itinerary = array();
		$y = 0;
		foreach($rs_itinerary as $item){
			$transport = @json_decode(@$item[17], true);
			$travel_mode = strtolower(trim((string)@$item[15]));
			$destination_mode = strtolower(trim((string)@$item[16]));
			$is_flight = in_array($travel_mode, array("flight","plane","air"))
				|| in_array($destination_mode, array("flight","plane","air"));
			$vehicle_regs = array();
			if(is_array($transport)){
				foreach(array("travel","destination_transport") as $section){
					if(!isset($transport[$section]) || !is_array($transport[$section])){
						continue;
					}
					$section_mode = strtolower(trim((string)@$transport[$section]["mode"]));
					if(in_array($section_mode, array("flight","plane","air"))){
						$is_flight = true;
					}
					if($section_mode=="vehicle"){
						$ids = @$transport[$section]["mode_identity"];
						if(is_array($ids)){
							foreach($ids as $id_item){
								$id_item = trim((string)$id_item);
								if($id_item!=""){ $vehicle_regs[$id_item]=$id_item; }
							}
						}else{
							foreach(array_map("trim", explode(",", (string)$ids)) as $id_item){
								if($id_item!=""){ $vehicle_regs[$id_item]=$id_item; }
							}
						}
					}
				}
			}
			$vehicle_name = implode(", ", array_values($vehicle_regs));
			$driver_names = array();
			foreach($vehicle_regs as $regno){
				$regno_sql = string_sanitize($regno);
				$rs_driver = fetchValue_array(
					"SELECT DISTINCT c.names
					 FROM client_driver_vehicle dv
					 INNER JOIN client c ON c.id=dv.clientid
					 WHERE dv.regno='$regno_sql' AND dv.status='1'
					 ORDER BY c.names ASC"
				);
				foreach($rs_driver as $driver_row){
					$name = trim((string)@$driver_row[0]);
					if($name!=""){ $driver_names[$name]=$name; }
				}
			}
			$driver_name = implode(", ", array_values($driver_names));
			if($primary_driver_name == "" && $driver_name != ""){
				$driver_values = array_values($driver_names);
				$primary_driver_name = @$driver_values[0];
				$first_regno_values = array_values($vehicle_regs);
				$first_regno = @$first_regno_values[0];
				if($first_regno != ""){
					$regno_sql = string_sanitize($first_regno);
					$rs_driver_meta = fetchValue_array(
						"SELECT DISTINCT c.id, c.names, c.mobile, $client_photo_select, v.id, v.regno
						 FROM client_driver_vehicle dv
						 INNER JOIN client c ON c.id=dv.clientid
						 LEFT JOIN vehicle v ON v.id=dv.vehicleid
						 WHERE dv.regno='$regno_sql' AND dv.status='1'
						 ORDER BY c.names ASC
						 LIMIT 1"
					);
					if(sizeof($rs_driver_meta) > 0){
						$driver_row = $rs_driver_meta[0];
						$primary_driver_id = @$driver_row[0];
						$primary_driver_name = @$driver_row[1] != "" ? @$driver_row[1] : $primary_driver_name;
						$primary_driver_mobile = @$driver_row[2];
						$primary_driver_photo = @$driver_row[3];
						$primary_vehicle_id = @$driver_row[4];
						$primary_vehicle_regno = @$driver_row[5];
						$primary_vehicle_name = implode(", ", array_values($vehicle_regs));
						$primary_vehicle_photos = array();
						if($primary_vehicle_id != ""){
							$rs_vehicle_img = fetchValue_array("select path from gallery where entityid='$primary_vehicle_id' and entity_type='vehicle' order by profile_photo desc");
							foreach($rs_vehicle_img as $img){
								if(is_file(__DIR__ . "/" . $img[0])){
									$primary_vehicle_photos[sizeof($primary_vehicle_photos)] = $img[0];
								}
							}
						}
					}
				}
			}
			$itinerary_ticket_meta=itinerary_flight_ticket_meta($transport);
			if($itinerary_ticket_meta["file_path"]=="" && $is_flight){
				$itinerary_ticket_meta=legacy_itinerary_ticket_meta($reservationid, $item[10]);
			}
			$air_ticket_file = $itinerary_ticket_meta["file_path"];
			$air_ticket_original = $itinerary_ticket_meta["original_filename"];
			$air_ticket_uploaded_at = $itinerary_ticket_meta["uploaded_at"];
			$ticket_status = $is_flight ? ($air_ticket_file!="" ? "uploaded" : "not_uploaded") : "not_required";
			if($is_flight && $air_ticket_file!="" && !isset($ticket_paths[$air_ticket_file])){
				$tickets[$z][0] = "air_itinerary_".$item[10];
				$tickets[$z][1] = $air_ticket_file;
				$tickets[$z][2] = $air_ticket_original;
				$tickets[$z][3] = "air_itinerary_".$item[10];
				$tickets[$z][4] = $air_ticket_uploaded_at;
				$ticket_paths[$air_ticket_file]=true;
				$z++;
			}

			$itinerary[$y][0] = $item[0];
			$itinerary[$y][1] = $item[1];
			$itinerary[$y][2] = $item[2];
			$itinerary[$y][3] = $item[3];
			$itinerary[$y][4] = $item[4];
			$itinerary[$y][5] = $item[5];
			$itinerary[$y][6] = $item[6];
			$itinerary[$y][7] = $item[7];
			$itinerary[$y][8] = $item[8];
			$itinerary[$y][9] = $item[9];
			$itinerary[$y][10] = $item[10];
			$itinerary[$y][11] = $item[11];
			$itinerary[$y][12] = $item[12];
			$itinerary[$y][13] = $item[13];
			$itinerary[$y][14] = $item[14];
			$itinerary[$y][15] = $host_name;
			$itinerary[$y][16] = $vehicle_name;
			$itinerary[$y][17] = $driver_name;
			$itinerary[$y][18] = $air_ticket_file;
			$itinerary[$y][19] = $air_ticket_original;
			$itinerary[$y][20] = $air_ticket_uploaded_at;
			$itinerary[$y][21] = $is_flight ? "1" : "0";
			$itinerary[$y][22] = $ticket_status;
			$y++;
		}
		
		$res = array();
		$res[0] = $booking[0];
		$res[1] = $booking[1];
		$res[2] = $booking[2];
		$res[3] = $booking[3];
		$res[4] = $booking[4];
		$res[5] = $booking[5];
		$res[6] = $booking[6];
		$res[7] = @json_decode($booking[7], true);
		$res[8] = $itinerary;
		$res[9] = $tickets;
		$res[10] = $booking[9];
		$res[11] = array($host_id, $host_name, $host_mobile, $host_photo);
		$res[12] = array($primary_driver_id, $primary_driver_name, $primary_driver_mobile, $primary_driver_photo);
		$res[13] = array($primary_vehicle_id, $primary_vehicle_name, $primary_vehicle_regno, $primary_vehicle_photos);
		
		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = $res;
		$data["statusMessage"] = "Success";
		echo json_encode($data);
	}

	else if(@$authdata['do']=="load_booking_action_requests"){
		fetchValue_query(
			"CREATE TABLE IF NOT EXISTS package_booking_itinerary_logistics (
				id INT AUTO_INCREMENT PRIMARY KEY,
				reservationid INT NOT NULL,
				destination_index INT NOT NULL,
				host_name VARCHAR(255),
				vehicle_name VARCHAR(255),
				driver_name VARCHAR(255),
				air_ticket_file VARCHAR(255),
				air_ticket_original_filename VARCHAR(255),
				air_ticket_uploaded_at TIMESTAMP NULL DEFAULT NULL,
				created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
				UNIQUE KEY unique_itinerary_logistics (reservationid, destination_index),
				INDEX idx_reservationid (reservationid),
				INDEX idx_destination_index (destination_index)
			)",
			""
		);
		$reservationid = @$authdata['reservationid'];

		$booking_where = "WHERE pb.id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND pb.clientid='$clientid'";
		}

		$booking_id = fetchValue_query(
			"SELECT pb.id FROM package_booking pb $booking_where", 0
		);

		if($booking_id == ""){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "101";
			$data["statusMessage"] = "Booking not found";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		$rs_requests = fetchValue_array(
			"SELECT id, reservationid, request_type, requested_start_date, requested_end_date,
			        request_notes, request_status, admin_notes, created_at, reviewed_at
			 FROM package_booking_action_requests
			 WHERE reservationid='$reservationid'
			 ORDER BY created_at DESC, id DESC"
		);

		$res = array();
		$x = 0;
		foreach($rs_requests as $request){
			$res[$x][0] = $request[0];
			$res[$x][1] = $request[1];
			$res[$x][2] = $request[2];
			$res[$x][3] = $request[3];
			$res[$x][4] = $request[4];
			$res[$x][5] = $request[5];
			$res[$x][6] = $request[6];
			$res[$x][7] = $request[7];
			$res[$x][8] = $request[8];
			$res[$x][9] = $request[9];
			$x++;
		}

		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = $res;
		$data["statusMessage"] = "Success";
		echo json_encode($data);
	}

	else if(@$authdata['do']=="load_booking_review"){
		fetchValue_query(
			"CREATE TABLE IF NOT EXISTS package_booking_itinerary_logistics (
				id INT AUTO_INCREMENT PRIMARY KEY,
				reservationid INT NOT NULL,
				destination_index INT NOT NULL,
				host_name VARCHAR(255),
				vehicle_name VARCHAR(255),
				driver_name VARCHAR(255),
				air_ticket_file VARCHAR(255),
				air_ticket_original_filename VARCHAR(255),
				air_ticket_uploaded_at TIMESTAMP NULL DEFAULT NULL,
				created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
				updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
				UNIQUE KEY unique_itinerary_logistics (reservationid, destination_index),
				INDEX idx_reservationid (reservationid),
				INDEX idx_destination_index (destination_index)
			)",
			""
		);
		$reservationid = @$authdata['reservationid'];

		$booking_where = "WHERE pb.id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND pb.clientid='$clientid'";
		}

		$booking_id = fetchValue_query(
			"SELECT pb.id FROM package_booking pb $booking_where", 0
		);

		if($booking_id == ""){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "101";
			$data["statusMessage"] = "Booking not found";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		$rs_review = fetchValue_array(
			"SELECT id, rating, feedback, reviewed_at
			 FROM package_booking_reviews
			 WHERE reservationid='$reservationid'
			   AND clientid='$clientid'
			 LIMIT 1"
		);

		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = $rs_review;
		$data["statusMessage"] = "Success";
		echo json_encode($data);
	}

	else if(@$authdata['do']=="submit_booking_action_request"){
		$reservationid = @$authdata['reservationid'];
		$request_type = strtolower(trim(@$authdata['request_type']));
		$requested_start_date = string_sanitize(@$authdata['requested_start_date']);
		$requested_end_date = string_sanitize(@$authdata['requested_end_date']);
		$request_notes = string_sanitize(@$authdata['request_notes']);

		if(!in_array($request_type, array("cancel", "reschedule", "change"))){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "100";
			$data["statusMessage"] = "Invalid request type";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		$booking_where = "WHERE pb.id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND pb.clientid='$clientid'";
		}

		$rs_booking = fetchValue_array(
			"SELECT pb.id, pb.status
			 FROM package_booking pb
			 $booking_where"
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

		$booking_status = strtolower(trim($rs_booking[0][1]));
		if(in_array($booking_status, array("98", "99", "cancelled", "completed"))){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "102";
			$data["statusMessage"] = "This booking can no longer be changed";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		if($request_type == "reschedule" && $requested_start_date == ""){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "100";
			$data["statusMessage"] = "Please select a new start date";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		fetchValue_query(
			"INSERT INTO package_booking_action_requests
			 (reservationid, clientid, request_type, requested_start_date, requested_end_date, request_notes, request_status, created_at, updated_at)
			 VALUES
			 ('$reservationid', '$clientid', '$request_type',
			  ".($requested_start_date != "" ? "'$requested_start_date'" : "NULL").",
			  ".($requested_end_date != "" ? "'$requested_end_date'" : "NULL").",
			  '$request_notes', 'pending', NOW(), NOW())",
			""
		);

		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = "";
		$data["statusMessage"] = "Request submitted successfully";
		echo json_encode($data);
	}

	else if(@$authdata['do']=="save_booking_review"){
		$reservationid = @$authdata['reservationid'];
		$rating = (int)@$authdata['rating'];
		$feedback = string_sanitize(@$authdata['feedback']);

		if($rating < 1){
			$rating = 1;
		}
		if($rating > 5){
			$rating = 5;
		}

		$booking_where = "WHERE pb.id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND pb.clientid='$clientid'";
		}

		$rs_booking = fetchValue_array(
			"SELECT pb.id, pb.packageid, pb.status
			 FROM package_booking pb
			 $booking_where"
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
		$booking_status = strtolower(trim($booking[2]));
		if(!in_array($booking_status, array("99", "completed"))){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "102";
			$data["statusMessage"] = "Review available after trip completion";
			$data["data"] = "";
			echo json_encode($data);
			return;
		}

		$packageid = $booking[1];
		$existing = fetchValue_query(
			"SELECT id FROM package_booking_reviews WHERE reservationid='$reservationid' AND clientid='$clientid'", 0
		);

		if($existing == ""){
			fetchValue_query(
				"INSERT INTO package_booking_reviews
				 (reservationid, packageid, clientid, rating, feedback, reviewed_at)
				 VALUES ('$reservationid', '$packageid', '$clientid', '$rating', '$feedback', NOW())",
				""
			);
		}else{
			fetchValue_query(
				"UPDATE package_booking_reviews
				 SET packageid='$packageid',
				     rating='$rating',
				     feedback='$feedback',
				     reviewed_at=NOW()
				 WHERE reservationid='$reservationid' AND clientid='$clientid'",
				""
			);
		}

		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = "";
		$data["statusMessage"] = "Review saved successfully";
		echo json_encode($data);
	}
	
	/* ============================================
	   3. UPDATE_ITINERARY_PROGRESS - Guide marks destination as done
	   ============================================ */
	else if(@$authdata['do']=="update_itinerary_progress"){
		$reservationid = @$authdata['reservationid'];
		$destination_index = (int)@$authdata['destination_index'];
		$progress_status = @$authdata['status'];
		$notes = string_sanitize(@$authdata['notes']);
		
		$booking_where = "id='$reservationid'";
		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$booking_where .= " AND clientid='$clientid'";
		}
		$verify_res = fetchValue_query(
			"SELECT id FROM package_booking WHERE $booking_where", 0
		);
		
		if($verify_res == ""){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "101";
			$data["statusMessage"] = "Booking not found";
			echo json_encode($data);
			return;
		}

		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "101";
			$data["statusMessage"] = "Access denied";
			echo json_encode($data);
			return;
		}
		
		if($progress_status == "in_progress"){
			$query = "UPDATE package_booking_itinerary_progress 
			         SET status='in_progress', started_at=NOW(), notes='$notes'
			         WHERE reservationid='$reservationid' AND destination_index='$destination_index'";
			fetchValue_query($query, "");
			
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

		$all_done = fetchValue_query(
			"SELECT COUNT(1) FROM package_reservation_destination prd
			 LEFT JOIN package_booking_itinerary_progress pbip
			   ON pbip.reservationid=prd.reservationid
			  AND pbip.destination_index=prd.destination_index
			 WHERE prd.reservationid='$reservationid'
			   AND COALESCE(pbip.status, 'pending') != 'done'", 0
		);
		if((int)$all_done == 0){
			fetchValue_query(
				"UPDATE package_booking SET status='99' WHERE id='$reservationid'", ""
			);
		} else {
			fetchValue_query(
				"UPDATE package_booking SET status='3' WHERE id='$reservationid' AND status IN ('0','1','2',0,1,2,'pending','confirmed')", ""
			);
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
		$destination_id = (int)@$authdata['destination_id'];
		$destination_index = (int)@$authdata['destination_index'];
		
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

		if(@$clienttype == "tourist" || @$clienttype == "client"){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "101";
			$data["statusMessage"] = "Access denied";
			echo json_encode($data);
			return;
		}
		
		$payment_confirmed = fetchValue_query(
			"SELECT payment_deposit_confirmed FROM package_reservation WHERE id='$reservationid'", 0
		);
		if((int)$payment_confirmed != 1){
			$data["res"] = "$act";
			$data["status"] = "Error";
			$data["statusCode"] = "100";
			$data["statusMessage"] = "Payment deposit must be confirmed first";
			echo json_encode($data);
			return;
		}
		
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
		
		$ticket_dir = __DIR__ . "/tickets/booking_" . $reservationid;
		if(!is_dir($ticket_dir)){
			mkdir($ticket_dir, 0755, true);
		}
		
		$timestamp = date('YmdHis');
		$file_name = "ticket_" . $reservationid . "_" . $timestamp . "." . $file_ext;
		$file_path = "tickets/booking_" . $reservationid . "/" . $file_name;
		$full_path = $ticket_dir . "/" . $file_name;
		
		if(move_uploaded_file($file['tmp_name'], $full_path)){
			$original_filename = string_sanitize($file['name']);
			$uploaded_at = date("Y-m-d H:i:s");
			$saved = false;

			if(strpos($ticket_type, "air_itinerary_") === 0){
				$parsed_index = (int)str_replace("air_itinerary_", "", $ticket_type);
				if($destination_index<=0 && $parsed_index>0){
					$destination_index = $parsed_index;
				}
				if($destination_id>0){
					$rs_dest=fetchValue_array("select id, transport_details from package_reservation_destination where reservationid='$reservationid' and id='$destination_id' limit 1");
				}else if($destination_index>0){
					$rs_dest=fetchValue_array("select id, transport_details from package_reservation_destination where reservationid='$reservationid' and destination_index='$destination_index' order by cast(day as unsigned), cast(destination_index as unsigned), id asc limit 1");
				}else{
					$rs_dest=array();
				}
				if(sizeof($rs_dest)>0){
					$dest_row=$rs_dest[0];
					$transport=@json_decode(@$dest_row[1], true);
					if(!is_array($transport)){ $transport=array(); }
					foreach(array("travel","destination_transport") as $section){
						if(!isset($transport[$section]) || !is_array($transport[$section])){ continue; }
						$mode=strtolower(trim((string)@$transport[$section]["mode"]));
						if(in_array($mode, array("flight","plane","air"))){
							$transport[$section]["mode_attachment"]=$file_path;
							$transport[$section]["mode_attachment_name"]=$original_filename;
							$transport[$section]["mode_attachment_uploaded_at"]=$uploaded_at;
						}
					}
					$transport_json=string_sanitize(json_encode($transport));
					fetchValue_query("update package_reservation_destination set transport_details='$transport_json' where id='".$dest_row[0]."' and reservationid='$reservationid'","");
					$saved = true;
				}
			}else if($ticket_type=="arrival" || $ticket_type=="departure" || $ticket_type=="arrival_air" || $ticket_type=="departure_air"){
				$field = ($ticket_type=="departure" || $ticket_type=="departure_air") ? "departure_mode_details" : "arrival_mode_details";
				$has_booking_field=(int)fetchValue_query("select count(1) from information_schema.columns where table_schema=database() and table_name='package_booking' and column_name='$field'",0);
				$target_table=$has_booking_field>0 ? "package_booking" : "package_reservation";
				$details_raw=fetchValue_query("select $field from $target_table where id='$reservationid'", 0);
				$details=@json_decode($details_raw, true);
				if(!is_array($details)){ $details=array(); }
				$details["mode_attachment"]=$file_path;
				$details["mode_attachment_name"]=$original_filename;
				$details["mode_attachment_uploaded_at"]=$uploaded_at;
				$details_json=string_sanitize(json_encode($details));
				fetchValue_query("update $target_table set $field='$details_json' where id='$reservationid'","");
				$saved = true;
			}else{
				$file_size = filesize($full_path);
				fetchValue_query(
					"INSERT INTO package_booking_tickets 
					 (reservationid, file_path, original_filename, ticket_type, file_size, uploaded_by) 
					 VALUES ('$reservationid', '$file_path', '$original_filename', '$ticket_type', '$file_size', '$clientid')", ""
				);
				$saved = true;
			}
			
			if($saved){
				$data["res"] = "$act";
				$data["status"] = "Ok";
				$data["statusCode"] = "1";
				$data["data"] = array("file_path" => $file_path, "file_name" => $file_name);
				$data["statusMessage"] = "Ticket uploaded successfully";
			}else{
				$data["res"] = "$act";
				$data["status"] = "Error";
				$data["statusCode"] = "100";
				$data["statusMessage"] = "Unable to map ticket to booking leg";
			}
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
		
		$rs_progress = fetchValue_array(
			"SELECT destination_index, status, started_at, completed_at, notes 
			 FROM package_booking_itinerary_progress 
			 WHERE reservationid='$reservationid'
			 ORDER BY destination_index ASC"
		);
		
		$progress = array();
		$x = 0;
		foreach($rs_progress as $item){
			$progress[$x][0] = $item[0];
			$progress[$x][1] = $item[1];
			$progress[$x][2] = $item[2];
			$progress[$x][3] = $item[3];
			$progress[$x][4] = $item[4];
			$x++;
		}
		
		$data["res"] = "$act";
		$data["status"] = "Ok";
		$data["statusCode"] = "1";
		$data["data"] = $progress;
		$data["statusMessage"] = "Success";
		echo json_encode($data);
	}
	
}
else
{
	$msg = "Error";
	$StatusCode = 101;
	$StatusMessage ="Access Denied!";
	echo  "{\"res\":\"$act\",\"status\":\"".$msg."\",\"statusCode\":\"".$StatusCode."\",\"statusMessage\":\"".$StatusMessage."\",\"data\":\"\"}";
}



?>
