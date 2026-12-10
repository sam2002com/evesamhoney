 <section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">ADD new complaints</h2>
	<div class="gallery-grids">
	<div class="panel-body">
		<div class="form">
		<?php
		
		if(isset($_POST['addComplaints']))
		{ 
			$ticket_no='';
			$dat1="";
			$dat2=""; 		//string_sanitize($imei);
			$dat3=""; 
			$dat4=string_sanitize(@$_POST['report_as']);
			$dat5=string_sanitize(@$_POST['on_behalf_of']); 
			$dat6=string_sanitize(@$_POST['mobile']);
			$dat7=string_sanitize(@$_POST['report_type']); 
			$dat8=string_sanitize(@$_POST['subject']); 
			$dat9=string_sanitize(@$_POST['smark_number']); 
			$dat10=string_sanitize(@$_POST['product_name']); 
			$dat11=string_sanitize(@$_POST['staff_id_number']); 
			$dat12=string_sanitize(@$_POST['staff_name']);
			$dat13=string_sanitize(@$_POST['company_name']);
			$dat14="";
			$dat15="";
			$dat16="";
			$dat17=string_sanitize(@$_POST['complaint']);
			$dat18=string_sanitize(@$_POST['complaint_details']);
			/* Tourism category, shared with the app so both raise the same
			   vocabulary. Falls back to the free-text subject if the select
			   is somehow empty. */
			$dat_category=string_sanitize(@$_POST['complaint_type']);
			if($dat_category==""){ $dat_category=string_sanitize(@$_POST['report_type']); }
			/* Optional: the booking this is about. Empty is normal - plenty of
			   complaints have nothing to do with a trip. */
			$dat_booking=string_sanitize(@$_POST['reservationid']);
			$dat19=''; 
			$dat20=date("Y-m-d");
			$dat21=date("H:i:s");
			$dat22=date("Ymd"); 
			$dat23=''; 
			$dat24='1';
			$dat25=string_sanitize(@$_POST['channel']);
			$dat26=string_sanitize(@$_POST['email']);
			$dat27="";
			
			 
			
			if(empty(@$_POST['report_as'])  || empty(@$_POST['complaint_details']) || empty(@$_POST['complaint']) || empty(@$_POST['subject']))
			{
				echo "<center><font color=red>All fields are Mandatory</font></center>";
			}
			else
			{
				/* The live table has 18 columns. This used to insert the 28 the
				   standards-body original had - refno, smark_number, staff_name and
				   the rest - none of which exist here, so saving always threw and no
				   complaint could be raised from the portal at all. Written against
				   the real schema, matching what the app submits. */
				$query="INSERT INTO `complaints` (`id`, `ticket_no`, `reservationid`, `deviceid`, `complaint_type`, `latlng`, `county`, `location_string`, `complaint`, `complaint_details`, `photo`, `dated`, `timed`, `indexed`, `rating`, `status`, `channel`, `sectionid`) VALUES (NULL,'','$dat_booking','$dat2','$dat_category','$dat14','$dat15','$dat16','$dat17','$dat18','$dat19','$dat20','$dat21','$dat22','$dat23','0','$dat25','$dat27');";
			
				/* executed by insertRow_query below */
				$id=insertRow_query($query);  /* was a refno lookup; refno is not a column here */
				$ticket_no="TKT-".$id;
				$rs=fetchValue_query("update `complaints` set ticket_no='$ticket_no' where id='$id'","");  /* keyed on the id the insert returned; refno is not a column here */
				 
				
				for($x=0;$x<sizeof($_FILES['attachment']["name"]);$x++) 
				{   
					if(is_file($_FILES['attachment']['tmp_name'][$x]) && attachment_allowed($_FILES['attachment']['name'][$x]))
					{
						$entity_type="Evidence attachment for complaint with ticket_no: $ticket_no ";
						$entityid=$ticket_no;
						$imgid=date("Ymdhis").$x;
						$tag ="$ticket_no";
						$info = pathinfo($_FILES['attachment']['name'][$x]);
						$ext = pathinfo($_FILES['attachment']['name'][$x], PATHINFO_EXTENSION);  
						$newname = $entityid."_".$imgid.".".$ext;				
						$target =  '../media/attachments/'.$newname; 
						$uploaded_by=@$_SESSION["names"];
						$upload_date=date("Y-m-d");
						move_uploaded_file( $_FILES['attachment']['tmp_name'][$x], __DIR__ ."/".$target); 
						$rs_=fetchValue_query("insert into attachment  values (NULL,'$entityid','$entity_type','$target','$tag','$uploaded_by','$upload_date')",""); 
					}
				}
				
				proc_log("complaints",$ticket_no,@$_SESSION["names"]." raised a ticket $ticket_no on behalf of client","Raised ticket");
				
				$_SESSION["step"]=6;
				
				if(string_sanitize(@$_POST['mobile'])!="")
				{
					$url ="https://intranet.kebs.org/sms_kernel/bulk_smssend.php";
					$login="test"; 
					$password="test";
					$mobile=string_sanitize(@$_POST['mobile']);
					
					$param="txtMobile=".$mobile."&txtMsg="."Your complaint has been recorded, your ticket number is $ticket_no";
					$curl = curl_init();
					curl_setopt($curl, CURLOPT_URL, $url);
					curl_setopt($curl, CURLOPT_RETURNTRANSFER, true);
					curl_setopt($curl, CURLOPT_POST, true);
					curl_setopt($curl, CURLOPT_HTTPAUTH, CURLAUTH_BASIC);
					curl_setopt($curl, CURLOPT_USERPWD, "$login:$password");
					curl_setopt($curl, CURLOPT_POSTFIELDS, $param);
					curl_setopt($curl,CURLOPT_CONNECTTIMEOUT ,60);
					curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, 0);
					curl_setopt($curl, CURLOPT_SSL_VERIFYHOST, 0); 
					$curl_response = curl_exec($curl); 
					 
					$temp=@json_decode($curl_response,true);
					if(@$temp["status"]=="Ok")
					{
						?>
						<script language="javascript">
							alert("SMS has been sent to the client");
							document.location="<?php echo "home.php?act=view-added-ticket&cid=$id" ?>";
						</script>
						<?php
						exit; 
					}else
					{
						?>
						<script language="javascript">
							alert("System error. password was not sent");
							document.location="<?php echo "home.php?act=view-added-ticket&cid=$id" ?>";
						</script>
						<?php
						exit; 
					}
				} 
				?>
				<script language="javascript"> 
					document.location="<?php echo "home.php?act=view-added-ticket&cid=$id" ?>";
				</script>
				<?php
				exit;
				
			} 
		}
		
		 
		if(isset($_POST['step1Next']))
		{
			$_SESSION["step"]=2;
		}else if(isset($_POST['step2Prev']))
		{
			$_SESSION["step"]=1;
		}else if(isset($_POST['step2Next']))
		{
			$_SESSION["step"]=4;
		}else if(isset($_POST['step3Prev']))
		{
			$_SESSION["step"]=2;
		}else if(isset($_POST['step3Next']))
		{
			$_SESSION["step"]=4;
		}else if(isset($_POST['step4Prev']))
		{
			$_SESSION["step"]=2;
		} else if(isset($_POST['addComplaints']))
		{
			$_SESSION["step"]=6;
		}else
		{
			$_SESSION["step"]=1;
		}
		  
		?>
