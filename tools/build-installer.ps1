param(
    [string]$PayloadPath,
    [string]$NsisCompiler = "${env:ProgramFiles(x86)}\NSIS\makensis.exe",
    [string]$CrtPath
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$versionMatch = [regex]::Match((Get-Content (Join-Path $projectRoot 'pubspec.yaml') -Raw), '(?m)^version:\s*(\d+\.\d+\.\d+)')
if (!$versionMatch.Success) { throw 'No se encontró la versión.' }
$version = $versionMatch.Groups[1].Value
if (!$PayloadPath) { $PayloadPath = Join-Path $projectRoot "dist/Terax-Windows-$version" }
$PayloadPath = (Resolve-Path -LiteralPath $PayloadPath).Path
if (!(Test-Path -LiteralPath (Join-Path $PayloadPath 'terax.exe'))) { throw 'Falta terax.exe en el paquete.' }
if (!(Test-Path -LiteralPath $NsisCompiler)) { throw 'Instala NSIS: winget install --id NSIS.NSIS -e' }
if (!$CrtPath) {
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vsPath = & $vswhere -latest -products '*' -property installationPath
    $CrtPath = Get-ChildItem -LiteralPath (Join-Path $vsPath 'VC/Redist/MSVC') -Directory |
        Where-Object { $_.Name -match '^\d+\.' } | Sort-Object { [version]$_.Name } -Descending | ForEach-Object {
            Get-ChildItem -Path (Join-Path $_.FullName 'x64/Microsoft.VC*.CRT') -Directory
        } | Select-Object -First 1 -ExpandProperty FullName
}
if (!$CrtPath -or !(Test-Path -LiteralPath (Join-Path $CrtPath 'vcruntime140.dll'))) { throw 'Indica -CrtPath con el runtime x64 redistribuible de Visual Studio.' }
$staging = Join-Path $projectRoot ('tmp/installer-' + [guid]::NewGuid().ToString('N'))
$payload = Join-Path $staging 'payload'
New-Item -ItemType Directory -Path $payload -Force | Out-Null
Get-ChildItem -LiteralPath $PayloadPath | Copy-Item -Destination $payload -Recurse
Get-ChildItem -LiteralPath $CrtPath -Filter '*.dll' | Copy-Item -Destination $payload
Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSE'), (Join-Path $projectRoot 'THIRD_PARTY_NOTICES.md') -Destination $payload -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'README.md') -Destination (Join-Path $payload 'LEEME.md') -Force
$files = @(Get-ChildItem -LiteralPath $payload -File -Recurse)
$manifest = Join-Path $staging 'uninstall-files.nsh'
$lines = @($files | ForEach-Object { 'Delete "$INSTDIR\' + $_.FullName.Substring($payload.Length + 1) + '"' })
$lines += Get-ChildItem -LiteralPath $payload -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending |
    ForEach-Object { 'RMDir "$INSTDIR\' + $_.FullName.Substring($payload.Length + 1) + '"' }
$lines | Set-Content -LiteralPath $manifest -Encoding utf8
$output = Join-Path $projectRoot "dist/Terax-Setup-$version.exe"
$payloadKb = [math]::Ceiling(($files | Measure-Object Length -Sum).Sum / 1024)
& $NsisCompiler /V2 "/DVERSION=$version" "/DPAYLOAD=$payload" "/DOUTPUT=$output" "/DMANIFEST=$manifest" "/DPAYLOAD_KB=$payloadKb" (Join-Path $PSScriptRoot 'installer/terax.nsi')
if ($LASTEXITCODE -ne 0) { throw "NSIS falló: $LASTEXITCODE" }
Get-FileHash -LiteralPath $output -Algorithm SHA256
