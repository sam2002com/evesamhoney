<?php 
 
if(strpos(json_encode($_GET),"enc")>0)
{
	$_GET=decryptGET($_GET);
	$_REQUEST=array_merge($_REQUEST,$_GET); 
}
if(@$contained!=true)
{
	header("location:home.php");
	exit;
}
/* Refuse - or for now, record - any POST arriving without this session's
   token. See csrf_guard() in include/admin.func.php. */
csrf_guard();

$date=date("d-m-Y");
$time=date("H:i:s");

$t = time();
$t0 = @$_SESSION['CREATED'];  
$diff=$t-$t0;
if ($diff > 7800 || !isset($t0)) {          //log off 7800s (2h10m) after login, or when trying to log in illegally
	session_unset();
	session_destroy(); 
 	header("location:login.php");
	exit();
}
else {
	$_SESSION['time'] = time();
}

if ( $_SESSION['tour_logged'] != 1  ) { // There was no session found!
	session_unset();
	session_destroy();
 	header("location:login.php");
	exit(); // Stops the rest of the script.
}
 


unset($_SESSION['CREATED']);
$_SESSION['CREATED']=time();

if(is_allowed(@$_GET['act'])==false) //Administrator
{
	header("location:home.php?".encryptGET("act=dashboard"));
	exit();
}

$url="login.php";
$homepage="dashboard.php";

$con= connect_DB();

$param="act=".@$_GET['act']."&sub_act=".@$_GET['sub_act']."&id=".@$_GET['id'];

//print_r($_SESSION);
$title=fetchValue_query("select value from settings where settings='title'","0");
if(@$title=="")
{
	$title="Evesam Honey";
}  
?>
 
<!DOCTYPE html >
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
<link href="css/staff_theme.css?v=4" rel="stylesheet"/>
<link href="css/user_mgmt.css?v=5" rel="stylesheet"/>
<!--<link href='//fonts.googleapis.com/css?family=Roboto:400,100,100italic,300,300italic,400italic,500,500italic,700,700italic,900,900italic' rel='stylesheet' type='text/css'>-->
<link rel="stylesheet" href="css/font.css" type="text/css"/>
<link href="css/font-awesome.css" rel="stylesheet"> 
<!-- morris.css / morris.js removed: morris requires Raphael, which was never
     loaded here, so it could not draw anything. The dashboard chart uses the
     Chart.js already vendored in settings/chart/. -->
<link rel="stylesheet" href="css/monthly.css">
<script src="js/jquery2.0.3.min.js"></script>
</head>
<body class="hero-image1"   >
<section id="container" >
<header class="header fixed-top clearfix" style="top:0; left:0; margin-top:0;">
<div class="brand" >
    <a href="home.php" class="logo eh-brand" title="<?php echo htmlspecialchars((string)$title, ENT_QUOTES, 'UTF-8'); ?>"><img src="images/apple-touch-icon.png" alt=""><span>Evesam Honey<small>Management system</small></span></a>
    <div class="sidebar-toggle-box">
        <div class="fa fa-bars"></div>
    </div>
</div>
<div class="nav notify-row" id="top_menu" >
    
	<?php
	//print_r($_SESSION);
	if($_SESSION["usertype"] == "director" || $_SESSION["usertype"] == "staff")
	{
	?>
	<!--  notification start -->
    <ul class="nav top-menu"> 
		 <!-- notification dropdown start-->
		<?php
			 /* Seed the badge from the DB so the first paint is correct rather
			    than always showing 0 until the first poll returns.

			    The badge covers complaints AND bookings still waiting for
			    portal confirmation. Reservations sit in package_reservation at
			    status 0 until somebody confirms them, and the type split
			    matters because a package is confirmed from a different queue
			    than an amenity or custom booking. */
			 $notification_sectionid_str = @$_SESSION["sectionid"]!=""
				? " and sectionid='".string_sanitize($_SESSION["sectionid"])."'" : "";
			 $notification_complaints=(int)@fetchValue_query("select count(1) from `complaints` where status in ('0','','2') $notification_sectionid_str","0");

			 $notification_overdue=(int)@fetchValue_query("select count(1) from beehive where stage_due<curdate()","0");
				 $notification_counter=$notification_complaints+$notification_overdue;
			?>
         <li id="header_notification_bar" class="dropdown">
            <a data-toggle="dropdown" class="dropdown-toggle" href="#"> 
                <i class="fa fa-bell-o"></i>
                <span class="badge bg-warning" id="notification_b"><?php echo  $notification_counter; ?></span>
            </a>
            <ul class="dropdown-menu extended notification">
                <li> 
                    <p id="notification_p">You have <?php echo $notification_counter; ?> Notifications</p>
                </li> 
				<li>
                    <a href="home.php?<?php echo encryptGET("act=new-complaints") ?>">
                        <div class="task-info clearfix">
                            <div class="desc pull-left" id="notification_mnu">
                                <h5>Complaints (<?php echo $notification_complaints; ?>)</h5>
                            </div>
                        </div>
                    </a>
                </li>
				<li>
                    <a href="home.php?<?php echo encryptGET("act=honey-monitor&overdue=1") ?>">
                        <div class="task-info clearfix">
                            <div class="desc pull-left" id="notification_bk">
                                <h5>Overdue hives (<?php echo $notification_overdue; ?>)</h5>
                            </div>
                        </div>
                    </a>
                </li> 
            
            </ul>
        </li>
        <!-- notification dropdown end -->
        <!-- inbox dropdown start-->
		<style>
			.branch_choice{ 
				-moz-border-radius:10px !important;
				-webkit-border-radius:10px !important;  
				border-radius:10px !important; 
			 }
		</style>
        <li id="header_inbox_bar" class="dropdown">
            <a data-toggle="dropdown" class="dropdown-toggle branch_choice" href="#" style="">
                <i class="fa fa-tree"> <?php 
				if(@$_GET["sbid"]!=""){
					$_SESSION["branchid"]=fetchValue_query("select id from branch where id='".@$_GET["sbid"]."' and clientid= '".@$_SESSION["ownerid"]."'",0); 
					$_SESSION["companyid"]=fetchValue_query("select companyid from branch where id='".$_SESSION["branchid"]."'",0);
				}
				if(@$_SESSION["branchid"]!=""){
					$branch=fetchValue_query("select name from branch where id='".@$_SESSION["branchid"]."' and clientid='".@$_SESSION["ownerid"]."'",0);
				}else{
					$branch="Select a branch";
				}
				echo  "$branch";  
				?> </i>
                <span class="badge bg-important" id="new_order"><?php echo  "0"; ?></span>
            </a>
            <ul class="dropdown-menu extended inbox">
                <li>
                    <p class="red"  id="new_order_details">Select a branch</p>
                </li>
                <?php
					$rs_branch=fetchValue_array("select id,name from branch where  clientid='".@$_SESSION["ownerid"]."'" );
					foreach($rs_branch as $thebranch){	
				?>
                <li>
                    <a href="home.php?<?php echo "act=".@$_GET["act"]."&bid=".$thebranch[0];  ?>">
                        <div class="task-info clearfix">
                            <div class="desc pull-left">
                                <h5><?php echo $thebranch[1]; ?></h5> 
                            </div> 
                                  <span class="notification-pie-chart pull-right" data-percent="45">
                            <span class="percent"></span>
                            </span>
                        </div>
                    </a>
                </li>
				<?php
				}
				?>  
				
            </ul>
        </li>

        <!-- inbox dropdown end -->
       
    </ul>
    <!--  notification end -->
<?php
	}