<style >
	.w3layouts-advert-apply { 
		max-width: 700px;
		margin:1em auto;
		background-color:#FFFFFF ; 
		padding: 0px;  
		-webkit-box-shadow: 0px 0px 1px 0px #7090B0;
		-moz-box-shadow:    0px 0px 1px 0px #7090B0;
		box-shadow:         0px 0px 1px 0px #7090B0; 
	}
	.container {
	  max-width: 700px;
	  position:relative;
	}
	
	.pbar {
	  counter-reset: step;
	}
	.pbar li {
	  list-style: none;
	  display: inline-block;
	  width: 16%;
	  position: relative;
	  text-align: center;
	  cursor: pointer;
	}
	.pbar li:before {
	  content: counter(step);
	  counter-increment: step;
	  width: 30px;
	  height: 30px;
	  line-height : 30px;
	  border: 1px solid #ddd;
	  border-radius: 100%;
	  display: block;
	  text-align: center;
	  margin: 0 auto 10px auto;
	  background-color: #fff;
	}
	.pbar li:after {
	  content: "";
	  position: absolute;
	  width: 100%;
	  height: 1px;
	  background-color: #ddd;
	  top: 15px;
	  left: -50%;
	  z-index : -1;
	}
	.pbar li:first-child:after {
	  content: none;
	}
	.pbar li.active {
	  color: green;
	}
	.pbar li.active:before {
	  border-color: green;
	} 
	.pbar li.active + li:after {
	  background-color: green;
	}
	.application_thead{
		font-weight:bold; margin-bottom:5px;
	}
	.application_header{
		font-weight:bold; margin-bottom:20px; font-size:24px;
	}
	.application_tr{
	display:block; position:relative; overflow:auto; 
	}
	.application_td1{
	 float:left; width:35%;
	}
	.application_td{
	float:left;width:65%; color:#000088; font-weight:bold
	}
	.application_body{
	display:block; position:relative; overflow:auto; padding-left:5px; margin-bottom:50px; border:thin dotted;
	}
