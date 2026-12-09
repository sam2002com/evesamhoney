<?php
/* CSV / XLSX / PDF writers for report results. Exports contain every filtered row plus the totals row, so they reconcile to the JSON totals. */

function ehms_export_cell($col, $v)
{
	if ($v === null || $v === '') { return $col['type'] === 'text' || $col['type'] === 'date' ? '' : 'N/A'; }
	if ($col['type'] === 'rate') { return number_format((float)$v * 100, 1, '.', '') . '%'; }
	if ($col['type'] === 'dec') { return number_format((float)$v, 2, '.', ''); }
	return (string)$v;
}

/* Spreadsheet formula injection: text that starts with = + - @ is prefixed so it stays text. */
function ehms_export_safe($s)
{
	return $s !== '' && strpos("=+-@\t\r", $s[0]) !== false && !is_numeric($s) ? "'" . $s : $s;
}

function ehms_export_table($rep)
{
	$cols = $rep['columns'];
	$head = array_map(function ($c) { return $c['label']; }, $cols);
	$body = array();
	foreach ($rep['rows'] as $r) { $line = array(); foreach ($cols as $c) { $line[] = ehms_export_cell($c, isset($r[$c['key']]) ? $r[$c['key']] : null); } $body[] = $line; }
	$tot = array(); $first = true;
	foreach ($cols as $c) { $tot[] = $first ? 'TOTAL' : (array_key_exists($c['key'], $rep['totals']) ? ehms_export_cell($c, $rep['totals'][$c['key']]) : ''); $first = false; }
	$body[] = $tot;
	return array($head, $body);
}

function ehms_export_meta($rep)
{
	$f = array(); foreach ($rep['filters'] as $k => $v) { $f[] = "$k=$v"; }
	return array($rep['title'], 'As of ' . $rep['as_of'] . ' | Filters: ' . ($f ? implode(', ', $f) : 'none'), $rep['basis']);
}

function ehms_export_csv($rep)
{
	list($head, $body) = ehms_export_table($rep);
	$fh = fopen('php://temp', 'w+');
	foreach (ehms_export_meta($rep) as $m) { fputcsv($fh, array(ehms_export_safe($m))); }
	fputcsv($fh, array());
	fputcsv($fh, array_map('ehms_export_safe', $head));
	foreach ($body as $l) { fputcsv($fh, array_map('ehms_export_safe', $l)); }
	rewind($fh);
	$out = "\xEF\xBB\xBF" . stream_get_contents($fh);
	fclose($fh);
	return array($out, 'text/csv; charset=utf-8', 'csv');
}

function ehms_export_xlsx($rep)
{
	list($head, $body) = ehms_export_table($rep);
	$cols = $rep['columns'];
	$cell = function ($ref, $v, $numeric) {
		$v = (string)$v;
		if ($numeric && $v !== '' && is_numeric($v)) { return "<c r=\"$ref\"><v>$v</v></c>"; }
		return "<c r=\"$ref\" t=\"inlineStr\"><is><t xml:space=\"preserve\">" . htmlspecialchars(ehms_export_safe($v), ENT_XML1 | ENT_QUOTES, 'UTF-8') . "</t></is></c>";
	};
	$col = function ($i) { return chr(65 + $i % 26); };
	$rows = ''; $n = 1;
	foreach (ehms_export_meta($rep) as $m) { $rows .= "<row r=\"$n\">" . $cell("A$n", $m, false) . "</row>"; $n++; }
	$n++;
	$rows .= "<row r=\"$n\">"; foreach ($head as $i => $h) { $rows .= $cell($col($i) . $n, $h, false); } $rows .= "</row>"; $n++;
	foreach ($body as $l) {
		$rows .= "<row r=\"$n\">";
		foreach ($l as $i => $v) { $rows .= $cell($col($i) . $n, $v, isset($cols[$i]) && in_array($cols[$i]['type'], array('int', 'dec'), true)); }
		$rows .= "</row>"; $n++;
	}
	$tmp = tempnam(sys_get_temp_dir(), 'xl');
	$z = new ZipArchive();
	$z->open($tmp, ZipArchive::OVERWRITE);
	$z->addFromString('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>');
	$z->addFromString('_rels/.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>');
	$z->addFromString('xl/workbook.xml', '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Report" sheetId="1" r:id="rId1"/></sheets></workbook>');
	$z->addFromString('xl/_rels/workbook.xml.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>');
	$z->addFromString('xl/worksheets/sheet1.xml', '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>' . $rows . '</sheetData></worksheet>');
	$z->close();
	$bin = file_get_contents($tmp);
	@unlink($tmp);
	return array($bin, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'xlsx');
}

