<?php
if ((string)@$_REQUEST['do'] === 'view') { $accessKind = 'faq'; include(__DIR__ . '/access_pages.php'); return; }
?>
<section class="wrapper">

<div class="gallery">
	<h2 class="w3ls_head">FREQUENTLY ASKED QUESTIONS</h2>
	<div class="gallery-grids">
    <div>
	<?php
	/* Questions and answers for farmers and staff.
	   They live in a table rather than in a build so they can be corrected
	   the moment they go stale, and so all three surfaces read one wording.

	   `audience` keeps a staff-only note away from
	   farmers, and `sort_order` because the reading order is editorial. */

	if(@$_REQUEST['do'] == 'del')
	{
		$id = string_sanitize((string)@$_REQUEST['id']);
		if(preg_match('/^[0-9]+$/',$id)){
			$q=(string)fetchValue_query("select question from `faq` where id='$id'",0);
			fetchValue_query("delete from `faq` where id='$id'","");
			proc_log("faq",$id,"Removed FAQ entry: ".$q,"FAQ");
		}
		?>
		<script language="javascript">
			alert("The entry has been removed");
			document.location="home.php?act=view-faq";
		</script>
		<?php
		exit;
	}
	else if(@$_REQUEST['do'] == 'toggle')
	{
		$id = string_sanitize((string)@$_REQUEST['id']);
		if(preg_match('/^[0-9]+$/',$id)){
			/* Hidden rather than deleted: an answer taken down for a season is
			   usually wanted back, and retyping it invites a different wording. */
			fetchValue_query("update `faq` set status = if(status='1','0','1') where id='$id'","");
			proc_log("faq",$id,"Toggled FAQ entry visibility","FAQ");
		}
		header("location:home.php?".encryptGET("act=view-faq"));
		exit;
	}

	$error="";
	if(isset($_POST['btnSave']))
	{
		$id       = string_sanitize(trim((string)@$_POST['id']));
		$category = string_sanitize(trim((string)@$_POST['category']));
		$question = string_sanitize(trim((string)@$_POST['question']));
		$answer   = string_sanitize(trim((string)@$_POST['answer']));
		$audience = string_sanitize(trim((string)@$_POST['audience']));
		$sort     = (int)@$_POST['sort_order'];

		if(!in_array($audience,array("farmer","staff"),true)){ $audience="farmer"; }
		if($category===""){ $category="General"; }

		if($question==="" || $answer===""){
			$error="A question and an answer are both needed.";
		}else{
			$dated=date("Y-m-d");
			if(preg_match('/^[0-9]+$/',$id)){
				fetchValue_query("update `faq` set category='$category', question='$question',
					answer='$answer', audience='$audience', sort_order='$sort'
					where id='$id'","");
				proc_log("faq",$id,"Updated FAQ entry: ".$question,"FAQ");
			}else{
				fetchValue_query("insert into `faq`
					(id,category,question,answer,audience,sort_order,status,dated)
					values (NULL,'$category','$question','$answer','$audience','$sort','1','$dated')","");
				proc_log("faq","","Added FAQ entry: ".$question,"FAQ");
			}
			header("location:home.php?".encryptGET("act=view-faq"));
			exit;
		}
	}

	/* Editing loads the row into the same form that adds one. */
	$edit=array("id"=>"","category"=>"","question"=>"","answer"=>"",
	            "audience"=>"farmer","sort_order"=>"0");
	if(@$_REQUEST['do']=='edit'){
		$id=string_sanitize((string)@$_REQUEST['id']);
		if(preg_match('/^[0-9]+$/',$id)){
			$rs=fetchValue_array("select id,category,question,answer,audience,sort_order
				from `faq` where id='$id'");
			if(sizeof($rs)>0){
				$edit=array("id"=>$rs[0][0],"category"=>$rs[0][1],"question"=>$rs[0][2],
				            "answer"=>$rs[0][3],"audience"=>$rs[0][4],"sort_order"=>$rs[0][5]);
			}
		}
	}

	/* Adding and editing have their own screen. A rejected save stays on it,
	   with what was typed. */
	if($error!==""){
		foreach(array("id","category","question","answer","audience","sort_order") as $k){ $edit[$k]=(string)@$_POST[$k]; }
	}
	$showForm = $error!=="" || @$_REQUEST['do']=='add' || @$_REQUEST['do']=='edit';

	$filt=string_sanitize(trim((string)@$_REQUEST['aud']));
	if(!in_array($filt,array("farmer","staff"),true)){ $filt=""; }
	$where = $filt!=="" ? " where audience='$filt' " : "";
	$rows=fetchValue_array("select id,category,question,answer,audience,sort_order,status
		from `faq` $where order by audience asc, sort_order asc, id asc");
	?>

	<?php if($showForm){ ?>
	<span class="um-page-title" data-title="<?php echo $edit["id"]!=="" ? "Edit question" : "Add question"; ?>"></span>
	<a class="btn btn-default um-head-action" href="home.php?<?php echo encryptGET("act=view-faq"); ?>"><i class="fa fa-arrow-left"></i> Back</a>
	<?php if($error!==""){ ?><div class="alert alert-danger"><?php echo $error; ?></div><?php } ?>

	<form class="cmxform form-horizontal" method="post" action="" style="margin-bottom:25px;">
		<input type="hidden" name="id" value="<?php echo htmlspecialchars($edit["id"]); ?>" />
		<div class="form-group">
			<label class="control-label col-lg-3">Audience</label>
			<div class="col-lg-6">
				<select class="form-control" name="audience">
					<option value="farmer" <?php if($edit["audience"]=="farmer"){echo "selected";} ?>>Farmers</option>
					<option value="staff" <?php if($edit["audience"]=="staff"){echo "selected";} ?>>Staff</option>
				</select>
			</div>
		</div>
		<div class="form-group">
			<label class="control-label col-lg-3">Category</label>
			<div class="col-lg-6">
				<input class="form-control" name="category" placeholder="Hives, Harvest, Payment..."
				       value="<?php echo htmlspecialchars($edit["category"]); ?>" />
			</div>
		</div>
		<div class="form-group">
			<label class="control-label col-lg-3">Question</label>
			<div class="col-lg-6">
				<input class="form-control" name="question" required
				       value="<?php echo htmlspecialchars($edit["question"]); ?>" />
			</div>
		</div>
		<div class="form-group">
			<label class="control-label col-lg-3">Answer</label>
			<div class="col-lg-6">
				<textarea class="form-control" name="answer" rows="4" required><?php echo htmlspecialchars($edit["answer"]); ?></textarea>
			</div>
		</div>
		<div class="form-group">
			<label class="control-label col-lg-3">Order</label>
			<div class="col-lg-6">
				<input class="form-control" name="sort_order" type="number"
				       value="<?php echo (int)$edit["sort_order"]; ?>" />
				<span style="font-size:11px; color:#666;">Lower numbers are read first.</span>
			</div>
		</div>
		<div class="form-group">
			<div class="col-lg-offset-3 col-lg-6">
				<button class="btn btn-primary" name="btnSave" type="submit" style="min-width:170px;">
					<?php echo $edit["id"]!=="" ? "Save changes" : "Add entry"; ?>
				</button>
				<a href="home.php?<?php echo encryptGET("act=view-faq"); ?>" style="margin-left:12px;">Cancel</a>
			</div>
		</div>
	</form>
	<?php }else{ ?>
	<a class="btn btn-primary um-head-action" href="home.php?<?php echo encryptGET("act=view-faq&do=add"); ?>"><i class="fa fa-plus"></i> Add question</a>

	<div class="form-group" style="margin-bottom:10px;">
		Showing:
		<a href="home.php?<?php echo encryptGET("act=view-faq"); ?>" <?php if($filt===""){echo 'style="font-weight:bold"';} ?>>All</a> |
		<a href="home.php?<?php echo encryptGET("act=view-faq&aud=farmer"); ?>" <?php if($filt==="farmer"){echo 'style="font-weight:bold"';} ?>>Farmers</a> |
		<a href="home.php?<?php echo encryptGET("act=view-faq&aud=staff"); ?>" <?php if($filt==="staff"){echo 'style="font-weight:bold"';} ?>>Staff</a>
	</div>

	<h4><span><?php echo sizeof($rows); ?> entries</span></h4>
	<table class="table" ui-jq="footable" ui-options='{
		"paging": { "enabled": true },
		"filtering": { "enabled": true },
		"sorting": { "enabled": true }}'>
		<thead class="thead">
			<tr>
				<th data-breakpoints="xs">Order</th>
				<th>Audience</th>
				<th>Category</th>
				<th>Question</th>
				<th class="mobile_h_col">Answer</th>
				<th>Action</th>
			</tr>
		</thead>
		<tbody>
		<?php foreach($rows as $r){
			$live = (string)$r[6]==="1";
		?>
			<tr class="um-open" data-href="<?php echo 'home.php?' . encryptGET("act=view-faq&do=view&id=" . (int)$r[0]); ?>" <?php if(!$live){ echo 'style="opacity:0.55"'; } ?>>
				<td><?php echo (int)$r[5]; ?></td>
				<td><?php echo $r[4]==="staff" ? "Staff" : "Farmers"; ?></td>
				<td><?php echo htmlspecialchars($r[1]); ?></td>
				<td><a href="<?php echo 'home.php?' . encryptGET("act=view-faq&do=view&id=" . (int)$r[0]); ?>"><b><?php echo htmlspecialchars($r[2]); ?></b></a></td>
				<td class="mobile_h_col"><?php echo htmlspecialchars(mb_substr((string)$r[3],0,90)); ?><?php echo mb_strlen((string)$r[3])>90?"...":""; ?></td>
				<td style="white-space:nowrap;">
					<a href="home.php?<?php echo encryptGET("act=view-faq&do=edit&id=".$r[0]); ?>"><i class="fa fa-edit zoomicon"> Edit</i></a> |
					<a href="home.php?<?php echo encryptGET("act=view-faq&do=toggle&id=".$r[0]); ?>"><?php echo $live ? "Hide" : "Show"; ?></a> |
					<a href="home.php?<?php echo encryptGET("act=view-faq&do=del&id=".$r[0]); ?>"
					   onclick="return confirm('Remove this entry?')"><i class="fa fa-remove zoomicon" style="color:#FF0000"> Delete</i></a>
				</td>
			</tr>
		<?php } ?>
		</tbody>
	</table>
	<?php } ?>

	</div>
	</div>
</div>

</section>
