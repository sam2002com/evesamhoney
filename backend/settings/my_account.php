<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">CHANGE PASSWORD</h2>
	<div class="panel-body">
	<br />
	<br />
	
	<?php

	$currentpass = fetchValue_query("select password from client where id='".@$_SESSION['myid']."'",0);
	 
	if(isset($_POST['updatepassword']))
	{

		$oldpass = $_POST['oldpass'];
		$newpass = $_POST['newpass'];
		$confirmpass = $_POST['confirmpass'];
		
		if(empty($oldpass) || empty($newpass) || empty($confirmpass))
		{
			echo "<center><font color=red>*All Fields are Mandatory</font></center>";
		}
		else
		{ 
			if(!password_check($oldpass, $currentpass, @$_SESSION['myid']))
			{
			   echo "<center><font color=red>*Old password input is wrong</font></center>";	
			}
			else if($newpass != $confirmpass)
			{
			   echo "<center><font color=red>*New password and Confirm password do not match</font></center>";	
			}
			else
			{
				$newpassword =  string_sanitize(password_make($newpass));
				fetchValue_query("update client set password='$newpassword' where id='".@$_SESSION['myid']."'","");
				echo "<center><font color=green>*The user password has been updated successfully</font></center>";
				?>
				<script language="javascript"> 
					alert("The user password has been updated successfully");
					document.location="<?php echo $homepage; ?>";
				</script>
				
				<?php	
			} 
		}
	}
	
	?>
	
<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
<div class="form-group ">
	<label for="oldpass" class="control-label col-lg-3">Old password</label>
	<div class="col-lg-6">
		<input class=" form-control" id="oldpass" name="oldpass" value="" type="password" required="">
	</div>
</div>
<div class="form-group ">
	<label for="newpass" class="control-label col-lg-3">New password</label>
	<div class="col-lg-6">
		<input class=" form-control" id="newpass" name="newpass" value="" type="password" required="">
	</div>
</div>
<div class="form-group ">
	<label for="confirmpass" class="control-label col-lg-3">Confirm password</label>
	<div class="col-lg-6">
		<input class=" form-control" id="confirmpass" name="confirmpass" value="" type="password" required="">
	</div>
</div>

<div class="form-group">
	<div class="col-lg-offset-3 col-lg-6">
		<button class="btn btn-primary" name="updatepassword" type="submit">UPDATE PASSWORD</button>
		<button class="btn btn-default" type="reset">RESET</button>
	</div>
</div>
</form>



</div>
</div>


</section>