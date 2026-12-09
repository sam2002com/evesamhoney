# (Re)create the local TEST database from the migrations. Refuses any name not ending in _test.
param([string]$Db = "evesamhoney_test", [string]$Mysql = "C:\xampp\mysql\bin\mysql.exe")
if ($Db -notmatch '_test$') { throw "Refusing to touch '$Db': test database names must end in _test" }
$mig = Join-Path $PSScriptRoot "..\backend\migrations"
& $Mysql -u root -e "DROP DATABASE IF EXISTS ``$Db``; CREATE DATABASE ``$Db`` CHARACTER SET utf8mb4;"
foreach ($f in Get-ChildItem $mig -Filter *.sql | Sort-Object Name) {
	$path = $f.FullName -replace '\\', '/'
	& $Mysql -u root $Db -e "source $path"
	if ($LASTEXITCODE -ne 0) { throw "Migration failed: $($f.Name)" }
	"applied $($f.Name)"
}
