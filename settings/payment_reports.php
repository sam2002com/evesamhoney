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
$providerFilter = trim((string)@$_REQUEST["provider"]);
$methodFilter = trim((string)@$_REQUEST["method"]);
$fromDate = trim((string)@$_REQUEST["from_date"]);
$toDate = trim((string)@$_REQUEST["to_date"]);

function h($value){
    return htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8');
}

function payment_status_label($status){
    $status = strtolower(trim((string)$status));
    switch($status){
        case "paid":
            return "Paid";
        case "partial":
            return "Partial";
        case "failed":
            return "Failed";
        case "pending":
            return "Pending";
        default:
            return $status !== "" ? ucfirst($status) : "Unknown";
    }
}

function payment_status_badge($status){
    $status = strtolower(trim((string)$status));
    switch($status){
        case "paid":
            return "background:#d4edda;color:#155724;";
        case "partial":
            return "background:#fff3cd;color:#856404;";
        case "failed":
            return "background:#f8d7da;color:#721c24;";
        case "pending":
            return "background:#d1ecf1;color:#0c5460;";
        default:
            return "background:#e9ecef;color:#495057;";
    }
}

$conditions = array("1=1");
if($ownerid !== ""){
    $conditions[] = "pb.clientid='" . string_sanitize($ownerid) . "'";
}
if($fromDate !== ""){
    $conditions[] = "DATE(p.paid_at) >= '" . string_sanitize($fromDate) . "'";
}
if($toDate !== ""){
    $conditions[] = "DATE(p.paid_at) <= '" . string_sanitize($toDate) . "'";
}
if($statusFilter !== "" && $statusFilter !== "all"){
    $conditions[] = "LOWER(p.payment_status)='" . string_sanitize(strtolower($statusFilter)) . "'";
}
if($providerFilter !== "" && $providerFilter !== "all"){
    $conditions[] = "LOWER(p.provider)='" . string_sanitize(strtolower($providerFilter)) . "'";
}
if($methodFilter !== "" && $methodFilter !== "all"){
    $conditions[] = "LOWER(p.method)='" . string_sanitize(strtolower($methodFilter)) . "'";
}
if($search !== ""){
    $safeSearch = string_sanitize($search);
    $conditions[] = "(p.payment_ref LIKE '%$safeSearch%' OR p.receipt_no LIKE '%$safeSearch%' OR p.payer_names LIKE '%$safeSearch%' OR i.invoice_no LIKE '%$safeSearch%' OR pb.package LIKE '%$safeSearch%' OR pb.id LIKE '%$safeSearch%')";
}
$whereSql = implode(" AND ", $conditions);

$summaryRows = fetchValue_array(
    "SELECT
        COUNT(1) AS total_payments,
        COALESCE(SUM(CASE WHEN LOWER(p.payment_status)='paid' THEN 1 ELSE 0 END), 0) AS paid_count,
        COALESCE(SUM(CASE WHEN LOWER(p.payment_status)='partial' THEN 1 ELSE 0 END), 0) AS partial_count,
        COALESCE(SUM(CASE WHEN LOWER(p.payment_status)='failed' THEN 1 ELSE 0 END), 0) AS failed_count,
        COALESCE(SUM(CASE WHEN LOWER(p.payment_status)='pending' THEN 1 ELSE 0 END), 0) AS pending_count,
        COALESCE(SUM(CAST(p.amount_paid AS DECIMAL(18,2))), 0) AS total_amount_paid,
        COALESCE(SUM(CAST(p.balance_after AS DECIMAL(18,2))), 0) AS total_balance_after
     FROM package_booking_invoice_payments p
     LEFT JOIN package_booking_invoice i ON i.id = p.invoiceid
     LEFT JOIN package_booking pb ON pb.id = p.reservationid
     LEFT JOIN client c ON c.id = pb.clientid
     WHERE $whereSql"
);

$summary = sizeof($summaryRows) > 0 ? $summaryRows[0] : array(0,0,0,0,0,0,0);

