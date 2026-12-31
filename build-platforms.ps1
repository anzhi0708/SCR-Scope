param([switch]$Offline)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$flutter = (Get-Command flutter -ErrorAction Stop).Source
$logDir = Join-Path $PSScriptRoot 'build-logs'
New-Item -ItemType Directory -Force $logDir | Out-Null

$pubArgs = @('pub', 'get')
if ($Offline) { $pubArgs += '--offline' }
& $flutter @pubArgs 2>&1 | Tee-Object -FilePath (Join-Path $logDir 'pub-get.log')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $flutter build windows --release --no-pub 2>&1 | Tee-Object -FilePath (Join-Path $logDir 'windows.log')
Set-Content -LiteralPath (Join-Path $logDir 'windows.exit') -Value $LASTEXITCODE
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $flutter build apk --release --no-pub 2>&1 | Tee-Object -FilePath (Join-Path $logDir 'android.log')
Set-Content -LiteralPath (Join-Path $logDir 'android.exit') -Value $LASTEXITCODE
exit $LASTEXITCODE
