<?php   
require_once("../include/dbinfo.inc.php");  
require_once("../include/admin.func.php");
//echo   $_POST['rid'] ."<<here";exit;
$rid = @$_POST['rid'];
$act="get_settings";
if(!empty($rid))
{ 
	$authdata = json_decode($rid, TRUE); 
	 
	if(@$authdata['do']=="save_settings"){ 
		$settings= @$authdata['settings']; 
		$value= @$authdata['value'];
		$dup=@fetchValue_query("SELECT count(1) FROM `settings` where settings='$settings'",0);
		if((int)$dup>0){  
			@fetchValue_query("update `settings` set value='$value' where settings='$settings'","");
			echo "Ok";
		}else{
			echo "NotOk";
		}
	}else{
		$settings= @$authdata['settings'];  
		$value=@fetchValue_query("SELECT value FROM `settings` where settings='$settings'",0);
		echo "$value"; 
	}
	   
}  
?>