?>
</div>
<?php
if(@$_GET['txtSearch']!=NULL)
{
	$search_str=string_sanitize(@$_GET['txtSearch']); 
	$_GET["index"]=0;
}else{
	$search_str="";
}

?>
<div class="top-nav clearfix">
    <!--search & user info start-->
    <ul class="nav pull-right top-menu">
        <li>
		<script>
			document.addEventListener("load", function(event) {
				var inputTxt = document.getElementById("txtSearch");
				inputTxt.addEventListener("keyup", function(event) {
				if("<?php echo @$_GET["do"]?>"!="cht"){ 
					  if (event.keyCode === 13) {
					  str=input.value.trim();
					  if(str.length>=6){
					   event.preventDefault();
					   document.frmSearch.submit();
					   }else{
						alert('Search string must be more than 6 characters');
					   }
					  }
				 }
				});
				
				
			}); 
			
		</script>
		
		<form name="frmSearch" method="post" action="#" enctype="multipart/form-data">
            <input name="txtSearch" type="text" class="form-control search" placeholder=" Search" value="<?php echo $search_str; ?>"   >
		</form>
        </li>
        <!-- user login dropdown start-->
        <li class="dropdown">
            <a data-toggle="dropdown" class="dropdown-toggle" href="#">
                <img alt="" src="images/2.png">
                <span class="username"><?php echo $_SESSION['names']; ?></span>
                <b class="caret"></b>
            </a>
            <ul class="dropdown-menu extended logout">
			<?php 
			if(is_allowed("my-account")==true)  
			{
			?>
                <li><a href="home.php?<?php echo encryptGET("act=my-account");?>"><i class="fa fa-cog"></i> Change password</a></li>
				<?php
			}
			?>	
                <li><a href="login.php"><i class="fa fa-key"></i> Log Out</a></li>
            </ul>
        </li>
        <!-- user login dropdown end -->
       
    </ul>
    <!--search & user info end-->
</div>
</header>
<!--header end-->
<!--sidebar start-->

