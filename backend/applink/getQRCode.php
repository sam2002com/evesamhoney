<?php
session_start();
 

//if(@$_SESSION['pass_logged'] != 1){echo "Invalid request";exit;}
require_once("phpqrcode/qrlib.php");

// Path where the images will be saved
$myid=date("YmdHis_"). @$_GET["regno"]; 
//$digsig= @$_SESSION["qrcode_data"];
//if($digsig==""){
$digsig= @$_GET["qrcode_data"];
//}
$digsig=str_replace("!!","#!",$digsig); 
$filepath = "qrcode_logo/".$myid."_qrcode.png";
// Image (logo) to be drawn
//$logopath = 'applink/qrcode_logo/qrcode_logo.png';
// qr code content 
$codeContents =  "$digsig";
// Create the file in the providen path
// Customize how you want
QRcode::png($codeContents,$filepath , QR_ECLEVEL_H, 3);

// Start DRAWING LOGO IN QRCODE

$QR = imagecreatefrompng($filepath);
unlink($filepath);
//session_destroy();
// START TO DRAW THE IMAGE ON THE QR CODE
//$logo = imagecreatefromstring(file_get_contents($logopath));
//imagecolortransparent($logo , imagecolorallocatealpha($logo , 255, 255, 255, 127));
//imagealphablending($logo , false);
//imagesavealpha($logo , true);
$QR_width = imagesx($QR);
$QR_height = imagesy($QR);

//$logo_width = imagesx($logo);
//$logo_height = imagesy($logo);

// Scale logo to fit in the QR Code
//$logo_qr_width = $QR_width/2;
//$scale = $logo_width/$logo_qr_width;
//$logo_qr_height = $logo_height/$scale;

//imagecopyresampled($QR, $logo, $QR_width/3.5, $QR_height/2.5, 0, 0, $logo_qr_width, $logo_qr_height, $logo_width, $logo_height);

// Save QR code again, but with logo on it
//imagepng($QR,$filepath);

$type = 'image/png';
header('Content-Type:'.$type);
//header('Content-Length: ' .  ima($QR));
imagepng($QR);
$_SESSION["contents_d"]=""; 
?>
