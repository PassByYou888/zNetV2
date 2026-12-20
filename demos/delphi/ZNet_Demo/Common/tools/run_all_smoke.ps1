param(
    [string]$Csv,
    [string]$Only
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $Csv) { $Csv = Join-Path $root 'Common\verify\smoke_summary.csv' }

$consoleTools = @(
    '_1493_EchoProbe', '_1493_LoadClient', '_1493_LoadServer', '_1494_LinkTest', '_1496_NetProbe'
)

$exes = Get-ChildItem -LiteralPath (Join-Path $root 'Binary') -Filter *.exe | Sort-Object Name
if ($Only) { $exes = $exes | Where-Object { $_.BaseName -like "*$Only*" } }

$rows = @()
$i = 0
foreach ($e in $exes) {
    $i++
    $name = $e.BaseName
    $isConsole = $consoleTools -contains $name
    Write-Host ("[{0}/{1}] {2}" -f $i, $exes.Count, $name)
    try {
        $r = & (Join-Path $PSScriptRoot 'run_smoke.ps1') -Exe $e.FullName -Console:$isConsole
        $rows += $r
    } catch {
        $rows += [pscustomobject]@{
            Demo = $name; Kind = if ($isConsole) { 'console' } else { 'gui' }
            Window = 'no'; Close = 'fail'; RunLog = 'no'; Shot = ''
            Audit = 'no'; Hits = ''; Title = $_.Exception.Message
        }
    }
}

$rows | Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
$gui = @($rows | Where-Object Kind -eq 'gui')
$win = @($gui | Where-Object Window -eq 'yes')
$closed = @($gui | Where-Object Close -eq 'ok')
$logged = @($gui | Where-Object RunLog -eq 'yes')
$audited = @($gui | Where-Object Audit -eq 'yes')
$hits = @($gui | Where-Object { $_.Hits -ne '' -and [int]$_.Hits -gt 0 })
"Smoke: gui $($gui.Count), window $($win.Count), closed $($closed.Count), runlog $($logged.Count), audited $($audited.Count), withHits $($hits.Count)  -> $Csv" | Write-Host
$rows | Where-Object { $_.Kind -eq 'gui' -and ($_.Window -ne 'yes' -or $_.Close -ne 'ok' -or $_.Audit -ne 'yes') } |
    Format-Table Demo, Window, Close, Audit, Title -AutoSize | Out-String | Write-Host
$hits | Format-Table Demo, Hits -AutoSize | Out-String | Write-Host
