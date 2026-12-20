{$mode delphi}{$H+}
unit _1480_JobQueueServerForm;

{ 1480 - server side of the job-queue pair.

  前十八对搬的是"内容"或"状态"：文件、块、日志行、配置版本。这一对搬的是
  *一个对象的生命周期*：作业从排队、到运行、到成功/失败/取消。每一次状态变化
  都写进 FS3 的一块 job-xxxxxx，所以"杀进程再开"接的是最后一条状态，而不是
  一份干净的内存队列；正在跑的那一条在重启后会放回队列，而不是凭空消失。

  与 1481 的契约（单命令 JobQ，首字段 kind）：

    0 list      - 全表：id/状态/尝试/上限/工作量/进度/标题/结果/字节
    1 submit    - 标题、工作量毫秒、最多重试、前几次故意失败
    2 cancel    - 排队中或运行中的作业立即作废
    3 retry     - 失败/取消的作业重新排队（尝试数归零）
    4 clearDone - 把已完成的作业从队列和库里一起删掉
    5 ping      - 只回计数，给看板做便宜的心跳 }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2, Z.ZDB2.Thread.LiteData, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TJobState = (jsQueued, jsRunning, jsDone, jsFailed, jsCanceled);

  TJob = class
    Id: Integer;
    Rev: Integer;
    Title: string;
    WorkMs: Integer;
    Tries: Integer;
    MaxTries: Integer;
    FailFirst: Integer;
    State: TJobState;
    ElapsedMs: Int64;
    CreatedAt: string;
    StartedAt: string;
    DoneAt: string;
    Result: string;
    Bytes: Int64;
  end;

  TFormJobQueueServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FRunMain: TLabel;
    FRunBar: TLabel;
    FHeader: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FScroll: TScrollBox;
    FCard1: TPanel;
    FCard1Accent: TShape;
    FCard1Title: TLabel;
    FCard1Body: TPanel;
    FCard1Ctl1: TLabel;
    FCard1Ctl3: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FListViewBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FStatCap5: TLabel;
    FStatVal5: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FHost: TC4ServerHost;
    FSvc: TC40_FS3_Service;
    FTimer: TTimer;
    FListView: TRowList;
    FLock: TCriticalSection;
    FJobs: TObjectList<TJob>;
    FRun: TJob;
    FRunTick: Cardinal;
    FNextId: Integer;
    FSubmitN: Integer;
    FStoreBytes: Int64;
    FLastBoard: Cardinal;
    FShownSig: string;
    FGetNames: TStringList;
    FGetBuf: TMS64;
    FGetOK: Boolean;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure EnsureStoreScript;
    procedure FormClose_(Sender: TObject; var Action: TCloseAction);
    procedure cmd_JobQ(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoList(OutData: TDFE);
    procedure DoSubmit(InData, OutData: TDFE);
    procedure DoCancel(InData, OutData: TDFE);
    procedure DoRetry(InData, OutData: TDFE);
    procedure DoClearDone(OutData: TDFE);
    procedure DoPing(OutData: TDFE);
    procedure RunTick;
    procedure FinishRun;
    function FindJob(id_: Integer): TJob;
    function NextQueued: TJob;
    function JobTag(j: TJob): string;
    function JobHead(id_: Integer): string;
    function StateName(s: TJobState): string;
    function StateColor(s: TJobState): TColor;
    function ProgressOf(j: TJob): Integer;
    function BodyOf(j: TJob): string;
    procedure WriteJob(j: TJob);
    function ReadBlock(const nm: string; out raw: string; out time_: string): Boolean;
    function ParseJob(const nm, raw: string): TJob;
    procedure LoadFromStore;
    procedure DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
      var Aborted: Boolean);
    procedure DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
      Fragment: TMS64; Data_Pos: Int64);
    procedure DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
    procedure DoRemoved(Sender: TZDB2_FS3_Lite; Successed: Boolean; Sequence_ID__: Int64);
    procedure RefreshBoard(force_: Boolean);
  end;

var
  FormJobQueueServer: TFormJobQueueServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10400;
  CRoot = '_1480_JobQueueServer_store';
  CTickMs = 200;

