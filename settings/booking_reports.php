<?php
session_start();
set_time_limit(120);
header('Content-Type: text/html; charset=UTF-8');

require_once("../include/dbinfo.inc.php");
require_once("../include/admin.func.php");

if(!isset($_SESSION["usertype"]) || ($_SESSION["usertype"] != "director" && $_SESSION["usertype"] != "staff")){
    header("location: ../login.php");
    exit;
}

$con = connect_DB();
$ownerid = trim((string)@$_SESSION["ownerid"]);
$search = trim((string)@$_REQUEST["search"]);
$statusFilter = trim((string)@$_REQUEST["status"]);
$fromDate = trim((string)@$_REQUEST["from_date"]);
$toDate = trim((string)@$_REQUEST["to_date"]);

function h($value){
    return htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8');
}

function normalized_booking_status($bookingStatus, $fallbackStatus = ""){
    $value = strtolower(trim((string)$bookingStatus));
    $fallback = strtolower(trim((string)$fallbackStatus));
    if($value === ""){
        $value = $fallback;
    }
    if(in_array($value, array("2", "confirmed"))){
        return "confirmed";
    }
    if(in_array($value, array("3", "active"))){
        return "active";
    }
    if(in_array($value, array("98", "cancelled"))){
        return "cancelled";
    }
    if(in_array($value, array("99", "completed"))){
        return "completed";
    }
    if(in_array($value, array("0", "1", "pending")) || $value === ""){
        return "pending";
    }
    return $value;
}

function booking_status_label($status){
    switch($status){
        case "pending":
            return "Pending confirmation";
        case "confirmed":
            return "Confirmed";
        case "active":
            return "Active";
        case "completed":
            return "Completed";
        case "cancelled":
            return "Cancelled";
        default:
            return ucfirst($status);
    }
}

function booking_status_badge($status){
    switch($status){
        case "pending":
            return "background:#fff3cd;color:#856404;";
        case "confirmed":
            return "background:#d1ecf1;color:#0c5460;";
        case "active":
            return "background:#d4edda;color:#155724;";
        case "completed":
            return "background:#e2e3e5;color:#383d41;";
        case "cancelled":
            return "background:#f8d7da;color:#721c24;";
        default:
            return "background:#e9ecef;color:#495057;";
    }
}

$conditions = array("1=1");
if($ownerid !== ""){
    $conditions[] = "pb.clientid='" . string_sanitize($ownerid) . "'";
}
if($fromDate !== ""){
    $conditions[] = "DATE(pb.dated) >= '" . string_sanitize($fromDate) . "'";
}
if($toDate !== ""){
    $conditions[] = "DATE(pb.dated) <= '" . string_sanitize($toDate) . "'";
}
if($statusFilter !== "" && $statusFilter !== "all"){
    $safeStatus = string_sanitize($statusFilter);
    if($safeStatus === "pending"){
        $conditions[] = "LOWER(pb.status) IN ('0','1','pending')";
    }else if($safeStatus === "confirmed"){
        $conditions[] = "LOWER(pb.status) IN ('2','confirmed')";
    }else if($safeStatus === "active"){
        $conditions[] = "LOWER(pb.status) IN ('3','active')";
    }else if($safeStatus === "completed"){
        $conditions[] = "LOWER(pb.status) IN ('99','completed')";
    }else if($safeStatus === "cancelled"){
        $conditions[] = "LOWER(pb.status) IN ('98','cancelled')";
    }
}
if($search !== ""){
    $safeSearch = string_sanitize($search);
    $conditions[] = "(pb.id LIKE '%$safeSearch%' OR pb.package LIKE '%$safeSearch%' OR c.names LIKE '%$safeSearch%' OR c.mobile LIKE '%$safeSearch%')";
}
$whereSql = implode(" AND ", $conditions);

$summaryRows = fetchValue_array(
    "SELECT
        COUNT(1) AS total_bookings,
        COALESCE(SUM(CASE WHEN LOWER(pb.status) IN ('0','1','pending') THEN 1 ELSE 0 END), 0) AS pending_count,
        COALESCE(SUM(CASE WHEN LOWER(pb.status) IN ('2','confirmed') THEN 1 ELSE 0 END), 0) AS confirmed_count,
        COALESCE(SUM(CASE WHEN LOWER(pb.status) IN ('3','active') THEN 1 ELSE 0 END), 0) AS active_count,
        COALESCE(SUM(CASE WHEN LOWER(pb.status) IN ('99','completed') THEN 1 ELSE 0 END), 0) AS completed_count,
        COALESCE(SUM(CASE WHEN LOWER(pb.status) IN ('98','cancelled') THEN 1 ELSE 0 END), 0) AS cancelled_count,
        COALESCE(SUM(CASE WHEN COALESCE(pr.payment_deposit_confirmed,0) = 1 THEN 1 ELSE 0 END), 0) AS payment_confirmed_count,
        COALESCE(SUM(CAST(pb.amount_due AS DECIMAL(18,2))), 0) AS total_amount_due
     FROM package_booking pb
     LEFT JOIN package_reservation pr ON pr.id = pb.id
     LEFT JOIN client c ON c.id = pb.clientid
     WHERE $whereSql"
);

$summary = sizeof($summaryRows) > 0 ? $summaryRows[0] : array(0,0,0,0,0,0,0,0);

