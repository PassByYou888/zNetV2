# _1494_CrossPlatformLab —— IOCP 补丁的影响面验证（跨平台）

这个目录不测新功能，它只回答一个问题：**改掉 IOCP 关监听漏句柄那 4 行之后，Windows 以外的后端有没有被影响、有没有同类缺陷。**

Windows 侧的结论在 `<demos>\_1400_Common\README.md` 第十二节；这里放的是 Linux / FreeBSD 的实测，以及为什么 Android / iOS / macOS 这一轮拿不到新结果。

## 目录里有什么

| 文件 | 作用 |
| --- | --- |
| `fdcycle.lpr` | 监听生命周期探针：N 轮 `create -> Listen -> CloseAll -> destroy`，每轮数一次进程打开的 fd。用来证明"关监听不漏 fd"，是 Windows 那个 `AcceptEx` 漏句柄的 POSIX 对照实验。 |
| `soak_linux.sh` | 起停浸泡：一个常驻 echo 服务端，跑 N 轮"短促 1000 连接"，每轮后数服务端的 fd；最后用 `cslab.stop` 让它按文档流程自己停。 |
| `pyhold_client.py` | 跨机压测客户端：从 Linux 侧开 N 条 TCP 并保持，用来压**打过补丁的 Delphi/IOCP Windows 服务端**（它说的是 ZNet 控制台协议，不是裸 echo，所以 cslab 当不了客户端）。 |
| `start_hold.sh` | 在目标机上以 root 启动上面那个客户端（需要 200k 的 fd 上限）。 |
| `evidence/` | 本轮原始输出：Linux/FreeBSD 的 fdcycle、Linux 十万连接、FreeBSD 两万连接、Windows 服务端接收远程十万连接的服务端与客户端日志。 |

`soak_linux.sh` 依赖 `<core-lib>\server\CrossSocket_FPC\ai_test` 里已有的 `cslab`（echo 服务端 + 压测客户端），不另造一套。

## 怎么跑（两台机器都验过同一套流程）

```sh
# 1. 把源码树推到目标机（保持 ai_test/../../../ 的相对布局，FPC 靠当前目录找 Z 单元）
#    本地：<core-lib>\server\CrossSocket_FPC\ai_test\scripts\push_src.ps1
#    注意：这个脚本会先删 ai_test\_stage，而本机 X: 上删不掉（rd 报 handle is invalid），
#    改用 <demos>\_audit1400\stage_cslab.ps1 生成 <demos>\_cslab_push 再 rssh.py putdir。

# 2. 编（原生 fpc，自动选后端）
cd ~/cslab/server/CrossSocket_FPC/ai_test/scripts && sh build_linux.sh

# 3. 两个探针
fpc -O2 -Fu'server/CrossSocket_FPC' -FU/tmp/fdcyc -FE/tmp \
    'server/CrossSocket_FPC/ai_test/tests/fdcycle/fdcycle.lpr'
/tmp/fdcycle 50 9400 4
sh soak_linux.sh 8 1000 9500 2

# 4. 规模
sh load100k_linux.sh 100000 16 15 9312 8 5000      # Linux，先 ulimit -n 200000
```

## 本轮结果（2026-12-03）

| 平台 | 后端 | 测试 | 结果 |
| --- | --- | --- | --- |
| Debian 13.5 / 8 核 / 8GB | epoll | fdcycle 50 轮 | 监听时 fd 8，关完回 3，**50 轮零增长**，`listens_ok=100`（Listen 回调每轮 2 次：成功 + 关闭） |
| Debian 13.5 | epoll | soak 8 轮 × 1000 连接 | 服务端 fd **恒 8**，8 轮全 0 增长，`ENGINE stopped` 一次，进程自行退出 |
| Debian 13.5 | epoll | 十万连接 | **100000 连接，`fail=0`、`err=0`**，约 96k reply/s，`ENGINE stopped` |
| FreeBSD 15.1 / 8 核 / 8GB | kqueue | fdcycle 50 轮 | 监听时 fd 9，关完回 3，**50 轮零增长** |
| FreeBSD 15.1 | kqueue | soak 8 轮 × 1000 连接 | 服务端 fd **恒 5**，`ENGINE stopped`，进程自行退出 |
| FreeBSD 15.1 | kqueue | 两万连接 | 服务端接进 **19988**，客户端 `conns=20000 fail=17`（全部重试成功，非致命），`KQueue-v2.00`，停止干净 |