</style>
<div class="container">
  <ul class="pbar">
	<li class="<?php if(@$_SESSION["step"]=="" || strpos( "step1,2,3,4,5,6",@$_SESSION["step"]."" )>0   ){echo "active";}?>">Step 1</li>
	<li  class="<?php if(strpos( "step2,3,4,5,6",@$_SESSION["step"]."" )>0){echo "active";}?>">Step 2</li>
	<li  class="<?php if(strpos( "step4,5,6",@$_SESSION["step"]."" )>0){echo "active";}?>">Step 3</li> 
  </ul>
</div>
<br />
<br />
			<form class="cmxform form-horizontal " id="signupForm" method="post" action="" enctype="multipart/form-data">
				<div id="step1" style=" <?php if(@$_SESSION["step"]=="1" || @$_SESSION["step"]=="" ){echo "display:block";}else{echo "display:none";} ?>">
					<div style="padding-bottom:10px;">
						<center><h1 class="h3 mb-3 font-weight-normal" >Nature of Complaint</h1></center> 
					</div>
					<div class="form-group ">
						<label for="channel" class="control-label col-lg-3">Channel</label>
						<div class="col-lg-6">
							 <select class="form-control " name ="channel" id="channel"   >   
								 <option value="Walk in" <?php if(@$_POST["channel"]=="Walk in"){?> selected="selected" <?php } ?> >Walk in</option> 
								 <option value="Social Media" <?php if(@$_POST["channel"]=="Social Media"){?> selected="selected" <?php } ?> >Social Media</option> 
								 <option value="Media" <?php if(@$_POST["channel"]=="Media"){?> selected="selected" <?php } ?> >Media</option>
								 <option value="Telephone" <?php if(@$_POST["channel"]=="Telephone"){?> selected="selected" <?php } ?> >Telephone</option> 
								 <option value="Staff" <?php if(@$_POST["channel"]=="Staff"){?> selected="selected" <?php } ?> >Staff</option> 
							</select>
						</div>
					</div>
					<div class="form-group ">
						<label for="report_as" class="control-label col-lg-3">Reported as</label>
						<div class="col-lg-6">
							 <select class="form-control " name ="report_as" id="report_as" onchange="
							if(this.value=='On Behalf'){document.getElementById('onBehalf').style.display='block';}else{document.getElementById('onBehalf').style.display='none'}  if(this.value=='Self'){document.getElementById('contacts').style.display='block'}else{document.getElementById('contacts').style.display='none'}
							  "   >   
								 <option value="Self" <?php if(@$_POST["report_as"]=="Self"){?> selected="selected" <?php } ?> >Self Identified</option> 
								 <option value="Anonymous" <?php if(@$_POST["report_as"]=="Anonymous"){?> selected="selected" <?php } ?> >Anonymous</option> 
								 <option value="On Behalf" <?php if(@$_POST["report_as"]=="On Behalf"){?> selected="selected" <?php } ?> >On Behalf</option> 
							</select>
						</div>
					</div> 
					<div id="contacts" style=" <?php if(@$_POST["report_as"]=="Self" || @$_POST["report_as"]=="" ){echo "display:block";}else{echo "display:none";} ?>">
						<div class="form-group ">
							<label for="mobile" class="control-label col-lg-3">Mobile</label>
							<div class="col-lg-6">
								<input class="form-control " id="mobile" name="mobile" type="text"  value="<?php echo @$_POST["mobile"]; ?>"  >
							</div>
						</div>
						<div class="form-group ">
							<label for="email" class="control-label col-lg-3">E-mail</label>
							<div class="col-lg-6">
								<input class="form-control " id="email" name="email" type="text"  value="<?php echo @$_POST["email"]; ?>" >
							</div>
						</div> 
					</div>
					<div id="onBehalf" style=" <?php if(@$_POST["report_as"]=="On Behalf"  ){echo "display:block";}else{echo "display:none";} ?>">
						<div class="form-group ">
							<label for="on_behalf_of" class="control-label col-lg-3">On Behalf of</label>
							<div class="col-lg-6">
								<input class="form-control " id="on_behalf_of" name="on_behalf_of" type="text"  value="<?php echo @$_POST["on_behalf_of"]; ?>" >
							</div>
						</div> 
					</div>
					
					<div class="form-group ">
						<label for="report_type" class="control-label col-lg-3">Report Type</label>
						<div class="col-lg-6">
							 <select class="form-control " name ="report_type" onchange=""   >   
								 <option value="Complaint" <?php if(@$_POST["report_type"]=="Complaint"){?> selected="selected" <?php } ?> >Complaint</option> 
								 <option value="Report" <?php if(@$_POST["report_type"]=="Report"){?> selected="selected" <?php } ?> >Report</option>  
							</select>
						</div>
					</div>
					<script language="javascript">
						function validateStep1(){
							var report_as=document.getElementById("report_as").value;
							 
							if(report_as=="Self")
							{
								if(document.getElementById("mobile").value=="" && document.getElementById("email").value=="")
								{
									alert("To capture complaint for self identied complainant you must provide their mobile or email to continue");
									return false;
								}
							}else if(report_as=="On Behalf")
							{
								if(document.getElementById("on_behalf_of").value=="" )
								{
									alert("To capture complain reported on behalf of someone else you must provide name of the refered party");
									return false;
								}
							} 
							return true;
						} 
					</script>
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="step1Next" type="submit" onclick="return validateStep1();" style="width:30%; min-width:100px;">Next</button> 
						</div>
					</div>
				</div>
				<div id="step2" style=" <?php if(@$_SESSION["step"]=="2"   ){echo "display:block";}else{echo "display:none";} ?>">
					<div style="padding-bottom:10px;">
						<center><h1 class="h3 mb-3 font-weight-normal" >Complaint details</h1></center> 
					</div>
					<div class="form-group ">
						<label for="subject" class="control-label col-lg-3">Subject</label>
						<div class="col-lg-6">
							 <select class="form-control " name ="subject" id="subject" onchange="
							if(this.value=='Product'){document.getElementById('product').style.display='block';}else{document.getElementById('product').style.display='none'}  if(this.value=='Company'){document.getElementById('company').style.display='block'}else{document.getElementById('company').style.display='none'}