$bookings = fetchValue_array(
    "SELECT pb.id, pb.package, pb.start_date, pb.end_date, pb.dated, pb.status, pb.clientid,
            COALESCE(pr.payment_deposit_confirmed, 0), pb.amount_due, pb.tourist_manifest, pb.additional_info,
            COALESCE(c.names, ''), COALESCE(c.mobile, ''), COALESCE(c.email, ''),
            pb.confirmation_status
     FROM package_booking pb
     LEFT JOIN package_reservation pr ON pr.id = pb.id
     LEFT JOIN client c ON c.id = pb.clientid
     WHERE $whereSql
     ORDER BY pb.dated DESC, pb.id DESC
     LIMIT 200"
);
?>
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>Bookings Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 24px; color: #222; background: #fafafa; }
        .card { border: 1px solid #ddd; border-radius: 10px; padding: 16px; margin-bottom: 16px; background: #fff; }
        .row { display: flex; gap: 16px; flex-wrap: wrap; }
        .col { flex: 1 1 240px; }
        .metric { font-size: 28px; font-weight: 800; margin-top: 6px; }
        .label { color: #666; font-size: 12px; text-transform: uppercase; letter-spacing: .04em; }
        input, select { padding: 8px; width: 100%; box-sizing: border-box; margin: 4px 0 12px; }
        button, .btn { padding: 10px 16px; cursor: pointer; display: inline-block; text-decoration: none; border: 0; border-radius: 6px; background: #0b5; color: #fff; }
        .btn-secondary { background: #555; }
        table { border-collapse: collapse; width: 100%; background: #fff; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; vertical-align: top; }
        th { background: #f5f5f5; }
        .badge { display: inline-block; padding: 4px 10px; border-radius: 999px; font-size: 12px; font-weight: 700; }
        .muted { color: #666; }
    </style>
</head>
<body>
    <div class="card">
        <h2>Bookings Report</h2>
        <p class="muted">Summary of bookings, payment confirmation, and booking status.</p>
        <form method="get">
            <div class="row">
                <div class="col">
                    <label>Search</label>
                    <input type="text" name="search" value="<?php echo h($search); ?>" placeholder="Booking ID, package, client">
                </div>
                <div class="col">
                    <label>Status</label>
                    <select name="status">
                        <?php
                        $statusOptions = array(
                            "all" => "All",
                            "pending" => "Pending",
                            "confirmed" => "Confirmed",
                            "active" => "Active",
                            "completed" => "Completed",
                            "cancelled" => "Cancelled"
                        );
                        foreach($statusOptions as $value => $label){
                            $selected = ($statusFilter === $value || ($statusFilter === "" && $value === "all")) ? "selected" : "";
                            echo '<option value="' . h($value) . '" ' . $selected . '>' . h($label) . '</option>';
                        }
                        ?>
                    </select>
                </div>
                <div class="col">
                    <label>From</label>
                    <input type="date" name="from_date" value="<?php echo h($fromDate); ?>">
                </div>
                <div class="col">
                    <label>To</label>
                    <input type="date" name="to_date" value="<?php echo h($toDate); ?>">
                </div>
            </div>
            <button type="submit">Filter Report</button>
            <a class="btn btn-secondary" href="booking_reports.php">Reset</a>
        </form>
    </div>

    <div class="row">
        <div class="card col"><div class="label">Total bookings</div><div class="metric"><?php echo h($summary[0]); ?></div></div>
        <div class="card col"><div class="label">Payment confirmed</div><div class="metric"><?php echo h($summary[6]); ?></div></div>
        <div class="card col"><div class="label">Pending</div><div class="metric"><?php echo h($summary[1]); ?></div></div>
        <div class="card col"><div class="label">Active</div><div class="metric"><?php echo h($summary[3]); ?></div></div>
        <div class="card col"><div class="label">Completed</div><div class="metric"><?php echo h($summary[4]); ?></div></div>
        <div class="card col"><div class="label">Cancelled</div><div class="metric"><?php echo h($summary[5]); ?></div></div>
    </div>

    <div class="card">
        <div class="label">Total amount due</div>
        <div class="metric"><?php echo h(number_format((float)$summary[7], 2)); ?></div>
    </div>

    <div class="card">
        <h3>Bookings</h3>
        <table>
            <thead>
                <tr>
                    <th>ID</th>
                    <th>Package</th>
                    <th>Client</th>
                    <th>Dates</th>
                    <th>Status</th>
                    <th>Payment</th>
                    <th>Amount Due</th>
                    <th>Booked On</th>
                    <th>Action</th>
                </tr>
            </thead>
            <tbody>
            <?php foreach($bookings as $row){
                $normalizedStatus = normalized_booking_status($row[5], "");
            ?>
                <tr>
                    <td><?php echo h($row[0]); ?></td>
                    <td><?php echo h($row[1]); ?></td>
                    <td>
                        <strong><?php echo h($row[11] !== "" ? $row[11] : "-"); ?></strong><br>
                        <span class="muted"><?php echo h($row[12] !== "" ? $row[12] : "-"); ?></span><br>
                        <span class="muted"><?php echo h($row[13] !== "" ? $row[13] : "-"); ?></span>
                    </td>
                    <td><?php echo h($row[2]); ?> to <?php echo h($row[3]); ?></td>
                    <td><span class="badge" style="<?php echo h(booking_status_badge($normalizedStatus)); ?>"><?php echo h(booking_status_label($normalizedStatus)); ?></span></td>
                    <td><?php echo ((int)$row[7] === 1 ? "Yes" : "No"); ?></td>
                    <td><?php echo h(number_format((float)$row[8], 2)); ?></td>
                    <td><?php echo h($row[4]); ?></td>
                    <td><a class="btn" href="../appi/booking_admin.remote.php?reservationid=<?php echo h($row[0]); ?>">Open</a></td>
                </tr>
            <?php } ?>
            </tbody>
        </table>
    </div>
</body>
</html>
