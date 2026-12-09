<?php
/* Geometry helpers shared by apiary, hive and inspection capture checks. Pure functions, no database. */

/* Normalise a ring into list of [lat,lng] floats. Accepts [{latitude,longitude}...]. Returns [ring|null, error|null]. */
function ehms_polygon_parse($raw)
{
	if (!is_array($raw) || count($raw) < 3 || count($raw) > 200) { return array(null, 'Polygon needs 3 to 200 points.'); }
	$ring = array();
	foreach ($raw as $p) {
		if (!is_array($p) || !isset($p['latitude'], $p['longitude']) || !is_numeric($p['latitude']) || !is_numeric($p['longitude'])) {
			return array(null, 'Each polygon point needs numeric latitude and longitude.');
		}
		$lat = (float)$p['latitude']; $lng = (float)$p['longitude'];
		if ($lat < -5.0 || $lat > 5.5 || $lng < 33.5 || $lng > 42.0) { return array(null, 'Polygon points must be inside Kenya.'); }
		$ring[] = array(round($lat, 7), round($lng, 7));
	}
	$n = count($ring);
	if ($ring[0] === $ring[$n - 1]) { array_pop($ring); $n--; }       // accept a closed ring, store it open
	if ($n < 3) { return array(null, 'Polygon needs at least 3 distinct points.'); }
	if (abs(ehms_ring_area($ring)) < 1e-12) { return array(null, 'Polygon has no area.'); }
	if (ehms_ring_self_intersects($ring)) { return array(null, 'Polygon edges must not cross each other.'); }
	return array($ring, null);
}

function ehms_ring_area($ring)
{
	$a = 0.0; $n = count($ring);
	for ($i = 0; $i < $n; $i++) { $j = ($i + 1) % $n; $a += $ring[$i][1] * $ring[$j][0] - $ring[$j][1] * $ring[$i][0]; }
	return $a / 2;
}

function ehms_orient($a, $b, $c) { return ($b[1] - $a[1]) * ($c[0] - $b[0]) - ($b[0] - $a[0]) * ($c[1] - $b[1]); }
function ehms_on_segment($a, $b, $c) { return min($a[0], $c[0]) <= $b[0] && $b[0] <= max($a[0], $c[0]) && min($a[1], $c[1]) <= $b[1] && $b[1] <= max($a[1], $c[1]); }

function ehms_segments_intersect($p1, $q1, $p2, $q2)
{
	$o1 = ehms_orient($p1, $q1, $p2); $o2 = ehms_orient($p1, $q1, $q2);
	$o3 = ehms_orient($p2, $q2, $p1); $o4 = ehms_orient($p2, $q2, $q1);
	if ((($o1 > 0) !== ($o2 > 0)) && $o1 != 0 && $o2 != 0 && (($o3 > 0) !== ($o4 > 0)) && $o3 != 0 && $o4 != 0) { return true; }
	if ($o1 == 0 && ehms_on_segment($p1, $p2, $q1)) { return true; }
	if ($o2 == 0 && ehms_on_segment($p1, $q2, $q1)) { return true; }
	if ($o3 == 0 && ehms_on_segment($p2, $p1, $q2)) { return true; }
	if ($o4 == 0 && ehms_on_segment($p2, $q1, $q2)) { return true; }
	return false;
}

/* True when any two non-adjacent edges touch or cross. */
function ehms_ring_self_intersects($ring)
{
	$n = count($ring);
	for ($i = 0; $i < $n; $i++) {
		for ($j = $i + 1; $j < $n; $j++) {
			if ($j === $i + 1 || ($i === 0 && $j === $n - 1)) { continue; }
			if (ehms_segments_intersect($ring[$i], $ring[($i + 1) % $n], $ring[$j], $ring[($j + 1) % $n])) { return true; }
		}
	}
	return false;
}

/* Ray casting; points on the boundary count as inside. */
function ehms_point_in_ring($lat, $lng, $ring)
{
	$n = count($ring); $in = false;
	for ($i = 0, $j = $n - 1; $i < $n; $j = $i++) {
		$a = $ring[$i]; $b = $ring[$j];
		if (ehms_orient($a, array($lat, $lng), $b) == 0 && ehms_on_segment($a, array($lat, $lng), $b)) { return true; }
		if ((($a[0] > $lat) !== ($b[0] > $lat)) && ($lng < ($b[1] - $a[1]) * ($lat - $a[0]) / ($b[0] - $a[0]) + $a[1])) { $in = !$in; }
	}
	return $in;
}
