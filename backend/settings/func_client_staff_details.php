<section class="wrapper">
<div class="gallery">
        <h2 class="w3ls_head">STAFF DETAILS</h2>
        <div class="gallery-grids">
                <div>
                        <?php
                        $id = row_id(@$_REQUEST['cid']);

                        if(@$_REQUEST['do'] == 'cd')
                        {
                                fetchValue_query("update client set deviceid='' where id='$id'","");
                                proc_log("client",$id,"Disconnected client device","Disconnect");
                                header("location:home.php?act=client-staff-details&cid=$id");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'd')
                        {
                                fetchValue_query("update client set status='0' where id='$id'","");
                                proc_log("client",$id,"Disabled staff user","Disabled");
                                header("location:home.php?act=client-staff-details&cid=$id");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'e')
                        {
                                fetchValue_query("update client set status='1' where id='$id'","");
                                proc_log("client",$id,"Enabled staff user","Enabled");
                                header("location:home.php?act=client-staff-details&cid=$id");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'edit')
                        {
                                $rs_client = fetchValue_array("select * from client where id='$id'");
                                $profiles = @$rs_client[0];
                                if(isset($_POST['updateclient']))
                                {
                                        $names = string_sanitize(@$_POST['names']);
                                        $username = string_sanitize(@$_POST['username']);
                                        $phone = string_sanitize(@$_POST['phone']);
                                        $sectionid = string_sanitize(@$_POST['sectionid']);
                                        $role = string_sanitize(@$_POST['role']);
                                        $client_type = string_sanitize(@$_POST['client_type']);
                                        $extension = string_sanitize(@$_POST['extension']);
                                        $newpass = @$_POST['newpass'];
                                        $confirmpass = @$_POST['confirmpass'];
                                        $rights = fetchValue_query("select rights from users_roles where role='".@$role."'",0);
                                        $check1 = fetchValue_query("select count(1) from client where email='$username' and id<>'$id'","0");
                                        if((int)$check1 == 0)
                                        {
                                                fetchValue_query("update client set names='$names', email='$username', mobile='$phone', client_type='$client_type', role='$role', rights='$rights', sectionid='$sectionid', extension='$extension' where id='$id'","");
                                                if(!empty($newpass) && !empty($confirmpass))
                                                {
                                                        if($newpass == $confirmpass)
                                                        {
                                                                $newpassword = string_sanitize(password_make($newpass));
                                                                fetchValue_query("update client set password='$newpassword' where id='$id'","");
                                                        }
                                                        else
                                                        {
                                                                echo "<center><font color=red>New password and Confirm password do not match</font></center>";
                                                        }
                                                }
                                                header("location:home.php?act=view-client-staff");
                                                exit;
                                        }
                                        else
                                        {
                                                echo "<center><font color=red>The username already exist.</font></center>";
                                        }
                                }

                                $names = @$profiles[1];
                                $phone = @$profiles[3];
                                $extension = @$profiles[14];
                        ?>
                        <div class="panel-body">
                                <div class="col-lg-offset-0 col-lg-1">
                                        <button class="btn btn-primary" name="btnBack" type="button" onclick="document.location='home.php?act=view-client-staff'">Back</button>
                                </div>
                                <br />
                                <p>&nbsp;</p>
                                <h4><span>Edit Staff</span></h4>
                                <p>&nbsp;</p>
                                <form class="cmxform form-horizontal " id="signupForm" method="post" action="">
                                        <div class="form-group ">
                                                <label class="control-label col-lg-3">Names</label>
                                                <div class="col-lg-6">
                                                        <input class=" form-control" name="names" value="<?php echo $names; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group ">
                                                <label class="control-label col-lg-3">Email</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control " name="username" readonly value="<?php echo @$profiles[5]; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group ">
                                                <label class="control-label col-lg-3">Mobile</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control " name="phone" value="<?php echo $phone; ?>" type="text" required="">
                                                </div>
                                        </div>
                                        <div class="form-group ">
                                                <label class="control-label col-lg-3">Extension</label>
                                                <div class="col-lg-6">
                                                        <input class="form-control " name="extension" value="<?php echo $extension; ?>" type="text">
                                                </div>
                                        </div>
                                        <div class="form-group ">
                                                <label class="control-label col-lg-3">Change password</label>
                                                <div class="col-lg-6">
                                                        <input type="checkbox" onclick="if(this.checked==true){document.getElementById('p').style.display='block';document.getElementById('cp').style.display='block';} else {document.getElementById('p').style.display='none';document.getElementById('cp').style.display='none';}">
                                                </div>
                                        </div>
                                        <div id="p" class="form-group" style="display:none">
                                                <label class="control-label col-lg-3">New password</label>
                                                <div class="col-lg-6">
                                                        <input class=" form-control" name="newpass" value="" type="password">
                                                </div>
                                        </div>
                                        <div id="cp" class="form-group" style="display:none">
                                                <label class="control-label col-lg-3">Confirm password</label>
                                                <div class="col-lg-6">
                                                        <input class=" form-control" name="confirmpass" value="" type="password">
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="col-sm-3 control-label col-lg-3">Account Type</label>
                                                <div class="col-lg-6">
                                                        <select class="form-control" name="client_type">
                                                                <option value="staff" <?php if(@$profiles[7]=="staff" || @$profiles[7]==""){?> selected="selected" <?php } ?>>Staff</option>
                                                                <option value="host" <?php if(@$profiles[7]=="host"){?> selected="selected" <?php } ?>>Tour guide</option>
                                                                <option value="director" <?php if(@$profiles[7]=="director"){?> selected="selected" <?php } ?>>Director</option>
                                                        </select>
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="col-sm-3 control-label col-lg-3">Section</label>
                                                <div class="col-lg-6">
                                                        <select class="form-control" name="sectionid">
                                                                <option value="" <?php if(@$profiles[13]==""){?> selected="selected" <?php } ?>>All</option>
                                                                <?php
                                                                $rs_sections = fetchValue_array("select * from users_sections");
                                                                foreach($rs_sections as $section)
                                                                {
                                                                ?>
                                                                        <option value="<?php echo $section[0]; ?>" <?php if(@$profiles[13]==$section[0]){?> selected="selected" <?php } ?>><?php echo $section[1]; ?></option>
                                                                <?php
                                                                }
                                                                ?>
                                                        </select>
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <label class="col-sm-3 control-label col-lg-3">User role</label>
                                                <div class="col-lg-6">
                                                        <select class="form-control" name="role">
                                                                <?php
                                                                $rs_roles = fetchValue_array("select * from users_roles");
                                                                foreach($rs_roles as $role)
                                                                {
                                                                ?>
                                                                        <option value="<?php echo $role[0]; ?>" <?php if(@$profiles[15]==$role[1]){?> selected="selected" <?php } ?>><?php echo $role[2]; ?></option>
                                                                <?php
                                                                }
                                                                ?>
                                                        </select>
                                                </div>
                                        </div>
                                        <div class="form-group">
                                                <div class="col-lg-offset-3 col-lg-6">
                                                        <button class="btn btn-primary" name="updateclient" type="submit">Update</button>
                                                        <button class="btn btn-default" type="reset">Reset</button>
                                                </div>
                                        </div>
                                </form>
                        </div>
                        <?php
                        }
                        else
                        {
                                $rs_staff = fetchValue_array("select * from client where id='$id'");
                                $profiles = @$rs_staff[0];
                        ?>
                        <div class="panel-body">
                                <div class="col-lg-offset-0 col-lg-1">
                                        <button class="btn btn-primary" name="cmdback" type="button" onclick="document.location='home.php?act=view-client-staff'">Back</button>
                                </div>
                                <br />
                                <p>&nbsp;</p>
                                <h4><span>Staff Details</span></h4>
                                <p>&nbsp;</p>
                                <table class="table">
                                        <tr><th>Names</th><td><?php echo @$profiles[1]; ?></td></tr>
                                        <tr><th>Email</th><td><?php echo @$profiles[5]; ?></td></tr>
                                        <tr><th>Mobile</th><td><?php echo @$profiles[3]; ?></td></tr>
                                        <tr><th>Client Type</th><td><?php echo @$profiles[7]; ?></td></tr>
                                        <tr><th>Status</th><td><?php echo @$profiles[6]; ?></td></tr>
                                        <tr><th>Extension</th><td><?php echo @$profiles[14]; ?></td></tr>
                                </table>
                                <p>
                                        <a class="btn btn-primary" href="home.php?act=client-staff-details&cid=<?php echo $id; ?>&do=edit">Edit</a>
                                        <a class="btn btn-warning" href="home.php?act=client-staff-details&cid=<?php echo $id; ?>&do=cd">Disconnect</a>
                                        <a class="btn btn-danger" href="home.php?act=client-staff-details&cid=<?php echo $id; ?>&do=d" onclick="return confirm('Disable this staff user?')">Disable</a>
                                        <a class="btn btn-success" href="home.php?act=client-staff-details&cid=<?php echo $id; ?>&do=e">Enable</a>
                                </p>
                        </div>
                        <?php
                        }
                        ?>
                </div>
        </div>
</div>
</section>
