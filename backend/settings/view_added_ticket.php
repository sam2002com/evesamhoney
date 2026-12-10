 <section class="wrapper">
	
<div class="gallery">
	<h2 class="w3ls_head">new complaints added</h2>
	<div class="gallery-grids">
	<div class="panel-body">
		<div class="form">
		<?php
			if(@$_SESSION["step"]!="6" &&  @$_REQUEST["cid"]=="")
			{
				header("location:home.php?act=dashboard");
				exit;
			} 
			$id = row_id(@$_REQUEST['cid']);
			$ticket_no=fetchValue_query("select ticket_no from  complaints  where id='$id' ","0"); 
		?>
<style >
	.w3layouts-advert-apply { 
		max-width: 700px;
		margin:1em auto;
		background-color:#FFFFFF ; 
		padding: 0px;  
		-webkit-box-shadow: 0px 0px 1px 0px #7090B0;
		-moz-box-shadow:    0px 0px 1px 0px #7090B0;
		box-shadow:         0px 0px 1px 0px #7090B0; 
	}
	.container {
	  max-width: 700px;
	  position:relative;
	}
	
	.pbar {
	  counter-reset: step;
	}
	.pbar li {
	  list-style: none;
	  display: inline-block;
	  width: 16%;
	  position: relative;
	  text-align: center;
	  cursor: pointer;
	}
	.pbar li:before {
	  content: counter(step);
	  counter-increment: step;
	  width: 30px;
	  height: 30px;
	  line-height : 30px;
	  border: 1px solid #ddd;
	  border-radius: 100%;
	  display: block;
	  text-align: center;
	  margin: 0 auto 10px auto;
	  background-color: #fff;
	}
	.pbar li:after {
	  content: "";
	  position: absolute;
	  width: 100%;
	  height: 1px;
	  background-color: #ddd;
	  top: 15px;
	  left: -50%;
	  z-index : -1;
	}
	.pbar li:first-child:after {
	  content: none;
	}
	.pbar li.active {
	  color: green;
	}
	.pbar li.active:before {
	  border-color: green;
	} 
	.pbar li.active + li:after {
	  background-color: green;
	}
	.application_thead{
		font-weight:bold; margin-bottom:5px;
	}
	.application_header{
		font-weight:bold; margin-bottom:20px; font-size:24px;
	}
	.application_tr{
	display:block; position:relative; overflow:auto; 
	}
	.application_td1{
	 float:left; width:35%;
	}
	.application_td{
	float:left;width:65%; color:#000088; font-weight:bold
	}
	.application_body{
	display:block; position:relative; overflow:auto; padding-left:5px; margin-bottom:50px; border:thin dotted;
	}
</style>
 
			<form class="cmxform form-horizontal " id="signupForm" method="post" action="" enctype="multipart/form-data"> 
				 
				<div class="form-group">
					<div class="col-lg-offset-3 col-lg-6">  
						<div class="obj-status-box" style="vertical-align:middle; margin:20px; padding:10px;">
							Complaint ticket number:
							<hr />
							<div style="text-align:center; font-size:50px; font-weight:bold; color:#009900;"> 
							<?php echo $ticket_no; ?>
							</div>
							<hr />
							<font color="red">This code to be used to track submitted complaint</font> 
						</div> 
					</div>
				</div>
				<div class="form-group">
					<div  align="center"> 
						<button class="btn btn-primary" name="addClose" type="button" onclick="document.location='home.php?act=new-complaints';"  style="width:20%; min-width:100px;">Close</button> 
					</div>
				</div>
				 
			</form>
		</div>
	</div>
	</div>
</div>


</section>