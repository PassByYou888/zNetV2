param(
    [string]$Csv,
    [string]$Only,
    [int]$Seconds = 45
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $Csv) { $Csv = Join-Path $root 'Common\verify\pair_summary.csv' }

$broad = '连接成功|已连接|已连上|已连到|已连通|link success|通道已就绪|通道就绪|建立成功|握手成功|依赖网络已建成|双隧道通了|依赖已建成|隧道已建立|映射.*生效|链路已建立|级联成功|同步就绪|已挂上|挂载成功|稳定会话已建立|linked to|拿到|答了|锁已|池子可以'

$pairs = @(
    @{ S='_1400_HelloServer';      C='_1401_HelloClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1402_FileServer';       C='_1403_FileClient';       A='开始监听'; B='连接';   W=$broad }
    @{ S='_1404_ChunkServer';      C='_1405_ChunkClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1406_RadioServer';      C='_1407_RadioClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1408_CodecServer';      C='_1409_CodecClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1410_BenchServer';      C='_1411_BenchClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1412_BufferServer';     C='_1413_BufferClient';     A='开始监听'; B='连接';   W=$broad }
    @{ S='_1414_SessionServer';    C='_1415_SessionClient';    A='开始监听'; B='连接';   W=$broad }
    @{ S='_1416_StreamServer';     C='_1417_StreamClient';     A='监听';     B='连接';   W=$broad }
    @{ S='_1418_PushServer';       C='_1419_PushClient';       A='开始监听'; B='连接';   W=$broad }
    @{ S='_1420_StableServer';     C='_1421_StableClient';     A='开始监听'; B='连接';   W=$broad }
    @{ S='_1422_C4Server';         C='_1423_C4Client';         A='起服务';   B='连接';   W=$broad }
    @{ S='_1424_PoolServer';       C='_1425_PoolClient';       A='起服务';   B='连接';   W=$broad }
    @{ S='_1426_NatServer';        C='_1427_NatClient';        A='启动穿透'; B='挂上隧道'; W='访客收到回包'; CS='挂上隧道'; ST='从访客口'; WO='server' }
    @{ S='_1428_C4NatServer';      C='_1429_C4NatClient';      A='启动穿透'; B='挂上隧道'; W='隧道已建立|回包'; CS='挂上隧道'; ST='穿隧道'; WO='server' }
    @{ S='_1430_JobServer';        C='_1431_JobClient';        A='起服务';   B='连接';   W=$broad }
    @{ S='_1432_MetricServer';     C='_1433_MetricClient';     A='起服务';   B='连接';   W=$broad }
    @{ S='_1434_AlertServer';      C='_1435_AlertClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1436_PresenceServer';   C='_1437_PresenceClient';   A='起服务';   B='连接';   W=$broad }
    @{ S='_1438_WatchServer';      C='_1439_WatchClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1440_AuditServer';      C='_1441_AuditClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1442_RandServer';       C='_1443_RandClient';       A='起服务';   B='连接';   W=$broad }
    @{ S='_1444_ConfServer';       C='_1445_ConfClient';       A='起服务';   B='连接';   W=$broad }
    @{ S='_1446_AliasServer';      C='_1447_AliasClient';      A='开始监听'; B='连接';   W=$broad }
    @{ S='_1448_KVServer';         C='_1449_KVClient';         A='起服务';   B='连接';   W=$broad }
    @{ S='_1450_LogServer';        C='_1451_LogClient';        A='起服务';   B='连接';   W=$broad }
    @{ S='_1452_AccServer';        C='_1453_AccClient';        A='起服务';   B='连接';   W=$broad }
    @{ S='_1454_DirServer';        C='_1455_DirClient';        A='起服务';   B='连接';   W=$broad }
    @{ S='_1456_ChestServer';      C='_1457_ChestClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1458_GateServer';       C='_1459_GateClient';       A='起服务';   B='连接';   W=$broad }
    @{ S='_1460_SweepServer';      C='_1461_SweepClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1462_SweepStaffServer'; C='_1463_SweepStaffClient'; A='起服务';   B='连接';   W=$broad }
    @{ S='_1464_TransitServer';    C='_1465_TransitClient';    A='起服务';   B='连接';   W=$broad }
    @{ S='_1466_FastCopyServer';   C='_1467_FastCopyClient';   A='起服务';   B='连接';   W=$broad }
    @{ S='_1474_BigBoxServer';     C='_1475_BigBoxClient';     A='起服务';   B='连接';   W=$broad }
    @{ S='_1476_LogHubServer';     C='_1477_LogHubClient';     A='起服务';   B='连接';   W=$broad }
    @{ S='_1478_ConfigHubServer';  C='_1479_ConfigHubClient';  A='起服务';   B='连接';   W=$broad }
    @{ S='_1480_JobQueueServer';   C='_1481_JobQueueClient';   A='起服务';   B='连接';   W=$broad }
    @{ S='_1482_QuotaServer';      C='_1483_QuotaClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1484_ImageStation';     C='_1485_ImageClient';      A='起服务';   B='连接';   W=$broad }
    @{ S='_1486_LeaseLockServer';  C='_1487_LeaseLockClient';  A='起服务';   B='连接';   W=$broad; AT='抢锁' }
    @{ S='_1488_DigestServer';     C='_1489_DigestClient';     A='起服务';   B='连接';   W=$broad }
    @{ S='_1490_SyncServer';       C='_1491_SyncClient';       A='起服务';   B='连接';   W=$broad }
    @{ S='_1497_FS3VaultServer';   C='_1498_FS3VaultClient';   A='起服务';   B='连接';   W=$broad }
)

if ($Only) { $pairs = $pairs | Where-Object { $_.S -like "*$Only*" -or $_.C -like "*$Only*" } }

$rows = @()
$i = 0
foreach ($p in $pairs) {
    $i++
    $label = "$($p.S) -> $($p.C)"
    Write-Host ("[{0}/{1}] {2}" -f $i, $pairs.Count, $label)
    $args = @{
        Server = $p.S; Client = $p.C; StartText = $p.A; ConnectText = $p.B
        WaitText = $p.W; PairName = $label; Seconds = $Seconds
    }
    if ($p.CS) { $args.ClientStartText = $p.CS }
    if ($p.AT) { $args.AfterConnectText = $p.AT }
    if ($p.ST) { $args.ServerThenText = $p.ST }
    if ($p.WO) { $args.WaitOn = $p.WO }
    try { $r = & (Join-Path $PSScriptRoot 'pair_check.ps1') @args }
    catch {
        $r = [pscustomobject]@{ Pair = $label; Linked = $false; Seconds = 0; Evidence = "THROW: $($_.Exception.Message)" }
    }
    $rows += $r
}

$rows | Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
$ok = @($rows | Where-Object Linked).Count
"Pairs: $ok / $($rows.Count) linked  -> $Csv" | Write-Host
$rows | Where-Object { -not $_.Linked } | Format-Table Pair, Seconds, Evidence -AutoSize | Out-String -Width 200 | Write-Host