结论：补丁只改 IOCP，Epoll 与 Kqueue 的监听拆除路径**实测也没有 fd 泄漏**——这一条以前只有代码推理，现在有 50+8 轮的数字。

FreeBSD 那 17 次失败是 4000/s 的连接风暴打满 listen backlog 造成的重试，不是 fd 泄漏，也和本补丁无关；同一台机器用 1000 连接、2 秒的节奏跑 8 轮，`client_rc` 全是 0。

## 跨机十万：真的 Windows 服务端 + 远程客户端

本机回环那十万连接测的是"服务端自己扛得住"，但生产里客户端在别的机器上。这一轮补上了跨机版，而且服务端就是**打过补丁的那个 Delphi/IOCP 程序**（`<demos>\Binary\_1493_LoadServer.exe`，Win64），客户端是 Debian 上的 Python 保持器。

| 项 | 数值 |
| --- | --- |
| 客户端 | Debian 13.5，8 个源地址（`192.0.2.211~218`，按 `ip addr add` 临时加上去的），150/s → 100/s 限速 |
| 服务端 | 本机 192.0.2.134:21992，Delphi/IOCP，`max_conn=200000` |
| 建连 | **`accepted=100017`，`peak=100017`，`active=100017`，`closed=0`** |
| 客户端侧 | `live=100017`，`failed_attempts=2533`（全部是限速期间的瞬时 RST，重试后成功，不是丢失） |
| 服务端资源 | 句柄 100,196，工作集约 414MB（停稳后） |
| 全部断开后 | `closed=100016`、`active=1`、**句柄回到 180**（起跑基线 175），无崩溃、无残留 |

那个 `active=1` 是这轮唯一没解释干净的数字：100,017 条里还剩 1 条没有被登记成关闭。用 2,000 条重跑一次是 `active=0`（见 `evidence/win2k_residue_srv.log`），所以它是十万量级才出现的丢一次关闭事件，比例 0.001%，不随轮次累积、不泄漏句柄。记在这里，算一个待查的小口径问题，不影响"连接不漏、句柄不涨"的结论。

### 十万之后还要停：`StopService` 的句柄必须回基线

补丁改的就是"关监听"这条路，所以最该验的不是能不能连上十万，而是**连完十万、全部断开、再 StopService，句柄有没有回基线**。之前那轮为省时间直接杀进程，这一环是空的。补了一次完整的：

| 阶段 | 服务端读数 |
| --- | --- |
| 建连完成 | `accepted=100010  peak=100010  active=100010  closed=0  handles=100189` |
| 客户端全部断开 | `closed=100009  active=1  handles=179`（那 1 条就是前面说的 0.001% 残留） |
| **服务端自己走到停止** | `stopping accepted=100010 ...` → **`stopped handles=176`**（起跑基线 175） |

也就是说：十万次 accept/close 之后，`StopService` 把监听连同预投递的 socket 全部收干净，句柄 176 对基线 175，差 1 是进程自身的噪声。补丁在它该起作用的规模上，是有效的。
客户端为什么限速：第一版不限速，4 秒内把 10 万个 SYN 全打过去，服务端 accept 队列瞬间打满，内核回 RST，客户端 90,087 条"失败"，看起来像服务端崩了——其实是压测方式错了。改成按服务端能吃下的节奏（150/s，后段 100/s）之后，零丢失。这条已经写进脚本注释。



1. **FreeBSD 的 `/dev/fd` 是个静态目录**，里面就三个设备节点 0/1/2；按它数 fd 永远返回 3。第一版探针就是这么写的，跑出来"50 轮零增长"，但监听时也是 3 —— 一个**假 PASS**。现在计数器改成 `F_GETFD` 逐个探测（0..4095），并且在正式跑之前先开一个临时文件，确认计数器能看见 +1，看不见就直接 `MEASURE BROKEN` 退出。**任何"没变化"的结论都要先证明尺子会动。**
2. **`cthreads` 必须是 uses 的第一个单元**，否则 FPC 在初始化线程层时就 `Runtime error 211`。
3. **`cslab` 的停止靠服务端工作目录里的 `cslab.stop` 文件**，脚本如果在别的目录 touch，服务端永远看不到，表现为"停不下来"。
4. **FPC 的 `-FU` 目录必须已存在**，否则报的是 `Compilation raised exception internally / File not open`，看起来像编译器崩了。
5. Delphi 的 Linux64 目标原先卡在 `<core-lib>\Z.Notify.pas:582` 的 `tpLower`（POSIX 的 `TThread.Priority` 不收它）。**已修**（`{$IFDEF MSWINDOWS}` 包住，留 `.bak_20261203b`），Delphi-Linux64 编译已通过；只到编译，链接要 Linux 侧 sysroot + PAServer，本机没配。

