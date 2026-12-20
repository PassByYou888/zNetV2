<#
  build_test.ps1 - build and run the FPC self-test of _1488_DigestCore.

  Why fpc and not lazbuild here: the Z library lives at the root of another
  mapped drive (X:\), and FPC 3.2.2 refuses a bare drive root as a unit path
  ("-FuX:\" -> can't find unit), while lazbuild always rewrites project-relative
  paths to absolute ones and sets the working directory to the project folder.
  The only form FPC accepts is "-Fu." with the working directory sitting in the
  library root - which is exactly how the existing cslab/znlab scripts build.

  The .lpi next to this script is kept for IDE users; the command line build
  goes through this script so it works on any machine that has fpc on PATH.

  Usage:
    powershell -ExecutionPolicy Bypass -File build_test.ps1
    powershell -ExecutionPolicy Bypass -File build_test.ps1 -LibRoot X:\ -Fpc C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe
#>
[CmdletBinding()]
param(
    [string]$LibRoot = $(if ($env:ZROOT) { $env:ZROOT } else { 'X:\' }),
    [string]$Fpc = ''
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

$KitDir = [IO.Path]::GetFullPath((Join-Path $Here '..\_1400_Common'))
$BuildDir = Join-Path $Here 'build\fpc'
$BinDir = Join-Path $Here 'bin'
New-Item -ItemType Directory -Force -Path $BuildDir, $BinDir | Out-Null

Write-Host "fpc     : $Fpc"
Write-Host "libroot : $LibRoot"
Write-Host "build   : $BuildDir"

# The compiler has to start in the library root: "-Fu." is the only spelling of
# "the drive root" that FPC 3.2.2 accepts.
Push-Location -LiteralPath $LibRoot
try {
    $out = & $Fpc '-MObjFPC' '-O2' '-vw' '-Fu.' '-Fuserver' '-FuObjectData' `
        "-Fu$Here" "-Fu$KitDir" "-FU$BuildDir" "-FE$BinDir" (Join-Path $Here '_1488_DigestCoreTest.lpr') 2>&1
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}

$errors = @($out | Select-String -Pattern ': Error:|Fatal:')
$warns = @($out | Select-String -Pattern ': Warning:')
foreach ($e in $errors) { Write-Host $e.Line.Trim() -ForegroundColor Red }
Write-Host ("build: {0} error(s), {1} warning(s)" -f $errors.Count, $warns.Count)
if ($code -ne 0) { exit $code }

$exe = Join-Path $BinDir '_1488_DigestCoreTest.exe'
Write-Host "run: $exe"
& $exe
$run = $LASTEXITCODE
Write-Host "self-test exit code: $run"
exit $run
