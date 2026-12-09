<?php
ob_start();
require_once __DIR__."/include/session_harden.php";
session_start();  
require_once("include/dbinfo.inc.php");  
require_once("include/admin.func.php");
$contained=true;
if(!function_exists("is_allowed"))
{
	header("location:setup_error.php");
	exit;
}
if(@$_SESSION["usertype"]=="director")
{
	require_once("dashboard.php");
}else if(@$_SESSION["usertype"]=="staff")
{
	require_once("dashboard.php");
}  else{
	header("location:login.php");
}
?>
