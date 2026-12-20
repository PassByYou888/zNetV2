param(
    [Parameter(Mandatory)][string]$Dpr,
    [string]$DcuDir,
    [string]$LogPath,
    [string]$Defines
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$dcc  = 'C:\PROGRA~2\Embarcadero\Studio\37.0\bin\dcc32.exe'
# Short path on purpose: dcc32 splits -U on ';', and a quoted long path with
# spaces is not accepted reliably when the option is passed from PowerShell.
$rtl  = 'C:\PROGRA~2\EMBARC~1\Studio\37.0\lib\win32\release'

$projDir = Split-Path -Parent $Dpr
$name    = [IO.Path]::GetFileNameWithoutExtension($Dpr)
if (-not $DcuDir) { $DcuDir = Join-Path $root "Temp\dcu\$name" }
New-Item -ItemType Directory -Force -Path $DcuDir | Out-Null

$units = @(
    '..\Common',
    'X:\',
    'X:\server',
    'X:\server\CrossSocket_FPC',
    'X:\server\CrossSocket',
    'X:\server\CrossSocket\Net',
    'X:\server\ShareMemory-Queue',
    'X:\ObjectData',
    $rtl
)
if ($name -eq '_1491_SyncClient') { $units += '..\_1490_SyncCore' }

$dccArgs = @(
    '-B', '-Q',
    '-E..\Binary',
    "-NU$DcuDir",
    "-U$($units -join ';')",
    '-IX:\;..\Common',
    '-NSSystem;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi',
    $Dpr
)
if ($Defines) { $dccArgs = @('-D' + $Defines) + $dccArgs }

Push-Location $projDir
try {
    $out = & $dcc @dccArgs 2>&1 | Out-String
    $code = $LASTEXITCODE
} finally { Pop-Location }

if (-not $out) { $out = '' }
if ($LogPath) { Set-Content -LiteralPath $LogPath -Value $out -Encoding UTF8 }

$errs   = ([regex]::Matches($out, '(?m)^.*\bError:')).Count
$warns  = ([regex]::Matches($out, '(?m)^.*\bWarning:')).Count
$fatal  = ([regex]::Matches($out, '(?m)^.*\bFatal:')).Count
$built  = $out -match '\d+\s+lines,\s+[\d.]+\s+sec'
$exe    = Join-Path $root "Binary\$name.exe"
$stamp  = (Get-Item -LiteralPath $exe -ErrorAction SilentlyContinue).LastWriteTime

[pscustomobject]@{
    Demo     = $name
    Code     = $code
    Errors   = $errs
    Warnings = $warns
    Fatal    = $fatal
    Built    = $built
    ExeTime  = $stamp
    Verdict  = if ($code -eq 0 -and $errs -eq 0 -and $fatal -eq 0 -and $built) { 'OK' } else { 'FAIL' }
    Log      = $LogPath
}
