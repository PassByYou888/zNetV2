<#
  build_test.ps1 - build and run the FPC self-test of _1490_PatchCore.

  Same toolchain constraint as the 1488 self-test: FPC 3.2.2 refuses a bare
  drive root as a unit path ("-FuX:\" cannot find unit), while lazbuild rewrites
  project-relative paths to absolute ones. The only spelling FPC accepts is
  "-Fu." while the current directory sits in the library root, so this script
  starts fpc from there and adds the two source folders explicitly.

  The .lpi beside this script is for IDE users only; every command line build on
  every machine goes through this script.

  Usage:
    powershell -ExecutionPolicy Bypass -File build_test.ps1
    powershell -ExecutionPolicy Bypass -File build_test.ps1 -LibRoot X:\ -Fpc <path to fpc.exe>
#>
[CmdletBinding()]
param(
    [string]$LibRoot = $(if ($env:ZROOT) { $env:ZROOT } else { 'X:\' }),
    [string]$Fpc = '',
    # The core is block-size agnostic while the apps run with 64 KB, so the
    # self-test runs once per size instead of only at the 4 KB default.
    [int[]]$BlockSizes = @(4096, 65536)
)

$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot

if (-not (Test-Path -LiteralPath (Join-Path $LibRoot 'Z.Core.pas'))) {
    throw "Z.Core.pas not found under LibRoot '$LibRoot'; pass -LibRoot explicitly."
}

if (-not $Fpc) {
    $cmd = Get-Command fpc.exe -ErrorAction SilentlyContinue
    if ($cmd) { $Fpc = $cmd.Source }
}
if (-not $Fpc -or -not (Test-Path -LiteralPath $Fpc)) {
    throw 'fpc.exe not found. Put it on PATH or pass -Fpc <path>.'
}

# Two siblings: the shared kit (digest core + UI shell) and this round's core.
$KitDir = [IO.Path]::GetFullPath((Join-Path $Here '..\_1400_Common'))
$OwnDir = [IO.Path]::GetFullPath((Join-Path $Here '..\_1490_SyncCore'))
$BuildDir = Join-Path $Here 'build\fpc'
$BinDir = Join-Path $Here 'bin'
New-Item -ItemType Directory -Force -Path $BuildDir, $BinDir | Out-Null

Write-Host "fpc     : $Fpc"
Write-Host "libroot : $LibRoot"
Write-Host "build   : $BuildDir"

Push-Location -LiteralPath $LibRoot
try {
    $out = & $Fpc '-MObjFPC' '-O2' '-vw' '-Fu.' '-Fuserver' '-FuObjectData' `
        "-Fu$OwnDir" "-Fu$KitDir" "-FU$BuildDir" "-FE$BinDir" (Join-Path $Here '_1490_PatchCoreTest.lpr') 2>&1
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}

$errors = @($out | Select-String -Pattern ': Error:|Fatal:')
$warns = @($out | Select-String -Pattern ': Warning:')
foreach ($e in $errors) { Write-Host $e.Line.Trim() -ForegroundColor Red }
Write-Host ("build: {0} error(s), {1} warning(s)" -f $errors.Count, $warns.Count)
if ($code -ne 0) { exit $code }

$exe = Join-Path $BinDir '_1490_PatchCoreTest.exe'
Write-Host "run: $exe"
$worst = 0
foreach ($bs in $BlockSizes) {
    Write-Host ("--- block size {0} ---" -f $bs)
    & $exe $bs
    $run = $LASTEXITCODE
    Write-Host ("block {0}: exit code {1}" -f $bs, $run)
    if ($run -ne 0) { $worst = $run }
}
Write-Host ("self-test exit code: {0}" -f $worst)
exit $worst