<?php
//#rights section 
$ehmsMenu = array(
	'view-farmer'=>'honey', 'view-farm'=>'honey', 'view-apiary'=>'honey', 'view-beehive'=>'honey',
	'view-harvest'=>'honey', 'honey-monitor'=>'honey', 'view-client-staff'=>'client',
	'honey-lifecycle'=>'settings', 'honey-reports'=>'reports'
);
if(@$_REQUEST['act'] =='my-account')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Dashboard-View dashboard-dashboard-0 !>
	$dashboard="active";
}
else if(@$_REQUEST['act'] =='add-user')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings User-Add User-user-1 !>
	$user="active";
	$adduser="active";
}
else if(@$_REQUEST['act'] =='view-user')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings User-View User-user-2 !>
	$user="active";
	$viewuser="active";
} 
else if(@$_REQUEST['act'] =='view-rights')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Rights-View Rights-rights-0 !>
	$user="active";
	$viewrights="active";
}else if(@$_REQUEST['act'] =='view-roles')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Roles-View Roles-roles-0 !>
	$user="active";
	$viewroles="active";
}else if(@$_REQUEST['act'] =='add-role')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Roles-Add Roles-role-1 !>
	$user="active";
	$viewroles="active";
}else if(@$_REQUEST['act'] =='view-faq')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Section-FAQ-section-9 !>
	$user="active";
	$viewfaq="active";
}else if(@$_REQUEST['act'] =='view-sightings')
{
	$operations="active";
	$viewsightings="active";
}else if(@$_REQUEST['act'] =='view-fleet')
{
	$operations="active";
	$viewfleet="active";
}else if(@$_REQUEST['act'] =='view-section')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Section-View Section-section-0 !>
	$user="active";
	$viewsection="active";
}else if(@$_REQUEST['act'] =='add-section')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Section-Add Section-section-1 !>
	$user="active";
	$viewsection="active";
}else if(@$_REQUEST['act'] =='view-new-client')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-View New Client-client-0 !>
	$client="active";
	$viewnewclient="active";
} else if(@$_REQUEST['act'] =='add-client' )
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-Add Client-client-1 !>
	$client="active";
	if(  @$_GET['t'] =='b')
	{
		$viewclientb="active";
	}else if(  @$_GET['t'] =='f'){
		$viewclientf="active";
	}else if(  @$_GET['t'] =='s'){
		$viewclients="active";
	}else if(  @$_GET['t'] =='h'){
		$viewclientg="active";
	}
}else if(@$_REQUEST['act'] =='view-pending-client')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-View Pending Clients-client-1 !>
	$client="active";
	$viewclientpb="active";
}else if(@$_REQUEST['act'] =='view-client-driver')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-View Drivers-client-1 !>
	$client="active";
	$viewclientb="active";
}
else if(@$_REQUEST['act'] =='client-driver-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-Drivers Details-client-1 !>
	$client="active";
	$viewclientb="active";
}  
else if(@$_REQUEST['act'] =='view-client-conductor')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-View Conductors-client-1 !>
	$client="active";
	$viewclientf="active";
}
else if(@$_REQUEST['act'] =='client-conductor-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-Conductors Details-client-1 !>
	$client="active";
	$viewclientf="active";
}
else if(@$_REQUEST['act'] =='view-client-host')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-View Tour Guides-client-1 !>
	$client="active";
	$viewclientg="active";
}
else if(@$_REQUEST['act'] =='client-host-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-Tour Guide Details-client-1 !>
	$client="active";
	$viewclientg="active";
}  
else if(@$_REQUEST['act'] =='view-disabled-client')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Client-View Disabled Client-client-2 !>
	$user="active";
	$viewdisabledclient="active";
} 
 
else if(@$_REQUEST['act'] =='view-client-tourist')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-View Stage Operator-client-1 !>
	$client="active";
	$viewclients="active";
}
else if(@$_REQUEST['act'] =='client-tourist-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-Stage Operator Details-client-1 !>
	$client="active";
	$viewclients="active";
} 
else if(@$_REQUEST['act'] =='view-client-director')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-View Director-client-1 !>
	$client="active";
	$viewclientd="active";
}
else if(@$_REQUEST['act'] =='client-director-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings  Client-Director Details-client-1 !>
	$client="active";
	$viewclientd="active";
}  
else if(@$_REQUEST['act'] =='view-contacts')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Contacts-settings-0 !>
	$settings="active";
	$viewcontacts="active";
} else if(@$_REQUEST['act'] =='add-contacts')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-Add Contacts-settings-1 !>
	$settings="active";
	$viewcontacts="active";
} else if(@$_REQUEST['act'] =='view-settings')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Settings-settings-2 !>
	$settings="active";
	$viewsettings="active";
}else if(@$_REQUEST['act'] =='view-hotel')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Settings-settings-2 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='add-booking-line')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Settings-settings-2 !>
	$settings="active";
	$viewhotel="active";
}


