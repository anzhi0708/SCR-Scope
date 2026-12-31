$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$release = Join-Path $root 'release'
New-Item -ItemType Directory -Force $release | Out-Null
$windows = Join-Path $root 'build\windows\x64\runner\Release'
if (!(Test-Path -LiteralPath (Join-Path $windows 'dot_scr_parser.exe'))) { throw 'Build Windows release first.' }
$stage = Join-Path $root ('build\installer-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
Copy-Item -LiteralPath $windows -Destination (Join-Path $stage 'app') -Recurse
foreach ($name in @('Install.cmd','Install.ps1','Uninstall.ps1')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "windows\$name") -Destination $stage
}
# Use the redistributable x64 runtime rather than copying from Windows system folders.
$redist = Get-ChildItem 'C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Redist\MSVC' -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'x64\Microsoft.VC143.CRT') } | Sort-Object Name -Descending | Select-Object -First 1
if ($redist) {
    $crt = Join-Path $redist.FullName 'x64\Microsoft.VC143.CRT'
    Get-ChildItem -LiteralPath $crt -File -Filter '*.dll' | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $stage 'app')
    }
}
$zip = Join-Path $release 'SCR-Scope-1.0.0-windows-x64.zip'
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal -Force
$setup = Join-Path $release 'SCR-Scope-1.0.0-windows-x64-setup.exe'
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw 'The .NET Framework compiler is required for the Windows setup bootstrapper.' }
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/out:$setup" "/resource:$zip,ScrScopePayload" "/win32icon:$(Join-Path $root 'windows\runner\resources\app_icon.ico')" "/reference:$(Join-Path $framework 'System.IO.Compression.dll')" "/reference:$(Join-Path $framework 'System.IO.Compression.FileSystem.dll')" /reference:System.Windows.Forms.dll (Join-Path $PSScriptRoot 'windows\Bootstrapper.cs')
if ($LASTEXITCODE -ne 0) { throw 'Windows setup compilation failed.' }
$apk = Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk'
if (Test-Path -LiteralPath $apk) {
    Copy-Item -LiteralPath $apk -Destination (Join-Path $release 'SCR-Scope-1.0.0-android.apk') -Force
}
Get-ChildItem $release -File | Where-Object Extension -in '.zip','.apk','.exe' | Get-FileHash -Algorithm SHA256 | Format-Table -AutoSize