function TBytesOf(const s: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(s);
end;

function TimeStr: string;
begin
  Result := FormatDateTime('hh:nn:ss', Now);
end;

function TFormJobQueueServer.JobTag(j: TJob): string;
begin
  { 每写一次就是一个新块名：job-000001_0001、_0002……同名覆盖会让 FS3 的
    "先删旧条目再建新条目"把 body 一起回收，重启后池里还有这条元数据，
    但抓取一律失败。追加式命名与 1476 / 1478 一样，是这套库已验证的用法。 }
  Result := Format('job-%.6d_%.4d', [j.Id, j.Rev]);
end;

function TFormJobQueueServer.JobHead(id_: Integer): string;
begin
  Result := Format('job-%.6d', [id_]);
end;

function TFormJobQueueServer.StateName(s: TJobState): string;
begin
  case s of
    jsQueued: Result := '排队中';
    jsRunning: Result := '运行中';
    jsDone: Result := '已完成';
    jsFailed: Result := '失败';
    jsCanceled: Result := '已取消';
  else
    Result := '?';
  end;
end;

function TFormJobQueueServer.StateColor(s: TJobState): TColor;
begin
  case s of
    jsQueued: Result := clInkSoft;
    jsRunning: Result := clAccent;
    jsDone: Result := clOk;
    jsFailed: Result := clBad;
    jsCanceled: Result := clIdle;
  else
    Result := clInk;
  end;
end;

function TFormJobQueueServer.ProgressOf(j: TJob): Integer;
begin
  Result := 0;
  if j.WorkMs <= 0 then
      Exit;
  if j.State = jsDone then
      Result := 100
  else if j.State = jsRunning then
      Result := Min(100, Integer(j.ElapsedMs * 100 div j.WorkMs))
  else if j.State = jsFailed then
      Result := 100;
end;

{ ---- life --------------------------------------------------------------- }

procedure TFormJobQueueServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  FJobs := TObjectList<TJob>.Create(True);
  FLock := TCriticalSection.Create;
  FGetNames := TStringList.Create;
  FNextId := 1;
  FSubmitN := 0;
  FShownSig := '';
  OnClose := FormClose_;
  FLog := TLogPump.Create(FLogMemo);
  FListView := TRowList.CreateOn(FListViewBox, '队列是空的：等 1481 提交第一件', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := CTickMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
  FreeAndNil(FGetBuf);
  FLock.Free;
  FJobs.Free;
  FGetNames.Free;
end;


procedure TFormJobQueueServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FHost.Running then
      Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  EnsureStoreScript;

  if not FHost.Start(host, Word(port), 'FS3', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      Exit;
    end;

  FSvc := TC40_FS3_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但找不到 FS3 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS3 实例');
      Exit;
    end;

  if FSvc.DTNoAuthService = nil then
      FLog.Post('警告：DTNoAuthService 是空的，命令通道没开放')
  else
    begin
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('JobQ').OnExecute := cmd_JobQ;
      FLog.Post('命令通道已开放：JobQ（kind 0 列表 / 1 提交 / 2 取消 / 3 重试 / 4 清完成 / 5 心跳）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d', [host, port]));
  FBadge.Caption := Format('运行中 %s:%d', [host, port]);
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS3 已实例化', [host, port]));
  FLog.Post('库根 ' + C40_RootPath);

  LoadFromStore;
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.FormClose_(Sender: TObject; var Action: TCloseAction);
begin
  { 每一件作业在状态变更时就写块并 Flush 了，关窗没什么要补的；把宿主停掉是礼貌。 }
  if FHost.Running then
    begin
      FHost.Stop;
      FSvc := nil;
    end;
end;

procedure TFormJobQueueServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
      Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止；队列与状态都在库里');
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.HostLog(const S: string);
begin
  FLog.Post(S);
end;

{ FS3 的 Body 池默认脚本按 2 片 × 1 GB 预分配（Fast_Alloc_Space），这台机器 C 盘
  只剩几百 MB，第一次写正文就会扩容失败——而 Sync_Post_Data 内部的 except 是空的，
  失败无声无息，只剩一堆"池里有元数据、正文读不回来"的块。启动前先放一份 32 MB 的
  Body 脚本，库小到演示够用，也不会把盘吃满。 }
procedure TFormJobQueueServer.EnsureStoreScript;
var
  sl: TStringList;

  function Section(const nm: string): string;
  begin
    Result :=
      '[' + nm + ']' + #13#10 +
      'RemoveDatabaseOnDestroy=False' + #13#10 +
      'Cache_Mode=NoCache' + #13#10 +
      'Cache_Memory=67108864' + #13#10 +
      'database=' + nm + '.ZDB2' + #13#10 +
      'OnlyRead=False' + #13#10 +
      'Delta=33554432' + #13#10 +
      'Fast_Alloc_Space=True' + #13#10 +
      'BlockSize=16384' + #13#10 +
      'First_Inited_Physics_Space=33554432' + #13#10 +
      'Limit_Max_Physics_Space=0' + #13#10 +
      'Rolling_Space_Step=100' + #13#10 +
      'Auto_Append_Space=True' + #13#10 +
      'Security=None' + #13#10 +
      'Password=DTC40@ZSERVER' + #13#10 +
      'Level=1' + #13#10 +
      'Tail=True' + #13#10 +
      'CBC=True' + #13#10 +
      'Copy_Mode=Auto' + #13#10 +
      'Static_Copy_Tech_Physics_Limit=33554432' + #13#10 +
      'Dynamic_Copy_Tech_Max_Queue=500' + #13#10 +
      'Backup_Directory' + #13#10 +
      'External_Header_Technology=True' + #13#10 +
      'Fragment_Space_Enabled=True' + #13#10 +
      'Fragment_Space_Span=1048576' + #13#10 +
      'Fragment_Space_Read_Buffer_Cache=True' + #13#10 +
      'Fragment_Space_Wait_hardware=True' + #13#10 +
      'Fragment_Space_Restore_Mode=Last' + #13#10 +
      'Fragment_Space_Max_Flush_History_Num=10' + #13#10 +
      'Password_Error_Or_Fault_Shutdown_Remove_Database=True' + #13#10;
  end;

  { Note: an earlier revision also mirrored a UNC root to <share-root>\hpc888 because the
    Z file system used to land there. The demo store now always lives next to
    the exe, so the mirror step is gone - a demo must never touch a fixed
    absolute path. }

  procedure Put(const Root: string);
  var
    d, f: string;
  begin
    d := IncludeTrailingPathDelimiter(Root) + 'FS3';
    f := IncludeTrailingPathDelimiter(d) + 'FileSystem_Body.conf';
    if FileExists(f) then
        Exit;
    if not ForceDirectories(d) then
        Exit;
    sl.SaveToFile(f);
    FLog.Post('库脚本：' + f + ' 按 32 MB 建（默认 2×1 GB，这台机器装不下）');
  end;

begin
  sl := TStringList.Create;
  try
    sl.Text := Section('FileSystem_Body(1)') + #13#10 +
      Section('FileSystem_Body(2)');
    Put(C40_RootPath);
  finally
    sl.Free;
  end;
end;

{ ---- store -------------------------------------------------------------- }

{ 一块作业是纯 UTF-8 文本，一行一个字段。状态是数字（TJobState 的序号），
  这样读回来不用做字符串映射；结果文本可能含 '='，所以只按前两个字符判断。 }
function TFormJobQueueServer.BodyOf(j: TJob): string;
begin
  Result :=
    'title=' + j.Title + #13#10 +
    'work=' + IntToStr(j.WorkMs) + #13#10 +
    'tries=' + IntToStr(j.Tries) + #13#10 +
    'max=' + IntToStr(j.MaxTries) + #13#10 +
    'fail=' + IntToStr(j.FailFirst) + #13#10 +
    'state=' + IntToStr(Ord(j.State)) + #13#10 +
    'result=' + j.Result + #13#10 +
    'created=' + j.CreatedAt + #13#10 +
    'started=' + j.StartedAt + #13#10 +
    'done=' + j.DoneAt + #13#10;
end;

procedure TFormJobQueueServer.WriteJob(j: TJob);
var
  body: string;
  b8: TBytes;
  ms: TMS64;
  nm: string;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  body := BodyOf(j);
  j.Bytes := Length(TEncoding.UTF8.GetBytes(body));
  Inc(j.Rev);
  nm := JobTag(j);
  ms := TMS64.Create;
  try
    b8 := TBytesOf(body);
    if Length(b8) > 0 then
        ms.Write(b8[0], Length(b8));
    try
      FSvc.FS3_Lite.Sync_Post_Data(ms, False, nm, Now, 0);
      { 同步写只是进了 ZDB2 的写回缓存，进程一被杀就丢；这一对承诺"重启接着跑"，
        所以每次状态变更都必须 Flush。同 1476 / 1478。 }
      FSvc.FS3_Lite.Flush;
      FStoreBytes := FSvc.FS3_Lite.Database_Size;
    except
      on E: Exception do
          FLog.Post('写块失败 ' + nm + '：' + E.ClassName + ' ' + E.Message);
    end;
  finally
    DisposeObject(ms);
  end;
end;

procedure TFormJobQueueServer.DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
  var Aborted: Boolean);
var
  fi: TZDB2_FS3_FileInfo;
  nm: string;
begin
  if p = nil then
      Exit;
  fi := p^.Data.Second;
  if fi = nil then
      Exit;
  nm := string(p^.Data.Primary);
  { 'job-' 是四个字符。第十八轮吃过"前缀长度写多一位、永远不匹配"的亏，这里
    干脆用常量判断，改前缀时只改一处。 }
  if Copy(nm, 1, 4) = 'job-' then
      FGetNames.Add(nm);
end;

procedure TFormJobQueueServer.DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
  Fragment: TMS64; Data_Pos: Int64);