$payments = fetchValue_array(
    "SELECT p.id, p.invoiceid, p.reservationid, p.payment_ref, p.receipt_no, p.provider, p.method, p.currency,
            p.amount_paid, p.balance_before, p.balance_after, p.payment_status, p.payer_names, p.paid_at,
            i.invoice_no, pb.package, pb.start_date, pb.end_date, COALESCE(c.names, ''), COALESCE(c.mobile, '')
     FROM package_booking_invoice_payments p
     LEFT JOIN package_booking_invoice i ON i.id = p.invoiceid
     LEFT JOIN package_booking pb ON pb.id = p.reservationid
     LEFT JOIN client c ON c.id = pb.clientid
     WHERE $whereSql
     ORDER BY p.paid_at DESC, p.id DESC
     LIMIT 200"
);
?>
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>Payments Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 24px; color: #222; background: #fafafa; }
        .card { border: 1px solid #ddd; border-radius: 10px; padding: 16px; margin-bottom: 16px; background: #fff; }
        .row { display: flex; gap: 16px; flex-wrap: wrap; }
        .col { flex: 1 1 220px; }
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
        <h2>Payments Report</h2>
        <p class="muted">Summary of invoice payments, payment status, and balances.</p>
        <form method="get">
            <div class="row">
                <div class="col">
                    <label>Search</label>
                    <input type="text" name="search" value="<?php echo h($search); ?>" placeholder="Receipt, payment ref, invoice, booking">
                </div>
                <div class="col">
                    <label>Status</label>
                    <select name="status">
                        <?php
                        $statusOptions = array("all" => "All", "paid" => "Paid", "partial" => "Partial", "failed" => "Failed", "pending" => "Pending");
                        foreach($statusOptions as $value => $label){
                            $selected = ($statusFilter === $value || ($statusFilter === "" && $value === "all")) ? "selected" : "";
                            echo '<option value="' . h($value) . '" ' . $selected . '>' . h($label) . '</option>';
                        }
                        ?>
                    </select>
                </div>
                <div class="col">
                    <label>Provider</label>
                    <select name="provider">
                        <?php
                        $providerOptions = array("all" => "All", "paypal" => "PayPal", "mpesa" => "M-Pesa", "card" => "Card", "cash" => "Cash");
                        foreach($providerOptions as $value => $label){
                            $selected = ($providerFilter === $value || ($providerFilter === "" && $value === "all")) ? "selected" : "";
                            echo '<option value="' . h($value) . '" ' . $selected . '>' . h($label) . '</option>';
                        }
                        ?>
                    </select>
                </div>
                <div class="col">
                    <label>Method</label>
                    <select name="method">
                        <?php
                        $methodOptions = array("all" => "All", "card" => "Card", "mobile_money" => "Mobile money", "cash" => "Cash", "paypal" => "PayPal");
                        foreach($methodOptions as $value => $label){
                            $selected = ($methodFilter === $value || ($methodFilter === "" && $value === "all")) ? "selected" : "";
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
            <a class="btn btn-secondary" href="payment_reports.php">Reset</a>
        </form>
    </div>

    <div class="row">
        <div class="card col"><div class="label">Total payments</div><div class="metric"><?php echo h($summary[0]); ?></div></div>
        <div class="card col"><div class="label">Paid</div><div class="metric"><?php echo h($summary[1]); ?></div></div>
        <div class="card col"><div class="label">Partial</div><div class="metric"><?php echo h($summary[2]); ?></div></div>
        <div class="card col"><div class="label">Failed</div><div class="metric"><?php echo h($summary[3]); ?></div></div>
        <div class="card col"><div class="label">Pending</div><div class="metric"><?php echo h($summary[4]); ?></div></div>
    </div>

    <div class="card">
        <div class="row">
            <div class="col">
                <div class="label">Total amount paid</div>
                <div class="metric"><?php echo h(number_format((float)$summary[5], 2)); ?></div>
            </div>
            <div class="col">
                <div class="label">Total balance after</div>
                <div class="metric"><?php echo h(number_format((float)$summary[6], 2)); ?></div>
            </div>
        </div>
    </div>

    <div class="card">
        <h3>Payments</h3>
        <table>
            <thead>
                <tr>
                    <th>ID</th>
                    <th>Invoice</th>
                    <th>Booking</th>
                    <th>Client</th>
                    <th>Payment Ref</th>
                    <th>Receipt</th>
                    <th>Provider</th>
                    <th>Method</th>
                    <th>Amount</th>
                    <th>Balance After</th>
                    <th>Status</th>
                    <th>Paid At</th>
                    <th>Action</th>
                </tr>
            </thead>
            <tbody>
            <?php foreach($payments as $row){ ?>
                <tr>
                    <td><?php echo h($row[0]); ?></td>
                    <td><?php echo h($row[14] !== "" ? $row[14] : $row[1]); ?></td>
                    <td><?php echo h($row[15]); ?></td>
                    <td>
                        <strong><?php echo h($row[18] !== "" ? $row[18] : "-"); ?></strong><br>
                        <span class="muted"><?php echo h($row[19] !== "" ? $row[19] : "-"); ?></span>
                    </td>
                    <td><?php echo h($row[3]); ?></td>
                    <td><?php echo h($row[4]); ?></td>
                    <td><?php echo h($row[5]); ?></td>
                    <td><?php echo h($row[6]); ?></td>
                    <td><?php echo h($row[7]); ?> <?php echo h(number_format((float)$row[8], 2)); ?></td>
                    <td><?php echo h($row[7]); ?> <?php echo h(number_format((float)$row[10], 2)); ?></td>
                    <td><span class="badge" style="<?php echo h(payment_status_badge($row[11])); ?>"><?php echo h(payment_status_label($row[11])); ?></span></td>
                    <td><?php echo h($row[13]); ?></td>
                    <td><a class="btn" href="../appi/booking_admin.remote.php?reservationid=<?php echo h($row[2]); ?>">Open booking</a></td>
                </tr>
            <?php } ?>
            </tbody>
        </table>
    </div>
</body>
</html>
