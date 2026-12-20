param(
    [string]$Csv,
    [int]$ThrottleLimit = 8,
    [string]$Only
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $Csv) { $Csv = Join-Path $root 'Common\verify\build_summary.csv' }

$projects = Get-ChildItem -LiteralPath $root -Recurse -Filter *.dproj -Depth 2 |
    Where-Object { $_.DirectoryName -notmatch '\\Binary|\\Temp|\\Common' }
if ($Only) { $projects = $projects | Where-Object { $_.BaseName -like "*$Only*" } }
$projects = $projects | Sort-Object FullName

"Projects: $($projects.Count)" | Write-Host

$rows = $projects | ForEach-Object -Parallel {
    $dpr = Join-Path $_.DirectoryName ($_.BaseName + '.dpr')
    $dcu = Join-Path $using:root "Temp\dcu\$($_.BaseName)"
    $log = Join-Path $using:root "Common\verify\$($_.BaseName).log"
    & (Join-Path $using:PSScriptRoot 'build.ps1') -Dpr $dpr -DcuDir $dcu -LogPath $log
} -ThrottleLimit $ThrottleLimit

$rows = $rows | Sort-Object Demo
$rows | Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8

$ok  = @($rows | Where-Object Verdict -eq 'OK').Count
$bad = @($rows | Where-Object Verdict -ne 'OK').Count
"Build: $ok OK / $bad FAIL  -> $Csv" | Write-Host
$rows | Where-Object Verdict -ne 'OK' | Format-Table Demo, Code, Errors, Fatal, Built, Log -AutoSize | Out-String -Width 200 | Write-Host
