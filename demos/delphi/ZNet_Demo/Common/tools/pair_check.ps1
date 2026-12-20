param(
    [Parameter(Mandatory)][string]$Server,
    [Parameter(Mandatory)][string]$Client,
    [Parameter(Mandatory)][string]$StartText,
    [string]$ConnectText = '',
    [Parameter(Mandatory)][string]$WaitText,
    [string]$ClientStartText = '',
    [string]$ServerThenText = '',
    [string]$AfterConnectText = '',
    [ValidateSet('client', 'server')][string]$WaitOn = 'client',
    [int]$Seconds = 45,
    [string]$PairName = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'ui.ps1')

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$bin  = Join-Path $root 'Binary'
$work = Join-Path $root "Temp\pairs\$($Server)__$($Client)"
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path $work | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $work 'audit_srv') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $work 'audit_cli') | Out-Null

$sw = [Diagnostics.Stopwatch]::StartNew()
$t0 = Get-Date
$srvProc = $null; $cliProc = $null
$evidence = ''
$linked = $false
$rows = @()

try {
    # --- server -----------------------------------------------------------
    $since = Get-Date
    $srvLaunch = Start-ZProcess -Exe (Join-Path $bin "$Server.exe") -WorkDir $bin `
        -Env @{ UI_AUDIT_LOG = (Join-Path $work 'audit_srv') } -Wrapper (Join-Path $work 'srv.cmd')
    $srvProc = Wait-ZProcessId -Name $Server -Since $since -TimeoutSec 15
    if (-not $srvProc) { throw "server $Server did not start" }
    $srvH = Wait-ZWindow -ProcessId $srvProc.Id -TimeoutSec 20
    if ($srvH -eq [IntPtr]::Zero) { throw "no server window" }

    $b = Find-ZButtonSmart -Hwnd $srvH -Text $StartText -Exclude '停止|断开|关闭' -Fallback '^(启动|开始|起)'
    if ($b -eq [IntPtr]::Zero) { throw "server button '$StartText' not found" }
    [void][ZW]::Click($b)
    Start-Sleep -Milliseconds 800

    # --- client -----------------------------------------------------------
    $since = Get-Date
    $cliLaunch = Start-ZProcess -Exe (Join-Path $bin "$Client.exe") -WorkDir $bin `
        -Env @{ UI_AUDIT_LOG = (Join-Path $work 'audit_cli') } -Wrapper (Join-Path $work 'cli.cmd')
    $cliProc = Wait-ZProcessId -Name $Client -Since $since -TimeoutSec 15
    if (-not $cliProc) { throw "client $Client did not start" }
    $cliH = Wait-ZWindow -ProcessId $cliProc.Id -TimeoutSec 20
    if ($cliH -eq [IntPtr]::Zero) { throw "no client window" }

    $txt = if ($ClientStartText) { $ClientStartText } else { $ConnectText }
    if ($txt) {
        $b = Find-ZButtonSmart -Hwnd $cliH -Text $txt -Exclude '停止|断开' -Fallback '连接|连上|挂上|接入|登录'
        if ($b -eq [IntPtr]::Zero) { throw "client button '$txt' not found" }
        [void][ZW]::Click($b)

        # A server that has only just bound the port can refuse the first
        # attempt; one retry covers that without hiding a real failure.
        Start-Sleep -Milliseconds 2500
        if ((Get-ZMemo -Hwnd $cliH) -match '连接失败|拒绝|refused') {
            Start-Sleep -Milliseconds 700
            [void][ZW]::Click($b)
        }
    }

    if ($AfterConnectText) {
        # Some clients only speak after a second button (the lease lock asks for
        # the lock, it does not pull anything on connect).
        Start-Sleep -Milliseconds 1500
        $b = Find-ZButtonSmart -Hwnd $cliH -Text $AfterConnectText -Exclude '停止|断开' -Fallback ''
        if ($b -ne [IntPtr]::Zero) { [void][ZW]::Click($b) }
    }

    if ($ServerThenText) {
        # The server-side button stays disabled until the client's tunnel is up.
        $tunnelDeadline = (Get-Date).AddSeconds(12)
        do {
            $cliText = Get-ZMemo -Hwnd $cliH
            if ($cliText -match '隧道已建立|映射.*生效|通道已就绪|挂上') { break }
            Start-Sleep -Milliseconds 400
        } while ((Get-Date) -lt $tunnelDeadline)
        Start-Sleep -Milliseconds 400
        $b = Find-ZButtonSmart -Hwnd $srvH -Text $ServerThenText -Exclude '' -Fallback ''
        if ($b -eq [IntPtr]::Zero) { throw "server button '$ServerThenText' not found" }
        [void][ZW]::Click($b)
    }

    # --- wait -------------------------------------------------------------
    $deadline = (Get-Date).AddSeconds($Seconds)
    $text = ''
    do {
        $text = if ($WaitOn -eq 'server') { Get-ZMemo -Hwnd $srvH } else { Get-ZMemo -Hwnd $cliH }
        if ($text -match $WaitText) { $linked = $true; break }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)

    $evidence = (($text -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -Last 4) -join ' / '
} catch {
    $evidence = "ERROR: $($_.Exception.Message)"
} finally {
    $sw.Stop()

    # Close politely first: the kit writes <exe>_run.log on shutdown, which is
    # the only universal evidence for demos that log into a list box.
    foreach ($h in @($cliH, $srvH)) {
        if ($h -and $h -ne [IntPtr]::Zero) { Close-ZWindow -Hwnd $h }
    }
    Start-Sleep -Milliseconds 800
    foreach ($p in @($cliProc, $srvProc)) {
        if ($p -and -not $p.HasExited) { Stop-ZProcess -ProcessId $p.Id }
    }

    if (-not $linked) {
        $logs = @()
        foreach ($n in @($Client, $Server)) {
            $lf = Join-Path $bin "${n}_run.log"
            if ((Test-Path -LiteralPath $lf) -and ((Get-Item -LiteralPath $lf).LastWriteTime -ge $t0.AddSeconds(-2))) {
                $tail = Get-Content -LiteralPath $lf -Tail 6 | Where-Object { $_.Trim() }
                $logs += $tail
            }
        }
        $all = ($logs -join "`n")
        if ($all -match $WaitText) { $linked = $true; $evidence = 'run.log: ' + (($logs | Select-Object -Last 3) -join ' / ') }
        elseif (-not $evidence) { $evidence = 'run.log: ' + (($logs | Select-Object -Last 3) -join ' / ') }
    }

    foreach ($w in @($work)) {
        Get-ChildItem -LiteralPath $w -Filter *.cmd -ErrorAction SilentlyContinue |
            Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

[pscustomobject]@{
    Pair    = if ($PairName) { $PairName } else { "$Server -> $Client" }
    Linked  = $linked
    Seconds = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    Evidence = $evidence
}
