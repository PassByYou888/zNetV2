param(
    [Parameter(Mandatory)][string]$Exe,
    [switch]$Console,
    [string]$Shot,
    [string]$AuditDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'ui.ps1')

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$name = [IO.Path]::GetFileNameWithoutExtension($Exe)
$bin  = Join-Path $root 'Binary'
if (-not $Shot) { $Shot = Join-Path $bin "${name}_screen.png" }
if (-not $AuditDir) { $AuditDir = Join-Path $root "Temp\audit\$name" }
if (Test-Path -LiteralPath $AuditDir) { Remove-Item -LiteralPath $AuditDir -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path $AuditDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $root 'Temp\launch') | Out-Null

$runLog = Join-Path $bin "${name}_run.log"
if (Test-Path -LiteralPath $runLog) { Remove-Item -LiteralPath $runLog -Force -ErrorAction SilentlyContinue }

$since = Get-Date
$launch = Start-ZProcess -Exe $Exe -WorkDir $bin -Env @{ UI_AUDIT_LOG = $AuditDir } `
    -Wrapper (Join-Path $root "Temp\launch\$name.cmd")

$proc = Wait-ZProcessId -Name $name -Since $since -TimeoutSec 15
if (-not $proc) { throw "process $name did not start" }

$row = [ordered]@{
    Demo = $name
    Kind = if ($Console) { 'console' } else { 'gui' }
    Window = 'no'
    Close = 'n/a'
    RunLog = 'no'
    Shot = ''
    Audit = 'no'
    Hits = ''
    Title = ''
}

if ($Console) {
    Start-Sleep -Seconds 2
    Stop-ZProcess -ProcessId $proc.Id
} else {
    $hwnd = Wait-ZWindow -ProcessId $proc.Id -TimeoutSec 20
    if ($hwnd -eq [IntPtr]::Zero) { throw "no window for $name" }
    $row.Window = 'yes'
    $row.Title = [ZW]::Text($hwnd)
    Start-Sleep -Milliseconds 1800          # the audit timer fires at 1200 ms
    $row.Shot = Save-ZShot -Hwnd $hwnd -Path $Shot
    Close-ZWindow -Hwnd $hwnd
    $deadline = (Get-Date).AddSeconds(10)
    while (-not $proc.HasExited -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
    $row.Close = if ($proc.HasExited) { 'ok' } else { 'stuck' }
    if (-not $proc.HasExited) { Stop-ZProcess -ProcessId $proc.Id }
}

Start-Sleep -Milliseconds 300
$logFile = Get-Item -LiteralPath $runLog -ErrorAction SilentlyContinue
if ($logFile -and $logFile.LastWriteTime -ge $since.AddSeconds(-2)) { $row.RunLog = 'yes' }

$auditFile = Join-Path $AuditDir "${name}_audit.txt"
if (Test-Path -LiteralPath $auditFile) {
    $row.Audit = 'yes'
    $row.Hits = @(Get-Content -LiteralPath $auditFile | Where-Object { $_ -match '^(CLIP|WIDE)\|' }).Count
}

[pscustomobject]$row