else if(@$_REQUEST['act'] =='add-stock-items')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-Add Stock Item-settings-0 !>
	$settings="active";
	$viewcharges="active";
}else if(@$_REQUEST['act'] =='view-charges')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Stock Item-settings-1 !>
	$settings="active";
	$viewcharges="active";
}else if(@$_REQUEST['act'] =='add-charges')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-View Stock Item-settings-1 !>
	$settings="active";
	$viewcharges="active";
}else if(@$_REQUEST['act'] =='view-booking-reservation')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewbookingreservation="active";
}else if(@$_REQUEST['act'] =='view-amenity-reservation')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Booking-Amenity Reservations-booking-1 !>
	$booking="active";
	$viewamenityreservation="active";
}else if(@$_REQUEST['act'] =='booking-reservation-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewbookingreservation="active";
}else if(@$_REQUEST['act'] =='view-age-groups')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Settings-Age Groups-settings-5 !>
	$settings="active";
	$viewagegroups="active";
}else if(@$_REQUEST['act'] =='view-vehicle-calendar')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Operations-Vehicle Calendar-complaints-2 !>
	$operations="active";
	$viewvehiclecalendar="active";
}else if(@$_REQUEST['act'] =='view-invoices-verification')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Invoices-Pending Verification-invoices-0 !>
	/* Each invoice queue is its own branch. The accordion reopens the group
	   whose link carries class="active", so an act missing from this chain
	   collapses the whole sidebar when it is clicked - and the rights
	   detector, which reads one comparison per branch, cannot see an act
	   folded into a combined condition. */
	$invoices="active";
	$inv_verification="active";
}else if(@$_REQUEST['act'] =='view-invoices-payment')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Invoices-Pending Payment-invoices-1 !>
	$invoices="active";
	$inv_payment="active";
}else if(@$_REQUEST['act'] =='view-invoices-paid')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Invoices-Paid Invoices-invoices-2 !>
	$invoices="active";
	$inv_paid="active";
}else if(@$_REQUEST['act'] =='view-invoices-cancelled')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Invoices-Cancelled Invoices-invoices-3 !>
	$invoices="active";
	$inv_cancelled="active";
}else if(@$_REQUEST['act'] =='view-invoices-archived')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Invoices-Archived Invoices-invoices-4 !>
	$invoices="active";
	$inv_archived="active";
}else if(@$_REQUEST['act'] =='view-booking-invoice')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewbookinginvoice="active";
}else if(@$_REQUEST['act'] =='booking-invoice-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewbookinginvoice="active";
}else if(@$_REQUEST['act'] =='view-new-booking')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewnewbooking="active";
}else if(@$_REQUEST['act'] =='new-booking-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Kitchen-View Approved Ingredient-kitchen-2 !>
	$booking="active";
	$viewnewbooking="active";
}else if(@$_REQUEST['act'] =='view-site')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='add-site')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='site-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='add-site-charges')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='view-site-activity')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='add-site-activity')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='site-activity-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewsite="active";
}else if(@$_REQUEST['act'] =='view-airport' || @$_REQUEST['act'] =='add-airport')
{
	$settings="active";
	$viewairport="active";
}else if(@$_REQUEST['act'] =='view-sgr-station' || @$_REQUEST['act'] =='add-sgr-station')
{
	$settings="active";
	$viewsgrstation="active";
}else if(in_array(@$_REQUEST['act'],array('view-flight-routes','view-sgr-routes','flight-route-details','sgr-route-details','add-flight-route','add-sgr-route'),true))
{
	$settings="active";
	$viewtransitroutes="active";
}else if(in_array(@$_REQUEST['act'],array('view-payment-methods','payment-method-details'),true))
{
	$settings="active";
	$viewpaymentmethods="active";}else if(@$_REQUEST['act'] =='add-hotel')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='hotel-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='add-room-charges')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='view-hotel-activity')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='add-hotel-activity')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='hotel-activity-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewhotel="active";
}else if(@$_REQUEST['act'] =='view-company')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewcompany="active";
}else if(@$_REQUEST['act'] =='add-company')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewcompany="active";
}else if(@$_REQUEST['act'] =='view-branch')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Branch-company-0 !>
	$settings="active";
	$viewcompany="active";
}else if(@$_REQUEST['act'] =='add-branch')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Company-View Company-company-0 !>
	$settings="active";
	$viewcompany="active";
}


