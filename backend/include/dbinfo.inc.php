<?php
/* Database connection. Settings come from, in order of precedence:
   1. environment variables EHMS_DB_HOST / EHMS_DB_USER / EHMS_DB_PASS / EHMS_DB_NAME
   2. backend/config/config.local.php (untracked; copy config.example.php)
   3. the local XAMPP defaults below (development only)
   The test runner sets EHMS_DB_NAME to the test database before including this file. */

function ehms_config()
{
	static $c = null;
	if ($c === null) {
		$c = array('host' => 'localhost', 'user' => 'root', 'pass' => '', 'db' => 'evesamhoney');
		$f = __DIR__ . '/../config/config.local.php';
		if (is_file($f)) {
			$local = require $f;
			if (is_array($local)) { $c = array_merge($c, $local); }
		}
		foreach (array('host' => 'EHMS_DB_HOST', 'user' => 'EHMS_DB_USER', 'pass' => 'EHMS_DB_PASS', 'db' => 'EHMS_DB_NAME') as $k => $env) {
			$v = getenv($env);
			if ($v !== false && $v !== '') { $c[$k] = $v; }
		}
	}
	return $c;
}

function connect_DB()
{
	$c = ehms_config();
	$con = mysqli_connect($c['host'], $c['user'], $c['pass'], $c['db']);
	if (mysqli_connect_errno())
	{
		echo "Failed to connect to MySQL: " . mysqli_connect_error();
	}
	/* Same lenient mode as the development MariaDB: legacy queries fail under MySQL 8's strict defaults. */
	else { mysqli_query($con, "SET SESSION sql_mode='NO_ZERO_IN_DATE,NO_ZERO_DATE,NO_ENGINE_SUBSTITUTION'"); }
	return $con;
}
?>
