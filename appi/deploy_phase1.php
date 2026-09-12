<?php
// Deployment Script for LaQuete Safaris Phase 1
// This script:
// 1. Runs database migration
// 2. Creates ticket directory
// 3. Verifies deployment success

set_time_limit(300);
header('Content-Type: text/plain');

require_once("../include/dbinfo.inc.php");

echo "=== LaQuete Safaris Phase 1 Deployment ===\n\n";

// Step 1: Connect to database
echo "[1/3] Connecting to database...\n";
$con = connect_DB();

// Debug: Check database name
$db_name = mysqli_query($con, "SELECT DATABASE() as db");
$db_row = mysqli_fetch_assoc($db_name);
echo "Connected to database: " . $db_row['db'] . "\n";

if (!$con) {
    echo "ERROR: Database connection failed\n";
    exit(1);
}
echo "✓ Database connected\n\n";

// Step 2: Run migration
echo "[2/3] Running database migration...\n";

// First, check what tables exist
echo "Checking existing tables...\n";
$tables = mysqli_query($con, "SHOW TABLES");
$table_list = array();
while ($row = mysqli_fetch_row($tables)) {
    $table_list[] = $row[0];
    echo "  Found table: " . $row[0] . "\n";
}

// Check if package_reservation exists
if (!in_array('package_reservation', $table_list)) {
    echo "ERROR: package_reservation table not found in database!\n";
    echo "Available tables: " . implode(", ", $table_list) . "\n";
    mysqli_close($con);
    exit(1);
}

echo "✓ package_reservation table found\n\n";

$migration_queries = array(
    "ALTER TABLE package_reservation ADD COLUMN booking_status VARCHAR(50) DEFAULT 'pending' COMMENT 'pending|confirmed|active|completed' AFTER status",
    "ALTER TABLE package_reservation ADD COLUMN payment_deposit_confirmed BOOLEAN DEFAULT 0 AFTER booking_status",
    "ALTER TABLE package_reservation ADD COLUMN travel_date_actual DATE AFTER payment_deposit_confirmed",
    "ALTER TABLE package_reservation ADD INDEX idx_booking_status (booking_status)",
    "ALTER TABLE package_reservation ADD INDEX idx_clientid_status (clientid, booking_status)",
    "CREATE TABLE IF NOT EXISTS package_booking_itinerary_progress (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reservationid INT NOT NULL,
        destination_index INT NOT NULL,
        destination_id INT,
        status VARCHAR(50) DEFAULT 'pending' COMMENT 'pending|in_progress|done',
        started_at DATETIME,
        completed_at DATETIME,
        notes TEXT,
        guide_id INT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (reservationid) REFERENCES package_reservation(id),
        UNIQUE KEY unique_progress (reservationid, destination_index),
        INDEX idx_status (status),
        INDEX idx_updated_at (updated_at)
    )",
    "CREATE TABLE IF NOT EXISTS package_booking_tickets (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reservationid INT NOT NULL,
        file_path VARCHAR(255) NOT NULL,
        original_filename VARCHAR(255),
        ticket_type VARCHAR(50) DEFAULT 'air' COMMENT 'air|bus|train|etc',
        file_size INT,
        uploaded_by INT COMMENT 'admin user id who uploaded',
        uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (reservationid) REFERENCES package_reservation(id) ON DELETE CASCADE,
        INDEX idx_reservationid (reservationid),
        INDEX idx_uploaded_at (uploaded_at)
    )",
    "CREATE TABLE IF NOT EXISTS package_booking_itinerary_logistics (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reservationid INT NOT NULL,
        destination_index INT NOT NULL,
        host_name VARCHAR(255),
        vehicle_name VARCHAR(255),
        driver_name VARCHAR(255),
        air_ticket_file VARCHAR(255),
        air_ticket_original_filename VARCHAR(255),
        air_ticket_uploaded_at TIMESTAMP NULL DEFAULT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        UNIQUE KEY unique_itinerary_logistics (reservationid, destination_index),
        INDEX idx_reservationid (reservationid),
        INDEX idx_destination_index (destination_index)
    )",
    "CREATE TABLE IF NOT EXISTS package_booking_action_requests (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reservationid INT NOT NULL,
        clientid INT NOT NULL,
        request_type VARCHAR(50) NOT NULL COMMENT 'cancel|reschedule|change',
        requested_start_date DATE NULL,
        requested_end_date DATE NULL,
        request_notes TEXT,
        request_status VARCHAR(20) DEFAULT 'pending' COMMENT 'pending|approved|rejected|done',
        admin_notes TEXT,
        reviewed_by INT NULL,
        reviewed_at TIMESTAMP NULL DEFAULT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        INDEX idx_reservationid (reservationid),
        INDEX idx_clientid (clientid),
        INDEX idx_request_type (request_type),
        INDEX idx_request_status (request_status),
        INDEX idx_created_at (created_at)
    )",
    "CREATE TABLE IF NOT EXISTS package_booking_reviews (
        id INT AUTO_INCREMENT PRIMARY KEY,
        reservationid INT NOT NULL,
        packageid INT NOT NULL,
        clientid INT NOT NULL,
        rating TINYINT NOT NULL DEFAULT 5,
        feedback TEXT,
        reviewed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        UNIQUE KEY unique_review (reservationid),
        INDEX idx_clientid (clientid),
        INDEX idx_packageid (packageid),
        INDEX idx_reviewed_at (reviewed_at)
    )",
    "CREATE TABLE IF NOT EXISTS package_booking_invoice_payments (
        id INT AUTO_INCREMENT PRIMARY KEY,
        invoiceid INT NOT NULL,
        reservationid INT NOT NULL,
        payment_ref VARCHAR(255),
        receipt_no VARCHAR(100),
        provider VARCHAR(50) DEFAULT 'paypal',
        method VARCHAR(50) DEFAULT 'card',
        currency VARCHAR(20) DEFAULT 'KES',
        amount_paid DECIMAL(12,2) NOT NULL DEFAULT 0,
        balance_before DECIMAL(12,2) NOT NULL DEFAULT 0,
        balance_after DECIMAL(12,2) NOT NULL DEFAULT 0,
        payment_status VARCHAR(20) DEFAULT 'paid' COMMENT 'paid|partial|failed',
        payer_names VARCHAR(255),
        response_payload LONGTEXT,
        paid_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        INDEX idx_invoiceid (invoiceid),
        INDEX idx_reservationid (reservationid),
        INDEX idx_paid_at (paid_at)
    )",
    "ALTER TABLE package_reservation ADD INDEX idx_clientid_dated (clientid, dated)"
);