else if(@$_REQUEST['act'] =='view-vehicles')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-View Vehicle-vehicle-3 !>
	$transport="active";
	$viewvehicle="active";
}else if(@$_REQUEST['act'] =='view-archived-vehicle')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-View Archived Vehicle-vehicle-3 !>
	$transport="active";
	$viewarchivedvehicle="active";
}else if(@$_REQUEST['act'] =='vehicle-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-Vehicle Details-vehicle-3 !>
	$transport="active";
	$viewvehicle="active";
}
else if(@$_REQUEST['act'] =='add-vehicle')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-Add Vehicle-vehicle-4 !>
	$transport="active";
	$viewvehicle="active";
}else if(@$_REQUEST['act'] =='view-brand')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-View Brand-vehicle-5 !>
	$transport="active";
	$viewbrand="active";
}else if(@$_REQUEST['act'] =='add-brand')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Vehicles-Add Brand-vehicle-6 !>
	$vehicle="active";
	$viewbrand="active";
} else if(@$_REQUEST['act'] =='add-package')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Routes-Add Route-route-0 !>
	$tourpackage="active";
	$viewpackage="active";
}else if(@$_REQUEST['act'] =='view-package')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Routes-View Route-route-1 !>
	$tourpackage="active";
	$viewpackage="active";
}else if(@$_REQUEST['act'] =='package-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Routes-Route Details-route-2 !>
	$tourpackage="active";
	$viewpackage="active";
}else if(@$_REQUEST['act'] =='package-itinerary-settings')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Routes-View Route-route-1 !>
	$tourpackage="active";
	$viewpackage="active";
}
else if(@$_REQUEST['act'] =='view-trip')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Routes-View Trips-route-3 !>
	$tourpackage="active";
	$viewtrip="active";
}
else if(@$_REQUEST['act'] =='add-gallery')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Gallery-Add Gallery-gallery-0 !>
	activateGalleryParentMenu();
}
else if(@$_REQUEST['act'] =='view-gallery')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Gallery-View Gallery-gallery-1 !>
	 activateGalleryParentMenu();
}else if(@$_REQUEST['act'] =='new-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-New Complaints-complaints-0 !>
	$complaints="active";
	$newcomplaints="active";
} 
else if(@$_REQUEST['act'] =='add-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Add Complaints-complaints-1 !>
	$complaints="active";
	$addcomplaints="active";
} else if(@$_REQUEST['act'] =='view-added-ticket')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-View Added Complaints-complaints-2 !>
	$complaints="active";
	$addcomplaints="active";
}
else if(@$_REQUEST['act'] =='new-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-New Complaint Details-complaints-3 !>
	$complaints="active";
	$newcomplaints="active";
} else if(@$_REQUEST['act'] =='process-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Process Complaints-complaints-4 !>
	$complaints="active";
	$processcomplaints="active";
}else if(@$_REQUEST['act'] =='process-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Process Complaints Details-complaints-5 !>
	$complaints="active";
	$processcomplaints="active";
}
else if(@$_REQUEST['act'] =='disregarded-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Disregarded Complaints-complaints-6 !>
	$complaints="active";
	$disregardedcomplaints="active";
}else if(@$_REQUEST['act'] =='disregarded-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Disregarded Complaints Details-complaints-7 !>
	$complaints="active";
	$disregardedcomplaints="active";
}else if(@$_REQUEST['act'] =='resolved-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Resolved Complaints-complaints-8 !>
	$complaints="active";
	$resolvedcomplaints="active";
}
else if(@$_REQUEST['act'] =='resolved-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Resolved Complaints Details-complaints-9 !>
	$complaints="active";
	$resolvedcomplaints="active";
}
else if(@$_REQUEST['act'] =='closed-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Closed Complaints-complaints-10 !>
	$complaints="active";
	$closedcomplaints="active";
}else if(@$_REQUEST['act'] =='closed-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Closed Complaints Details-complaints-11 !>
	$complaints="active";
	$closedcomplaints="active";
}else if(@$_REQUEST['act'] =='view-active-bookings')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Booking-Active bookings-booking-2 !>
	$booking="active";
	$viewactivebookings="active";
}else if(@$_REQUEST['act'] =='view-confirmed-bookings')
{
	$booking="active";
	$viewconfirmedbookings="active";
}else if(@$_REQUEST['act'] =='view-completed-bookings')
{
	$booking="active";
	$viewcompletedbookings="active";
}else if(@$_REQUEST['act'] =='view-cancelled-bookings')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Booking-Cancelled bookings-booking-3 !>
	$booking="active";
	$viewcancelledbookings="active";
}else if(@$_REQUEST['act'] =='booking-requests')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Booking-Booking Requests-booking-4 !>
	$booking="active";
	$bookingrequests="active";
}else if(@$_REQUEST['act'] =='pending-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Pending Complaints-complaints-12 !>
	$complaints="active";
	$pendingcomplaints="active";
}else if(@$_REQUEST['act'] =='pending-complaints-details')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-Pending Complaints Details-complaints-13 !>
	$complaints="active";
	$pendingcomplaints="active";
}else if(@$_REQUEST['act'] =='all-complaints')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Complaints-All Complaints-complaints-14 !>
	$complaints="active";
	$allcomplaints="active";
}else if(@$_REQUEST['act'] =='reservation-reports')
{
	$reports="active";
	$reservationreports="active";
}else if(@$_REQUEST['act'] =='booking-reports')
{
	$reports="active";
	$bookingreports="active";
}else if(@$_REQUEST['act'] =='budget-actual-report')
{
	$reports="active";
	$budgetactualreport="active";
}else if(@$_REQUEST['act'] =='investor-report')
{
	$reports="active";
	$investorreport="active";
}else if(@$_REQUEST['act'] =='payment-reports')
{
	$reports="active";
	$paymentreports="active";
}else if(@$_REQUEST['act'] =='escalation-supervisor')
{
	//<ExclSettings GroupTitle-Title-groupvalue-index Excl> <!Settings Supervisor-Escallation Supervisor-supervisor-0 !>
	//Blank right, escalation right
}

 
else if(isset($ehmsMenu[@$_REQUEST['act']]))
{
	${$ehmsMenu[$_REQUEST['act']]}="active";
}
else
{
	$dashboard="active"; 
}
//#rights section
 
function activateGalleryParentMenu(){ 
	if(@$_GET['entity_type']=="vehicle"){ 
		global $transport;
		global $viewvehicle; 
		$transport="active";
		$viewvehicle="active"; 
	}else if(@$_GET['entity_type']=="route"){ 
		global $tourpackage;
		global $viewpackage;
		$tourpackage="active";
		$viewpackage="active";
	}else if(@$_GET['entity_type']=="vehicle_route"){ 
		global $transport;
		global $viewvehicle;
		$vehicle="active";
		$viewvehicle="active";
	} else if(@$_GET['entity_type']=="site"){ 
		global $settings;
		global $viewsite;
		$settings="active";
		$viewsite="active";
	} else if(@$_GET['entity_type']=="site_activity"){ 
		global $settings;
		global $viewsite;
		$settings="active";
		$viewsite="active";
	}
}

