<?php
// Migration runner for LaQuete Safaris
// This script reads and executes SQL migration files

require_once("../include/dbinfo.inc.php");

$migration_file = "001_add_booking_status_and_tickets.sql";

if(!file_exists($migration_file)){
    echo "Migration file not found: $migration_file\n";
    exit(1);
}

// Read SQL file
$sql = file_get_contents($migration_file);

// Split by semicolon
$statements = array_filter(array_map('trim', preg_split('/;/', $sql)), function($stmt){
    return !empty($stmt) && substr(trim($stmt), 0, 2) !== '--';
});

// Connect to database
$con = connect_DB();

if(!$con){
    echo "Database connection failed\n";
    exit(1);
}

$success_count = 0;
$error_count = 0;

foreach($statements as $statement){
    $statement = trim($statement) . ";";
    
    echo "Executing: " . substr($statement, 0, 100) . "...\n";
    
    if(mysqli_query($con, $statement)){
        echo "  ✓ Success\n";
        $success_count++;
    } else {
        echo "  ✗ Error: " . mysqli_error($con) . "\n";
        $error_count++;
    }
}

mysqli_close($con);

echo "\n=== Migration Summary ===\n";
echo "Successful: $success_count\n";
echo "Errors: $error_count\n";

if($error_count == 0){
    echo "Migration completed successfully!\n";
    exit(0);
} else {
    echo "Migration completed with errors.\n";
    exit(1);
}

?>
