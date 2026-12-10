<?php
$payment_h=function($value){ return htmlspecialchars((string)$value,ENT_QUOTES,'UTF-8'); };
$payment_act='view-payment-methods';
$id=(int)@$_REQUEST['id'];
$is_new=@$_REQUEST['new']==='1';
$method=array('id'=>0,'method_code'=>'','display_name'=>'','provider'=>'mpesa','environment'=>'sandbox','configuration'=>array(),'notes'=>'','is_active'=>1,'created_at'=>'','updated_at'=>'');
$error=''; $saved_message='';

if(!$is_new && $id>0){
	$rows=fetchValue_array("select id,method_code,display_name,provider,environment,configuration,notes,is_active,created_at,updated_at from payment_method_setting where id='$id' limit 1");
	if(sizeof($rows)===0){ echo '<div class="panel-body"><h4>Not found</h4><p>This payment method no longer exists.</p></div>'; return; }
	$row=$rows[0]; $decrypt_error=null; $payload=payment_config_decrypt($row[5],$decrypt_error);
	if(!is_array($payload)){ $error=$decrypt_error; $payload=array(); }
	$method=array('id'=>(int)$row[0],'method_code'=>$row[1],'display_name'=>$row[2],'provider'=>$row[3],'environment'=>$row[4],'configuration'=>$payload,'notes'=>$row[6],'is_active'=>(int)$row[7],'created_at'=>$row[8],'updated_at'=>$row[9]);
}else if(!$is_new){ header('location:home.php?'.encryptGET('act='.$payment_act)); exit; }