?>
<aside>
    <div id="sidebar" class="nav-collapse">
        <!-- sidebar menu start-->
        <div class="leftside-navigation">
            <ul class="sidebar-menu" id="nav-accordion">
			<?php
			if(is_allowed("dashboard")==true)  
			{
			
			?>
                <li >
                    <a class="<?php echo @$dashboard; ?>" href="home.php?<?php echo encryptGET("act=dashboard"); ?>">
                        <i class="fa fa-dashboard"></i>
                        <span>Dashboard</span>
                    </a> 
                </li>
            <?php
			}
			  
			if(is_allowed("user")==true)  
			{
			?>
                <li class="sub-menu">
                    <a class="<?php echo @$user; ?>" href="javascript:;">
                        <i class="fa fa-user"></i>
                        <span>Users Management</span>
                    </a>
                    <ul class="sub"> 
						<?php if(is_allowed("view-user")==true) { ?><li class="<?php echo @$viewuser; ?>"><a href="home.php?<?php echo encryptGET("act=view-user"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i> View User</a></li><?php } ?>
						<?php if(is_allowed("view-rights")==true) { ?><li class="<?php echo @$viewrights; ?>"><a href="home.php?<?php echo encryptGET("act=view-rights"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i> Rights settings</a></li><?php } ?>
						<?php if(is_allowed("view-roles")==true) { ?><li class="<?php echo @$viewroles; ?>"><a href="home.php?<?php echo encryptGET("act=view-roles"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i> Roles settings</a></li><?php } ?>
						<?php if(is_allowed("view-section")==true) { ?><li class="<?php echo @$viewsection; ?>"><a href="home.php?<?php echo encryptGET("act=view-section"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i> Section settings</a></li><?php } ?>
						<?php if(is_allowed("view-faq")==true) { ?><li class="<?php echo @$viewfaq; ?>"><a href="home.php?<?php echo encryptGET("act=view-faq"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i> FAQ</a></li><?php } ?>
                    </ul>
                </li> 
			<?php
			}
			if(is_allowed("honey")==true)
			{
			?>
				<li class="sub-menu">
                    <a class="<?php echo @$honey; ?>" href="javascript:;">
                        <i class="fa fa-leaf"></i>
                        <span>Honey</span>
                    </a>
                    <ul class="sub">
						<?php if(is_allowed("view-farmer")==true) { ?><li class="<?php echo @$_GET['act']=='view-farmer' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-farmer"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Farmers</a></li><?php } ?>
						<?php if(is_allowed("view-farm")==true) { ?><li class="<?php echo @$_GET['act']=='view-farm' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-farm"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Farms</a></li><?php } ?>
						<?php if(is_allowed("view-apiary")==true) { ?><li class="<?php echo @$_GET['act']=='view-apiary' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-apiary"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Apiaries</a></li><?php } ?>
						<?php if(is_allowed("view-beehive")==true) { ?><li class="<?php echo @$_GET['act']=='view-beehive' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-beehive"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Beehives</a></li><?php } ?>
						<?php if(is_allowed("view-harvest")==true) { ?><li class="<?php echo @$_GET['act']=='view-harvest' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-harvest"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Harvests</a></li><?php } ?>
						<?php if(is_allowed("honey-monitor")==true) { ?><li class="<?php echo @$_GET['act']=='honey-monitor' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=honey-monitor"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Lifecycle monitor</a></li><?php } ?>
                    </ul>
                </li>
			<?php
			}
			if(is_allowed("client")==true)
			{
			?>
				<li class="sub-menu">
                    <a class="<?php echo @$client; ?>" href="javascript:;">
                        <i class="fa fa-briefcase"></i>
                        <span>App Users</span>
                    </a>
                    <ul class="sub">
						<?php if(is_allowed("view-client-tourist")==true) { ?><li class="<?php echo @$_GET['act']=='view-client-tourist' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-client-tourist"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Field officers</a></li><?php } ?>
						<?php if(is_allowed("view-client-director")==true) { ?><li class="<?php echo @$_GET['act']=='view-client-director' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-client-director"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Directors</a></li><?php } ?>
						<?php if(is_allowed("view-client-staff")==true) { ?><li class="<?php echo @$_GET['act']=='view-client-staff' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-client-staff"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Staff</a></li><?php } ?>
                    </ul>
                </li>
			<?php
			}
						if(is_allowed("complaints")==true)  
			{
			?>	 
				
				<li class="sub-menu">
                    <a class="<?php echo @$complaints; ?>" href="javascript:;">
                        <i class="fa fa-mobile"></i> 
                        <span>Complaints</span>
                    </a>
                    <ul class="sub">
						<?php if(is_allowed("add-complaints")==true) { ?><li class="<?php echo @$addcomplaints; ?>"><a href="home.php?act=add-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Add New Complaints</a></li><?php } ?>						
						<?php if(is_allowed("new-complaints")==true) { ?><li class="<?php echo @$newcomplaints; ?>"><a href="home.php?act=new-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>New Complaints</a></li><?php } ?>  
						<?php if(is_allowed("process-complaints")==true) { ?><li class="<?php echo @$processcomplaints; ?>"><a href="home.php?act=process-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Process Complaints</a></li><?php } ?>   
						<?php if(is_allowed("disregarded-complaints")==true) { ?><li class="<?php echo @$disregardedcomplaints; ?>"><a href="home.php?act=disregarded-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Disregarded Complaints</a></li><?php } ?>
						<?php if(is_allowed("pending-complaints")==true) { ?><li class="<?php echo @$pendingcomplaints; ?>"><a href="home.php?act=pending-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Pending Complaints</a></li><?php } ?>
						<?php if(is_allowed("resolved-complaints")==true) { ?><li class="<?php echo @$resolvedcomplaints; ?>"><a href="home.php?act=resolved-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Resolved Complaints</a></li><?php } ?>
						<?php if(is_allowed("closed-complaints")==true) { ?><li class="<?php echo @$closedcomplaints; ?>"><a href="home.php?act=closed-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Closed Complaints</a></li><?php } ?>
						<?php if(@$_SESSION['roleid']=='director') { /* every stage in one list - directors only */ ?><li class="<?php echo @$allcomplaints; ?>"><a href="home.php?act=all-complaints"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>All Complaints</a></li><?php } ?>
                    </ul>
                </li> 
			<?php
			}
			 if(is_allowed("settings")==true)
			{
			?>
               <li class="sub-menu">
                    <a class="<?php echo @$settings; ?>" href="javascript:;">
                        <i class=" fa fa-gear"></i>
                        <span>Settings</span>
                    </a>
                    <ul class="sub">
						<?php if(is_allowed("honey-lifecycle")==true) { ?><li class="<?php echo @$_GET['act']=='honey-lifecycle' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=honey-lifecycle"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Honey lifecycle</a></li><?php } ?>
						<?php if(is_allowed("view-company")==true) { ?><li class="<?php echo @$_GET['act']=='view-company' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-company"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Company</a></li><?php } ?>
						<?php if(is_allowed("view-payment-methods")==true) { ?><li class="<?php echo @$_GET['act']=='view-payment-methods' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-payment-methods"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Payment methods</a></li><?php } ?>
						<?php if(is_allowed("view-contacts")==true) { ?><li class="<?php echo @$_GET['act']=='view-contacts' ? 'active' : ''; ?>"><a href="home.php?<?php echo encryptGET("act=view-contacts"); ?>"><i class="fa fa-arrow-circle-right" aria-hidden="true"></i>Contacts</a></li><?php } ?>
                    </ul>
                </li>
			<?php
			}
			if(is_allowed("honey-reports")==true)
			{
			?>
				<li>
                    <a class="<?php echo @$reports; ?>" href="home.php?<?php echo encryptGET("act=honey-reports"); ?>">
                        <i class="fa fa-bar-chart"></i>
                        <span>Reports</span>
                    </a>
                </li>
			<?php
			}
			?>
				 <li class="sub-menu" style="height:40px;"></li> 
              
                
            </ul>            </div>
        <!-- sidebar menu end-->
    </div>
</aside>
<!--sidebar end-->
<!--main content start-->
<?php $umPage = in_array(@$_GET['act'], array('view-user','add-user','view-rights','view-roles','add-role','view-section','add-section','view-faq'), true) ? $_GET['act'] : ''; ?>
<section id="main-content"<?php if ($umPage) { echo ' class="um" data-page="' . $umPage . '"'; } ?>>
<?php
		$module = @$_GET['act']; 
		//menu__item--current
	 
			switch ($module) 
			{ 	 
 	 
				case "profile":
					 include('settings/profile.php');
					 break;

					 
				case "my-account":
					 include('settings/my_account.php');
					 break;

					 
				case "dashboard":
					 include('settings/home.php');
					 break;


				case "add-user":
					 include('settings/add_user.php');
					 break;

					 
				case "view-user":
					 include('settings/view_user.php');
					 break;

  
				case "view-rights":
					 include('settings/view_rights.php');
					 break;

 
				case "view-roles":
					 include('settings/view_roles.php');
					 break;


				case "add-role":
					 include('settings/add_role.php');
					 break;


				case "view-faq":
					 include('settings/view_faq.php');
					 break;


				case "view-section":
					 include('settings/view_section.php');
					 break;


				case "add-section":
					 include('settings/add_section.php');
					 break;


				case "add-client":
					 include('settings/add_client.php');
					 break;


				case "view-client-tourist":
					 include('settings/view_tourist.php');
					 break;


				case "client-tourist-details":
					 include('settings/func_tourist_details.php');
					 break;


				case "view-client-staff":
					 include('settings/view_client_staff.php');
					 break;


				case "view-client-staff-details":
					 include('settings/func_client_staff_details.php');
					 break;


				case "view-client-director":
					 include('settings/view_director.php');
					 break;


				case "client-director-details":
					 include('settings/func_client_director_details.php');
					 break;


				case "view-disabled-client":
					 include('settings/view_disabled_client.php');
					 break;

 
				case "view-contacts":
					 include('settings/view_contacts.php');
					 break;


				case "add-contacts":
					 include('settings/add_contacts.php');
					 break;


				case "view-settings":
					 include('settings/view_settings.php');
					 break;


				case "view-payment-methods":
	 include('settings/view_payment_methods.php');
	 break;


case "payment-method-details":
	 include('settings/payment_method_details.php');
	 break;


				case "view-company":
					 include('settings/view_company.php');
					 break;


				case "add-company":
					 include('settings/add_company.php');
					 break;


				case "view-branch":
					 include('settings/view_branch.php');
					 break;


				case "add-branch":
					 include('settings/add_branch.php');
					 break;


				case "add-complaints":
					 include('settings/add_complaints.php');
					 break;


				case "view-added-ticket":
					 include('settings/view_added_ticket.php');
					 break;


				case "all-complaints":
					 include('settings/view_all_complaints.php');
					 break;


				case "new-complaints":
					 include('settings/view_new_complaints.php');
					 break;


				case "new-complaints-details":
					 include('settings/new_complaints_details.php');
					 break;


				case "process-complaints":
					 include('settings/view_processing_complaints.php');
					 break;


				case "process-complaints-details":
					 include('settings/processing_complaints_details.php');
					 break;

 
				case "disregarded-complaints":
					 include('settings/view_disregarded_complaints.php');
					 break;


				case "disregarded-complaints-details":
					 include('settings/disregarded_complaints_details.php');
					 break;


				case "resolved-complaints":
					 include('settings/view_resolved_complaints.php');
					 break;


				case "resolved-complaints-details":
					 include('settings/resolved_complaints_details.php');
					 break;

 
				case "closed-complaints":
					 include('settings/view_closed_complaints.php');
					 break;


				case "closed-complaints-details":
					 include('settings/closed_complaints_details.php');
					 break;


				case "pending-complaints":
					 include('settings/view_pending_complaints.php');
					 break;

 
				case "pending-complaints-details":
					 include('settings/pending_complaints_details.php');
					 break;
				case "view-farmer":
					 $honey_entity='farmer';
					 include('settings/honey_entity.php');
					 break;
				case "view-farm":
					 $honey_entity='farm';
					 include('settings/honey_entity.php');
					 break;
				case "view-apiary":
					 $honey_entity='apiary';
					 include('settings/honey_entity.php');
					 break;
				case "view-beehive":
					 $honey_entity='beehive';
					 include('settings/honey_entity.php');
					 break;
				case "view-harvest":
					 $honey_entity='honey_harvest';
					 include('settings/honey_entity.php');
					 break;
				case "honey-monitor":
					 include('settings/honey_monitor.php');
					 break;
				case "honey-lifecycle":
					 include('settings/honey_lifecycle.php');
					 break;
				case "honey-reports":
					 include('settings/honey_reports.php');
					 break;
				default:
					include('settings/home.php');
		    } 
		
		
		 
		?>

	
 <!-- footer -->
		  <div class="footer">
			<div class="wthree-copyright">
			  <p style="text-align:center;color:#8a7f6c">&copy; <?php echo date('Y'); ?> <strong style="color:#6b4308">Evesam Honey</strong>. All rights reserved</p>
			  <p><center> <img src="images/evesamtechnologies.png" height="100" style="margin-top:10px;" /> </center></p>
			</div>
		  </div>
  <!-- / footer -->
</section> 
<!--main content end-->
</section>
<script src="js/bootstrap.js"></script>
<script src="js/jquery.dcjqaccordion.2.7.js"></script>
<script src="js/scripts.js"></script>
<script src="js/user_mgmt.js?v=5"></script>
<script src="js/jquery.slimscroll.js"></script>
<script src="js/jquery.nicescroll.js"></script>
<!--[if lte IE 8]><script language="javascript" type="text/javascript" src="js/flot-chart/excanvas.min.js"></script><![endif]-->
<script src="js/jquery.scrollTo.js"></script>
<script>
/* Attach this session's CSRF token to every form as it is submitted.

   Delegated on document rather than injected at load, so a form that markup
   builds later is covered too - and there is exactly one place to maintain
   instead of 146 form tags. */
(function () {
    var token = "<?php echo htmlspecialchars(csrf_token()); ?>";
    function attach(form) {
        if (!form || form.tagName !== "FORM") { return; }
        if ((form.method || "get").toLowerCase() !== "post") { return; }
        if (form.querySelector('input[name="csrf_token"]')) { return; }
        var field = document.createElement("input");
        field.type = "hidden";
        field.name = "csrf_token";
        field.value = token;
        form.appendChild(field);
    }
    document.addEventListener("submit", function (e) { attach(e.target); }, true);
    /* form.submit() called from script (onchange handlers) fires no submit event. */
    var nativeSubmit = HTMLFormElement.prototype.submit;
    HTMLFormElement.prototype.submit = function () {
        attach(this);
        return nativeSubmit.call(this);
    };
}());
</script>
<!-- morris JavaScript -->	
<script>
	/* Notification badge.
	   This used to poll every 2 seconds against an endpoint whose query was
	   commented out, with the code that applied the response also commented out -
	   a permanent no-op request loop. The endpoint returns a real count now, the
	   badge is actually updated, and the interval is 60s. Polling also stops while
	   the tab is hidden. */
	var notification_counter = Number("<?php echo (int)@$notification_counter; ?>");
	var notificationTimer = null;

	$(document).ready(function() {
		checkNotification();
	});

	function applyNotificationCount(data)
	{
		if(data.total === notification_counter){ return; }
		notification_counter = data.total;

		var p = document.getElementById('notification_p');
		var mnu = document.getElementById('notification_mnu');
		var bk = document.getElementById('notification_bk');
		var badge = document.getElementById('notification_b');
		if(p){ p.innerHTML = "You have " + data.total + " Notifications"; }
		if(mnu){ mnu.innerHTML = "<h5>Complaints (" + data.complaints + ")</h5>"; }
		if(bk){ bk.innerHTML = "<h5>Overdue hives (" + data.overdue + ")</h5>"; }
		if(badge){ badge.innerHTML = data.total; }
	}

	function scheduleNotificationCheck()
	{
		if(notificationTimer){ clearTimeout(notificationTimer); }
		notificationTimer = setTimeout(checkNotification, 60000);
	}

	function checkNotification()
	{
		if(document.hidden){ scheduleNotificationCheck(); return; }

		var xhttp = new XMLHttpRequest();
		xhttp.onreadystatechange = function() {
			if(this.readyState == 4){
				if(this.status == 200){
					try{
						var data = JSON.parse(this.responseText);
						if(data && typeof data.total !== "undefined"){ applyNotificationCount(data); }
					}catch(e){ /* leave the seeded counts in place */ }
				}
				scheduleNotificationCheck();
			}
		};
		xhttp.open("POST", "settings/get_complaints_count.php", true);
		xhttp.setRequestHeader('Content-type', 'application/x-www-form-urlencoded');
		xhttp.send('id=');
	}
	</script>
</body>
</html>




