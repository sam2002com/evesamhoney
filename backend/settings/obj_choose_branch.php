 
<div class="obj_details" style="background:#E4E8EB;">
 	<div style="overflow:visible; height:40px;">
		<div style=" float:left; width:60%" ><h1 style="font-size:36px;">Branches</h1></div>  
		<div style=" float:right; width:100px; text-align:right;"  > </div>
	</div>
	<hr color="#000000" style="border:thin solid #000000" />
	<div  class=""> 
		<div class="obj_container_row"  style="background:#E4E8EB;" >
			<div class="" style="">
				<?php 
						$rs_branches=fetchValue_array("select * from branch where clientid='".@$_SESSION["ownerid"]."' "); 
					 
						if( sizeof($rs_branches)>0){ 
							foreach($rs_branches as $branch){ 
								 $company_name=fetchValue_query("select name from company where id='$branch[1]' ",0); 
								?>
									<div class="w3layouts-advert " style="cursor:pointer" onclick="document.location='home.php?act=<?php echo @$_REQUEST["act"]; ?>&bid=<?php echo $branch[0]; ?>';"  > 
										<div class="job-prefix"  >
											 
										</div>
										<div  class="w3layouts-inner-layout job-title" id="advert_panel"  > 
											<div class="job-header" > 
												<h3><?php echo  "Branch: $branch[5]" ; ?></h3>  
												<h4><?php echo  "Company: ".$company_name; ?></h4>    
											</div> 
											<div class="job-body">  
												<div id="" style="display:visible">
											   <?php echo "";   ?> 
												</div>
											</div> 
										</div>
										<div  class="job-suffix" > 
										</div> 
										<div style="clear:both"></div>
									</div>
								<?php
							} 
						} 
				?>
			</div>
		</div>  
	</div> 
 </div>
 