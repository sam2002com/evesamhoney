<?php
 
	if(@$_REQUEST["t"]=="d"){
		$title="ADD DATACAPTURE USER"; 
		$prev_act="view-client-datacapture";
	}else if(@$_REQUEST["t"]=="b"){
		$title="ADD DRIVER"; 
		$prev_act="view-client-driver";
	} else if(@$_REQUEST["t"]=="f"){
		$title="ADD CONDUCTOR"; 
		$prev_act="view-client-conductor";
	} else if(@$_REQUEST["t"]=="s"){
		$title="ADD STAGE OPERATOR"; 
		$prev_act="view-client-stage-operator";
	}else if(@$_REQUEST["t"]=="di"){
		$title="ADD DIRECTOR"; 
		$prev_act="view-client-director";
	}else if(@$_REQUEST["t"]=="h"){
		$title="ADD TOUR GUIDE"; 
		$prev_act="view-client-host";
	}else{
		$title="ADD CLIENT";
		$prev_act="view-client-conductor";
	}
	//$clientmobile=fetchValue_query("select mobile from client where id='$clientid'","0");
?>
<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head"><?php echo $title;?></h2>
	<div class="gallery-grids">
	<div class="panel-body">
		<div class="form">
		<?php
		if(isset($_POST['addClient']))
		{
			
			$names = @$_POST['names']; 
			$idnumber = @$_POST['idnumber'];
			$deviceid="";
			$password = @$_POST['password'];
			$confirm_password = @$_POST['confirm_password'];								 
			$mobile = @$_POST['mobile']; 
			$email = @$_POST['email'];
			$freelicenseperiod= "0";// @$_POST['freelicenseperiod'];
			$dated=date("d/m/Y");
			$app_code ="";   
			$appcode=""; 
			$countyofoperation= @$_POST['countyofoperation'];
			$county= @$_POST['countyofoperation'];
			$capture_market=isset($_POST['capture_market'])?"1":"0";
			$add_driver=isset($_POST['add_driver'])?"1":"0";
			$add_datacapture=isset($_POST['add_datacapture'])?"1":"0";
			$add_conductor=isset($_POST['add_conductor'])?"1":"0";
			$view_all_capture=isset($_POST['view_all_capture'])?"1":"0";
			 
			if(@$_REQUEST["t"]=="d"){
				$client_type="datacapture";
				$regfee = "0";
				$monthlyfee = "0";  
			}else if(@$_REQUEST["t"]=="b"){
				$client_type="driver";
				$regfee = "0";
				$monthlyfee = "0";  
			} else if(@$_REQUEST["t"]=="f"){
				$client_type="conductor";
				$regfee = "0";
				$monthlyfee = "0";  
			}else if(@$_REQUEST["t"]=="s"){
				$client_type="stage operator";
				$regfee = "0";
				$monthlyfee = "0";  
			}else if(@$_REQUEST["t"]=="di"){
				$client_type="director";
				$regfee = "0";
				$monthlyfee = "0";  
			}else if(@$_REQUEST["t"]=="h"){
				$client_type="host";
				$regfee = "0";
				$monthlyfee = "0";  
			}else{
				$client_type="conductor";
				$regfee ="0";// @$_POST['regfee'];
				$monthlyfee ="0";// @$_POST['monthlyfee']; 
			}
			
			if(empty($names)  || empty($email) || empty($password) || empty($mobile) || empty($idnumber) || empty($countyofoperation) )
			{
				echo "<center><font color=red>All fields are Mandatory</font></center>";
			}
			else if($password != $confirm_password)
			{
				echo "<center><font color=red>The two entered password inputs do not Match</font></center>";
			}
			else
			{
				$check = fetchValue_query("select count(1) from client where email='$email'","0");   
				if((int)$check == 0 )
				{
					$password = string_sanitize(password_make($password));  
					$rs_=fetchValue_query("INSERT INTO `client` 
					(`id`, `names`, `deviceid`, `mobile`, `date_created`, `email`, `password`, `client_type`, `pointqr`, `status`, `companyid`, `branchid`, `rights`, `sectionid`, `extension`, `role`) VALUES 
					(NULL, '$names', '', '$mobile', '$dated', '$email', '$password', '$client_type', '', '0', '', '', '', '', '', '');",""); 
					
					
					$clientid=fetchValue_query("select id from client where email='$email' and mobile='$mobile' ","0");
					  
					 
					header("location:home.php?act=$prev_act"); 
					exit;
					
				}
				else
				{
					echo "<center><font color=red>The client already exist</font></center>";
				}
				
				
			}
		}
		
		?>
		<div class="form-group">
			<div class="col-lg-offset-0 col-lg-1">
				<button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=<?php echo $prev_act; ?>'">Back</button></div>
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
					<label for="idnumber" class="control-label col-lg-3">ID Number</label>
					<div class="col-lg-6">
						<input class=" form-control" id="idnumber" name="idnumber" type="text" value="<?php echo @$_REQUEST["idnumber"]; ?>" required=""   >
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
					<label for="password" class="control-label col-lg-3">password</label>
					<div class="col-lg-6">
						<input class="form-control " id="password" name="password" type="password" value="<?php echo @$_REQUEST["password"]; ?>" required="">
					</div>
				</div>
				<div class="form-group ">
					<label for="confirm_password" class="control-label col-lg-3">Confirm password</label>
					<div class="col-lg-6">
						<input class="form-control " id="confirm_password" name="confirm_password" value="<?php echo @$_REQUEST["confirm_password"]; ?>" type="password" required="">
					</div>
				</div> 
				<!--<div class="form-group ">
					<label for="regfee" class="control-label col-lg-3">Registration fee</label>
					<div class="col-lg-6">
						<input class="form-control " id="regfee" name="regfee" type="text"   value="<?php  //echo @$_REQUEST["regfee"]; ?>"    >
					</div>
				</div> 
				<div class="form-group ">
					<label for="monthlyfee" class="control-label col-lg-3">Monthly fee</label>
					<div class="col-lg-6">
						<input class="form-control " id="monthlyfee" name="monthlyfee" type="text"   value="<?php //echo @$_REQUEST["monthlyfee"]; ?>"    >
					</div>
				</div> 
				<div class="form-group ">
					<label for="monthlyfee" class="control-label col-lg-3">Free license period (days)</label>
					<div class="col-lg-6">
						<input class="form-control " id="freelicenseperiod" name="freelicenseperiod" type="text"   value="<?php  /*if(@$_REQUEST["freelicenseperiod"]!=""){echo @$_REQUEST["freelicenseperiod"];}else if (@$_REQUEST["t"]=="d"){echo "0"; }else if(@$_REQUEST["t"]=="b"){echo fetchValue_query("select value from settings where settings='driver_freelicenseperiod'",0); }else if(@$_REQUEST["t"]=="f"){echo fetchValue_query("select value from settings where settings='conductor_freelicenseperiod'",0); }*/ ?>"    >
					</div>
				</div> -->
				<div class="form-group ">
					<label for="countyofoperation" class="control-label col-lg-3">County of operation</label>
					<div class="col-lg-6">
					<select class="form-control " name ="countyofoperation"    >
						<option value="" >Select a county</option> 
						<?php
						$counties=array("Baringo","Bomet","Bungoma","Busia","Elgeyo-Marakwet","Embu","Garissa","Homa Bay","Isiolo","Kajiado","Kakamega","Kericho","Kiambu","Kilifi","Kirinyaga","Kisii","Kisumu","Kitui","Kwale","Laikipia","Lamu","Machakos","Makueni","Mandera","Marsabit","Meru","Migori","Mombasa","Muranga","Nairobi","Nakuru","Nandi","Narok","Nyamira","Nyandarua","Nyeri","Samburu","Siaya","Taita-Taveta","Tana River","Tharaka-Nithi","Trans Nzoia","Turkana","Uasin Gishu","Vihiga","Wajir","West Pokot");
						for($x=0;$x<47;$x++)
						{
							?>
							<option value="<?php echo $counties[$x]; ?>" <?php if(@$_REQUEST["countyofoperation"]==$counties[$x]){?> selected="selected" <?php } ?> ><?php echo $counties[$x]; ?></option> 
							<?php
						}
						?>
					</select>
						 
					</div>
				</div> 
			  	<?php if(@$_REQUEST["t"]=="d"){?>
			  	<div class="form-group ">
					<label for="capture_market" class="control-label col-lg-3">Update fare</label>
					<div class="col-lg-6">
						<input  style="vertical-align:middle; font-size:16px" type="checkbox" id="capture_market" name="capture_market" <?php if( @$_REQUEST["capture_market"]=="1"){echo "checked=\"checked\"";} ?>    /> 
					</div>
				</div>
				<div class="form-group ">
					<label for="add_driver" class="control-label col-lg-3">Add driver</label>
					<div class="col-lg-6">
						<input  style="vertical-align:middle; font-size:16px" type="checkbox" id="add_driver" name="add_driver" <?php if( @$_REQUEST["add_driver"]=="1"){echo "checked=\"checked\"";} ?>    />  
					</div>
				</div>
				<div class="form-group ">
					<label for="add_datacapture" class="control-label col-lg-3">Add datacapture</label>
					<div class="col-lg-6">
						<input  style="vertical-align:middle; font-size:16px" type="checkbox" id="add_driver" name="add_datacapture" <?php if( @$_REQUEST["add_datacapture"]=="1"){echo "checked=\"checked\"";} ?>    />  
					</div>
				</div>
				<div class="form-group ">
					<label for="add_conductor" class="control-label col-lg-3">Add conductor</label>
					<div class="col-lg-6">
						<input  style="vertical-align:middle; font-size:16px" type="checkbox" id="add_conductor" name="add_conductor" <?php if( @$_REQUEST["add_conductor"]=="1"){echo "checked=\"checked\"";} ?>    />  
					</div>
				</div>
				<div class="form-group ">
					<label for="view_all_capture" class="control-label col-lg-3">View all datacapture</label>
					<div class="col-lg-6">
						<input  style="vertical-align:middle; font-size:16px" type="checkbox" id="view_all_capture" name="view_all_capture" <?php if( @$_REQUEST["view_all_capture"]=="1"){echo "checked=\"checked\"";} ?>    />  
					</div>
				</div>
				<?php } ?>
	
				<div class="form-group">
					<div class="col-lg-offset-3 col-lg-6">
						<button class="btn btn-primary" name="addClient" type="submit">Save</button>
						<button class="btn btn-default" type="reset">Reset</button>
					</div>
				</div> 
			</form>
		</div>
	</div>
	</div>
</div>


</section>