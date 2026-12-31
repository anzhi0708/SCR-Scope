$ErrorActionPreference = 'Stop'
$destination = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs\SCR Scope'))
if (![IO.Path]::GetFullPath($PSScriptRoot).Equals($destination,[StringComparison]::OrdinalIgnoreCase)) { throw 'Uninstall must be run from the application directory.' }
if (Get-Process dot_scr_parser -ErrorAction SilentlyContinue) { throw 'Close SCR Scope before uninstalling it.' }
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'SCR Scope.lnk'
if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force }
$reg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SCRScope'
if (Test-Path -LiteralPath $reg) { Remove-Item -LiteralPath $reg -Force }
Set-Location $env:LOCALAPPDATA
if (Test-Path -LiteralPath $destination) { Remove-Item -LiteralPath $destination -Recurse -Force }
Write-Host 'SCR Scope uninstalled.'