begin
  if not Successed then
    begin
      FGetOK := False;
      Exit;
    end;
  if (Fragment = nil) or (FGetBuf = nil) or (Fragment.Size <= 0) then
      Exit;
  if Data_Pos < 0 then
      Data_Pos := 0;
  if Data_Pos + Fragment.Size > FGetBuf.Size then
      FGetBuf.Size := Data_Pos + Fragment.Size;
  FGetBuf.Position := Data_Pos;
  Fragment.Position := 0;
  FGetBuf.CopyFrom(Fragment, Fragment.Size);
end;

procedure TFormJobQueueServer.DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
begin
  if not Successed then
      FGetOK := False;
end;

function TFormJobQueueServer.ReadBlock(const nm: string; out raw: string; out time_: string): Boolean;
var
  fi: TZDB2_FS3_FileInfo;
  b8: TBytes;
begin
  Result := False;
  raw := '';
  time_ := '';
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
  if fi = nil then
    begin
      FLog.Post('读块失败 ' + nm + '：池里没有这一条');
      Exit;
    end;
  if FGetBuf = nil then
      FGetBuf := TMS64.Create
  else
      FGetBuf.Clear;
  FGetOK := True;
  try
    FSvc.FS3_Lite.Sync_Get_Data_M(fi.Sequence_ID, 0, 0, DoGotFragment, DoGotDone);
  except
    on E: Exception do
      begin
        FLog.Post('读块失败 ' + nm + '：' + E.Message);
        Exit;
      end;
  end;
  if not FGetOK then
    begin
      FLog.Post(Format('读块失败 %s：抓取过程报错（池里 %d 字节，序号 %d）',
        [nm, fi.FileSize, fi.Sequence_ID]));
      Exit;
    end;
  if FGetBuf.Size <= 0 then
    begin
      FLog.Post(Format('读块失败 %s：拿到 0 字节（池里 %d 字节，序号 %d）',
        [nm, fi.FileSize, fi.Sequence_ID]));
      Exit;
    end;
  SetLength(b8, FGetBuf.Size);
  FGetBuf.Position := 0;
  FGetBuf.Read(b8[0], FGetBuf.Size);
  raw := TEncoding.UTF8.GetString(b8);
  time_ := FormatDateTime('hh:nn:ss', fi.Time_);
  Result := True;
