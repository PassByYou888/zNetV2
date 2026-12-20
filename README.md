# ZNetV2

Z 系第二代网络与分布式应用内核库 —— 纯 Pascal，Delphi / Free Pascal（Lazarus）双编译器支持。

**ZNetV2 只有一个网络接口：CrossSocket-FPC。** ICS、ICS9、DIOCP、Indy、Synapse、旧版 CrossSocket 等网络通讯组件
全部废弃，由 CrossSocket-FPC 统一替代（Windows IOCP / Linux epoll / BSD·macOS kqueue）。也正因为如此，构建 V2
必须使用替换版 `Z.Define.inc`（见下），它删除了旧接口开关，统一到 `PhysicsIO_On_FPC_CrossSocket`。

## 仓库结构

| 目录 | 说明 |
| --- | --- |
| `source\` | 主库 `Z.*.pas` + `Z.Define.inc`（替换版）+ `include_path.txt` |
| `source\sec\` | 副库 `sec.*.pas`（由 `ZNetV2_Secondary_Model.OX2` 经 PRP 批量生成，可独立编译/内置） |
| `binary\` | 动态库（`dll\`）与说明 |
| `convoy\` | 旧 ZNet → ZNetV2 源码迁移工具 |
| `fp_compiler_test\` | FPC 编译器自检工程 |
| `demos\` | `delphi\`（S 盘）与 `lazarus\`（Q 盘）：`ZNet_Demo` 96 工程 + `CrossScoket_Demo` 16 工程 |
| `docs\` | 系统性文档 10 篇，入口 [`docs/README.md`](docs/README.md) |
| `LICENSE` | MIT License |

## 快速开始

```bat
set FPC=C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe
mkdir out
%FPC% -Mdelphi -FuZNetV2\source -FuZNetV2\source\sec -FiZNetV2\source -FUout -oHello.exe Hello.lpr
```

Lazarus 请用 `lazbuild --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec --opt=-FiZNetV2\source xxx.lpi`；
Delphi 37.0 直接把 `source`、`source\sec` 加入搜索路径即可。完整步骤见 [`docs/02-QuickStart.md`](docs/02-QuickStart.md)。

```pascal
uses Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO;   // 唯一物理网络门面：TPhysicsServer / TPhysicsClient
```

## 关于 `Z.Define.inc`

母体根目录的 `X:\Z.Define.inc` 仍带着旧一代多接口开关（ICS / ICS9 / DIOCP / Synapse / 旧 CrossSocket 等），
属于开发期遗留，不能用于 V2。V2 使用 CodeBuilder 工具目录里的替换版
`X:\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc`：它删除了上述旧接口开关，统一到
`PhysicsIO_On_FPC_CrossSocket`；同目录的 `Z.Net.PhysicsIO.pas` 把 `TPhysicsServer / TPhysicsClient`
固定别名到 `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket`。发布树中的 `source\Z.Define.inc`
就是这份替换版（经 CodeBuilder 的 Rule_13 投放）。

> 详细说明与自检命令见 [`docs/01-Overview.md`](docs/01-Overview.md) 与 [`docs/07-Tools-Migration.md`](docs/07-Tools-Migration.md)。

## 文档

- [01 概览](docs/01-Overview.md)
- [02 快速开始](docs/02-QuickStart.md)
- [03 网络内核](docs/03-Network.md)
- [04 C4 集群框架](docs/04-C4.md)
- [05 ZDB2 与 FS3](docs/05-ZDB2-FS3.md)
- [06 内核运行时](docs/06-Core-Runtime.md)
- [07 工具链与迁移](docs/07-Tools-Migration.md)
- [08 Demo 向导](docs/08-Demos.md)
- [09 常见坑与排查](docs/09-FAQ.md)

## 旧文档的归宿

旧 `ZNet` 仓库 `Doc\` 下的 27 篇中文 PDF、`Doc_EN\ZNet_Manual_EN.pdf` 以及两份 README 已全部消化、按 V2 现状重构并
并入 `docs\`；对应关系见 [`docs/README.md`](docs/README.md)。旧接口相关写法一律按“已废弃，由 CrossSocket-FPC 取代”处理。

## 许可

[MIT](LICENSE) © 2026 老张