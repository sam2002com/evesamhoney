<?php
	$id = @$_REQUEST['cid'];
	$rs_client = fetchValue_array("select * from client where id='$id' ");
	$client=@$rs_client[0]; 
?>	
 <div class="obj_details">
 	<div style="overflow:visible; height:40px;">
		<div style=" float:left; width:60%" ><h1 style="font-size:36px;"> <?php echo $client[1] ; ?></h1></div>  
		<div style=" float:right; width:100px; text-align:right;"  ><a href="home.php?act=view-client-director"><i class="fa fa-left-arrow awesome-box" aria-hidden="true" ></i>Back</a></div>
	</div>
	<hr />
	<div style="overflow:visible; height:40px;">
		Details
	</div>
	<?php if(@$_REQUEST["reset_password_shown"]!=""){ ?>
	<div style="border:1px solid #00AA00; border-left:4px solid #00AA00; background:#f2fbf2; padding:12px 15px; margin-bottom:15px;">
		<b style="color:#00AA00;">Password reset.</b>
		Temporary password: <b style="font-size:16px; letter-spacing:1px;"><?php echo htmlspecialchars(@$_REQUEST["reset_password_shown"]); ?></b>
		<div style="font-size:11.5px; color:#666; margin-top:5px;">Shown once. Also sent to the client by SMS and email. They should change it after signing in.</div>
	</div>
	<?php } ?>
	<div  class="obj_container"> 
		<div class="obj_container_row">
			<div class="obj-col-1"  >Mobile :</div>
			<div class="obj-col-2">
				<?php  echo $client[3]; ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"   >Email :</div>
			<div class="obj-col-2">
				<?php  
				echo $client[5]; 
				 ?>
			</div>
		</div>
		<div class="obj_container_row">
			<div class="obj-col-1"  >Date Created :</div>
			<div class="obj-col-2">
				<?php echo $client[4] ; ?>
			</div>
		</div>  
		<div class="obj_container_row">
			<div class="obj-col-1"  >Status :</div>
			<div class="obj-col-2">
				<?php echo $client[9]=="1"?"Enabled":"Disabled" ; ?>
			</div>
		</div> 
		<div class="obj_container_row">
			<div class="obj-col-1"  >App connected  :</div>
			<div class="obj-col-2">
				<?php echo $client[2]!=""?"Yes":"No" ;
				
				if($client[2]!=""){
				?>
				| <a href="home.php?act=client-driver-details&cid=<?php echo $client[0];?>&do=cd" style="color:#FF0000" > Disconnect </a>
				<?php
				}
				
				 ?>
			</div>
		</div> 
		<div class="obj_container_row">
			<div class="obj-col-1"  >Agent :</div>
			<div class="obj-col-2">
				<?php 
				$dup=fetchValue_query("select count(1) from client_director_settings where clientid='$client[0]' and agency_status='1'",0);
				echo (int)$dup> 0 ?"Yes":"No" ; ?>
			</div>
		</div> 
		<?php  if((int)fetchValue_query("select count(1) from client_director_settings where clientid='$client[0]' and agency_status='1'",0)>0){ ?>
			<div class="obj_container_row">
				<div class="obj-col-1"  >Agency type:</div>
				<div class="obj-col-2">
					<?php 
					$dup=fetchValue_query("select count(1) from client_director_settings where clientid='$client[0]' and agency_status='1' and superagentid=''",0);
					echo (int)$dup> 0 ?"Super agent":"Agent" ; ?>
				</div>
			</div>
			<div class="obj_container_row">
				<div class="obj-col-1"  >Maximum Agents:</div>
				<div class="obj-col-2">
					<?php 
					$max_agents=fetchValue_query("select max_agents from client_director_settings where clientid='$client[0]' and agency_status='1' and superagentid=''",0);
					echo (int)$max_agents ; ?>
				</div>
			</div>
			<div class="obj_container_row">
				<div class="obj-col-1"  >Current Agents:</div>
				<div class="obj-col-2">
					<?php 
					$agentid=fetchValue_query("select agentid from client_director_settings where clientid='$client[0]' and superagentid=''",0);
					$current_agents=fetchValue_query("select count(1) from client_director_settings where superagentid='$agentid'",0);
					echo (int)$current_agents ; ?>
				</div>
			</div>
		<?php }  ?> 
	</div> 
	
	<div  class="control_container"  > 
			<div style="width:100%; margin-bottom:10px; margin-top:20px;">
			<?php if($client[9]=="1"){ ?>
				<button class="btn btn-primary" name="cmdResetPassword" type="button" style="width:100%; background-color:#000099;" onclick="if(confirm('Reset this account\'s password? A new temporary password will be generated and sent to them.')==true){document.location='home.php?act=client-director-details&cid=<?php echo $client[0]; ?>&do=rp';}"> <i class="fa fa-key"></i> Reset password</button>
				<p>&nbsp;</p>
				<button class="btn btn-primary" name="cmddisregard" type="button"    style="width:100%; background-color:#FF0000" onclick="document.location='home.php?act=client-director-details&cid=<?php echo $client[0]; ?>&do=d'" >Disable</button> 
				
			<?php }else{?> 
				<button class="btn btn-primary" name="cmdregard" type="button"    style="width:100%; background-color:#009900" onclick="document.location='home.php?act=client-director-details&cid=<?php echo $client[0]; ?>&do=e'" >Enable</button> 
			<?php } ?>  
			</div> 
		 
			<?php if((int)fetchValue_query("select count(1) from client_director_settings where clientid='$client[0]' and agency_status='1'",0)==0){ ?>
				<button class="btn btn-primary" name="cmdmakeagent" type="button"    style="width:100%;"  onclick="document.location='home.php?act=client-director-details&cid=<?php echo $client[0]; ?>&do=mkag'" >Make Agent</button> 
			<?php }else{?> 
				 <button class="btn btn-primary" name="cmdremoveagency" type="button"    style="width:100%;" onclick="document.location='home.php?act=client-director-details&cid=<?php echo $client[0]; ?>&do=rmag'" >Remove Agency</button> 
			<?php } ?>  
			</div> 
		 
	</div> 
	
		
		
		 
 </div>
