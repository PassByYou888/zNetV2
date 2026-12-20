# ZNetV2

Second-generation Z-series networking and distributed application kernel — pure Pascal, supports both
Delphi and Free Pascal (Lazarus).

**ZNetV2 has exactly one network interface: CrossSocket-FPC.** ICS, ICS9, DIOCP, Indy, Synapse and the old
CrossSocket driver are all deprecated; CrossSocket-FPC replaces every one of them (IOCP on Windows, epoll on Linux,
kqueue on BSD/macOS). For that reason V2 must be built with the replacement `Z.Define.inc`, which removes the old
interface switches and keeps only `PhysicsIO_On_FPC_CrossSocket`.

## Repository layout

| Path | Description |
| --- | --- |
| `source\` | Core library `Z.*.pas` + `Z.Define.inc` (replacement edition) + `include_path.txt` |
| `source\sec\` | Secondary library `sec.*.pas` (generated from `ZNetV2_Secondary_Model.OX2` via PRP; compilable standalone or embeddable) |
| `binary\` | Runtime libraries (`dll\`) and notes |
| `convoy\` | Legacy ZNet → ZNetV2 source migration tools |
| `fp_compiler_test\` | FPC compiler self-test projects |
| `demos\` | `delphi\` (from drive S) and `lazarus\` (from drive Q): `ZNet_Demo` (96 projects) + `CrossScoket_Demo` (16 projects) |
| `docs\` | 10 systematic documents (Chinese), entry: [`docs/README.md`](docs/README.md) |
| `LICENSE` | MIT License |

## Quick start

```bat
set FPC=C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe
mkdir out
%FPC% -Mdelphi -FuZNetV2\source -FuZNetV2\source\sec -FiZNetV2\source -FUout -oHello.exe Hello.lpr
```

For Lazarus use `lazbuild --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec --opt=-FiZNetV2\source xxx.lpi`;
for Delphi 37.0 just add `source` and `source\sec` to the search path. See
[`docs/02-QuickStart.md`](docs/02-QuickStart.md) for details.

```pascal
uses Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO;   // the only physical network facade: TPhysicsServer / TPhysicsClient
```

## About `Z.Define.inc`

The mother-tree `X:\Z.Define.inc` still carries the old multi-interface switches (ICS / ICS9 / DIOCP / Synapse /
old CrossSocket …) and must not be used for V2. V2 uses the replacement edition shipped in the CodeBuilder tool
directory `X:\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc`: the legacy interface switches are
removed and the network interface is unified on `PhysicsIO_On_FPC_CrossSocket`. The accompanying `Z.Net.PhysicsIO.pas` aliases
`TPhysicsServer / TPhysicsClient` to `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket`.
`source\Z.Define.inc` in this repository is that replacement edition (placed by CodeBuilder Rule_13).

## Documentation (Chinese)

- [01 Overview](docs/01-Overview.md)
- [02 Quick Start](docs/02-QuickStart.md)
- [03 Network Kernel](docs/03-Network.md)
- [04 C4 Cluster Framework](docs/04-C4.md)
- [05 ZDB2 & FS3](docs/05-ZDB2-FS3.md)
- [06 Core Runtime](docs/06-Core-Runtime.md)
- [07 Toolchain & Migration](docs/07-Tools-Migration.md)
- [08 Demo Guide](docs/08-Demos.md)
- [09 FAQ](docs/09-FAQ.md)

## Legacy documentation

All 27 Chinese PDFs, the English manual and both READMEs from the old `ZNet` repository have been rewritten for V2
and merged into `docs\`; the mapping is listed in [`docs/README.md`](docs/README.md). Legacy interface usage is
treated as deprecated and replaced by CrossSocket-FPC.

## License

[MIT](LICENSE) © 2026 老张