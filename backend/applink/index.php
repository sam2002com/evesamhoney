<?php
 	$host=@$_SERVER['HTTP_HOST'];
	$uri=@$_SERVER['REQUEST_URI']; 
	$proto=@$_SERVER['SERVER_PROTOCOL']; 
	$temp=explode("/",$proto);
	$url= "https://".$host.$uri."indexed.php";  
	$curl = curl_init();
	curl_setopt($curl, CURLOPT_URL, $url);
	curl_setopt($curl, CURLOPT_RETURNTRANSFER, true); 
	curl_setopt($curl,CURLOPT_CONNECTTIMEOUT ,60);
	curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, 0);
	curl_setopt($curl, CURLOPT_SSL_VERIFYHOST, 0); 
	$curl_response = curl_exec($curl); 
	echo $curl_response;
	exit;
?>

