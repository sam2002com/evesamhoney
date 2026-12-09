<?php
	$sid=@$_REQUEST["sid"]; 
	if($sid=="")
	{	$uid = $_SESSION['myid'];
		$data= fetchValue_array("select names,mobile,app_code from  users where id='$uid'");
		$profiles=$data [0]; 
		$str_title="STAFF APP JOIN CODE";
	}else
	{
		$data= fetchValue_array("select names,mobile,app_code  from  staff where id='$sid'");
		$profiles=$data [0]; 
		$str_title="USER APP JOIN CODE";
	}
?>
<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head"><?php echo $str_title; ?></h2>
	<div class="gallery-grids">
	
	 
<div  class="panel-body">
<div  class="form">

<?php
	if($sid=="")
	{
		 if(@$_REQUEST['do'] == 'gencode')
		{	 
			$id = @$_SESSION['myid']; 
			$join_code=	"U".@$id."-". ActivationCode();
			$rs_update = fetchValue_query("update  users set app_code='$join_code' where id='$id' ",""); 
			header("location:home.php?act=profile");
			exit;
		}
	}else
	{
		if(@$_REQUEST['do'] == 'gencode')
		{ 
			$join_code=	"S".@$sid."-". ActivationCode();
			$rs_update = fetchValue_query("update  staff set app_code='$join_code' where id='$sid' ",""); 
			header("location:home.php?act=profile&sid=$sid");
			exit;
		} 
	}

?>

<form class="cmxform form-horizontal " id="signupForm" method="post" action="">
<div class="form-group ">
	<label for="names" class="control-label col-lg-3">Names</label>
	<div class="col-lg-6">
		<input class=" form-control" id="names" name="names" value="<?php echo $profiles[0]; ?>" type="text"  readonly="1">
	</div>
</div>
 
 
<div class="form-group ">
	<label for="email" class="control-label col-lg-3">Phone</label>
	<div class="col-lg-6">
		<input class="form-control " id="phone" name="phone"  value="<?php echo $profiles[1]; ?>" type="text" readonly="1">
	</div>
</div>

<div class="form-group ">
	<label for="email" class="control-label col-lg-3">App code</label>
	<div class="col-lg-6" style="font-size:24px; font-weight:bold;">
		<?ph

	</div>
p echo $profiles[2]; ?> <a href="home.php?act=profile&do=gencode<?php if(@$sid!=""){echo "&sid=$sid";}?>">&nbsp; <img src="images/refresh.png" alt="Refresh join code" /></a>
	</div>
</div> 
<div class="form-group ">
	<label for="email" class="control-label col-lg-3">Scan this QRCode with AMS App</label> 
	<div class="col-lg-6" style="text-align:center; vertical-align:middle; border:thin dotted; height:200px;">
		<img src="applink/getQRCode.php" height="100%;"  /> 
	</div>
</div>  
<div class="form-group">
	<div class="col-lg-offset-3 col-lg-6">
		<button class="btn btn-primary" name="updateStaff" type="button" onclick="document.location='home.php'">Close</button> 
	</div>
</div>

 
</form>

</div>
</div> 
</div>


</section>