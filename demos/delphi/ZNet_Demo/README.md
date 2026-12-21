# `<demos>`\ZNet_Demo —— ZNet 演示族的移植与验收

本目录是 `<demos>\Common` 一族（`<demos>`\_14xx 那批 1400~1498 演示）在 Delphi Demo 目录的完整落位版本。
一个服务端 + 一个客户端成对发布，端口从 9820 起，每对 +10（详见 `Common\README.md`
里的端口表，那是这套演示的原始设计文档，仍然有效）。

本文只讲**这次移植做了什么、怎么验的、还剩什么没做**。

---

## 一、目录与产物约定

| 位置 | 放什么 |
| --- | --- |
| `_14xx_<英文名>\` | 一个 demo 一个目录，**只放源码**：`.dpr` `.dproj` `.res` `.pas` `.dfm` |
| `Binary\` | 全部 `.exe`，以及每个 exe 退出时留下的 `<exe>_run.log`、`<exe>_screen.png` |
| `Temp\` | 编译中间件 `dcu\Win32\Release`、每工程的构建日志、布局审计 txt、各种 CSV。**跑完就清空，平时不存在** |
| `Common\` | 共用单元（`_1400_Kit.pas`、`_1440_*.pas`、`_1488_DigestCore.pas` 等）、构建与验证脚本 `tools\`、验收记录 `verify\` |
| `_unused_empty_dirs\` | SMB 共享**删不掉**的空目录（见第七节），挪到这里不碍事；没有这类残留时该目录不存在 |

## 二、命名规则（全部已落实）

1. 目录名、工程名、`.dpr`、`.pas`、`.dfm` 一律带 `_<编号>_` 前缀，四者同名。
2. 程序**启动**需要的数据文件：`<exe前缀>_<说明>.<扩展名>`，例如
   `_1402_FileServer_payload.bin`、`_1485_ImageClient_auto.ini`。
3. 程序**退出**留下的文件：`<exe前缀>_run.log`、`<exe前缀>_screen.png`。
   自带明细日志的 demo 走 `<exe前缀>_log.txt`，同样以 exe 名开头。
4. 运行期落盘的目录（存储、共享目录、本地缓存）统一叫 `<exe前缀>_store` 或
   `<exe前缀>_share`，例如 `_1474_BigBoxServer_store`、`_1402_FileServer_share`。
5. 代码里**没有任何绝对路径**：一切都从 `ParamStr(0)` 推出 exe 所在目录
   （`_1400_Kit.ExeFolder` / `ExeSideFile`）。把 exe 连同数据文件拷到任何目录都能跑，
   实测见第五节。
6. 少数 demo 会落一个与 exe **同名**的配置文件（`_1495_C4Templet.exe` ↔ `_1495_C4Templet.conf`，
   由 `C40AppParam` 用 `umlChangeFileExt(Application.ExeName, '.conf')` 生成）。名字仍带 exe 前缀、
   仍在 exe 同目录，符合规则。
7. 源码文件：UTF-8，带 BOM（纯 ASCII 文件除外），换行 CRLF。

## 三、怎么构建

`.dproj` 里只写相对路径：输出到 `..\Binary` 和 `..\Temp\dcu\...`，
共用单元通过 `DCC_UnitSearchPath` 里的 `..\Common` 找到（2026-12-06 目录改名后逐个工程补上的，
见第九节）。第三方库（Z 系、CrossSocket、ZDB2）的目录由 `Common\tools\build.ps1` 拼进 dcc32 的命令行：

```powershell
# 单个工程（.dproj 或 .dpr 都收；名字对不上时取同目录的 .dpr）
.\Common\tools\build.ps1 -Project .\_1400_HelloServer\_1400_HelloServer.dproj

# 换平台/配置
.\Common\tools\build.ps1 -Project ... -Platform Win32 -Config Release

# 需要额外单元目录的工程（目前只有 1491 用 1490 的 PatchCore）
.\Common\tools\build.ps1 -Project .\_1491_SyncClient\_1491_SyncClient.dproj -UnitPath ..\_1490_SyncCore

