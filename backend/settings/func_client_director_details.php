<section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">DIRECTOR DETAILS</h2>
	<div class="gallery-grids">
    	<div>
	<?php 
	
	$id = row_id(@$_REQUEST['cid']);
	
	 if(@$_REQUEST['do'] == 's' )  
	{  
		if(isset($_POST['btnSaveterminal']))
		{
		//move complaints
			$clientid=row_id(@$_REQUEST["cid"]);
			$rs=fetchValue_query("delete from client_stage_operator_stage where clientid='$clientid'",""); 
			if( @$_REQUEST["selectedterminals"]!=""){
				$substr=string_sanitize(substr( @$_REQUEST["selectedterminals"],1, strlen(@$_REQUEST["selectedterminals"])-2));
			 	$terminalids=array();
				$terminalids=explode("##",$substr); 
				foreach($terminalids as $terminalid){ 
					$temp_terminal=explode("!",$terminalid); 
					$routename=sql_escape(@fetchValue_query("select route from route where id='$temp_terminal[0]'","0")); 
					$latlng=sql_escape(@fetchValue_query("select latlng1 from route where id='$temp_terminal[0]' and terminal1='$temp_terminal[1]'","0"));
					if($latlng==""){
						$latlng=sql_escape(@fetchValue_query("select latlng2 from route where id='$temp_terminal[0]' and terminal2='$temp_terminal[1]'","0"));
					}
					 
					$rs=fetchValue_query("insert into client_stage_operator_stage values(NULL,'$clientid','$temp_terminal[0]','$routename', '$temp_terminal[1]','$latlng' )",""); 
				}
			}
			proc_log("client_stage_operator_stage",$clientid,"Updated allocated terminal to stage operator user","Allocation");
			 
			header("location:home.php?act=client-director-details&cid=$clientid");
		}else
		{ 
		  include("func_obj_client_stage_operator_stages.php"); 
		}
		
	}   else if(@$_REQUEST['do'] == 'rp' )
	{
		/* Staff-initiated reset. The temporary password is shown once on
		   the details page and also sent to the client. */
		$newpass = reset_client_password($id);
		if($newpass!=""){ $_REQUEST['reset_password_shown']=$newpass; }
		include("func_obj_client_director_details.php");

	}else if(@$_REQUEST['do'] == 'cd' )  
	{  
		$rs=fetchValue_query("update client set deviceid='' where id='$id '","");
		proc_log("client",$id,"Disconnected client device","Disconnect"); 
		header("location:home.php?act=client-director-details&cid=$id"); 
	}else if(@$_REQUEST['do'] == 'd') 
	{  
		$rs=fetchValue_query("update client set status='0' where id='$id '","");
		proc_log("client",$id,"Disabled client","Disabled"); 
		header("location:home.php?act=client-director-details&cid=$id"); 
	} else if(@$_REQUEST['do'] == 'e') 
	{  
		$rs=fetchValue_query("update client set status='1' where id='$id '","");
		proc_log("client",$id,"Enabled client","Enabled"); 
		header("location:home.php?act=client-director-details&cid=$id"); 
	}else if(@$_REQUEST['do'] == 'mkag') 
	{  
		$agentid="STKH$id";
		$rs=fetchValue_query("update client_director_settings set agency_status='1', agentid='STKH$id', max_agents='10' where clientid='$id'","");
		proc_log("client",$id,"Upgraded client to angent","Issued agency"); 
		header("location:home.php?act=client-director-details&cid=$id"); 
	}else if(@$_REQUEST['do'] == 'rmag') 
	{   
		$rs=fetchValue_query("update client_director_settings set agency_status='0', agentid='' where clientid='$id'","");
		proc_log("client",$id,"Downgraded agent to client","Revoked agency"); 
		header("location:home.php?act=client-director-details&cid=$id"); 
	}
	else
	{  
		include("func_obj_client_director_details.php");  
	}
	?> 
		</span>
	</div> 
</div>


</section>