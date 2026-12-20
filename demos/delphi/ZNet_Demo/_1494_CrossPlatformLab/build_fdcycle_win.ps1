# build_fdcycle_win.ps1 - build fdcycle_win.lpr with the local FPC (Win64).
#
# Why a staging copy instead of compiling the lab file in place:
#   FPC refuses to use a drive root as a unit or include path ("-FuX:\" and
#   "-FiX:\" are both silently dropped, the compile then dies with "Can't
#   find unit Z.Core"). The working recipe, copied from the library's own
#   ai_test/build_linux.sh, is: run the compiler with the source root as the
#   current directory (FPC always searches CWD for units) and pass only the
#   relative subdirectory. The .lpr therefore has to sit under X:\ to keep a
#   relative {$I ...Z.Define.inc}; this script stages it, rewrites that one
#   include line, builds, and copies the binary back into the lab.
#
#   Usage:  ./build_fdcycle_win.ps1
param(
    [string]$Fpc = 'C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe',
    [string]$SourceRoot = 'X:\',
    [string]$LibRel = 'server\CrossSocket_FPC'
)
$ErrorActionPreference = 'Stop'
$lab = Split-Path -Parent $MyInvocation.MyCommand.Path
$stage = Join-Path $SourceRoot "$LibRel\ai_test\_fdwin"
$out = Join-Path $stage 'out'
New-Item -ItemType Directory -Force -Path $out | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $lab 'build_win') | Out-Null

$src = Get-Content (Join-Path $lab 'fdcycle_win.lpr') -Raw
$src = $src.Replace('{$I Z.Define.inc}', '{$I ..\..\..\..\Z.Define.inc}')
[IO.File]::WriteAllText((Join-Path $stage 'fdcycle_win.lpr'), $src, (New-Object Text.UTF8Encoding($false)))

Push-Location $SourceRoot
try {
    & $Fpc -O2 -vw "-Fu$LibRel" "-FU$out" "-FE$out" (Join-Path $stage 'fdcycle_win.lpr')
    $code = $LASTEXITCODE
}
finally {
    Pop-Location
}
if ($code -ne 0) {
    Write-Host "BUILD FAILED exit=$code"
    exit $code
}
Copy-Item (Join-Path $out 'fdcycle_win.exe') (Join-Path $lab 'build_win\fdcycle_win.exe') -Force
Write-Host "BUILD OK -> $(Join-Path $lab 'build_win\fdcycle_win.exe')"
