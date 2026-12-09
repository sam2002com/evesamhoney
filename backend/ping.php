<?php
/*ob_start();
session_start();

require_once("settings/include/dbinfo.inc.php");  
require_once("settings/include/admin.func.php");

$date=date("d-m-Y");
$time=date("H:i:s");

$t = time();
$t0 = @$_SESSION['CREATED'];
$diff = $t - $t0;
if ($diff > 7800|| !isset($t0)) {          //log off after being idle for 30 minutes or trying to log illegally
	session_unset();
	session_destroy();
 	header("location:index.php");
	exit();
}
else {
	$_SESSION['time'] = time();
}

if ( $_SESSION['logged'] != 1  ) { // There was no session found!
	session_unset();
	session_destroy();
 	header("location:index.php");
	exit(); // Stops the rest of the script.
}
unset($_SESSION['CREATED']);
$_SESSION['CREATED']=time();*/

$ip =   @$_GET["p"];
if(@$ip!="")
{
	exec("ping -n 3 $ip", $output, $status);
	$test=json_encode($output);
	if($test!="")
		{
		if(strpos( $test,"Lost = 0 (0% loss)")>0 )
		{
			echo "up";
		}else{
			echo "down";
		}
	}
}else{
	echo "down";
}

?>
