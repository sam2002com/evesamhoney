<?php
/* A "phantom" right is only an entry: no menu item or page leads to its act,
   so granting it changes nothing a user can see. Found by reading the source,
   so a link assembled at run time would not be seen. */
if (!function_exists("right_is_phantom")) {
	function right_is_phantom($act)
	{
		static $src = null;
		if ($src === null) {
			$src = array();
			foreach (array_merge(array("dashboard.php"), glob("settings/*.php"), glob("include/*.php")) as $f) {
				$src[$f] = file_get_contents($f);
			}
		}
		/* This right is checked under the page name report-commercial (see is_allowed). */
		if ($act === "commercial-reports") { $act = "report-commercial"; }
		$q = preg_quote((string)$act, "/");
		$page = preg_match('/case\s+"' . $q . '"\s*:.*?include\(\'([^\']+)\'\)/s', $src["dashboard.php"], $m) ? $m[1] : "";
		if ($page === "" || !is_file($page)) { return true; }
		foreach ($src as $f => $code) {
			if ($f !== $page && preg_match('/act=' . $q . '(?![a-z0-9\-])/', $code)) { return false; }
		}
		return true;
	}
}
