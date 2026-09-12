<productitem class="wrapper">
<div class="gallery">
        <h2 class="w3ls_head">PRODUCT ITEM DETAILS</h2>
        <div class="gallery-grids">
                <div>
                        <?php
                        $id=@$_REQUEST["pid"];
                        $rs_product_item=fetchValue_array("select * from product_items where id='$id'");
                        $product_item=@$rs_product_item[0];

                        if(@$_REQUEST['do'] == 'del')
                        {
                                $dup=@fetchValue_query("select count(1) from production_product where product_itemid='$id'","0");
                                if((int)$dup == 0)
                                {
                                        fetchValue_query("delete from product_items where id='$id'","");
                                        fetchValue_query("delete from product_ingredient where product_itemid='$id'","");
                                        fetchValue_query("delete from product_item_activity where product_itemid='$id'","");
                                        fetchValue_query("delete from product_item_activity_inputbyproduct where product_itemid='$id'","");
                                        fetchValue_query("delete from product_item_activity_outputbyproduct where product_itemid='$id'","");
                                        fetchValue_query("delete from product_item_activity_rawmaterial where product_itemid='$id'","");
                                        header("location:home.php?act=view-product-item");
                                        exit;
                                }
                                else
                                {
                                        echo "<center><font color=red>This product item has product attached, remove all product first</font></center>";
                                }
                        }
                        else if(isset($_POST['updateproductitem']))
                        {
                                $item = @$_POST['item'];
                                $units = @$_POST['units'];
                                $production_line = json_encode(@$_POST['production_line']);
                                $production_cost = @$_POST['production_cost'];
                                $business_cost = @$_POST['business_cost'];
                                $sms_alert = json_encode(@$_POST['sms_alert']);
                                $notification_alert = json_encode(@$_POST['notification_alert']);
                                $incharge = json_encode(@$_POST['incharge']);
                                fetchValue_query("update product_items set item='$item', units='$units', production_line='$production_line', production_cost='$production_cost', business_cost='$business_cost', alertee_notification='$notification_alert', alertee_sms='$sms_alert', incharge='$incharge' where id='$id' and clientid='".@$_SESSION["ownerid"]."'","");
                                header("location:home.php?act=product-item-details&pid=$id");
                                exit;
                        }
                        ?>
                        <div class="panel-body">
                                <div class="col-lg-offset-0 col-lg-1">
                                        <button class="btn btn-primary" type="button" onclick="document.location='home.php?act=view-product-item'">Back</button>
                                </div>
                                <br />
                                <p>&nbsp;</p>
                                <p>
                                        <a class="btn btn-primary" href="home.php?act=product-item-details&pid=<?php echo $id; ?>&do=edit">Edit</a>
                                        <a class="btn btn-warning" href="home.php?act=view-product-ingredient&pid=<?php echo $id; ?>">Ingredients</a>
                                        <a class="btn btn-danger" href="home.php?act=product-item-details&pid=<?php echo $id; ?>&do=del" onclick="return confirm('Delete this product item?')">Delete</a>
                                </p>
                                <table class="table">
                                        <tr><th>Item</th><td><?php echo @$product_item[1]; ?></td></tr>
                                        <tr><th>Units</th><td><?php echo @$product_item[2]; ?></td></tr>
                                        <tr><th>Production Cost</th><td><?php echo @$product_item[4]; ?></td></tr>
                                        <tr><th>Selling Price</th><td><?php echo @$product_item[5]; ?></td></tr>
                                </table>
                                <?php if(@$_REQUEST['do'] == 'edit'){ ?>
                                <form class="cmxform form-horizontal" method="post" action="">
                                        <div class="form-group">
                                                <label class="control-label col-lg-3">Product Item</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control" name="item" value="<?php echo @$product_item[1]; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="control-label col-lg-3">Measuring Units</label>
                                                <div class="col-lg-6">
                                                        <select class="form-control" name="units">
                                                                <option value="">--Select measuring unit--</option>
                                                                <option value="Kilograms" <?php if(@$product_item[2]=="Kilograms"){?> selected="selected" <?php } ?>>Kilograms</option>
                                                                <option value="Litres" <?php if(@$product_item[2]=="Litres"){?> selected="selected" <?php } ?>>Litres</option>
                                                                <option value="Count Items" <?php if(@$product_item[2]=="Count Items"){?> selected="selected" <?php } ?>>Count Items</option>
                                                        </select>
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="control-label col-lg-3">Production Cost</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control" name="production_cost" value="<?php echo @$product_item[4]; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="control-label col-lg-3">Selling Price</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control" name="business_cost" value="<?php echo @$product_item[5]; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <div class="col-lg-offset-3 col-lg-6">
                                                        <button class="btn btn-primary" name="updateproductitem" type="submit">Update</button>
                                                </div>
                                        </div>
                                </form>
                                <?php } ?>
                        </div>
                </div>
        </div>
</div>
</productitem>