/* Minimal PDF 1.4 (Helvetica, landscape A4). Text is converted to Latin-1; long cells are truncated. */
function ehms_export_pdf($rep)
{
	list($head, $body) = ehms_export_table($rep);
	$latin = function ($s) { $t = @iconv('UTF-8', 'ISO-8859-1//TRANSLIT', (string)$s); return $t === false ? preg_replace('/[^\x20-\x7E]/', '?', $s) : $t; };
	$esc = function ($s) { return str_replace(array('\\', '(', ')', "\r", "\n"), array('\\\\', '\\(', '\\)', ' ', ' '), $s); };
	$W = 842; $H = 595; $m = 28; $n = max(1, count($head)); $cw = ($W - 2 * $m) / $n; $maxc = max(4, (int)floor($cw / 3.6));
	$lines = array_merge(array($head), $body);
	$perPage = 28; $pages = array_chunk($lines, $perPage);
	$meta = ehms_export_meta($rep);
	$objs = array();
	$objs[1] = '<< /Type /Catalog /Pages 2 0 R >>';
	$kids = array(); $next = 4;
	$content = array();
	foreach ($pages as $pi => $chunk) {
		$s = "BT /F1 12 Tf $m " . ($H - 30) . " Td (" . $esc($latin(mb_substr($meta[0], 0, 110))) . ") Tj ET\n";
		$s .= "BT /F1 7 Tf $m " . ($H - 42) . " Td (" . $esc($latin(mb_substr($meta[1], 0, 220))) . ") Tj ET\n";
		$y = $H - 62;
		foreach ($chunk as $li => $row) {
			$bold = ($pi === 0 && $li === 0);
			foreach ($row as $ci => $v) {
				$t = mb_strlen($v) > $maxc ? mb_substr($v, 0, $maxc - 1) . '~' : $v;
				$s .= "BT /F1 7 Tf " . round($m + $ci * $cw, 1) . " $y Td (" . $esc($latin($t)) . ") Tj ET\n";
			}
			if ($bold) { $s .= "$m " . ($y - 3) . " m " . ($W - $m) . " " . ($y - 3) . " l S\n"; }
			$y -= 14;
		}
		$s .= "BT /F1 6 Tf $m 14 Td (Page " . ($pi + 1) . " of " . count($pages) . " - " . $esc($latin(mb_substr($meta[2], 0, 200))) . ") Tj ET\n";
		$content[] = $s;
	}
	foreach ($content as $s) {
		$pid = $next++; $cid = $next++;
		$objs[$pid] = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $W $H] /Resources << /Font << /F1 3 0 R >> >> /Contents $cid 0 R >>";
		$objs[$cid] = "<< /Length " . strlen($s) . " >>\nstream\n" . $s . "endstream";
		$kids[] = "$pid 0 R";
	}
	$objs[2] = '<< /Type /Pages /Kids [' . implode(' ', $kids) . '] /Count ' . count($kids) . ' >>';
	$objs[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>';
	ksort($objs);
	$out = "%PDF-1.4\n"; $off = array();
	foreach ($objs as $id => $body2) { $off[$id] = strlen($out); $out .= "$id 0 obj\n$body2\nendobj\n"; }
	$x = strlen($out);
	$out .= "xref\n0 " . (count($objs) + 1) . "\n0000000000 65535 f \n";
	foreach ($off as $o) { $out .= sprintf("%010d 00000 n \n", $o); }
	$out .= "trailer\n<< /Size " . (count($objs) + 1) . " /Root 1 0 R >>\nstartxref\n$x\n%%EOF";
	return array($out, 'application/pdf', 'pdf');
}
