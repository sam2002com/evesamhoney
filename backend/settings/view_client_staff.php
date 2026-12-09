<section class="wrapper">
<div class="gallery">
        <h2 class="w3ls_head">VIEW STAFF</h2>
        <div class="gallery-grids">
                <div>
                        <?php
                        if(@$_REQUEST['do'] == 'del')
                        {
                                $id = @$_REQUEST['id'];
                                fetchValue_query("delete from client where id='$id'","");
                                header("location:home.php?act=view-client-staff");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'dis')
                        {
                                $id = @$_REQUEST['id'];
                                fetchValue_query("update client set status='0' where id='$id'","");
                                header("location:home.php?act=view-client-staff");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'en')
                        {
                                $id = @$_REQUEST['id'];
                                fetchValue_query("update client set status='1' where id='$id'","");
                                header("location:home.php?act=view-client-staff");
                                exit;
                        }
                        else if(@$_REQUEST['do'] == 'edit')
                        {
                                header("location:home.php?act=client-staff-details&cid=".@$_REQUEST['id']);
                                exit;
                        }
                        else
                        {
                                if($search_str!="")
                                {
                                        $where=" and (names like '%$search_str%' or mobile like '%$search_str%')";
                                        $title_str="Search results";
                                }else{
                                        $where="";
                                        $title_str="Staff";
                                }

                                $counts=(int)fetchValue_query("select count(1) from client where client_type in ('staff','host') and (status='0' or status='1') $where","0");
                        ?>
                        <div class="form-group">
                                <div class="col-lg-offset-0 col-lg-1">
                                        <button class="btn btn-primary" name="addstaff" type="button" onclick="document.location='home.php?act=add-client&t=s'">Add Staff/Tour guide</button>
                                </div>
                        </div>
                        <br />
                        <p>&nbsp;</p>
                        <h4><span><?php echo "$title_str ($counts)"; ?></span></h4>
                        <p>&nbsp;</p>
                        <form name="frmApp" method="post" action="#" enctype="multipart/form-data">
                                <div class="form-group">
                                        <div class="col-lg-6">
                                                <input class="form-control" name="txtSearch" type="text" placeholder=" Search" value="<?php echo @$search_str; ?>">
                                        </div>
                                </div>
                        </form>
                        <table class="table" ui-jq="footable" ui-options='{"paging":{"enabled":true},"filtering":{"enabled":true},"sorting":{"enabled":true}}'>
                                <thead>
                                        <tr>
                                                <th data-breakpoints="xs">Index</th>
                                                <th>Names</th>
                                                <th>Email</th>
                                                <th>Mobile</th>
                                                <th>Section</th>
                                                <th>Action</th>
                                        </tr>
                                </thead>
                                <tbody>
                                <?php
                                $max=50;
                                $start=(int)@$_REQUEST['index'];
                                $act=@$_REQUEST['act'];
                                $get_client = fetchValue_array("select * from client where client_type in ('staff','host') and (status='0' or status='1') $where order by names asc limit $start,$max");
                                $x=0;
                                foreach($get_client as $client)
                                {
                                        $x+=1;
                                ?>
                                        <tr data-expanded="true">
                                                <td><?php echo ($x+$start); ?></td>
                                                <td><a href="home.php?act=client-staff-details&cid=<?php echo $client[0]; ?>"><?php echo $client[1]; ?></a></td>
                                                <td><?php echo $client[5]; ?></td>
                                                <td><?php echo $client[3]; ?></td>
                                                <td><?php echo $client[13]; ?></td>
                                                <td>
                                                        <a href="home.php?act=view-client-staff&do=edit&id=<?php echo $client[0]; ?>"><i class="fa fa-edit zoomicon" title="edit"></i></a>
                                                        <a href="home.php?act=view-client-staff&do=del&id=<?php echo $client[0]; ?>" onclick="return confirm('Are you sure you want to delete?')"><i class="fa fa-remove zoomicon" style="color:#FF0000" title="delete"></i></a>
                                                </td>
                                        </tr>
                                <?php
                                }
                                ?>
                                </tbody>
                        </table>
                        <?php
                        }
                        ?>
                </div>
        </div>
</div>
</section>
