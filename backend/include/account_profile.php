<?php

/* A traveller's own account: their profile photo, and closing the account.
   Used by the web site's account page. Needs admin.func.php.

   The photo is where the app already looks for it - media/profile/img_<id>.jpg -
   so a photo set on the web shows in the app and the other way round. */

function account_photo_file($clientid)
{
	$id=preg_replace('/[^0-9]/',"",(string)$clientid);
	return $id==="" ? "" : __DIR__."/../media/profile/img_".$id.".jpg";
}

/* The photo as a page under tourist/ can show it, or "" when there is none. */
function account_photo_src($clientid)
{
	$file=account_photo_file($clientid);
	if($file==="" || !is_file($file)){ return ""; }
	return "../media/profile/img_".preg_replace('/[^0-9]/',"",(string)$clientid).".jpg?v=".filemtime($file);
}

/* Save an uploaded image as the account's photo. It is decoded and written out
   again as a JPEG no bigger than 800 pixels, so whatever was uploaded, only a
   real picture is ever stored. Returns "" on success or the reason why not. */
function account_photo_save($clientid,$tmp_path)
{
	$file=account_photo_file($clientid);
	if($file===""){ return "Unknown account"; }
	if(!is_file($tmp_path) || filesize($tmp_path)>4*1024*1024){ return "Choose a picture of up to 4 MB."; }
	$info=@getimagesize($tmp_path);
	if($info===false || !in_array($info[2],array(IMAGETYPE_JPEG,IMAGETYPE_PNG,IMAGETYPE_GIF,IMAGETYPE_WEBP),true)){
		return "That is not a picture we can use. Choose a JPG, PNG, GIF or WebP image.";
	}
	$dir=dirname($file);
	if(!is_dir($dir) || !is_writable($dir)){ return "We cannot save pictures right now. Please try again later."; }

	if(!function_exists("imagecreatefromstring")){
		/* Without the image library only a JPEG can be kept as it is. */
		if($info[2]!==IMAGETYPE_JPEG){ return "That is not a picture we can use. Choose a JPG image."; }
		return @copy($tmp_path,$file) ? "" : "We could not save that picture.";
	}
	$img=@imagecreatefromstring((string)file_get_contents($tmp_path));
	if($img===false){ return "That is not a picture we can use."; }
	$w=imagesx($img); $h=imagesy($img); $max=800;
	if($w>$max || $h>$max){
		$scale=$max/max($w,$h);
		$small=imagecreatetruecolor((int)round($w*$scale),(int)round($h*$scale));
		imagecopyresampled($small,$img,0,0,0,0,imagesx($small),imagesy($small),$w,$h);
		imagedestroy($img); $img=$small;
	}
	/* A transparent PNG has no background to keep in a JPEG. */
	$flat=imagecreatetruecolor(imagesx($img),imagesy($img));
	imagefill($flat,0,0,imagecolorallocate($flat,255,255,255));
	imagecopy($flat,$img,0,0,0,0,imagesx($img),imagesy($img));
	$ok=@imagejpeg($flat,$file,85);
	imagedestroy($img); imagedestroy($flat);
	return $ok ? "" : "We could not save that picture.";
}

function account_photo_remove($clientid)
{
	$file=account_photo_file($clientid);
	if($file!=="" && is_file($file)){ @unlink($file); }
}

/* Why this account cannot be closed yet, or "" when it can. Money and trips are
   not something to walk away from: a trip still to come or under way, an unpaid
   invoice, or a request the office has not finished with each needs dealing
   with first. */
function account_close_blocker($clientid)
{
	$cid=string_sanitize(trim((string)$clientid));
	if($cid===""){ return "Unknown account"; }
	return "";
}

/* Close the account. The person goes; the record of what was booked and paid
   stays, because invoices and receipts are the company's books as well as the
   traveller's - so the row is emptied of everything that identifies them rather
   than deleted out from under those records. Returns array("ok","error"). */
function account_close($clientid)
{
	$why=account_close_blocker($clientid);
	if($why!==""){ return array("ok"=>false,"error"=>$why); }
	$cid=string_sanitize(trim((string)$clientid));

	fetchValue_query("delete from `client_notification` where clientid='$cid'","");
	account_photo_remove($cid);

	$locked=string_sanitize(password_make(bin2hex(random_bytes(16))));
	fetchValue_query("update `client` set names='Closed account', mobile='', email='', deviceid='',
		password='$locked', status='0' where id='$cid'","");
	proc_log("client",$cid,"Traveller closed their account from the web","Account");
	return array("ok"=>true,"error"=>"");
}

?>

