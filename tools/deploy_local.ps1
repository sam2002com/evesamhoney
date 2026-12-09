# Copy backend/ into the local XAMPP web root. Local development only; never touches a remote server.
# Additive: files removed from backend/ are NOT deleted from htdocs (no /MIR). Untracked local files
# (config.local.php, media, uploads, payment keys) are left alone.
param([string]$Target = "C:\xampp\htdocs\evesamhoney")
$src = Join-Path $PSScriptRoot "..\backend"
robocopy $src $Target /E /XD media uploads /XF config.local.php payment_config_key.php paypal_config_legacy.php /NFL /NDL /NJH /NP
if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
"Deployed backend/ to $Target"
