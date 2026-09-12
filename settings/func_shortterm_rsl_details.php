<section class="wrapper">
<div class="gallery">
        <h2 class="w3ls_head">SHORTTERM RSL DETAILS</h2>
        <div class="gallery-grids">
                <div>
                        <?php
                        $id = @$_REQUEST['mid'];
                        $rs = fetchValue_array("select * from route_current_trip where id='$id'");
                        $trip = @$rs[0];

                        if(@$_REQUEST['do']=="del")
                        {
                                fetchValue_query("delete from route_current_trip where id='$id'","");
                                header("location:home.php?act=view-shortterm-rsl");
                                exit;
                        }
                        ?>
                        <div class="panel-body">
                                <div class="col-lg-offset-0 col-lg-1">
                                        <button class="btn btn-primary" type="button" onclick="document.location='home.php?act=view-shortterm-rsl'">Back</button>
                                </div>
                                <br />
                                <p>&nbsp;</p>
                                <table class="table">
                                        <tr><th>Regno</th><td><?php echo @$trip[2]; ?></td></tr>
                                        <tr><th>Trip</th><td><?php echo @$trip[3]; ?></td></tr>
                                        <tr><th>Direction</th><td><?php echo @$trip[4]; ?></td></tr>
                                        <tr><th>Trip Type</th><td><?php echo @$trip[5]; ?></td></tr>
                                        <tr><th>Date</th><td><?php echo @$trip[6]; ?></td></tr>
                                        <tr><th>Start Time</th><td><?php echo @$trip[7]; ?></td></tr>
                                        <tr><th>End Time</th><td><?php echo @$trip[8]; ?></td></tr>
                                        <tr><th>Status</th><td><?php echo @$trip[9]; ?></td></tr>
                                        <tr><th>Terminal</th><td><?php echo @$trip[10]; ?></td></tr>
                                        <tr><th>Destination</th><td><?php echo @$trip[11]; ?></td></tr>
                                        <tr><th>Fare</th><td><?php echo @$trip[12]; ?></td></tr>
                                        <tr><th>Charges</th><td><?php echo @$trip[13]; ?></td></tr>
                                </table>
                                <p>
                                        <a class="btn btn-danger" href="home.php?act=route_current_trip-details&mid=<?php echo $id; ?>&do=del" onclick="return confirm('Delete this shortterm RSL?')">Delete</a>
                                </p>
                        </div>
                </div>
        </div>
</div>
</section>