end;

{ 手写按 #10 分行，理由同 1476：这段 RTL 的 TStringList.Text 会把裸 CR 当换行。 }
function TFormJobQueueServer.ParseJob(const nm, raw: string): TJob;
var
  i, start, id: Integer;
  ln: string;
  j: TJob;

  procedure Take(const s: string);
  begin
    if Copy(s, 1, 6) = 'title=' then
        j.Title := Copy(s, 7, MaxInt)
    else if Copy(s, 1, 5) = 'work=' then
        j.WorkMs := StrToIntDef(Copy(s, 6, MaxInt), 0)
    else if Copy(s, 1, 6) = 'tries=' then
        j.Tries := StrToIntDef(Copy(s, 7, MaxInt), 0)
    else if Copy(s, 1, 4) = 'max=' then
        j.MaxTries := StrToIntDef(Copy(s, 5, MaxInt), 1)
    else if Copy(s, 1, 5) = 'fail=' then
        j.FailFirst := StrToIntDef(Copy(s, 6, MaxInt), 0)
    else if Copy(s, 1, 6) = 'state=' then
        j.State := TJobState(StrToIntDef(Copy(s, 7, MaxInt), 0))
    else if Copy(s, 1, 7) = 'result=' then
        j.Result := Copy(s, 8, MaxInt)
    else if Copy(s, 1, 8) = 'created=' then
        j.CreatedAt := Copy(s, 9, MaxInt)
    else if Copy(s, 1, 8) = 'started=' then
        j.StartedAt := Copy(s, 9, MaxInt)
    else if Copy(s, 1, 5) = 'done=' then
        j.DoneAt := Copy(s, 6, MaxInt);
  end;

begin
  Result := nil;
  id := StrToIntDef(Copy(nm, 5, 6), 0);
  if id <= 0 then
      Exit;
  j := TJob.Create;
  j.Id := id;
  j.Rev := StrToIntDef(Copy(nm, 12, 4), 0);
  j.Title := '';
  j.WorkMs := 1000;
  j.Tries := 0;
  j.MaxTries := 2;
  j.FailFirst := 0;
  j.State := jsQueued;
  j.Result := '';
  j.Bytes := Length(TEncoding.UTF8.GetBytes(raw));

  start := 1;
  i := 1;
  while i <= Length(raw) + 1 do
    begin
      if (i > Length(raw)) or (raw[i] = #10) then
        begin
          ln := Copy(raw, start, i - start);
          start := i + 1;
          if (ln <> '') and (ln[Length(ln)] = #13) then
              SetLength(ln, Length(ln) - 1);
          if ln <> '' then
              Take(ln);
        end;
      Inc(i);
    end;
  Result := j;
end;

procedure TFormJobQueueServer.LoadFromStore;
var
  i, id, rev, maxId: Integer;
  nm, raw, time_: string;
  j: TJob;
  best: TDictionary<Integer, string>;
  fi: TZDB2_FS3_FileInfo;
  lt: TZDB2_FS3_Link_Table;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  FGetNames.Clear;
  FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
  try
    FSvc.FS3_Lite.FileInfo_Pool.For_M(DoIterPair);
  finally
    FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
  end;
  if FGetNames.Count = 0 then
    begin
      FLog.Post('库里还没有作业，队列从 #0001 开始');
      Exit;
    end;

  { 一件作业会留下好几块（每变一次状态追加一块），恢复时只看每件作业最后那一块：
    job-000007_0001 … job-000007_0005，取修订号最大的。 }
  best := TDictionary<Integer, string>.Create;
  try
    maxId := 0;
    for i := 0 to FGetNames.Count - 1 do
      begin
        nm := FGetNames[i];
        id := StrToIntDef(Copy(nm, 5, 6), 0);
        rev := StrToIntDef(Copy(nm, 12, 4), 0);
        if id <= 0 then
            Continue;
        if best.ContainsKey(id) then
          begin
            if StrToIntDef(Copy(best[id], 12, 4), 0) >= rev then
                Continue;
            best.AddOrSetValue(id, nm);
          end
        else
            best.Add(id, nm);
        if id > maxId then
            maxId := id;
      end;

    for id := 1 to maxId do
      begin
        if not best.TryGetValue(id, nm) then
            Continue;
        if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
          begin
            fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
            if fi = nil then
                FLog.Post('诊断 ' + nm + '：FileInfo 池里没有')
            else
              begin
                lt := FSvc.FS3_Lite.LinkTable.Lite_Sequence_Pool[fi.Relate_Link_Table] as TZDB2_FS3_Link_Table;
                if lt = nil then
                    FLog.Post(Format('诊断 %s：连接表 %d 不在池里', [nm, fi.Relate_Link_Table]))
                else
                    FLog.Post(Format('诊断 %s：连接表在，body %d 块，引用 %d，大小 %d',
                      [nm, lt.Relate_Body.Num, lt.Reference_Count, fi.FileSize]));
              end;
          end;
        if not ReadBlock(nm, raw, time_) then
          begin
            FLog.Post('恢复失败：' + nm + ' 读不回内容');
            Continue;
          end;
        j := ParseJob(nm, raw);
        if j = nil then
          begin
            FLog.Post(Format('恢复失败：%s 解析不出编号（%d 字节）', [nm, Length(raw)]));
            Continue;
          end;
        { 崩溃恢复：运行中的那一件没有"跑完"的事实，放回队列重跑，而不是标成失败。
          真实调度器也是这么做的——幂等性由作业自己保证。 }
        if j.State = jsRunning then
          begin
            j.State := jsQueued;
            j.ElapsedMs := 0;
            j.Result := '重启时还在跑，已放回队列';
            WriteJob(j);
            FLog.Post(Format('恢复 #%.6d：上次正在跑，放回队列（%s）', [j.Id, j.Title]));
          end
        else
            FLog.Post(Format('恢复 #%.6d：%s · %s（第 %d 版）',
              [j.Id, StateName(j.State), j.Title, j.Rev]));
        FJobs.Add(j);
      end;
  finally
    best.Free;
  end;

  FNextId := maxId + 1;
  FStoreBytes := FSvc.FS3_Lite.Database_Size;
  FLog.Post(Format('从库里恢复 %d 件作业，下一件编号 #%.6d', [FJobs.Count, FNextId]));
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.DoRemoved(Sender: TZDB2_FS3_Lite; Successed: Boolean;
  Sequence_ID__: Int64);
begin
  if Successed then
      begin
        { 删除也是要落盘的：不 Flush 的话，块在这次的池里没了，可磁盘上还是旧的，
          下次启动照样"复活"。 }
        if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
            FSvc.FS3_Lite.Flush;
        FLog.Post(Format('删掉一块：序号 %d', [Sequence_ID__]));
      end
  else
      FLog.Post(Format('删除块失败：序号 %d', [Sequence_ID__]));
end;

{ ---- clock -------------------------------------------------------------- }

function TFormJobQueueServer.NextQueued: TJob;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FJobs.Count - 1 do
    if FJobs[i].State = jsQueued then
      begin
        Result := FJobs[i];
        Exit;
      end;
end;

procedure TFormJobQueueServer.RunTick;
begin
  if FRun = nil then
    begin
      FRun := NextQueued;
      if FRun <> nil then
        begin
          FRun.State := jsRunning;
          FRun.StartedAt := TimeStr;
          FRun.ElapsedMs := 0;
          { 上一次的结果留在 Result 里会让人以为"运行中却在报错"；开跑就把结果
            改成本次尝试的说明，终态再覆盖它。 }
          FRun.Result := Format('第 %d 次尝试中', [FRun.Tries + 1]);
          FRunTick := GetTickCount;
          WriteJob(FRun);
          FLog.Post(Format('开始 #%.6d：%s（预计 %.1f 秒，第 %d 次尝试）',
            [FRun.Id, FRun.Title, FRun.WorkMs / 1000, FRun.Tries + 1]));
        end;
    end;

  if FRun <> nil then
    begin
      FRun.ElapsedMs := Int64(GetTickCount - FRunTick);
      if FRun.ElapsedMs >= FRun.WorkMs then
          FinishRun;
    end;
end;

procedure TFormJobQueueServer.FinishRun;
var
  j: TJob;
begin
  j := FRun;
  if j = nil then
      Exit;
  Inc(j.Tries);
  j.ElapsedMs := j.WorkMs;

  { fail 字段是"前几次故意失败"，用来把重试链路演示出来；真实的作业失败是跑出来的，
    这里只是给它一个可复现的剧本。 }
  if j.Tries <= j.FailFirst then
    begin
      if j.Tries < j.MaxTries then
        begin
          j.State := jsQueued;
          j.Result := Format('第 %d 次失败：连接超时（自动重排）', [j.Tries]);
          j.ElapsedMs := 0;
          FLog.Post(Format('#%.6d 第 %d 次失败，已重新排队（上限 %d 次）',
            [j.Id, j.Tries, j.MaxTries]));
        end
      else
        begin
          j.State := jsFailed;
          j.DoneAt := TimeStr;
          j.Result := Format('第 %d 次失败，已达上限 %d 次', [j.Tries, j.MaxTries]);
          FLog.Post(Format('#%.6d 失败：%s', [j.Id, j.Result]));
        end;
    end
  else
    begin
      j.State := jsDone;
      j.DoneAt := TimeStr;
      j.Result := Format('完成，用时 %.1f 秒', [j.WorkMs / 1000]);
      FLog.Post(Format('#%.6d 完成：%s（共尝试 %d 次）', [j.Id, j.Title, j.Tries]));
    end;

  WriteJob(j);
  FRun := nil;
end;

procedure TFormJobQueueServer.TimerTick(Sender: TObject);
begin
  FLog.Drain;
  if not FHost.Running then
      Exit;
  FHost.Pump;
  RunTick;
  if GetTickCount - FLastBoard >= 400 then
      RefreshBoard(False);
end;

procedure TFormJobQueueServer.RefreshBoard(force_: Boolean);
var
  rows: TArray<TRowItem>;
  i, n, q, r, d, f, c: Integer;
  j: TJob;
  sig: string;
  p: Integer;
  bar: string;
begin
  FLastBoard := GetTickCount;

  q := 0;
  r := 0;
  d := 0;
  f := 0;
  c := 0;
  sig := '';
  for i := 0 to FJobs.Count - 1 do
    begin
      case FJobs[i].State of
        jsQueued: Inc(q);
        jsRunning: Inc(r);
        jsDone: Inc(d);
        jsFailed: Inc(f);
        jsCanceled: Inc(c);
      end;
      sig := sig + IntToStr(Ord(FJobs[i].State)) + ':' + IntToStr(ProgressOf(FJobs[i]) div 5) + ',';
    end;
  sig := IntToStr(FJobs.Count) + '/' + sig;
  if (not force_) and (sig = FShownSig) then
      Exit;
  FShownSig := sig;

  SetLength(rows, FJobs.Count);
  n := 0;
  for i := FJobs.Count - 1 downto 0 do
    begin
      j := FJobs[i];
      rows[n].Text := Format('#%.6d  %s  %d/%d 次  %d%%  %s',
        [j.Id, StateName(j.State), j.Tries, j.MaxTries, ProgressOf(j), j.Title]);
      rows[n].Color := StateColor(j.State);
      if j.State = jsRunning then
          rows[n].Bold := True;
      Inc(n);
    end;
  if FListView <> nil then
      FListView.SetRows(rows);

  if FRun <> nil then
    begin
      p := ProgressOf(FRun);
      bar := StringOfChar('|', p div 5) + StringOfChar('.', 20 - p div 5);
      FRunMain.Caption := Format('#%.6d  %s', [FRun.Id, FRun.Title]);
      FRunBar.Caption := Format('[%s] %d%%   %.1f / %.1f 秒', [bar, p,
        FRun.ElapsedMs / 1000, FRun.WorkMs / 1000]);
      FRunBar.Font.Color := clAccent;
    end
  else
    begin
      FRunMain.Caption := '空转：队列里没有待跑的作业';
      FRunBar.Caption := Format('%d 件在排，%d 件已完成', [q, d]);
      FRunBar.Font.Color := clInkFaint;
    end;

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(q);
      FStatVals[1].Caption := IntToStr(r);
      FStatVals[2].Caption := IntToStr(d);
      FStatVals[3].Caption := IntToStr(f);
      FStatVals[4].Caption := FmtBytes(FStoreBytes);
    end;
  FBadge.Caption := Format('排 %d · 跑 %d · 成 %d · 败 %d', [q, r, d, f]);
end;

{ ---- commands ----------------------------------------------------------- }

function TFormJobQueueServer.FindJob(id_: Integer): TJob;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FJobs.Count - 1 do
    if FJobs[i].Id = id_ then
      begin
        Result := FJobs[i];
        Exit;
      end;
end;

procedure TFormJobQueueServer.cmd_JobQ(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoList(OutData);
    1: DoSubmit(InData, OutData);
    2: DoCancel(InData, OutData);
    3: DoRetry(InData, OutData);
    4: DoClearDone(OutData);
    5: DoPing(OutData);
  end;
end;

procedure TFormJobQueueServer.DoList(OutData: TDFE);
var
  i: Integer;
  j: TJob;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FJobs.Count);
    for i := 0 to FJobs.Count - 1 do
      begin
        j := FJobs[i];
        OutData.WriteInteger(j.Id);
        OutData.WriteInteger(Ord(j.State));
        OutData.WriteInteger(j.Tries);
        OutData.WriteInteger(j.MaxTries);
        OutData.WriteInteger(j.WorkMs);
        OutData.WriteInteger(ProgressOf(j));
        OutData.WriteString(j.Title);
        OutData.WriteString(j.Result);
        OutData.WriteInt64(j.Bytes);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormJobQueueServer.DoSubmit(InData, OutData: TDFE);
var
  title_: string;
  work_, max_, fail_, id: Integer;
  j: TJob;
begin
  if InData = nil then
      Exit;
  title_ := string(InData.R.ReadString);
  work_ := InData.R.ReadInteger;
  max_ := InData.R.ReadInteger;
  fail_ := InData.R.ReadInteger;

  if work_ < 200 then
      work_ := 200;
  if work_ > 60000 then
      work_ := 60000;
  if max_ < 1 then
      max_ := 1;
  if max_ > 5 then
      max_ := 5;
  if fail_ < 0 then
      fail_ := 0;
  if fail_ > max_ then
      fail_ := max_;
  if Trim(title_) = '' then
      title_ := '未命名作业';

  FLock.Enter;
  try
    id := FNextId;
    Inc(FNextId);
    j := TJob.Create;
    j.Id := id;
    j.Rev := 0;
    j.Title := title_;
    j.WorkMs := work_;
    j.Tries := 0;
    j.MaxTries := max_;
    j.FailFirst := fail_;
    j.State := jsQueued;
    j.ElapsedMs := 0;
    j.CreatedAt := TimeStr;
    j.Result := '已入队';
    FJobs.Add(j);
    Inc(FSubmitN);
    WriteJob(j);
    FLog.Post(Format('收到作业 #%.6d：%s（%.1f 秒，最多 %d 次）',
      [j.Id, j.Title, j.WorkMs / 1000, j.MaxTries]));
    OutData.WriteInteger(id);
  finally
    FLock.Leave;
  end;
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.DoCancel(InData, OutData: TDFE);
var
  id, ok: Integer;
  j: TJob;
begin
  if InData = nil then
      Exit;
  id := InData.R.ReadInteger;
  ok := 0;
  FLock.Enter;
  try
    j := FindJob(id);
    if j = nil then
        FLog.Post(Format('取消失败：#%.6d 不存在', [id]))
    else if (j.State <> jsQueued) and (j.State <> jsRunning) then
        FLog.Post(Format('取消失败：#%.6d 已经是%s', [id, StateName(j.State)]))
    else
      begin
        j.State := jsCanceled;
        j.DoneAt := TimeStr;
        j.Result := '被操作员取消';
        if FRun = j then
            FRun := nil;
        WriteJob(j);
        FLog.Post(Format('取消 #%.6d：%s', [j.Id, j.Title]));
        ok := 1;
      end;
  finally
    FLock.Leave;
  end;
  OutData.WriteInteger(ok);
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.DoRetry(InData, OutData: TDFE);
var
  id, ok: Integer;
  j: TJob;
begin
  if InData = nil then
      Exit;
  id := InData.R.ReadInteger;
  ok := 0;
  FLock.Enter;
  try
    j := FindJob(id);
    if j = nil then
        FLog.Post(Format('重试失败：#%.6d 不存在', [id]))
    else if (j.State <> jsFailed) and (j.State <> jsCanceled) then
        FLog.Post(Format('重试失败：#%.6d 是%s，只有失败/取消的作业才需要重试',
          [id, StateName(j.State)]))
    else
      begin
        j.State := jsQueued;
        j.Tries := 0;
        j.ElapsedMs := 0;
        j.DoneAt := '';
        { 手动重试意味着"再来一次"：把剧本里的故意失败消耗掉一次，否则一个
          fail=1/max=1 的作业会永远失败，演示时看不到"重试之后成功"这条路。 }
        if j.FailFirst > 0 then
            Dec(j.FailFirst);
        j.Result := '手动重试，重新排队';
        WriteJob(j);
        FLog.Post(Format('重排 #%.6d：%s', [j.Id, j.Title]));
        ok := 1;
      end;
  finally
    FLock.Leave;
  end;
  OutData.WriteInteger(ok);
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.DoClearDone(OutData: TDFE);
var
  i, removed, id: Integer;
  ids: TZDB2_Lite_Sequence_ID_Array;
  fi: TZDB2_FS3_FileInfo;
  doneIds: TStringList;
  nm: string;
begin
  removed := 0;
  doneIds := TStringList.Create;
  SetLength(ids, 0);
  FLock.Enter;
  try
    for i := 0 to FJobs.Count - 1 do
      if FJobs[i].State = jsDone then
          doneIds.Add(IntToStr(FJobs[i].Id));

    { 一件已完成作业会留下 4–6 块（每变一次状态一块），一块不留地删干净，
      否则下次启动它们会从"最后一版"里复活。 }
    if (doneIds.Count > 0) and (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
      begin
        FGetNames.Clear;
        FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
        try
          FSvc.FS3_Lite.FileInfo_Pool.For_M(DoIterPair);
        finally
          FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
        end;
        for i := 0 to FGetNames.Count - 1 do
          begin
            nm := FGetNames[i];
            id := StrToIntDef(Copy(nm, 5, 6), 0);
            if doneIds.IndexOf(IntToStr(id)) < 0 then
                Continue;
            fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
            if fi <> nil then
              begin
                SetLength(ids, Length(ids) + 1);
                ids[Length(ids) - 1] := fi.Sequence_ID;
              end;
          end;
        if Length(ids) > 0 then
            FSvc.FS3_Lite.Remove_M(ids, DoRemoved);
      end;

    for i := FJobs.Count - 1 downto 0 do
      if FJobs[i].State = jsDone then
        begin
          FJobs.Delete(i);
          Inc(removed);
        end;
  finally
    doneIds.Free;
    FLock.Leave;
  end;
  FLog.Post(Format('清掉 %d 件已完成的作业（%d 块一起删）', [removed, Length(ids)]));
  OutData.WriteInteger(removed);
  RefreshBoard(True);
end;

procedure TFormJobQueueServer.DoPing(OutData: TDFE);
var
  i, q, r, d, f, c: Integer;
begin
  q := 0;
  r := 0;
  d := 0;
  f := 0;
  c := 0;
  FLock.Enter;
  try
    for i := 0 to FJobs.Count - 1 do
      begin
        case FJobs[i].State of
          jsQueued: Inc(q);
          jsRunning: Inc(r);
          jsDone: Inc(d);
          jsFailed: Inc(f);
          jsCanceled: Inc(c);
        end;
      end;
    OutData.WriteInteger(q);
    OutData.WriteInteger(r);
    OutData.WriteInteger(d);
    OutData.WriteInteger(f);
    OutData.WriteInteger(c);
    OutData.WriteInteger(FJobs.Count);
    if FRun <> nil then
      begin
        OutData.WriteInteger(FRun.Id);
        OutData.WriteInteger(ProgressOf(FRun));
        OutData.WriteString(FRun.Title);
      end
    else
      begin
        OutData.WriteInteger(0);
        OutData.WriteInteger(0);
        OutData.WriteString('');
      end;
  finally
    FLock.Leave;
  end;
end;

end.