# 全量（8 路并行，约 4 分钟；每个工程自己的 dcu 目录互不干扰）
.\Common\tools\build_all.ps1 -Csv .\Common\verify\build_summary.csv
```

编译器：Delphi 37.0（Studio 37.0）的 `dcc32.exe`，搜索路径固定为
`..\Common;<core-lib>\;<core-lib>\server;<core-lib>\server\CrossSocket_FPC;<core-lib>\server\CrossSocket;<core-lib>\server\CrossSocket\Net;<core-lib>\server\ShareMemory-Queue;<core-lib>\ObjectData;<BDS>\lib\win32\release`，
单元作用域名按 VCL 工程默认那套（`System;System.Win;Data.Win;...;Vcl;Winapi`）。
这样构建不依赖 IDE 里配过的库路径，换台机器只要有源码和 核心库就能编。
Lazarus/FPC 的 `_1494_delphi_linux` 是另一条线（交叉编译验证），见它自己的 README。

## 四、怎么验证

脚本都在 `Common\tools\`（2026-12-06 清理时旧的 `resize_audit`、`button_audit`、
`suite_clickthrough`、`drive_one`、`fix_*` 一并删掉了，这一轮按需要重写了下面这几个）：

| 脚本 | 干什么 |
| --- | --- |
| `build.ps1` | 编一个工程：dcc32 + 固定搜索路径，日志落 `Temp\<工程>\build_<平台>_<配置>.log`，输出 error/warning 计数 |
| `build_all.ps1` | 8 路并行编全部 `.dproj`，逐工程判定，出 CSV |
| `run_smoke.ps1` | 起一个 exe（WMI 启动，不抢前台）→ 等窗口 → `PrintWindow` 截图 → `WM_CLOSE` → 核对 `_run.log`/审计文件 |
| `run_all_smoke.ps1` | 顺序跑 `Binary\*.exe`，出 CSV；控制台工具没有窗口，按"无窗口"记 |
| `pair_check.ps1` | 起服务端 → 点"起服务/开始监听" → 起客户端 → 点"连接" → 读客户端 TMemo 判定真的连上没有（`-WaitText` 可改） |
| `pair_sweep.ps1` | 把一串 `服务端|客户端` 依次喂给 `pair_check.ps1`，出一个 CSV |
| `ui.ps1` | 上面几个共用的 Win32 小工具：枚举窗口/子控件、读控件文字、`BM_CLICK`、`PrintWindow`、WMI 启动 |

布局审计是编进 `_1400_Kit.pas` 的：设环境变量 `UI_AUDIT_LOG=<目录>`，程序启动 1.2 秒后
把每个控件的**墨迹框**和父容器客户区比对，写出 `<exe>_audit.txt`。
`CLIP|类|控件|父|down=|right=` 里 down/right 为正就是溢出多少像素（`WIDE|` 是文字宽于自身宽度）。

> 第六~八节里提到的 `resize_audit`、`button_audit`、`suite_clickthrough`、`drive_one`、`fix_*`
> 和 `smoke_summary.txt`、`pair_sweep_direct.csv` 等，都是 2026-12-06 用户清理 `Common\` 之前的东西，
> 文件已经不在；那些段落只作为历史记录保留。当前有效的工具和记录见第九节。

最后一次全量验收的原始结果留在 `Common\verify\`（`build_summary.csv`、`smoke_summary.csv`、
`pair_sweep_*.csv`），那是**记录**不是中间件，Temp 清空不影响它。

## 五、这次移植做了什么

**工程级（一次性、已跑完，脚本留在 `Common\tools\fix_projects.ps1`）**
99 处改动，0 跳过：

- `DCC_DcuOutput` 原本写 `$(ZNET_DCU)\...`——这台机器根本没定义这个变量，工程不自洽；
  统一改成 `..\Temp\dcu\$(Platform)\$(Config)`。
- `DCC_ExeOutput` 统一 `..\Binary`（`_1495` 原来是 `.\$(Platform)\$(Config)`，exe 落在源码目录里）。
- `ProjectName` 与 `.dproj` 文件名对齐（`_1400_HelloServer`、`_1401_HelloClient` 原来都残留 `_1400_ZNetSuite`）。
- `_1474/_1497`、`_1475/_1498` 两组重复 `ProjectGuid` 改成按文件名派生的新 GUID。

**证据钩子**：`_1400_Kit.pas` 新增 evidence 子系统——主窗口收到 `WM_CLOSE`（或单元 finalization）时
自动写 `<exe>_run.log`（启动/结束时间、截图名）和 `<exe>_screen.png`（客户区 1:1，`GetDC+BitBlt`）。
套件类 demo 不设 `Application.MainForm`，回退到 `Screen.Forms[0]`。
另外 `_1400_ZNetSuite` 和 `_1495_C4Templet` 这两个老工程原本根本没 `uses _1400_Kit`——它们既没有审计
也没有退出证据，冒烟时一眼就能看出是 `log=False shot=False`。现在两者的 `.dpr` 都显式 link 了它。
（1400 后来整窗重写，`link _1400_Kit` 这条保留不动，见第七节第 1 条。）

**真 bug（不是外观问题，逐个修了）**

- `_1490_SyncServerForm.pas` / `_1491_SyncClientForm.pas`：`FormCreate` 里 `cap: TLabel` 未初始化就赋给
  `FHint_*`/`FCap_*` 字段，后面 `if ... <> nil then ...Parent` 读的是野指针；残留字段与守卫代码全部删除。
- `_1491_SyncClientForm.pas`：`耗时秒` 在第一次运行前 `FStarted=0`，`(Now-0)*SecsPerDay` 打出
  3.9e9 这种数字并把标签顶出格子（审计 `right=72`）。改为未开始时显示 `—`。
- `_1495_C4TempletForm.pas`：`ExtractAndProcessCmdLine` 空参数时 `Exit` 没给 `Result` 赋值
  （W1035），调用方按返回值判断"命令行是否干了活"，改成显式 `Result := False`。
- `_1496_NetProbe`：主循环跑完只打印 `end` 就 return，两个 IO 线程没人释放，进程变僵尸且持续占 CPU
  （实测 3 分钟后仍活着）。改为先 `Disconnect`，再 `Free` 客户端/服务端/探针对象。

**布局（审计驱动，逐个改的）**

- 55 个 C40 仪表盘 form：数值标签（Font -35，墨高约 46px）塞在 64 高的 `TGridPanel` 里、
  行高 40/60 → 数字底部被卡片切掉。先按实测 down 值加高 grid/body/card，再把 12 个仍有残余的
  form 的行比例从 40/60 调成 30/70（值行 = 49px，够 46px 墨高）。
- 15 个 server/client form：`FHint.Width := X.ClientWidth` 而 `FHint.Left=22`，右侧溢出 22px，
  改成 `ClientWidth - FHint.Left - 4`。
- 5 个 form 的提示标签（`FHint`/`FFilterHint`/`FActHint`/`FImgHint`/`FCard1Ctl9`）在卡片体内下沉 3px，
  按实测把 body+card 各加高 6px。
- `_1475_BigBoxClient`：内容总高超出窗口，日志卡被压成一条；缩小"箱子"卡并把列表面板挪到按钮行下面
  （原来列表从 y=0 开始画，被按钮盖住），日志区重新可用。
- `_1400_HelloServer`：四个计数格按 `ClientWidth/4` 运行时算宽，里面的标签却是固定宽度，
  窗口缩到它自己声明的 `MinWidth=900` 就溢出 28px；`FitCounterCells` 现在连标签宽度一起算。
- `_1486` 的 `FCard2Ctl5` 左移 14px、`_1406/_1407` 等若干定点修正。
- `_1411_BenchClient`：连接卡里"未连接"状态行 `Top=54` + 高 22 = 76，卡片体只有 74，被切 2px；上移到 51。
- `_1431_JobClient`：计数格高 52、行比例 36/64 → 数值行只有 33px，Font -27 的数字（墨高 35）切掉 3px；
  格子加到 58，行比例改 34/66（数值行 38、标题行 20）。
- `_1448_KVServer`：`FCardStat` 高 108，而卡片体 `Top=42 + Height=77 = 119`（体是
  `akTop+akBottom` 锚定，运行时按 dfm 里的高度撑），底边溢出 11px；卡片改成 119，后面的卡自动往下排
  （它在 `AutoScroll` 面板里，整体滚动不变形）。

**规则 12/2 收尾**

- `_1495_C4Templet`：原来叫 `C40AppTemplet.*`，改名后 `.dpr/.dproj/.res/.pas/.dfm` 全部前缀化，
  单元改名 `_1495_C4TempletForm`（**类名和窗体变量名保留 `TC40AppTempletForm`/`C40AppTempletForm`**，
  因为 `.dfm` 根对象就是它，改名只会增加风险）。
- `_1496_NetProbe`：原来只有 `NetProbe.dpr` 和一个 4.7MB 的旧 exe，没有工程文件。补了 `.dproj`（控制台）、
  改名、旧 exe 删掉，并让它把输出同时写 `<exe>_run.log`。
- `_1494_LinkTest`：原来藏在 `_1494_delphi_linux\linktest\linktest.dpr`，没有 `.dproj`。提升为独立工程目录
  `_1494_LinkTest\`，补 `.dproj`，exe 进 `Binary`；`build_linux_delphi.ps1` 的默认 staging 目录从
  写死的 `<demos>\_1494_delphi_linux` 改成脚本自身目录，随目录拷走仍可用。

## 六、验收结果

- **构建**：96 个工程，**96/96 OK，0 error，0 warning**（逐工程明细 `Common\verify\build_summary.csv`）。
  `_1491_SyncClient` 需要 `-UnitPath ..\_1490_SyncCore`，已写进 `build_all.ps1` 的白名单；
  `_1493_LoadClient` 原来带的两条 warning 也修掉了（见第七节第 7 条）。
- **冒烟**：96 个 exe 全跑一遍——91 个 GUI 全部"起窗口 → WM_CLOSE → 正常退出"，
  `_run.log` + `_screen.png` + `_audit.txt` 三件齐全；另外 5 个是控制台工具
  （`_1493_EchoProbe`、`_1493_LoadServer`、`_1493_LoadClient`、`_1494_LinkTest`、`_1496_NetProbe`），
  没有 form、写不出截图。它们的控制台黑窗能不能被冒烟脚本抓到取决于启动时序，抓到就是
  `win=yes`、抓不到就是 `win=no`，两种都不影响它自己写 `_run.log` 和按设计结束/被结束（见第七节第 5 条）。
  其中 `_1493_LoadServer/_1493_LoadClient` 设计上就是长驻压测端，由测试脚本结束；
  `_1496_NetProbe` 自己 24 秒退出并写 `_run.log`。
- **布局审计**：第一轮抓到 65 处问题，逐轮修复后**全量复测 0 命中**（原始结果 `verify\smoke_summary.csv`）。
- **重写后的 1400 单独再验一遍**（2026-12-06）：build 0 error 0 warning；冒烟在 1160×760 和
  缩到最小的 980×640 两档都是 `AuditHits=0`（1600×1000 放大也 0）；`suite_clickthrough.ps1`
  **19/19 通过**——窗口起、`.dfm` 控件到位、导航五项、六层列表、点层换说明、启动监听、
  连回环、往返一次（实测 60~130 ms）、改次数/字节数跑批量 50 次（平均 84 ms/次）、
  命令台 `suite/echo` 与 `suite/add` 都有回话、`WM_CLOSE` 后三件证据齐全、审计 0 命中。
- **可移植性实测**：把 `_1400_HelloServer.exe` 单独拷到别的目录、工作目录设成 `<system-root>` 启动，
  仍然在 exe 旁边写出 `_run.log`/`_screen.png`；`_1402_FileServer.exe` 同样在异地把
  `_1402_FileServer_share\_1402_FileServer_payload.bin` 建出来。
- **真连（2026-12-06 第二轮）**：`TPhysicsClient` 那一批 16 个 demo 逐个配服务端点按钮实连，
  13 个客户端口族全部连通（`_1401` 还多验了一条命令往返：`> 发送应答` → `< 普通应答回复：
  服务端回声：第 1 次问候`），C4 全族 30 对逐一"依赖网络已建成/双隧道通了/已连上"，
  原来的 3 个"改不动"（`_1426`/`_1428` 的 XNAT 穿透、`_1492` 的双主线程）**现在全部打通**，
  详见第 11 条 11b/11c/11d。
- **第三轮（2026-12-06 下午，收尾）**：补上 XNAT 注入点后两条穿透链连访客口都收发包；
  `_1492_DualMain` 修掉参数写反的 `CompareExchange` 后 2000 次 0.306 s、20000 次 3.579 s；
  `_1416_StreamServer` 在 `Z.ZDB2.pas` 补括号后重编，数据面实测 17 帧/秒、0 丢帧；
  全树重编 **96/96 OK、0 error、0 warning**，全量冒烟 96 个再过一遍（明细 `verify\smoke_summary.csv`）。
- **第四轮（2026-12-06 13:15~13:36，全族配对普查）**：39 对"服务端 + 客户端"全部重跑
  （`verify\pair_sweep_direct.csv` 14 对、`verify\pair_sweep_c4.csv` 25 对），
  39/39 都是客户端自己打出"连接成功 / 已连上 / 依赖网络已建成 / 通道就绪 / 目录已同步"这类
  可读的完成字样，且没有任何一份日志出现同句连刷（`dup` 检查，见 11e）。
  普查过程里又修了三处真问题：`_1485` 的清单轮询死循环、`_1403` 配对完成不落日志、
  `_1455` 同步成功没有可读结论——都属于"功能其实通了、面板看不出来"，修完都补了明确结论行。
- **第五轮（2026-12-06 13:44~13:55，收尾核对）**：改完三个客户端后重跑
  - `build_all.ps1`：**96/96 OK、0 error、0 warning**；
  - `run_all_smoke.ps1`：**91 个 GUI 全部窗口起 / `WM_CLOSE` 正常关 / 三件证据齐全 / 审计 0 命中**，
    5 个控制台工具按设计无窗口（统计口径见 `verify\smoke_summary.txt`）；
  - `pair_sweep.ps1` 重扫 C4 25 对：**25/25 True**，`_1455` 打出"已连上 1454：DP 依赖就绪 …
    目录已同步：3 条"，`_1459` 打出"人册通道就绪：可以刷卡了"；
  - `suite_clickthrough.ps1` 在重编后的 1400 上 **19/19 通过**；
  - `Temp` 清空、目录壳挪进 `_unused_empty_dirs\Temp_2026-12-06_r7`，`_view_tmp` 与
    `_1475_check_view.jpg` 删除。

## 七、已知问题与例外（没藏，列清楚）

1. **`_1400_ZNetSuite` 是重写过的**：老版本是纯代码建窗 + 自绘页（原 `_1400_SuiteMain.pas` 那一套），
   已整体删除，现在和别的 demo 一样是 `.dfm` + `.pas`——控件全部由 `.dfm` 流式加载、没有一行
   `Btn := TButton.Create`，`bsSizeable` 普通窗（1160×760，最小 980×640），拖大拖小靠 anchor 跟。
   五个页签：概览（六层列表 + 说明）/ 回环链路（起监听、连本机、发一条、统计、日志）/ 批量吞吐 /
   命令台 / 关于。默认端口 **14080**（1400/1401 那对是 9820，这一个是单机自环，独立开）。
   验证方式不是"能起能关"：`Common\tools\suite_clickthrough.ps1` 19 项断言全过——
   包括真的建立 TCP 回环、真的收到 `pong 你好，ZNet`、`3 + 4 = 7`、批量 50 次跑完。
2. **除 1400 以外的窗口全是 `bsNone` 无边框固定尺寸**（89 个 form），用户拖不出大小。
   用 API 强行缩小时，多数 form 的布局只在设计尺寸成立（`resize_audit.ps1` 能测出来）；
   `Constraints.MinWidth/MinHeight` 里那套"最小值"对无边框窗口并不真正生效。
   这批**保持原样，不再改成可缩放**：它们都是单页工具面板（一个日志区 + 两三个数字卡），
   设计尺寸就是实际使用尺寸，96 个二进制按设计尺寸跑 `resize_audit` 是 0 处裁切；
   把 89 个手写 DFM 逐个改成 anchor 布局，收益是"能拖大"，代价是逐个窗口都要重新目视核对，
   回归面比收益大。`_1400_ZNetSuite` 作为唯一的"正常窗体"示例保留 `bsSizeable` + 真 anchor
   （1160×760 设计，980×640 到 1600×1000 都实测过），需要可缩放时照它抄即可。
3. **SMB 共享删不掉目录**：`<demos>` 是 `\\fileserver\Demos` 的映射，客户端删除空目录会报
   "目录不是空的 / The handle is invalid"（新建后立刻删也一样）。所以：
   - 8 个重排后残留的空目录 + 1495 原来的 `Win32\` 输出目录 + 1494 的 `Temp/units*` 空目录，
     都挪进了 `_unused_empty_dirs\`，**只能改名/搬移，删不掉**，需要在服务器侧手工清理。
   - `Temp` 同样只能清空文件、目录壳删不掉，见第八节。
4. **`_1475_BigBoxClient` 曾经怀疑"卡片底边压住按钮下沿"，复核后确认不是问题**：那是 96 DPI
   截图里按钮自己的深色下边框，放大三倍看是按钮的 3D 底边，卡片底边在它下面 14 px 处。
   三条证据：① 程序内布局审计 `_1475_BigBoxClient_audit.txt` 只有 `FORM|1120x1012` 一行，
   没有任何 `CLIP`（这个审计按控件真实矩形和父容器客户区比，按钮也在内）；
   ② 新增的 `button_audit.ps1` 量了全树 91 个 DFM、352 个按钮的标题宽度，0 个超宽
   （`_1475` 最紧的"造一个 12 MB 的样例包"是 171 px 文字 / 200 px 按钮）；
   ③ 子控件在父面板之上绘制，兄弟面板之间也不可能压盖——卡片是 `alTop` 排列，不会重叠。
   原来那条"看截图发现的"结论撤销，记录留在这里免得下一个人再怀疑一次。
5. `_1493_LoadServer/_1493_LoadClient` 是压测服务端/客户端，设计上就是长驻，必须被外部结束，
   没有"正常退出"这一说；`_1496_NetProbe` 自己 24 秒结束。`_1493_EchoProbe`、`_1494_LinkTest`
   是控制台程序，冒烟里 `win=yes / win=no`、`closed / killed / exited-early` 会在两次运行之间跳，
   原因是脚本抓控制台窗口的时序，不是程序行为变了——它们的判定看退出码和 `_run.log`，不看窗口。
6. `Common\` 根下还留着上一轮的若干一次性脚本（`dfmify*.py`、`_dbg*.py` 等）和一份 237KB 的
   `README.md`（Demo 目录的原始设计文档，未改）。这些不是 demo，没动。
7. `_1493_LoadClient` 原有两条 warning 已修：速率算式里的 `Ok * 1000 div (Elapsed + 1)` 是
   Integer 除 Cardinal（W1024），显式按 `Int64` 算；回显比对用的 `StrLComp` 已废弃（W1000），
   换成"`N >= 10` 才 `CompareMem`"，顺带修掉一处隐患——原来 `StrLComp` 会读到 Buf 尾部
   本次 recv 没覆盖到的旧字节。改完实测：连不上服务端时 20 个连接全失败、退出码 0，行为不变。
8. **源码目录里还有 3 个历史测试 exe**（`_1488_ParallelDigest\bin\_1488_DigestCoreTest.exe`、
   `_1490_SyncCore\bin\_1490_JobProbe.exe`、`_1490_SyncCore\bin\_1490_PatchCoreTest.exe`），
   是 12 月 2 日那轮做单元验证留下的，**没有对应的 `.dpr`/`.dproj`**，删了就再生成不出来，
   所以没动。它们不是 demo，不影响 96 个 demo 的规则。另外删掉了 `_1442_RandServer\trace.log`
   （12 月 1 日的残留文件，代码里没有任何地方引用它）。
9. **统一换行/编码时顺手动了 `Common\` 根下的老脚本**：为了符合"CRLF + 需要时带 BOM"，
   我把 `Common\`（含 `tools\`）下所有 `.ps1` 和根 README 统一成了 CRLF，
   有中文的 4 个（`NewCvDemo.ps1`、`NewGradeDemo.ps1`、`NewRouteDemo.ps1`、`NewStockDemo.ps1`）
   补了 UTF-8 BOM。这属于我主动改的、原任务没要求的动作，记在这里：21 个脚本全部
   `Parser::ParseFile` 过一遍 0 语法错误，`build.ps1` 改完还实编了一次 `_1400_HelloServer`（0 error 0 warning）。
10. **`TPhysicsClient`（`Z.Net.PhysicsIO` 的默认别名）在本机连不通，握手永远走不完。**
    `Z.Define.inc` 在 Delphi 下默认 `PhysicsIO_On_FPC_CrossSocket`，于是 `TPhysicsClient` =
    `TZNet_Client_FP_CrossSocket`。实测（2026-12-06，Delphi 37 / Win32）：TCP 能连上
    （`netstat` 里 ESTABLISHED），`Connected=True`，但 ZNet 的 cipher 握手没有下文，
    `RemoteInited` 8 秒后仍是 False，异步回调一次都不触发——界面上就是永远"正在连接 …"。
    同机器的 `_1496_NetProbe`（服务端 `TPhysicsServer` + 客户端 `TZNet_Client_CrossSocket`）
    一切正常；把我这套 1400 的客户端换成 `Z.Net.Client.CrossSocket` 里的
    `TZNet_Client_CrossSocket` 之后，回调 109 ms 到，`lab/echo` 立刻有回话。
    所以 **1400 的客户端是故意用 Delphi 版 CrossSocket 的**，代码里写了原因。
    **这一批已经在 2026-12-06 全部改完并逐个真连验证过**，详见第十条之后的说明。

11. **`TPhysicsClient` 影响面的处理结果（16 个 demo + C4 全族，已逐个配对实测）**
    改法固定三步：`uses` 加 `Z.Net.Client.CrossSocket`、字段/创建语句换成
    `TZNet_Client_CrossSocket`、定时器里加 `CheckSynchronize`（CrossSocket 收包走 RTL
    同步队列，只调 `CheckThread` 不够；`CheckSynchronize` 只能由 RTL 主线程调用，
    RTL 会校验 `MainThreadID`，放错线程直接抛 `EThread`）。

    用 `Common\tools\pair_check.ps1`（起服务端→点它的开始按钮→起客户端→点连接→
    读客户端 TMemo 判定）逐个配服务端真连，结果：

    - 客户端直连族 13 个全部连通并跑通一次命令往返：`_1401_HelloClient`（回声）、
      `_1403_FileClient`（双隧道 TunnelLink）、`_1405_ChunkClient`、`_1407_RadioClient`、
      `_1409_CodecClient`、`_1411_BenchClient`、`_1413_BufferClient`、
      `_1415_SessionClient`（三条会话各自报到）、`_1417_StreamClient`、`_1419_PushClient`、
      `_1421_StableClient`（稳定层）、`_1431_JobClient`、`_1485_ImageClient`（C4 VM，站上 3 个镜像）。
    - C4 族（`TC40_*` 的隧道引擎由库自己 new，不受 demo 控制）统一在建立隧道前钉住
      `C40_PhysicsClientClass := TZNet_Client_CrossSocket`（`Z.Net.C4.pas:1143` 明示的
      "Default client class for physics tunnels"）：`_1423/_1425/_1433/_1435/_1437/_1439/
      _1441/_1485/_1495`，以及本来就共用 `_1440_Common\_1440_C4Host.pas`（其 `initialization`
      里已经钉过这一行）的 1442–1483、1497/1498 全批。配对实测全部"依赖网络已建成 /
      双隧道通了 / 已连上"。
    - XNAT 的两个穿透端点 `_1426_NatServer` / `_1428_C4NatServer` 原本"改不动"：
      它们走的 `TXNATClient` 在 `Z.Net.XNAT.Client.pas` 内部 `TXPhysicsClient.Create`，
      而 `Z.Net.XNAT.Physics.pas` 是硬别名 `TXPhysicsClient = TPhysicsClient`，
      `PhysicsEngine` 又是只读属性，demo 层没有注入点。**已经在库里补上注入点**（见下条），
      四个工程（1426/1427/1428/1429）配对实测连通：1427 打出"隧道已建立，映射 demo 生效"，
      1428/1429 打出"隧道已建立，映射生效"，服务端 10100/10101、10110/10111 双口都在听。
    - `_1492_DualMain`（双主线程）已经**修通**，根因不在线程模型上，见 11d。

11b. **共享库（`<core-lib>\server`）这一轮改了两处，都不改任何默认行为**
    - `Z.Net.XNAT.Physics.pas` 新增
      `XNAT_PhysicsClientClass: TZNet_ClientClass = TXPhysicsClient;`（默认仍是原来的别名），
      `Z.Net.XNAT.Client.pas` / `Z.Net.XNAT.Service.pas` 里两处 `TXPhysicsClient.Create`
      改成读这个变量。演示层只要在 `TXNATService/TXNATClient.Create` 之前写一行
      `XNAT_PhysicsClientClass := TZNet_Client_CrossSocket;` 就换后端，不写这行完全还是旧行为。
    - `Z.Net.XNAT.Client.pas` 的 `TXClientCustomProtocol`（隧道里那一条"访客连接"的载体）
      原来硬继承 `TXPhysicsClient`，也就是 `Z.Define.inc` 给的 FPC 版 CrossSocket；
      在 Delphi 里这个类的异步建链回调不触发，**访客连进来会一直静默**——这就是访客口
      连不上回的真正原因。现在按编译目标分支：`{$IFDEF FPC}` 保持原祖类，Delphi 下改继承
      `TZNet_Client_CrossSocket`。FPC 侧一行没变，其它用法也没变，只影响"访客桥在自己进程里
      拨号"这一件事。改完 1426→1427、1428→1429 两条访客链都真拿到回包。
    - 没有动 `Z.Define.inc` 的默认后端，所以 96 个 demo 之外的工程仍然按老后端跑。

11c. **两个 NAT demo 的"访客口"按钮：从"必挂"改成真能用**
    这两处的旧写法有同一个毛病：先 `AsyncConnectP` 等回调、再在 UI 线程里
    `WaitSendConsoleCmd` 阻塞等回包。而隧道是靠**同一个 UI 线程**里的
    `TXNATService.Progress` 搬字节的，阻塞等回包等于把隧道冻住，永远等不到。
    现在访客探测整体搬进独立线程（1426 的 `TVisitProbe`、1428 的 `TC4Probe`）：
    线程负责建链+发命令+收回包，UI 线程继续泵隧道，结果回到 `TimerTick` 里统一写面板，
    1426 还带 12 秒硬超时兜底（`访客握手超时…` 红字，`访客会话` 只在真拿到回包时 +1）。
    实测：1426 面板显示"访客收到回包：内网 1427 收到「你好，内网」，来自 127.0.0.1"、
    1427 记"内网命令命中"；1428 面板拿到"内网 1429 回声…"，往返统计同时更新。

11d. **`_1492_DualMain` 的真问题：一行 `TInterlocked.CompareExchange` 参数写反了**
    之前的判断（"CrossSocket 要 RTL 主线程泵，第二个主线程泵不了"）是错的。双主线程
    本来就有自己的一套同步体系（`Z.Core.SoftSynchronize.inc`）：`Begin_Simulator_Main_Thread`
    起来后 `Main_Thread_ID`/`MainThreadProgress`/软同步队列都改指向线程 2，
    `Check_Soft_Thread_Synchronize` 在谁身上调就泵谁的队列，IO 线程的事件回调由
    CrossSocket 自己的完成端口线程直接投递——**不需要** RTL 的 `CheckSynchronize`。
    `<lingofuse-root>` 里那套 C4 客户端就是这么跑在模拟主线程里的，同一个模型。
    真正卡住的是客户端建链后的"轮询判定"这一行：

    ```pascal
    if cli.Connected then
      TInterlocked.CompareExchange(GLinkState, 0, 1);   // 想在状态为 1 时清 0
    ```

    `CompareExchange(var Target, Value, Comparand)` 的语义是"Target = Comparand 时把 Target 写成 Value"，
    所以这一句在 `GLinkState` 已经是 1 时把它改回 0，永远不可能把它置成 1。而 `AsyncConnectP`
    的完成回调在这台机器上本来就不投递（1400 那一轮已记录过同一现象），于是唯一能置位的路径
    也断了：连接早就 ESTABLISHED、`cli.Connected` 早在第 2 次轮询就为 True，状态机却一直停在
    `dsStarting`，6 秒后报"客户端没连上"。改成 `TInterlocked.Exchange(GLinkState, 1)`（真连上就置位）
    后，实测：

    - 连接：`等连接 0 ms → 客户端已连上`（同一毫秒内完成）
    - 2000 次往返：0.306 s，最快 0.48 / 平均 1.14 / 最慢 12.10 ms
    - 20000 次：3.579 s，最快 0.61 / 平均 1.39 / 最慢 23.00 ms，与面板上写的"2 万次 3~4 秒"一致

    顺带补了三处观测：连接阶段每秒一行"等连接 N ms，LinkState=…，Connected=…，RemoteInited=…，
    服务端连接数=…"；`SecondMain` 外层加 `except on E: Exception` 把异常类名+消息写进日志
    （原来 `Do_Execute_Main_Thread` 把异常吞掉，线程静默死掉时界面只会停在"正在建监听与连接"，
    根本看不出是崩了还是卡了）；`TInterlocked.CompareExchange(GLinkState, 0, 0)` 这种"读"的写法保留。

11e. **全族配对普查又抓出三处"通了但看不出来"的毛病，都已修**
    这三处的共同点：数据面其实是通的，但客户端面板要么刷屏、要么不给结论，人看着像坏了。

    - `_1485_ImageClient`：`FListAsked` 声明了却**从来没被置过 True**，定时器每 1.2 秒重问一次
      镜像清单，服务端每次都答，日志被"站上有 3 个镜像"刷满（实测连刷十几行），真正的连接结果
      被埋掉。改成：`DoAskList` 计数、`OnList` 成功时置位 `FListAsked`、最多补问 8 次、
      断开/重连清零；成功那行并成"已连上 1484：站上有 N 个镜像…"。修完日志只剩三行。
    - `_1403_FileClient`：`TunnelLinkP` 的异步回调在这台机器上不投递（和 1492 同一个现象），
      所以面板会永远停在"正在配对 …"，尽管库自己已经打出 `tunnel link success`。
      改成在 `RefreshState` 里用 `FClient.LinkOk` 把状态从 2 提到 1（回调仍保留），
      并补一行"配对完成：两条隧道已打通，文件通道可用"，只打一次。
    - `_1455_DirClient`：DP（服务目录）的整表推送确实到了，但面板只说"第 N 次问 DP 要目录…"，
      不说结果。加 `OnServiceInfoChange` 回调，落一行"目录已同步：3 条（1454 的 DP 推来的整表）"，
      attach 那行也改成"已连上 1454：DP 依赖就绪…"。这一条顺便证明了整条 DP 链路
      （请求 → 服务端延迟广播 → 客户端合并 → 回调）在 Delphi 下是好的。

12. **`pair_check.ps1` / `drive_one.ps1` 的坑与新增参数（都是工具侧，不是 demo 侧）**
    起点匹配"开始"会先命中灰掉的"开始推送"（`_1418_PushServer` 上就摆着一个），
    所以选按钮时必须先排除 disabled；`SendMessage(BM_CLICK)` 打到没接 `OnClick` 的按钮上
    什么也不发生，`_1416_StreamServer` 就是 dfm 里漏了 `OnClick`（开始/停止两个都漏），
    已补上并顺手补了开始/停止按钮的互斥 enable。

    本轮扩的参数（都是"要按第二、第三个按钮"逼出来的）：
    - `pair_check.ps1 -AfterServerText/-AfterServerReply`：两端连上后按**服务端窗口**里的按钮
      （1426 的"从访客口连进去"），等它的 TMemo 出字样；退出码 4 = 连上了但这一步没成。
    - `pair_check.ps1 -AfterClientText/-AfterClientReply/-AfterClientHoldSec`：两端连上后按
      **客户端窗口**里的按钮（1417 的"开始推送"），等客户端日志，然后空等 N 秒并在退出前给
      服务端窗口补一张 `_client_push.png`——数据到底有没有真的过去，看那张图里的计数器；
      退出码 5 = 这一步没成。
    - `drive_one.ps1 -ThenText/-ThenWaitText/-ThenWaitSec`：单窗口 demo 里按第二个按钮
      （1492 先"启动第二个主线程"、再"跑 2000 次往返"）；退出码 3 = 按钮没找到，4 = 第二步没出字样。
    - `pair_check.ps1` 的默认文案扩了：`-StartText` 加 `起服务`（`_1430_JobServer` 的按钮就叫这个，
      不然服务端根本没起、客户端报"对端没应答"看起来像 demo 坏了）；`-WaitText` 加 `已连上`
      （`_1475`/`_1498` 的完成行是"已连上 1474/1497：…"）。
    - `pair_check.ps1` 新增**同句连刷检查**：收尾时数 TMemo 里"连续完全相同的行"有多长，
      ≥2 就打印 `dup=N`，≥6 直接判失败（退出码 6）。`_1485` 的清单死循环就是被这一条抓出来的：
      功能在跑，但日志被同一句刷满，等于没有结论。`-Diag` 现在会在收尾时把两端 TMemo 全文打出来，
      比事后翻截图快。

13. **`_1416_StreamServer` 之前编不过，是被共享库挡住；括号已补，重编后实测真的在收数据**
    `<core-lib>\ObjectData\Z.ZDB2.pas` 在 2026-12-06 11:39:58 被本任务之外的东西改过，
    第 2939 行写成 `else if Header_Is_Blank then`，而这个函数声明是
    `function Header_Is_Blank(): Boolean;`（第 437 行），Delphi 要求调用时带括号，
    于是报 `E2003 Undeclared identifier: 'Header_Is_Blank'`，凡是用到 ZDB2 的工程都编不过。
    按"其他问题一并修掉"的要求，把这个括号补上了（只加 `()`，不动那段逻辑，文件是纯 ASCII、
    无 BOM，未改编码）。之后：
    - `_1416_StreamServer` 重编 0 error 0 warning；
    - 全树 96 个工程 `build_all.ps1` 重跑：**96/96 OK，0 error，0 warning**（这是 ZDB2 改动的
      影响面证据：没有任何工程因为这一行而失败）；
    - `_1416` + `_1417` 配对实测：客户端"连接成功 127.0.0.1:10030"→按"开始推送"→
      服务端面板 4 秒后读数为 **68 帧 / 4.18 KB / 17 帧/秒 / 0 丢帧，最新一帧 22.47 ℃、100.96 kPa、52.46 L/min**
      （截图 `Temp\pairs\_1416_StreamServer_client_push.png`，收尾时随 Temp 清掉）。
      之前那个 03:17 版本的 exe 只是"能起能关"，从没验证过数据面。

14. **`_1403_FileClient` 的面板里会混着库自己的 `Cross-Socket-Client … Send Stream cmd` 这类行**：
    这个 demo 是故意 `AddDoStatusHookP(FClient, …)` 把库的状态回调收进 40 行环形缓冲再落面板的，
    目的是让人看见"隧道在干什么"，不是异常，也不会盖掉"配对完成：两条隧道已打通"那一行。
    嫌吵就去掉那个 hook（库侧 `PrintParams` 一起安静），但那就看不到隧道内部过程了。

## 八、清理与重建

收尾时 `Temp\` 下的文件全部删除；空目录壳 SMB 删不掉，整个 `Temp` 壳搬到了
`_unused_empty_dirs\Temp_2026-12-05\`。之后为了证明"删掉 Temp 之后工具链还能自己恢复"，
又做了两次"清空后重建"验证，对应的空壳分别在 `Temp_2026-12-05_buildcheck\` 和
`Temp_2026-12-05_buildcheck2\`。**现在 `<demos>\ZNet_Demo\Temp` 这个目录本身不存在了**，
下次 `build.ps1` 会自己把它建出来（实测过三次：删掉 Temp 后单编 `_1400_HelloServer`、
重写 1400 那一轮、以及本轮收官后再次重建，dcu / build log / 冒烟产物都正常）。
最近一次（2026-12-06 重写 1400 + 全量冒烟之后）的空壳搬到了
`_unused_empty_dirs\Temp_2026-12-06\`，里面是 `_diag`、`audit`、`dcu` 这些空目录。
再往后这一轮（真连改造：`pair_check` 截图、`pair_sweep` 的 CSV、各工程的 dcu 和 build log）
又把 `Temp` 填满了一次，收官时 507 个文件全删，空壳搬到
`_unused_empty_dirs\Temp_2026-12-06_r2\Temp\`；`<demos>\ZNet_Demo\Temp` 现在不存在，
下次 `build.ps1` 会自己建。

本轮（XNAT 注入点 + 两个 NAT demo 的访客探测线程重做）又填了一次，收官时 276 个文件全删，
空壳搬到 `_unused_empty_dirs\Temp_2026-12-06_r5\`（11 个空目录：`dcu`、`audit`、`pairs`、
`single`、`_launch` 等）。`<demos>\ZNet_Demo\Temp` 当前不存在。

最后一轮（1492 双主线程 + 1416 重编 + 全树重编 + 全量冒烟）再填了一次：**506 个文件全删**，
101 个空目录壳整体搬到 `_unused_empty_dirs\Temp_2026-12-06_r6\`；这一轮之后
`<demos>\ZNet_Demo\Temp` 同样不存在，下次构建会自己重建。

收官这一轮（1403/1485/1455 三处修完、39 对普查、96 个二进制最后一次冒烟）填了 390 个文件，
全删；11 个空目录壳搬到 `_unused_empty_dirs\Temp_2026-12-06_r7\`，同时删掉 `_view_tmp\`
（5 张调试图 + 一个 `.cmd` wrap）和根下的 `_1475_check_view.jpg`。**`<demos>\ZNet_Demo` 根下现在
没有任何 `Temp`/`_view_tmp` 类残留**，只剩 96 个工程目录、`Binary`、`Common`、
`_unused_empty_dirs` 和这份 `README.md`。

从零重建：

```powershell
cd <demos>\ZNet_Demo
.\Common\tools\build_all.ps1                  # 96 个工程，8 路并行，约 4 分钟
.\Common\tools\run_all_smoke.ps1              # 冒烟，约 12 分钟
```

复核某个 demo：

```powershell
.\Common\tools\run_smoke.ps1 -Exe .\Binary\_1432_MetricServer.exe -HoldSec 5
```

## 九、2026-12-06 目录改名（`_1400_Common` → `Common`）后的重修

用户手工整理了仓库：`_1400_Common\` 改名成 `Common\`（只留 6 个共用单元：
`_1400_Kit.pas`、`_1440_C4Host.pas`、`_1440_Ops.pas`、`_1440_Page.pas`、
`_1488_DigestCore.pas`、`InspCore.pas`）；`Binary\` 下的运行目录、`_unused_empty_dirs\`、
旧的 `tools\`/`verify\` 全部删掉。改名后所有工程的 `.dproj` 都指向旧路径，必然编不过，所以整族重修了一遍：

**工程侧（96 个 `.dproj` 全部改，脚本改完后逐个 XML 解析校验，0 个坏文件）**

1. 每个工程在 Base 配置里加一条
   `<DCC_UnitSearchPath>..\Common;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>`
   ——这就是"在 dproj 里给出 Common 目录引用"的落点，IDE 打开即可编，不依赖库路径设置。
   `_1491_SyncClient` 多加一段 `..\_1490_SyncCore`（它用 1490 的 `PatchCore`）。
2. 87 个工程里原来写死的 `<DCCReference Include="..\_1400_Common\_1400_Kit.pas"/>`
   改成 `..\Common\_1400_Kit.pas`；另外 9 个工程本来就没有这条引用（共用单元走搜索路径），不用补。
3. 输出位置不变：exe 到 `..\Binary`，dcu 到 `..\Temp\dcu\<工程>`。

**工具侧（旧的被清理掉了，按同样职责重写，都在 `Common\tools\`）**

`build.ps1`（dcc32 + 固定搜索路径 + `-I <core-lib>\` 找 `Z.Define.inc`）、`build_all.ps1`（8 路并行）、
`run_smoke.ps1`（WMI 启动、等窗口、`PrintWindow` 截图、`WM_CLOSE`）、`run_all_smoke.ps1`、
`pair_check.ps1`（点服务端"起服务/开始监听"、点客户端"连接"、读客户端 TMemo 判完成字样）、
`pair_sweep.ps1`、`ui.ps1`（公共 Win32 封装）。

修编译时踩到的两个新坑，都是搜索路径缺目录，不是代码问题：
`Z.Net.Client.IPC` 在 `<core-lib>\server\ShareMemory-Queue`（C4 全族要它）；
`<core-lib>\ObjectData\Z.MH_ZDB.pas` 要 `Z.Define.inc`，而 include 只认真实目录，所以 dcc32 必须带 `-IX:\`。

**结果（原始记录在 `Common\verify\`）**

| 项 | 结果 |
| --- | --- |
| 构建 | 96/96 出了 exe，**但这个结论当时是假的**——`-U` 参数带引号导致全部 `F1026`，脚本只看"exe 在不在"，旧 exe 冒充成功。修正过程见第十节 |
| 冒烟 | 91 个 GUI 能起能关；**审计文件当时其实一个都没生成**，"0 命中"是空判定。修正见第十节 |
| 实连 | **44/44 对全部打通**（`pair_summary.csv`；其中 `_1416` 的失败是工具排除词写错、`_1486/1487` 是客户端漏设物理后端，都已修） |
| `_1492_DualMain` | 第二个主线程 TID 独立，2000 次往返 0.444 s、平均 1.63 ms |
| NAT 链 | 1426/1427「访客收到回包」；1428/1429「隧道已建立，映射生效」「回包 516 ms」 |

两个容易误判的点，记下来省得下次再查：

- **XNAT 那两对必须按顺序点**：先服务端「启动穿透端点」，再客户端「起服务并挂上隧道」，
  最后服务端「从访客口连进去 / 穿隧道发一条」。反过来先起客户端，客户端会先报一次
  "隧道建立失败"，而服务端稍后其实能连上——顺序不对时日志看着像坏了。
- **`Binary\` 里跑出来的 `<exe前缀>_share` / `_store` 是程序自己建的运行数据**，不是源码产物；
  这一轮测完把它们整体挪到了 `Temp\bin_runtime_dirs\`，现在 `Binary\` 下只有 96 个 exe
  和各自的 `_run.log`/`_screen.png`/`_audit.txt`。下次跑 demo 还会再建出来，属正常。

---

## 十、2026-12-06 二次复检：把上一轮的"通过"逐个复核

上一轮的结论有三处站不住脚，这一轮全部推翻重来。

**1. 构建：96/96 是假通过，已改成真编**

`build.ps1` 把带空格的 RTL 长路径塞进 `-U"..."`，dcc32 实际报
`Fatal: F1026 File not found: '..\Common;<core-lib>\;...\release.dpr'`；
而 `build_all.ps1` 只判"日志里没有 `Error:` 且 exe 存在"，旧 exe 一直在，于是 96 个全绿。

现在的做法与判据：

- RTL 用短路径 `<workspace>\EMBARC~1\Studio\37.0\lib\win32\release`（无空格）；
- `-U` / `-I` / `-NS` 一律不加引号，整串当一个参数传给 dcc32；
- 判定改成 **`Code=0` 且无 `Error:`、无 `Fatal:`、且日志里有 `N lines, X sec`** 三条同时成立。

重跑结果：**96/96 真编通过，0 error，0 warning**，原始日志 96 份在 `Common\verify\*.log`。

**2. 冒烟：审计文件原来根本没生成，现在是真的**

`_1400_Kit.pas` 的 `TUiAuditTimer` 只在环境变量 `UI_AUDIT_LOG` 指向一个已存在目录时才写
`<exe>_audit.txt`，而 WMI 的 `Win32_Process.Create` 传不了环境块。
现在改成写一个 `Temp\launch\<name>.cmd`（`set UI_AUDIT_LOG=...` + `start "" "<exe>"`），
再用 WMI 启动这个 cmd，审计文件落在 `Temp\audit\<name>\`。

结果：**91 个 GUI 全部起窗 → 截图 → `WM_CLOSE` 正常关 → `_run.log` 齐全 → 91 份审计文件齐全，命中 0**
（只数 `CLIP|` / `WIDE|` 两类裁切/压字告警）；5 个控制台工具按设计无窗口，
其中 `_1493_EchoProbe` 不带参数时以退出码 3 直接退，属用法提示，不是缺陷。

读日志也换了办法：VCL 的 TMemo 不暴露 UIA 子树，`GetWindowText` / `WM_GETTEXT` 都拿不到，
必须 `EnumChildWindows` 找到 `ClassName='TMemo'` 的子窗口，再
`AutomationElement::FromHandle(memo).Current.Name` 读全文。

**3. 实连：44/44，`_1416` 和 `_1486/1487` 都修好了**

- `_1416` 的失败根因在工具不在 demo：`Find-ZButton` 的 `-Exclude '停止|断开'` 用 `-like` 整体匹配，
  `'停止监听'` 匹配不上这个模式串，于是"起服务"点成了"停止监听"。改成按 `|` 拆词逐词排除后单测通过。
- `_1486_LeaseLockServer → _1487_LeaseLockClient` 一开始也是"TCP 连上、应用层一声不响"：
  客户端 `link state=False`，服务端从不出现"授予：…"。定位过程是三次交叉试验：
  1. 给服务端 `cmd_Lock` 加命中日志 → 一次都没被调到，说明命令没到服务端；
  2. 把 1487 客户端指向已知能用的 1484 服务端 → 仍然是 `link state=False`，
     把嫌疑从服务端挪到了客户端；
  3. 把 1487 和能用的 1485 客户端逐句对照，发现 1485 在 `FVM.Connect` 之前有一行
     `C40_PhysicsClientClass := TZNet_Client_CrossSocket;`（注释写着"默认后端在这台机器上握手永远完不成"），
     1487 没有这一行，落到了默认物理后端。
- 修复：1487 补上这一行（并在 uses 里加 `Z.Net.Client.CrossSocket`）。修完 `link state=True`，
  客户端"拿到 counter：令牌 1"，服务端"授予：…"，续约也正常。
- 顺手修掉的两个真缺陷：
  - `FAskPending` 置位后没有超时，第一次请求丢了就永远不再发；现在 2.5 s 没回音自动重发
    （`FAskAt` + `TimerTick` 里的超时分支），并会在日志里留一行英文状态。
  - `pair_check.ps1` 原来只会点"连接"，而租约锁要点了"抢锁"才会说话，所以这一对在自动表里
    永远判 False；新增 `-AfterConnectText`（表里给 1486 配 `AT='抢锁'`），现在能自动验到"拿到"。
- 最终 `pair_summary.csv`：**44 对 44 通**。

**4. 一个编码事故，记下来别再犯**

为排查 1487 用 `Set-Content -Encoding UTF8` 改 `.pas`，PS7 写出的是**无 BOM** UTF-8，
Delphi 按 ANSI 解析，中文全变乱码；改回 BOM 时又把解码文本里的 `U+FEFF` 写了一遍，变成双 BOM，
报 `E2005 'TPeerIO' is not a type identifier`。
**规则：改 `.pas` 必须是 UTF-8 BOM + CRLF，且解码后的文本要 `TrimStart([char]0xFEFF)`。**

**5. 收尾**

`Binary\` 下现在只有 96 个 exe 和各自的 `_run.log` / `_screen.png`；demo 自己建的运行目录
（如 `_1486_LeaseLockServer_store`）测完整体挪到 `Temp\bin_runtime_dirs\`，`Temp\` 里的
`dcu` / `audit` / `launch` / `pairs` 用完清空——下次跑 demo 还会再生成，属正常。

---

## 十一、2026-12-15 从“人怎么用”出发的一轮修正

这一轮只做三件事：把用户看得见的毛病逐个修掉，把每一处修改实跑验证，把修不动的写清楚。

**1. 修了什么（全部逐个编译 + 实跑）**

- 端口/参数输入框空白：全族 35 处 `TEdit` 补默认值（端口、条数、并发等），
  用户在 1403、1411 这类界面上不再面对一个空框猜该填什么。
- 静默回退默认端口：`StrToIntDef(...)` 全部换成 `TryStrToInt` + 就地提示 +
  `SetFocus/SelectAll`，填错会被告知，而不是“嘴上报错、背后照旧监听 10120”。
- 日志框横滚：38 个 `TMemo` 的 `ScrollBars` 从 `ssBoth` 改 `ssVertical` + `WordWrap`，
  一屏就能读完，不用左右拖。
- 启停按钮不翻转：7 个 demo（1418、1420、1424、1426、1427、1429、1430）的
  “停止/断开”在 DFM 里 `Enabled=False` 且代码从不打开——**用户根本停不了服务**。
  现在启动后按钮与输入框成对切换状态。
- 1418 的“开始推送”同样是永久灰：随监听开启/关闭，推送中“停止推送”才可点。
- 1423 依赖建立失败后 `FTunnel` 不清空，再点“连接并建立依赖”会撞上
  `if FTunnel <> nil then Exit` 变成死按钮；失败分支现在释放隧道并解锁输入。
- 1423 “刷新目录”按钮原先紧贴卡片右边缘、边框被裁，加了 8 px 右边距。
- 1404、1408、1410、1412、1414、1465 等此前修的几何/重叠问题保持有效。

**2. 一个没解决、必须记下来的引擎缺陷（不是 demo 的错）**

`TC40_PhysicsService` 在 **VCL 宿主里** `DisposeObject` 之后，窗口能关，
`FormDestroy` 也能跑完（用文件 trace 证明过），但**进程不退**：主线程停在
`Wait/Executive`，只剩 4 个线程（3 个空闲），12 秒后由测试脚本杀掉。
对照实验：

- 控制台程序里 `DisposeObject` 同一个对象，203 ms 返回并正常退出（含单元 finalization）；
- 同样的 dispose 放进 `FormDestroy`：1438、1440 稳定复现（各 3/3、4/4）；
- 只在 `StopService`、不 dispose：1438 连跑 4/4 干净退出（≈0.65 s）。

试过三种修法都**不够稳**，所以没写进代码：Z.Core 软同步队列泵 400 ms（3/4 过）、
1500 ms（3/6 过）；在 `FreeCoreThreadPool` 前泵（仍挂）；关窗时先显式
`FreeCoreThreadPool`（4/4 挂）。因此 demo 侧按“可靠关窗”优先处理：
C4 的 5 个服务端（1432/1434/1436/1438/1440）在 `FormDestroy` 只 `StopService` 不 dispose，
注释写明了原因和实测数据；**真正的修复应落在 `<core-lib>\server\Z.Net.C4.pas`
（`TC40_PhysicsService.Destroy` / 依赖服务池的停止顺序）**，属于库的问题，不属于 demo。
裸 `TPhysicsServer` 的 1418/1420/1430 没有这一层，`DisposeObject` 实测 9/9 干净，保留释放。

**3. 复检**

96 个 exe 全量跑一遍：启动→截图→查 `#32770` 异常框→关窗。GUI 全部 `Close=ok`，
异常框 0，布局自审仅 1465 报 1 条 `CLIP`（卡片底部超出 `TScrollBox` 视口 21 px，
滚动框内正常现象，非缺陷）。4 个控制台 demo（1493/1496 族）没有窗口，脚本判 `stuck` 属预期。

引擎缺陷的复现脚本和探针是临时物（`<temp>`），已按约定清空，结论留在本节。

---

**这套 demo 是给人看的**：中文界面、中文提示、点一遍就能看出是个什么东西；
代码里注释是英文，状态输出也是英文。
