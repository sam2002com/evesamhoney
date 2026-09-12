<section class="wrapper">
<div class="gallery">
        <h2 class="w3ls_head">ADD BOOKING LINE</h2>
        <div class="gallery-grids">
                <div class="panel-body">
                        <div class="form">
                                <?php
                                if(isset($_POST['cmdopen']))
                                {
                                        $reservationid = string_sanitize(@$_POST['reservationid']);
                                        if($reservationid=="")
                                        {
                                                echo "<center><font color=red>Reservation ID is mandatory</font></center>";
                                        }
                                        else
                                        {
                                                $packageid = fetchValue_query("select packageid from package_reservation where id='$reservationid'",0);
                                                if($packageid=="")
                                                {
                                                        $packageid = string_sanitize(@$_POST['packageid']);
                                                }
                                                if($packageid=="")
                                                {
                                                        echo "<center><font color=red>Package ID or Reservation ID not found</font></center>";
                                                }
                                                else
                                                {
                                                        header("location:home.php?act=package-itinerary-settings&rid=$packageid");
                                                        exit;
                                                }
                                        }
                                }
                                ?>
                                <div class="form-group">
                                        <div class="col-lg-offset-0 col-lg-1">
                                                <button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=dashboard'">Back</button>
                                        </div>
                                </div>
                        </div>
                        <br />
                        <p>&nbsp;</p>
                        <form class="cmxform form-horizontal " id="frmApp" method="post" action="">
                                <div class="form-group ">
                                        <label for="reservationid" class="control-label col-lg-3">Reservation ID</label>
                                        <div class="col-lg-6">
                                                <input class=" form-control" id="reservationid" name="reservationid" value="<?php echo @$_REQUEST["reservationid"]; ?>" type="text">
                                        </div>
                                </div>
                                <div class="form-group ">
                                        <label for="packageid" class="control-label col-lg-3">Package ID</label>
                                        <div class="col-lg-6">
                                                <input class=" form-control" id="packageid" name="packageid" value="<?php echo @$_REQUEST["packageid"]; ?>" type="text">
                                        </div>
                                </div>
                                <div class="form-group">
                                        <div class="col-lg-offset-3 col-lg-6">
                                                <button class="btn btn-primary" name="cmdopen" type="submit">Open itinerary setup</button>
                                                <button class="btn btn-default" type="reset">Reset</button>
                                        </div>
                                </div>
                        </form>
                </div>
        </div>
</div>
</section>
