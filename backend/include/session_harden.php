<?php
/* Session cookie hardening, set before any session_start(). Errors go to the
   log, not the page, anywhere but a local machine. */
if(session_status()===PHP_SESSION_NONE){
	ini_set("session.use_strict_mode","1");
	ini_set("session.cookie_httponly","1");
	ini_set("session.cookie_samesite","Lax");
	if((!empty($_SERVER["HTTPS"]) && $_SERVER["HTTPS"]!=="off") || @$_SERVER["HTTP_X_FORWARDED_PROTO"]==="https"){ ini_set("session.cookie_secure","1"); }
}
if(!preg_match('/^(localhost|127\.0\.0\.1)(:\d+)?$/',(string)@$_SERVER["HTTP_HOST"]) && PHP_SAPI!=="cli"){ ini_set("display_errors","0"); ini_set("log_errors","1"); }
