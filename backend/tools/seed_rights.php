<?php
/* Register Evesam Honey's web portal permissions and a working set of roles.
 *
 * Rights come from the sidebar, so they match what staff can actually reach.
 *
 * Run it:
 *     php tools/seed_rights.php            what it would do, changing nothing
 *     php tools/seed_rights.php --apply    do it
 *
 * Safe to run twice: rights are matched on act, roles on their code, and
 * anything already there is left alone. It never edits a person's rights - use
 * the role screen for that, which asks before carrying a change across.
 */

if (php_sapi_name() !== "cli") {
	header("HTTP/1.1 404 Not Found");
	exit;
}

chdir(dirname(__DIR__));
require_once("include/dbinfo.inc.php");
require_once("include/admin.func.php");

$apply = in_array("--apply", $argv, true);

/* ---------------------------------------------------------------------------
   Which act gates each sidebar group. Granting any right inside a group has to
   grant the group's own act too, or the group never appears and the item inside
   it cannot be reached - that is what the first segment of a right's `value` is
   for.
   --------------------------------------------------------------------------- */
$group_gate = array(
	"Users Management" => "user",
	"Honey"            => "honey",
	"App Users"        => "client",
	"Complaints"       => "complaints",
	"Settings"         => "settings",
	"Reports"          => "reports",
);

/* ---------------------------------------------------------------------------
   Read the menu.
   --------------------------------------------------------------------------- */
$src = file_get_contents("dashboard.php");
$menu = array();
$current = "";
foreach (explode("\n", $src) as $line) {
	if (preg_match('/<span>([^<]{2,40})<\/span>/', $line, $g)) {
		$current = trim($g[1]);
	}
	if ($current !== ""
		&& preg_match('/is_allowed\("([a-z0-9\-]+)"\)==true.*?fa-arrow-circle-right[^>]*><\/i>\s*([^<?]{2,40})/', $line, $m)) {
		$label = trim(preg_replace('/\s+/', ' ', $m[2]));
		$menu[$current][trim($m[1])] = $label !== "" ? $label : trim($m[1]);
	}
}

/* Not arrow-style menu items, so the reader above cannot see them. */
$menu["Users Management"]["add-user"] = "Add User";
$menu["Reports"] = array("honey-reports" => "Honey Reports", "commercial-reports" => "Stock and Sales Reports");

/* ---------------------------------------------------------------------------
   Rights.
   --------------------------------------------------------------------------- */
$made = 0; $skipped = 0;
$value_of = array();

foreach ($menu as $group => $items) {
	$gate = isset($group_gate[$group]) ? $group_gate[$group] : strtolower($group);
	$i = 0;
	foreach ($items as $act => $label) {
		$value = "#" . $gate . "#" . $act . "#";
		$value_of[$act] = $value;
		$i++;

		$have = (int)fetchValue_query("select count(1) from `users_rights`
			where act='" . string_sanitize($act) . "'", "0");
		if ($have > 0) { $skipped++; continue; }

		printf("  right   %-34s %-22s %s\n", $act, $group, $label);
		if ($apply) {
			fetchValue_query("insert into `users_rights` (group_title,title,act,value,indexed)
				values ('" . string_sanitize($group) . "','" . string_sanitize($label) . "',
				        '" . string_sanitize($act) . "','" . string_sanitize($value) . "','$i')", "");
		}
		$made++;
	}
}

/* ---------------------------------------------------------------------------
   Roles, as the jobs this company actually has.

   Directors are deliberately absent: is_allowed() lets them past everything, so
   a director role would be a list nobody reads. Rights and Roles are absent
   from every role below for the same reason they are director-gated on screen -
   anyone who can edit a right can widen it until it grants everything.
   --------------------------------------------------------------------------- */
$roles = array(
	"field" => array(
		"name" => "Field Officer",
		"acts" => array("view-farmer", "view-farm", "view-apiary", "view-beehive", "view-harvest", "honey-monitor"),
	),
	"management" => array(
		"name" => "Management",
		"acts" => array("view-farmer", "view-farm", "view-apiary", "view-beehive", "view-harvest", "honey-monitor", "honey-reports"),
	),
	"support" => array(
		"name" => "Customer Support",
		"acts" => array("view-client-tourist", "add-complaints", "new-complaints", "process-complaints",
			"pending-complaints", "resolved-complaints", "closed-complaints", "disregarded-complaints", "view-faq"),
	),
);

echo "\n";
$roles_made = 0; $roles_skipped = 0;

foreach ($roles as $code => $role) {
	$have = (int)fetchValue_query("select count(1) from `users_roles`
		where role='" . string_sanitize($code) . "'", "0");
	if ($have > 0) {
		echo "  role    " . str_pad($code, 14) . " already exists, left alone\n";
		$roles_skipped++;
		continue;
	}

	/* Compose the rights string. An act with no registered right is reported
	   rather than skipped silently - it means the menu and this list have
	   drifted apart, and a role quietly missing a permission is exactly the
	   kind of thing nobody notices until somebody cannot do their job. */
	$rights = "";
	$missing = array();
	foreach ($role["acts"] as $act) {
		if (!isset($value_of[$act])) { $missing[] = $act; continue; }
		$rights .= $value_of[$act];
	}

	printf("  role    %-14s %-22s %d rights%s\n", $code, $role["name"],
		sizeof($role["acts"]) - sizeof($missing),
		$missing ? "  MISSING: " . implode(",", $missing) : "");

	if ($apply) {
		$section = fetchValue_query("select id from `users_sections` order by id asc", 0);
		if ($section === "" || $section === null || $section === "0") {
			fetchValue_query("insert into `users_sections` (section,department) values ('General','Operations')", "");
			$section = fetchValue_query("select id from `users_sections` order by id asc", 0);
		}
		fetchValue_query("insert into `users_roles` (role,role_name,rights,sectionid)
			values ('" . string_sanitize($code) . "','" . string_sanitize($role["name"]) . "',
			        '" . string_sanitize($rights) . "','" . string_sanitize($section) . "')", "");
	}
	$roles_made++;
}

echo "\n";
echo str_repeat("-", 62) . "\n";
printf("  rights: %d to add, %d already registered\n", $made, $skipped);
printf("  roles:  %d to add, %d already there\n", $roles_made, $roles_skipped);
echo str_repeat("-", 62) . "\n";
if (!$apply) {
	echo "  Nothing was written. Re-run with --apply to make these changes.\n";
} else {
	echo "  Applied.\n";
}