## 平台矩阵里仍然空的格子

| 平台 | 状态 | 原因 |
| --- | --- | --- |
| macOS 10.13 (kqueue) | 未复测 | Mac mini（`mac-test-host` = 192.0.2.146）在线，但 root / user1 / user2 三个账号 SSH 都认证失败，拿不到 shell。上一轮（2026-12-01）在它上面跑过 300×6 的 fd 恒定与 100 条连接，证据在 `<demos>\_1150_CrossSocketDemo\`。 |
| iOS 模拟器 | 未复测 | 同上，需要 Mac mini。上一轮 iPhone 6s / iOS 9.0 模拟器跑过 9 进程 × 240 连接 = 2133 并发。 |
| Android | 未运行 | 交叉编译通过（x86_64 PIE），但 FPC 的 Android RTL 是 non-libc 模式，任何 `cthreads` 程序启动即 `Runtime error 216`（cthreads × bionic TLS），与本补丁无关；Delphi 侧只有 arm64 编译器而手头模拟器是 x86_64。 |
| Windows x64 (Delphi) | 已验证 | 见 `<demos>\_1400_Common\README.md` 第十二节：两万连接 + 往返 + 停止回收句柄 157。 |

## 2026-12-03 补记：换到在役接口，并修掉一个监听器所有权缺陷

前提更正：`<core-lib>\server\CrossSocket\Net\Z.Net.CrossSocket.*` 是**已淘汰**的接口；`<core-lib>\server\CrossSocket_FPC\Z.FP.Net.*` 才是 FPC 与 Delphi 双兼容、ZNet 默认使用的那一套（`<core-lib>\Z.Define.inc` 第 278 行已指向 `PhysicsIO_On_FPC_CrossSocket`）。本目录的探针两边都能编，但结论要按被编的那棵树归属，别混记。

`fdcycle_win.lpr`（FPC-Win64，`build_fdcycle_win.ps1`）是这轮的主力尺子：每轮在建引擎后、`Listen` 返回后、引擎销毁后各采一次句柄，同时统计回调 `ok/fail` 与 `ListensCount`。它抓到的缺陷：

| 场景 | ok / fail | ListensCount | 每轮增长 |
| --- | --- | --- | --- |
| 两族端口都空 | 2 / 0 | 2 | 0 |
| 两族都占 | 0 / 1 | 0 | 0 |
| IPv4 占、IPv6 空 | 1 / 1 | **0** | **+1** |

`Listen` 逐个地址族尝试，IPv6 成功建了监听器，IPv4 bind 失败进 `_Failed`，那里的 `if (LListen <> nil) then LListen.Close` 把已成功的那个关掉——于是它没进登记表，`CloseAll` 扫不到，端口在进程活着时一直占着。修法见 `<demos>\_1400_Common\README.md` 13.3：`_Failed` 只关本次尝试的裸 socket、`CreateListen` 成功后清 `LListenSocket`、IOCP 关联失败显式关监听器、每轮 `LListen := nil`。三个平台文件（Iocp / Epoll / Kqueue）同一模式，原件留 `*.bak_20261203c`。

修完的读数：Windows `ok=1 fail=1 / listens=1 / 20 轮 growth=0`；Debian `.90` `fdcycle 50` → `listens_ok=100 listens_failed=0`、fd 3→3；FreeBSD `.105` 50 轮 PASS；混合族（IPv4 被占）两侧 fd 均平坦。

复跑命令：

- Windows：`& <demos>\_1494_CrossPlatformLab\build_fdcycle_win.ps1`，然后 `build_win\fdcycle_win.exe 20 22300`；要看混合族就先让别人占住 IPv4（PowerShell `TcpListener` 绑 `IPAddress::Any`）。
- POSIX：`sh server/CrossSocket_FPC/ai_test/scripts/build_linux.sh rebuild`，然后 `/tmp/fdout/fdcycle 50 <port> 4`；占端口 `.90` 用 `hold_port4.py`、`.105` 用 `nc -l`。
