$ErrorActionPreference = 'Stop'
$root = Join-Path $env:LOCALAPPDATA 'Programs'
$destination = Join-Path $root 'SCR Scope'
$source = Join-Path $PSScriptRoot 'app'
if (!(Test-Path -LiteralPath (Join-Path $source 'dot_scr_parser.exe'))) { throw 'Application files are missing.' }
if (Get-Process dot_scr_parser -ErrorAction SilentlyContinue) { throw 'Close SCR Scope before installing or updating it.' }
if ((Test-Path -LiteralPath $destination) -and !(Test-Path -LiteralPath (Join-Path $destination 'dot_scr_parser.exe'))) { throw 'The install directory already exists and does not contain SCR Scope.' }
New-Item -ItemType Directory -Force $root | Out-Null
$stage = Join-Path $root ('SCR Scope.stage.' + [Guid]::NewGuid().ToString('N'))
$backup = Join-Path $root ('SCR Scope.backup.' + [Guid]::NewGuid().ToString('N'))
$rootFull = [IO.Path]::GetFullPath($root).TrimEnd('\') + '\'
foreach ($candidate in @($destination, $stage, $backup)) {
    if (![IO.Path]::GetFullPath($candidate).StartsWith($rootFull,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid install location.' }
}
try {
    Copy-Item -LiteralPath $source -Destination $stage -Recurse
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall.ps1') -Destination $stage
    if (Test-Path -LiteralPath $destination) { Move-Item -LiteralPath $destination -Destination $backup }
    Move-Item -LiteralPath $stage -Destination $destination
} catch {
    if (!(Test-Path -LiteralPath $destination) -and (Test-Path -LiteralPath $backup)) { Move-Item -LiteralPath $backup -Destination $destination }
    throw
}
if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Recurse -Force }
$shortcutPath = Join-Path ([Environment]::GetFolderPath('Programs')) 'SCR Scope.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = Join-Path $destination 'dot_scr_parser.exe'
$shortcut.WorkingDirectory = $destination
$shortcut.Save()
$reg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SCRScope'
New-Item -Path $reg -Force | Out-Null
Set-ItemProperty -Path $reg -Name DisplayName -Value 'SCR Scope'
Set-ItemProperty -Path $reg -Name DisplayVersion -Value '1.0.0'
Set-ItemProperty -Path $reg -Name InstallLocation -Value $destination
Set-ItemProperty -Path $reg -Name DisplayIcon -Value $shortcut.TargetPath
Set-ItemProperty -Path $reg -Name UninstallString -Value ('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $destination 'Uninstall.ps1') + '"')
Set-ItemProperty -Path $reg -Name NoModify -Value 1
Set-ItemProperty -Path $reg -Name NoRepair -Value 1
Write-Host 'SCR Scope installed.'
Start-Process -FilePath $shortcut.TargetPath -WorkingDirectory $destination