if(isset($_POST['savepaymentmethod'])){
	if(!payment_config_ready()){
		$error='The server payment encryption key is not configured. Create include/payment_config_key.php with a random base64 32-byte key, or set LAQUETE_PAYMENT_CONFIG_KEY.';
	}else{
		$method_code=$is_new ? strtolower(trim((string)@$_POST['method_code'])) : $method['method_code'];
		$display_name=trim((string)@$_POST['display_name']);
		$provider=strtolower(trim((string)@$_POST['provider']));
		$environment=strtolower(trim((string)@$_POST['environment']));
		$notes=trim((string)@$_POST['notes']);
		$is_active=@$_POST['is_active']==='1' ? 1 : 0;
		if(!preg_match('/^[a-z0-9][a-z0-9_-]{1,59}$/',$method_code)){
			$error='Method code must use lowercase letters, numbers, hyphens or underscores and be 2 to 60 characters long.';
		}else if($display_name===''){
			$error='Payment method name is required.';
		}else if(!in_array($provider,array('mpesa','paypal','other'),true)){
			$error='Select M-Pesa, PayPal or Other provider.';
		}else if(!in_array($environment,array('sandbox','live'),true)){
			$error='Select a valid environment.';
		}else{
			$configuration=$method['configuration'];
			$known=array('consumer_key','consumer_secret','passkey','token_endpoint','stk_push_endpoint','stk_query_endpoint','callback_url','business_shortcode','till_number','transaction_type','account_reference','transaction_description','client_id','client_secret','webhook_id','base_url','webhook_url','return_url','cancel_url');
			foreach($known as $key){
				if(isset($_POST[$key]) && trim((string)$_POST[$key])!==''){ $configuration[$key]=trim((string)$_POST[$key]); }
			}
			$extra=trim((string)@$_POST['additional_json']);
			if($extra!==''){
				$extra_value=json_decode($extra,true);
				if(!is_array($extra_value) || array_values($extra_value)===$extra_value){ $error='Additional configuration must be a JSON object, for example {"merchant_id":"value"}.'; }
				else{ $configuration=payment_config_merge($configuration,$extra_value); }
			}
			if($error===''){
				$encrypted=payment_config_encrypt($configuration);
				if($encrypted===false){ $error='Payment configuration could not be encrypted.'; }
				else{
					$code_sql=string_sanitize($method_code); $name_sql=string_sanitize($display_name); $provider_sql=string_sanitize($provider); $environment_sql=string_sanitize($environment); $config_sql=string_sanitize($encrypted); $notes_sql=string_sanitize($notes); $by=(int)@$_SESSION['myid'];
					if($is_new){
						$dup=(int)fetchValue_query("select count(1) from payment_method_setting where method_code='$code_sql'",'0');
						if($dup>0){ $error='That payment method code is already in use.'; }
						else{ fetchValue_query("insert into payment_method_setting (method_code,display_name,provider,environment,configuration,notes,is_active,created_by,updated_by) values ('$code_sql','$name_sql','$provider_sql','$environment_sql','$config_sql','$notes_sql','$is_active','$by','$by')",''); $id=(int)fetchValue_query('select last_insert_id()','0'); }
					}else{
						fetchValue_query("update payment_method_setting set display_name='$name_sql',provider='$provider_sql',environment='$environment_sql',configuration='$config_sql',notes='$notes_sql',is_active='$is_active',updated_by='$by' where id='$id'",'');
					}
					if($error===''){
						if(function_exists('proc_log')){ proc_log('payment_method_setting',$id,($is_new?'Created ':'Updated ').$method_code.' payment method configuration','Payment settings'); }
						header('location:home.php?'.encryptGET('act=payment-method-details&id='.$id.'&saved=1')); exit;
					}
				}
			}
		}
		$method['method_code']=$method_code; $method['display_name']=$display_name; $method['provider']=$provider; $method['environment']=$environment; $method['notes']=$notes; $method['is_active']=$is_active; $method['configuration']=$configuration;
	}
}
if(@$_REQUEST['saved']==='1'){ $saved_message='Payment method saved. Secret values remain encrypted and are not displayed.'; }
$config=$method['configuration'];
function payment_field_value($config,$key){ return payment_config_is_secret_key($key) ? '' : (string)@$config[$key]; }
function payment_field_stored($config,$key){ return payment_config_is_secret_key($key) && trim((string)@$config[$key])!==''; }
$mpesa_fields=array('consumer_key'=>'Consumer key','consumer_secret'=>'Consumer secret','passkey'=>'Passkey','business_shortcode'=>'Business shortcode','till_number'=>'Till number','token_endpoint'=>'Access-token endpoint','stk_push_endpoint'=>'STK push endpoint','stk_query_endpoint'=>'STK query endpoint','callback_url'=>'Callback URL','transaction_type'=>'Transaction type','account_reference'=>'Default account reference','transaction_description'=>'Default transaction description');
$paypal_fields=array('client_id'=>'Client ID','client_secret'=>'Client secret','base_url'=>'API base URL','webhook_id'=>'Webhook ID','webhook_url'=>'Webhook URL','return_url'=>'Return URL','cancel_url'=>'Cancel URL');
?>
<company class="wrapper"><div class="gallery"><h2 class="w3ls_head"><?php echo $is_new?'ADD PAYMENT METHOD':'PAYMENT METHOD DETAILS'; ?></h2><div class="gallery-grids"><div class="panel-body"><div class="form">
<div class="form-group"><div class="col-lg-2"><button class="btn btn-primary" type="button" onclick="document.location='home.php?<?php echo encryptGET('act=view-payment-methods'); ?>'">Back</button></div></div><br /><p>&nbsp;</p>
<?php if(!$is_new){ ?><div class="fp-card fp-hero"><div class="fp-cover"></div><div class="fp-id"><span class="fp-avatar"><i class="fa fa-credit-card"></i></span><div class="fp-name"><h1><?php echo $payment_h($method['display_name']); ?> <span class="fp-badge<?php echo (int)$method['is_active']===1?'':' fp-off'; ?>"><?php echo (int)$method['is_active']===1?'Active':'Inactive'; ?></span></h1><p><?php echo $payment_h($method['method_code'].' · '.ucfirst($method['provider']).' · '.ucfirst($method['environment']).' · Updated '.$method['updated_at']); ?></p></div></div></div><?php } ?>
<?php if($error!==''){ ?><div class="alert alert-danger"><?php echo $payment_h($error); ?></div><?php } ?>
<?php if($saved_message!==''){ ?><div class="alert alert-success"><?php echo $payment_h($saved_message); ?></div><?php } ?>
<form class="cmxform form-horizontal" method="post" action="">
<div class="form-group"><label class="control-label col-lg-3">Method name <span style="color:red">*</span></label><div class="col-lg-6"><input class="form-control" name="display_name" value="<?php echo $payment_h($method['display_name']); ?>" required></div></div>
<div class="form-group"><label class="control-label col-lg-3">Method code <span style="color:red">*</span></label><div class="col-lg-6"><input class="form-control" name="method_code" value="<?php echo $payment_h($method['method_code']); ?>" <?php echo $is_new?'required pattern="[a-z0-9_-]{2,60}"':'readonly'; ?>><span class="help-block">Use <strong>mpesa</strong> or <strong>paypal</strong> to supply the live payment integration.</span></div></div>
<div class="form-group"><label class="control-label col-lg-3">Provider <span style="color:red">*</span></label><div class="col-lg-6"><select class="form-control" id="provider" name="provider" onchange="paymentProviderFields()"><option value="mpesa" <?php echo $method['provider']==='mpesa'?'selected':''; ?>>M-Pesa</option><option value="paypal" <?php echo $method['provider']==='paypal'?'selected':''; ?>>PayPal</option><option value="other" <?php echo $method['provider']==='other'?'selected':''; ?>>Other</option></select></div></div>
<div class="form-group"><label class="control-label col-lg-3">Environment <span style="color:red">*</span></label><div class="col-lg-6"><select class="form-control" name="environment"><option value="sandbox" <?php echo $method['environment']==='sandbox'?'selected':''; ?>>Sandbox</option><option value="live" <?php echo $method['environment']==='live'?'selected':''; ?>>Live</option></select></div></div>
<div class="form-group"><label class="control-label col-lg-3">Status</label><div class="col-lg-6"><label><input type="checkbox" name="is_active" value="1" <?php echo (int)$method['is_active']===1?'checked':''; ?>> Active and available to runtime integrations</label></div></div>
<div id="mpesa_fields"><h4 class="col-lg-offset-3 col-lg-6">M-Pesa settings</h4><div class="clearfix"></div><?php foreach($mpesa_fields as $key=>$label){ $secret=payment_config_is_secret_key($key); ?><div class="form-group"><label class="control-label col-lg-3"><?php echo $payment_h($label); ?></label><div class="col-lg-6"><input class="form-control" type="<?php echo $secret?'password':'text'; ?>" name="<?php echo $key; ?>" value="<?php echo $payment_h(payment_field_value($config,$key)); ?>" placeholder="<?php echo payment_field_stored($config,$key)?'Stored - leave blank to retain':''; ?>" autocomplete="new-password"></div></div><?php } ?></div>
<div id="paypal_fields"><h4 class="col-lg-offset-3 col-lg-6">PayPal settings</h4><div class="clearfix"></div><?php foreach($paypal_fields as $key=>$label){ $secret=payment_config_is_secret_key($key); ?><div class="form-group"><label class="control-label col-lg-3"><?php echo $payment_h($label); ?></label><div class="col-lg-6"><input class="form-control" type="<?php echo $secret?'password':'text'; ?>" name="<?php echo $key; ?>" value="<?php echo $payment_h(payment_field_value($config,$key)); ?>" placeholder="<?php echo payment_field_stored($config,$key)?'Stored - leave blank to retain':''; ?>" autocomplete="new-password"></div></div><?php } ?></div>
<div class="form-group"><label class="control-label col-lg-3">Additional configuration JSON</label><div class="col-lg-6"><textarea class="form-control" name="additional_json" rows="5" placeholder='{"any_future_provider_field":"value"}'></textarea><span class="help-block">Merged into the encrypted configuration. Existing fields are preserved; secret values are never shown after saving.</span></div></div>
<div class="form-group"><label class="control-label col-lg-3">Notes</label><div class="col-lg-6"><textarea class="form-control" name="notes" rows="4"><?php echo $payment_h($method['notes']); ?></textarea></div></div>
<div class="form-group"><div class="col-lg-offset-3 col-lg-6"><button class="btn btn-primary" name="savepaymentmethod" type="submit">Save payment method</button></div></div>
</form>
<?php if(!$is_new){ ?><hr /><h4>Stored configuration</h4><table class="table"><tbody><?php foreach(payment_config_redact($config) as $key=>$value){ ?><tr><th style="width:32%;"><?php echo $payment_h($key); ?></th><td><pre style="border:0;background:none;margin:0;padding:0;white-space:pre-wrap;"><?php echo $payment_h(is_array($value)?json_encode($value,JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES):$value); ?></pre></td></tr><?php } ?></tbody></table><p class="text-muted">Created: <?php echo $payment_h($method['created_at']); ?> &nbsp; Updated: <?php echo $payment_h($method['updated_at']); ?></p><?php } ?>
</div></div></div></div></company>
<script>
function paymentProviderFields(){ var p=document.getElementById('provider').value; document.getElementById('mpesa_fields').style.display=p==='mpesa'?'block':'none'; document.getElementById('paypal_fields').style.display=p==='paypal'?'block':'none'; }
paymentProviderFields();
</script>