if(this.value=='KEBS Staff'){document.getElementById('staff').style.display='block'}else{document.getElementById('staff').style.display='none'}							
							  "   >   
								 <option value="Product" <?php if(@$_POST["subject"]=="Product"){?> selected="selected" <?php } ?> >Product</option> 
								 <option value="Company" <?php if(@$_POST["subject"]=="Company"){?> selected="selected" <?php } ?> >Company</option> 
								 <option value="KEBS Services" <?php if(@$_POST["subject"]=="KEBS Services"){?> selected="selected" <?php } ?> >KEBS Services</option>
								 <option value="KEBS Staff" <?php if(@$_POST["subject"]=="KEBS Staff"){?> selected="selected" <?php } ?> >KEBS Staff</option> 
							</select>
						</div>
					</div> 
					<div id="product" style=" <?php if(@$_POST["subject"]=="Product" || @$_POST["subject"]=="" ){echo "display:block";}else{echo "display:none";} ?>">
						<div class="form-group ">
							<label for="smark_number" class="control-label col-lg-3">SM# Number</label>
							<?php
							/* Tourism categories, the same list the app offers, held in
							   settings so staff can change them without a release. The
							   fields that stood here - S-Mark number, product name, staff
							   ID - came from the standards-body app this module was taken
							   from and have no column in this database. */
							?>
							<div class="form-group">
								<label>Category</label>
								<select class="form-control" name="complaint_type" id="complaint_type">
									<option value="">-- choose --</option>
									<?php foreach(complaint_categories() as $cc){ ?>
										<option value="<?php echo htmlspecialchars($cc); ?>" <?php echo @$_POST["complaint_type"]==$cc?"selected":""; ?>><?php echo htmlspecialchars($cc); ?></option>
									<?php } ?>
								</select>
							</div>
							<div class="form-group">
								<label>Booking reference <span style="font-weight:normal;color:#888;">(optional - leave blank if this is not about a trip)</span></label>
								<input class="form-control" id="reservationid" name="reservationid" type="text" value="<?php echo htmlspecialchars((string)@$_POST['reservationid']); ?>">
							</div>
					<div class="form-group ">
						<label for="complaint" class="control-label col-lg-3">Complaint</label>
						<div class="col-lg-6">
							<input class="form-control " id="complaint" name="complaint" type="text" value="<?php echo @$_POST["complaint"]; ?>" >
						</div>
					</div>
					<div class="form-group ">
						<label for="complaint_details" class="control-label col-lg-3">Complaint Details</label>
						<div class="col-lg-6">
							<textarea class="form-control " name="complaint_details" id="complaint_details" rows="5"><?php echo @$_POST["complaint_details"]; ?></textarea>
						</div>
					</div>
					<script language="javascript">
						function validateStep2(){
							var subject=document.getElementById("subject").value;
							 
							if(subject=="Product")
							{
								if(document.getElementById("smark_number").value=="" && document.getElementById("product_name").value=="")
								{
									alert("Please enter product name or SM# number to continue");
									return false;
								}
							}else if(subject=="Company")
							{
								if(document.getElementById("company_name").value=="" )
								{
									alert("Please enter company name to continue");
									return false;
								}
							} else if(subject=="KEBS Staff")
							{
								if(document.getElementById("staff_id_number").value=="" && document.getElementById("staff_name").value=="")
								{
									alert("Please enter staf name or id number to continue");
									return false;
								}
							} 
							if(document.getElementById("complaint_details").value=="" || document.getElementById("complaint").value=="")
							{
								alert("You must enter complaint title and details to continue");
								return false;
							}
							return true;
						} 
					</script>
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="step2Prev" type="submit" onclick="" style="width:30%; min-width:100px;">Previous</button> 
							<button class="btn btn-primary" name="step2Next" type="submit" onclick="return validateStep2();" style="width:30%; min-width:100px;">Next</button> 
						</div>
					</div>
				</div>
				
				
				<div id="step4" style=" <?php if(@$_SESSION["step"]=="4"   ){echo "display:block";}else{echo "display:none";} ?>"> 
					<div style="padding-bottom:10px;">
						<center><h1 class="h3 mb-3 font-weight-normal" >Evidence upload</h1></center> 
					</div>
					<div class="form-group ">
						<label for="complaint_details" class="control-label col-lg-3">Attach file</label>
						<div class="col-lg-6">
							<div style="margin-bottom:10px; margin-left:20px;" >
							<script language="javascript">
								function cloneAttachment()
								{   
									var file=document.getElementById("attachment").cloneNode(true);
									file.value = "";
									document.getElementById("supplier_attachment_cont").appendChild(file) 
								}
							</script>
								<input class=" form-control" id="attachment" name="attachment[]" type="file" style="margin-bottom:10px;" onchange="if(this.files[0].name ==''){document.getElementById('add_attachment').style.visibility='hidden';}else{if(document.getElementById('supplier_attachment_cont').childElementCount<=1)
							{document.getElementById('add_attachment').style.visibility='visible';}}"  >
								<div id="supplier_attachment_cont">  
								</div>
							</div>
							  
							<a class="zoomicon"  href="#" id="add_attachment" style=" visibility:hidden" onclick="this.style.visibility='hidden';cloneAttachment()">Add more attachments <i class="fa fa-plus"></i>   </a>
						</div>
					</div>
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="step4Prev" type="submit" onclick="" style="width:30%; min-width:100px;">Previous</button> 
							<button class="btn btn-primary" name="step4Next" type="button" onclick="
								document.getElementById('step5').style.display='block'; 
								document.getElementById('step4').style.display='none';
							"  style="background-color:#009900;width:30%; min-width:100px;">Next</button> 
						</div>
					</div>
				</div> 
				  <div id="step5" style=" <?php if(@$_SESSION["step"]=="5"   ){echo "display:block";}else{echo "display:none";} ?>"> 
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<div style="padding-bottom:10px;">
								<center><h1 class="h3 mb-3 font-weight-normal" >Complaint summary</h1></center> 
							</div>
							<div class="application_header"  >Verify your complaint</div> 
							<div class="application_body"  > 
								<div class="application_tr" style="color:#FF0000">Before submitting, please verify the details</div> 
							</div>
							<div class="application_thead" >Nature of Complaint</div>
							<div class="application_body"  > 
								<div class="application_tr"><div class="application_td1">Channel :</div> <div class="application_td" ><?php echo @$_POST["channel"]; ?></div></div>
								
								 <div class="application_tr"><div class="application_td1">Resported as :</div> <div class="application_td" ><?php  echo @$_POST["report_as"];  ?></div></div>
								 <?php  if(@$_POST["report_as"]=="Self"){  ?>
								 <div class="application_tr"><div class="application_td1">Mobile :</div> <div class="application_td" ><?php  echo @$_POST["mobile"];  ?></div></div>
								 <div class="application_tr"><div class="application_td1">Email :</div> <div class="application_td" ><?php  echo @$_POST["email"];  ?></div></div> 
								 <?php } ?>
								  <?php  if(@$_POST["report_as"]=="On Behalf"){  ?>
								 <div class="application_tr"><div class="application_td1">On behalf of :</div> <div class="application_td" ><?php  echo @$_POST["on_behalf_of"];  ?></div></div>
								 <?php } ?>
								 <div class="application_tr"><div class="application_td1">Report Type :</div> <div class="application_td" ><?php  echo @$_POST["report_type"];  ?></div></div>
							</div>
							
							<div class="application_thead" >Complaints details</div>
							<div class="application_body"  > 
								<div class="application_tr"><div class="application_td1">Subject :</div> <div class="application_td" ><?php echo @$_POST["subject"]; ?></div></div> 
								 <?php  if(@$_POST["subject"]=="Product"){  ?>
								 <div class="application_tr"><div class="application_td1">SM# Number :</div> <div class="application_td" ><?php  echo @$_POST["smark_number"];  ?></div></div>
								 <div class="application_tr"><div class="application_td1">Product Name :</div> <div class="application_td" ><?php  echo @$_POST["product_name"];  ?></div></div> 
								 <?php } ?>
								  <?php  if(@$_POST["subject"]=="Company"){  ?>
								 <div class="application_tr"><div class="application_td1">On behalf of :</div> <div class="application_td" ><?php  echo @$_POST["company_name"];  ?></div></div>
								 <?php } ?>
								 <?php  if(@$_POST["subject"]=="KEBS Staff"){  ?>
								 <div class="application_tr"><div class="application_td1">Staff ID Number :</div> <div class="application_td" ><?php  echo @$_POST["staffid"];  ?></div></div>
								 <div class="application_tr"><div class="application_td1">Staff Names :</div> <div class="application_td" ><?php  echo @$_POST["staff_name"];  ?></div></div>
								 <?php } ?>
								 <div class="application_tr"><div class="application_td1"><?php  echo @$_POST["report_type"];  ?> :</div> <div class="application_td" ><?php  echo @$_POST["complaint"];  ?></div></div>
								 <div class="application_tr"><div class="application_td1"><?php  echo @$_POST["report_type"];  ?> Details :</div> <div class="application_td" ><?php  echo @$_POST["complaint_details"];  ?></div></div>
							</div>
						</div>
					</div>
					
					<div class="form-group">
						<div class="col-lg-offset-3 col-lg-6">
							<button class="btn btn-primary" name="step5Prev" type="button" onclick=" 
								document.getElementById('step5').style.display='none'; 
								document.getElementById('step4').style.display='block';
							"  style="width:30%; min-width:100px;">Previous</button> 
							<button class="btn btn-primary" name="addComplaints" type="submit"  style="background-color:#009900;width:30%; min-width:100px;">Submit</button> 
						</div>
					</div>
				</div>  
			</form>
		</div>
	</div>
	</div>
</div>


</section>