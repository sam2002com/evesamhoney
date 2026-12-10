<?php
/* Branches are listed, edited and deleted on the company page (setting_pages.php). */
$pid = (int)@$_REQUEST['pid'];
$to = "home.php?" . encryptGET($pid ? "act=view-company&do=view&id=$pid" : "act=view-company");
echo "<script>document.location.replace(" . json_encode($to) . ");</script>";
