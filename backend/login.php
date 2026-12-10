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
	$title="Production Master";
} 

?>


<!DOCTYPE html>
<head>
<link rel="icon" href="images/favicon.ico" sizes="16x16 32x32 48x48">
<link rel="apple-touch-icon" href="images/apple-touch-icon.png">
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
<link href="css/honeycomb.css?v=2" rel="stylesheet"/> 
<script src="js/jquery2.0.3.min.js"></script>
</head>
<body class="hero-image" >


<?php
if (@$_REQUEST['act'] == 'forgot')
{
?>
<div>
	
	<div class="log-w3">
		
		<div class="w3layouts-main"> 
			<div class="login-layout" id="login_panel">
				<h2><a href="index.php"><img title="Production Master" src="images/logo_login.png" width="250"></a></h2>
		<center><h3>Forgot password</h3></center>
		<?php
		if(isset($_POST['forgotpass']))
		{ 
		   $username = @$_POST['username']; 
		   if(empty($username))
		   {
			   echo "<center><font color=red>*Please Enter your Email</font></center>";
		   }
		   else
		   {
			   $username = stripslashes($username);
			   $username = mysqli_real_escape_string($con, $username); 
			   $check = fetchValue_query("select count(1) from client where email='$username'",0 );  
			   if((int)$check == 0)
			   {
					echo "<center><font size=3 color=red>*User with provided email does not exist</font></center>";
			   }
			   else
			   {
			   		
					$id = fetchValue_query("select id from  client where email='$username'",0 ); 
					$mobile = fetchValue_query("select mobile from client where email='$username'",0 ); 
					$newpass =   "p".@$id. ActivationCode(); 
					$password  = string_sanitize(password_make($newpass));	
					$rs=fetchValue_query("update client set password='$password' where id='$id'","");
					
					proc_log("",$id,"Requested password reset and OTP sent to $mobile","password reset"); 
					 
					$clienttype=fetchValue_query("select client_type from client where id='$id'",0);  
					if($clienttype=="director"){
						$ownerid=$id;
					}else{
						$thebranchid=fetchValue_query("select branchid from client where  id='$id'",0);
						$ownerid=fetchValue_query("SELECT clientid FROM `branch` where id='$thebranchid'",0);
					}
					$curl_response = sendSMS($mobile,"Your new password is: $newpass please login and reset","$ownerid");  
					 
					 
					 
					//$temp=@json_decode($curl_response,t);
					if(strpos($curl_response,"Message successfully queued!")>0)
					{
						?>
						<script language="javascript">
							alert("Your new password has been sent to you");
							document.location="<?php echo "login.php" ?>";
						</script>
						<?php
						exit; 
					}else
					{
						?>
						<script language="javascript">
							alert("System error. password was not sent, try again later <?php echo $curl_response; ?>");
							document.location="<?php echo "login.php?act=forgot" ?>";
						</script>
						<?php 
					} 
			   }
			   
		   }
		   
		}
			
			?>
				<form action="" method="post">
				<input type="text" class="ggg" name="username" placeholder="Enter your email" required=""> 
				 	<input type="submit" value="Submit" name="forgotpass">
				</form>
				<p>&nbsp;<a href=#></a></p>
				<p>Already Registered ?<a href="login.php">Login</a></p>
			</div>
	</div>
</div>

<?php
}else if (@$_SESSION["login_otp"]!="" &&  @$_REQUEST["act"]=="verify")
{ 
	 
?>
<div> 
	<div class="log-w3">
		
		<div class="w3layouts-main"> 
			<div class="login-layout" id="login_panel">
				<h2><a href="index.php"><img title="Production Master" src="images/logo_login.png" width="250"></a></h2>
		<center><h3>Enter login OTP from your phone</h3></center>
		<?php
		if(isset($_POST['btnotp']))
		{  
			if(@$_SESSION["login_otp"]==@$_POST['otp'])
			{
		     	$_SESSION['production_logged'] = 1;
				header("location:home.php");
				$_SESSION["login_otp"]="";
				exit;
			 }else{
				echo "<center><font color=red>*Invalid OTP, please check your phone</font></center>";
			}
		}
			
			?>
				<form action="" method="post">
				<input type="text" class="ggg" name="otp" placeholder="Enter your Login OTP" required=""> 
				 	<input type="submit" value="Submit" name="btnotp">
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
<div>
	
	<div class="log-w3">
		
		<div class="w3layouts-main"> 
			<div class="login-layout" id="login_panel">
				<h2><a href="index.php"><img title="Production Master" src="images/logo_login.png" width="250"></a></h2>
				<center><h1 class="h3 mb-3 font-weight-normal">Please sign in</h1></center>
				<?php
				if(isset($_POST['login']))
				{
				
				   $PhoneNo = $_POST['PhoneNo'];
				   $password = $_POST['password'];
				   
				   if(empty($PhoneNo) || empty($password))
				   {
					   echo "<center><font color=red>*All Fields are Mandatory</font></center>";
				   }
				   else
				   {
						$PhoneNo = stripslashes($PhoneNo);
						$PhoneNo = mysqli_real_escape_string($con, $PhoneNo);
					   
						/* Checked in PHP below rather than inside the query: a modern hash
						   is salted, so two hashes of one password differ and an
						   equality match could never succeed. */		
						
						   
						$user  = fetchValue_array("select * from  client where email='$PhoneNo'  ");
						if(sizeof($user)==1 && !password_check($password, @$user[0][6], @$user[0][0])){
							/* Same outcome as a row that never matched, so a wrong
							   password and an unknown address stay indistinguishable. */
							$user = array();
						}
						 
						
						if(sizeof($user)==1)
						{
							/* The staff portal and the tourist app share the `client` table, and
							   this query never asked which kind of account it had just matched.
							   A tourist signing in here landed on home.php, where is_allowed()
							   correctly emptied the menu but the dashboard tiles still rendered:
							   booking pipeline, complaint counts and revenue per currency, because
							   'dashboard' is always allowed and a tile prints its number before it
							   checks permission. Tourists belong on the tourist site. */
							if(in_array((string)$user[0][7],array("tourist"),true))
							{
								echo "<center><font color=red>*This login is for staff. Please sign in on the traveller site.</font></center>";
							}
							else
							{
							//$rows = mysql_fetch_array($loguser);
							 
							$_SESSION['myid'] = $user[0][0];
							$_SESSION['username'] = $user[0][5];
							$_SESSION['names'] = $user[0][1];
							$_SESSION['mobile'] = $user[0][3];
							$_SESSION['roleid'] = $user[0][7];
							$_SESSION['CREATED'] = time();
							session_regenerate_id(true);
							//$_SESSION['virginia_coach_logged'] = 1; // Sets the session; 
							$_SESSION["rights"]=$user[0][12]; 
							$_SESSION["usertype"]=$user[0][7];    
							if($_SESSION["usertype"]=="director"){
								$_SESSION["ownerid"]= $user[0][0]; 
								$_SESSION["company_name"]="";
								$_SESSION["companyid"]="";
								$_SESSION["branchid"]=""; 
								$_SESSION["branch_name"]="";
							}else if($_SESSION["usertype"]=="codirector"){
								$thecompanyid=fetchValue_query("SELECT companyid FROM `client_company` where clientid='$user[0][0]'",0);
								$_SESSION["ownerid"]=fetchValue_query("SELECT clientid FROM `company` where id='$thecompanyid'",0); 
								$_SESSION["company_name"]="";
								$_SESSION["companyid"]="";
								$_SESSION["branchid"]=""; 
								$_SESSION["branch_name"]="";
							}else{
								$thebranchid=$user[0][11]; 
								$_SESSION["ownerid"]=fetchValue_query("SELECT clientid FROM `branch` where id='$thebranchid'",0);
								$_SESSION["company_name"]=fetchValue_query("select name from company where clientid='".$_SESSION["ownerid"]."'  ",0);
								$_SESSION["companyid"]=fetchValue_query("select id from company where clientid='".$_SESSION["ownerid"]."'  ",0);
								$_SESSION["branchid"]=$user[0][11]; 
								$_SESSION["branch_name"]=fetchValue_query("select name from branch where id='".$user[0][11]."'  ",0);
							} 
							
							
							//print_r($_SESSION);
							//proc_log("","",@$_SESSION['names']." logged in and OTP sent to ".@$_SESSION['mobile']."","login");
							
							if(@$_SERVER['HTTP_HOST']=="localhost")
							{
								$_SESSION['tour_logged'] = 1;
								header("location:home.php");
								exit;
							}else
							{
								$_SESSION['tour_logged'] = 1;
								header("location:home.php");
								exit;
							} 
							}
						}else  
						{
						   echo "<center><font color=red>Invalid username or password, please enter correct email and password</font></center>";
						}
							 
				   }
				}
				
				?>
				<form action="" method="post">
					<input type="text" class="ggg" name="PhoneNo" placeholder="Phone Number/Username/Id number" required="">
					<input type="password" class="ggg" name="password" placeholder="password" required="">
					<span style="width:200px"><a href="login.php?act=forgot">Forgot password?</a> </span> 
						<div class="clearfix"></div>
						<input type="submit" value="Sign In" name="login">
				</form> 
				 
			</div> 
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
