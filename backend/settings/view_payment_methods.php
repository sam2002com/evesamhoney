<?php
/* Payment methods are rows, not columns on a payment table. Their encrypted
   provider JSON is intentionally never selected here, so the list can be used
   without exposing credentials. */
$payment_h=function($value){ return htmlspecialchars((string)$value,ENT_QUOTES,'UTF-8'); };
$payment_act='view-payment-methods';
$max=50;
$start=max(0,(int)@$_REQUEST['index']);
$search=trim((string)@$_REQUEST['search']);
$where='';
if($search!==''){
	$s=string_sanitize($search);
	$where=" where method_code like '%$s%' or display_name like '%$s%' or provider like '%$s%' ";
}
$counts=(int)fetchValue_query("select count(1) from payment_method_setting $where",'0');
$rows=fetchValue_array("select id,method_code,display_name,provider,environment,is_active,updated_at from payment_method_setting $where order by display_name asc, id desc limit $start,$max");
$first='First'; $prev='Previous'; $next='Next'; $last='Last'; $url='home.php';
if($start>0){
	$first='<a href="'.$url.'?'.encryptGET("act=$payment_act&index=0").'">First</a>';
	$prev_start=max(0,$start-$max);
	$prev='<a href="'.$url.'?'.encryptGET("act=$payment_act&index=$prev_start").'">Previous</a>';
}
if($counts>$start+$max){
	$last_start=max(0,$counts-$max);
	$last='<a href="'.$url.'?'.encryptGET("act=$payment_act&index=$last_start").'">Last</a>';
	$next_start=$start+$max;
	$next='<a href="'.$url.'?'.encryptGET("act=$payment_act&index=$next_start").'">Next</a>';
}
?>
<company class="wrapper">
<div class="gallery">
	<h2 class="w3ls_head">PAYMENT METHODS</h2>
	<div class="gallery-grids">
		<div class="form-group">
			<div class="col-lg-2"><button class="btn btn-primary" type="button" onclick="document.location='home.php?<?php echo encryptGET('act=payment-method-details&new=1'); ?>'">Add payment method</button></div>
		</div>
		<br /><p>&nbsp;</p>
		<div class="alert alert-info" style="max-width:900px;">
			Provider credentials and endpoints are stored as authenticated encrypted JSON. This list never displays them. Use the runtime codes <strong>mpesa</strong> and <strong>paypal</strong> when replacing the existing M-Pesa or PayPal configuration.
		</div>
		<h4><span>Payment methods (<?php echo $counts; ?>)</span></h4>
		<table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
			<thead><tr><th data-breakpoints="xs">Index</th><th>Method</th><th>Code</th><th>Provider</th><th>Environment</th><th>Status</th><th>Updated</th><th>Action</th></tr></thead>
			<tbody>
			<?php $x=0; foreach($rows as $row){ $x++; $details='home.php?'.encryptGET('act=payment-method-details&id='.(int)$row[0]); ?>
			<tr data-expanded="true" class="um-open" data-href="<?php echo $details; ?>">
				<td><?php echo $start+$x; ?></td>
				<td><a href="<?php echo $details; ?>"><?php echo $payment_h($row[2]); ?></a></td>
				<td><?php echo $payment_h($row[1]); ?></td><td><?php echo $payment_h($row[3]); ?></td><td><?php echo $payment_h(ucfirst($row[4])); ?></td>
				<td><?php echo ((int)$row[5]===1?'<span style="color:#16803c;font-weight:bold;">Active</span>':'<span style="color:#b3261e;font-weight:bold;">Inactive</span>'); ?></td>
				<td><?php echo $payment_h($row[6]); ?></td>
				<td><a href="<?php echo $details; ?>"><i class="fa fa-edit zoomicon" title="View or edit"></i></a></td>
			</tr><?php } ?>
			</tbody>
		</table>
		<table class="table_footer" style="width:100%;"><tr>
			<td align="left">Displaying <?php echo sizeof($rows)===0?0:$start+1; ?> to <?php echo $start+sizeof($rows); ?> of <?php echo $counts; ?></td>
			<td align="right"><?php echo "$first | $prev | $next | $last"; ?></td>
		</tr></table>
	</div>
</div>
</company>