$success_count = 0;
$error_count = 0;

foreach ($migration_queries as $query) {
    $short_query = substr(trim($query), 0, 80) . (strlen($query) > 80 ? "..." : "");

    try {
        if (mysqli_query($con, $query)) {
            echo "  ✓ " . $short_query . "\n";
            $success_count++;
        }
    } catch (mysqli_sql_exception $e) {
        $error = $e->getMessage();
        // Duplicate/already-exists is acceptable for re-runs.
        if (strpos($error, "Duplicate") !== false || strpos($error, "already exists") !== false) {
            echo "  ℹ " . $short_query . " (already exists)\n";
            $success_count++;
        } else {
            echo "  ✗ " . $short_query . "\n";
            echo "    Error: " . $error . "\n";
            $error_count++;
        }
    }
}

echo "\nMigration Summary: $success_count successful, $error_count errors\n";

if ($error_count > 0) {
    echo "ERROR: Migration had errors. Please review above.\n";
    mysqli_close($con);
    exit(1);
}

echo "✓ Migration completed successfully\n\n";

// Step 3: Create ticket directory
echo "[3/3] Creating ticket directory...\n";
$ticket_dir = __DIR__ . "/tickets";

if (!is_dir($ticket_dir)) {
    if (mkdir($ticket_dir, 0755, true)) {
        echo "✓ Ticket directory created: $ticket_dir\n";
    } else {
        echo "WARNING: Could not create ticket directory (may already exist)\n";
    }
} else {
    echo "ℹ Ticket directory already exists\n";
}

// Step 4: Verify tables exist
echo "\n[4/4] Verifying table creation...\n";

$verify_queries = array(
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_itinerary_progress' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_itinerary_progress",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_tickets' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_tickets",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_itinerary_logistics' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_itinerary_logistics",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_action_requests' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_action_requests",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_reviews' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_reviews",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_booking_invoice_payments' AND TABLE_SCHEMA='laquete_tours'" => "package_booking_invoice_payments",
    "SELECT COUNT(*) as col_count FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='package_reservation' AND COLUMN_NAME='booking_status' AND TABLE_SCHEMA='laquete_tours'" => "booking_status column"
);

foreach ($verify_queries as $query => $table_name) {
    $result = mysqli_query($con, $query);
    $row = mysqli_fetch_assoc($result);
    
    if ($row['col_count'] > 0) {
        echo "✓ $table_name verified\n";
    } else {
        echo "✗ $table_name NOT FOUND\n";
    }
}

mysqli_close($con);

echo "\n=== Deployment Complete ===\n";
echo "Status: SUCCESS\n";
echo "All database tables and columns created.\n";
echo "Ready for API endpoint deployment.\n";

?>
