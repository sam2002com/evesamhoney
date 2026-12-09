<?php
ob_start();
require_once("include/admin.func.php");
require_once("include/dbinfo.inc.php"); 
//If the HTTPS is not found to be "on"



if(!isset($_SERVER["HTTPS"]) || $_SERVER["HTTPS"] != "on")
{
    //Tell the browser to redirect to the HTTPS URL.
    //header("Location: https://" . $_SERVER["HTTP_HOST"] . $_SERVER["REQUEST_URI"], true, 301);
    //Prevent the rest of the script from executing.
    //exit;
}
session_start(); 


$con= connect_DB();

disablecache();

 /*if (@$_SESSION["login_otp"]=="") {
	session_unset();
	$_SESSION['myid'] = '';
	$_SESSION['names'] = '';
	$_SESSION['email'] = '';
	$_SESSION['mobile'] = '';
	$_SESSION['roleid'] = '';
	$_SESSION['CREATED'] = '';
	$_SESSION['logged'] = '';
	session_destroy();
} */
//ob_start();

$title=fetchValue_query("select value from settings where settings='title'","0");
if(@$title=="")
{
	$title="Pettycash Master";
} 

?>


<!DOCTYPE html>
<head>
<link rel="icon" href="images/favicon.png" size="16x16">
<link rel="icon" href="images/favicon.png" size="32x32">
<link rel="icon" href="images/favicon.png" size="96x96">
<title><?php echo $title; ?></title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<script type="application/x-javascript"> addEventListener("load", function() { setTimeout(hideURLbar, 0); }, false); function hideURLbar(){ window.scrollTo(0,1); } </script>
<link rel="stylesheet" href="css/bootstrap.min.css" >
<link href="css/style.css?<?php echo "r=".time();?>" rel='stylesheet' type='text/css' />
<link href="css/style-responsive.css" rel="stylesheet"/>
<link href='//fonts.googleapis.com/css?family=Roboto:400,100,100italic,300,300italic,400italic,500,500italic,700,700italic,900,900italic' rel='stylesheet' type='text/css'>
<link rel="stylesheet" href="css/font.css" type="text/css"/>
<link href="css/font-awesome.css" rel="stylesheet"> 
<script src="js/jquery2.0.3.min.js"></script>
</head>
<body style="background:#F8F9FA">


<?php
if (   @$_REQUEST["act"]=="confirm")
{ 
	if(@$_SESSION["loggedin"]!=1){
		session_destroy();
		header("location:remove_account.php") ;
		exit;
	}	 
?>
<div> 
	<div class="log-w3">
		
		<div class="w3layouts-main"> 
			<div class="login-layout" id="login_panel">
				<h2><a href="index.php"><img title="Attendance Master" src="images/logo_login.png" width="250"></a></h2>
		<center><h3>Confirm account deletion</h3></center>
		<br />
		<h4>We are sad to see you go,<br />Before you leave, please contact us though your app and share the reason for leaving, we would love to keep you as our customer as we ensure you enjoy our services</h4> 
		<br />
		<center><h3><?php  echo "Delete code: ".@$_SESSION["login_otp"]; ?></h3></center>
		<?php
		if(isset($_POST['btndelete']))
		{  
			 
			if(@$_SESSION["login_otp"]==@$_POST['otp'])
			{
				$rs_  = fetchValue_query("delete from client where email='".@$_SESSION['email']."' ","");
				?> 
				<script language="javascript">
					alert("your account has been deleted.");
					document.location="remove_account.php";
				</script>
				<?php
		     	session_destroy();
				//header("location:remove_account.php"); 
				exit;
			 }else{
				echo "<center><font color=red>*Invalid delete code, please type the code correctly</font></center>";
			}
		}
			
			?>
				<form action="" method="post">
				<input type="text" class="ggg" name="otp" placeholder="Enter delete code" required=""> 
				 	<input type="submit" value="Delete" name="btndelete">
				</form> 
			</div>
		</div>
	</div>
</div>

<?php
} 
else
{
	 
?>
 <div class="log-w3">
		
		<div class="w3layouts-main"> 
			<div class="login-layout" id="login_panel">
				<h2><a href="index.php"><img title="Pettycash Master" src="images/logo_login.png" width="250"></a></h2>
		<center><h3>Remove your account</h3></center>
		 	<?php
				if(isset($_POST['login']))
				{
				
				   $PhoneNo = $_POST['username'];
				   $password = $_POST['password'];
				   
				   if(empty($PhoneNo) || empty($password))
				   {
					   echo "<center><font color=red>*All Fields are Mandatory</font></center>";
				   }
				   else
				   {
						$PhoneNo = stripslashes($PhoneNo);
						$PhoneNo = mysqli_real_escape_string($con, $PhoneNo);
					   
						$password  = hash('sha256', $password);		
						
						   
						$user  = fetchValue_array("select * from  client where email='$PhoneNo' and password='$password'  ");
						 
						
						if(sizeof($user)==1)
						{ 
							 
							$_SESSION['myid'] = $user[0][0];
							$_SESSION['email'] = $user[0][5];
							$_SESSION["login_otp"]="".ActivationCode()."";
							 
							$_SESSION['loggedin'] = 1;
							header("location:remove_account.php?act=confirm");
							exit;
							 
						}else{
							echo "<br /><br /><center><font color=red>Invalid username or password.<br />Please note that you can also use the App to delete your account or reset your password</font></center>";
						}
							 
				   }
				} 
				
				?>
				<form action="" method="post">
					<input type="text" class="ggg" name="username" placeholder="Username/ Email" required="">
					<input type="password" class="ggg" name="password" placeholder="password" required="">
					 
						<div class="clearfix"></div>
						<input type="submit" value="Login" name="login">
				</form> 
		
			</div>
	</div>
</div>
<?php
}
?>


<script src="js/bootstrap.js"></script>
<script src="js/jquery.dcjqaccordion.2.7.js"></script>
<script src="js/scripts.js"></script>
<script src="js/jquery.slimscroll.js"></script>
<script src="js/jquery.nicescroll.js"></script>
<!--[if lte IE 8]><script language="javascript" type="text/javascript" src="js/flot-chart/excanvas.min.js"></script><![endif]-->
<script src="js/jquery.scrollTo.js"></script>
</body>
</html>
<?php
ob_end_flush() ;
?>
