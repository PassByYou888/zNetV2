{$mode delphi}{$H+}
unit _1482_QuotaServerForm;

{ 1482 - server side of the rate-limit pair.

  Forty pairs of demos have stored things, moved things and scheduled things.
  What none of them did is *refuse* a request on purpose: decide, per caller,
  how many operations per second are allowed and what happens past that line.

  So this is a small API gateway's throttle: every tenant gets a token bucket
  (capacity + refill per second) and a daily quota.  Below the line a request
  is served; above it, it is refused with a reason - and the refusal is a
  first-class counted event, because "how many did we turn away" is the number
  an operator actually reads.

  Two things make it more than a counter:

    - the bucket is *time-based*, so the observed pattern is a burst that
      passes, then a trickle as tokens come back;
    - usage is written to FS3 every minute, so restarting the process does
      not hand everybody a fresh daily quota.

  Contract with 1483 (one command 'Quota', first field is the kind):

    0 policy   - capacity, refill/s, daily quota; answers what was stored
    1 acquire  - tenant name + one request; answers allowed(0/1), tokens
                 left, used today, and the reason when refused
    2 stats    - tenants (name, tokens, used, allowed, denied, quota) and
                 the last N seconds of allowed/denied counts
    3 reset    - tenant name ('' = everybody): clear today's usage
    4 ping     - tenant count, block count, per-second curve depth }

interface

uses
  SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3,
  Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2,
  Z.ZDB2.Thread.LiteData,
  LCLType, SyncObjs, Math, Generics.Collections, Generics.Defaults,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1400_Kit, _1440_Page, _1440_C4Host;

type
  TSecPoint = record
    Time_: string;
    Allow: Integer;
    Deny: Integer;
  end;

  TBucket = class
    Name: string;
    Tokens: Double;
    Used: Int64;
    Allowed: Int64;
    Denied: Int64;
    LastFill: Cardinal;
    LastSeen: string;
  end;

  TLabelArray = array of TLabel;

  TFormQuotaServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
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
    FPolViewBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FTenViewBox: TPaintBox;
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TLabelArray;
    FHost: TC4ServerHost;
    FSvc: TC40_FS3_Service;
    FTimer: TTimer;
    FPolView: TRowList;
    FTenView: TRowList;
    FLock: TCriticalSection;
    FBuckets: TObjectDictionary<string, TBucket>;
    FCurve: TList<TSecPoint>;
    FCap: Double;
    FRate: Double;
    FQuotaDay: Int64;
    FAllowSec: Integer;
    FDenySec: Integer;
    FLastSec: Cardinal;
    FBlockSeq: Integer;
    FSecSinceRoll: Integer;
    FNeedFlush: Boolean;
    FFlushAt: Cardinal;
    FStoreBytes: Int64;
    FLastBoard: Cardinal;
    FShownSig: string;
    FGetNames: TStringList;
    FGetBuf: TMS64;
    FGetOK: Boolean;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure cmd_Quota(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoPolicy(InData, OutData: TDFE);
    procedure DoAcquire(InData, OutData: TDFE);
    procedure DoStats(InData, OutData: TDFE);
    procedure DoReset(InData, OutData: TDFE);
    procedure DoPing(OutData: TDFE);
    function BucketOf(const nm: string): TBucket;
    procedure Refill(b: TBucket);
    procedure SecondTick;
    procedure RollBlock;
    procedure LoadFromStore;
    procedure RememberCurve(const tm: string; allow, deny: Integer);
    procedure DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
      var Aborted: Boolean);
    procedure DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
      Fragment: TMS64; Data_Pos: Int64);
    procedure DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
    function ReadBlock(const nm: string; out seq_: Integer): Boolean;
    procedure EnsureStoreScript;
    procedure RefreshBoard(force_: Boolean);
    procedure FormClose_(Sender: TObject; var Action: TCloseAction);
    function BlockName(seq_: Integer): string;
  end;

var
  FormQuotaServer: TFormQuotaServer;

implementation

{ FPC has no anonymous functions: the comparer is a plain unit level function.
  Heaviest users first, so the board reads as who is closest to the wall. }
function CompareBucketByUsed(constref L, R: TBucket): Integer;
begin
  Result := 0;
  if L.Used > R.Used then
      Result := -1
  else if L.Used < R.Used then
      Result := 1;
end;

{$R *.lfm}

const
  CDefaultPort = 10410;
  CRoot = '_1482_QuotaServer_store';
  CCurveMax = 300;
  CRollEvery = 60;
  CTenantMax = 200;

var
  GScriptWritten: Boolean = False;

function TBytesOf(const s: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(s);
end;

function TFormQuotaServer.BlockName(seq_: Integer): string;
begin
  Result := Format('quota-%.6d', [seq_]);
end;

{ ---- life --------------------------------------------------------------- }

procedure TFormQuotaServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  FLock := TCriticalSection.Create;
  FBuckets := TObjectDictionary<string, TBucket>.Create([doOwnsValues]);
  FCurve := TList<TSecPoint>.Create;
  FGetNames := TStringList.Create;
  FCap := 10;
  FRate := 2;
  FQuotaDay := 200;
  FShownSig := '';
  OnClose := FormClose_;
  FLog := TLogPump.Create(FLogMemo);
  FPolView := TRowList.CreateOn(FPolViewBox, '还没有策略：等服务端启动后按默认值工作', 26);
  FTenView := TRowList.CreateOn(FTenViewBox, '还没有租户发过请求', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);
end;

procedure TFormQuotaServer.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
  FreeAndNil(FGetBuf);
  FLock.Free;
  FBuckets.Free;
  FCurve.Free;
  FGetNames.Free;
end;


{ The FS3 body pool defaults to 2 x 1 GB and reserves it on the first write.
  This machine has a few hundred megabytes free, so that first write fails and
  the post tool swallows the exception: metadata present, body unreachable.
  A 32 MB pool is plenty here. Both spellings of the share are written because
  the library resolves into the local mirror even when the exe was started
  from the UNC path. }
procedure TFormQuotaServer.EnsureStoreScript;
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

  { The store always sits next to the exe, so a UNC-to-local-mirror step is not
    needed here (and a demo must never touch a fixed absolute path). }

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
  if GScriptWritten then
      Exit;
  GScriptWritten := True;
  sl := TStringList.Create;
  try
    sl.Text := Section('FileSystem_Body(1)') + #13#10 +
      Section('FileSystem_Body(2)');
    Put(C40_RootPath);
  finally
    sl.Free;
  end;
end;

procedure TFormQuotaServer.BtnStartClick(Sender: TObject);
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
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('Quota').OnExecute := cmd_Quota;
      FLog.Post('命令通道已开放：Quota（kind 0 策略 / 1 请求一次 / 2 统计 / 3 清零 / 4 心跳）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d', [host, port]));
  FBadge.Caption := Format('运行中 %s:%d', [host, port]);
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS3 已实例化', [host, port]));
  FLog.Post('库根 ' + C40_RootPath);
  FLog.Post(Format('默认策略：桶容量 %.0f、每秒补 %.1f、每日配额 %d 次',
    [FCap, FRate, FQuotaDay]));

  FLastSec := GetTickCount;
  LoadFromStore;
  RefreshBoard(True);
end;

procedure TFormQuotaServer.FormClose_(Sender: TObject; var Action: TCloseAction);
begin
  if FHost.Running then
    begin
      FHost.Stop;
      FSvc := nil;
    end;
end;

procedure TFormQuotaServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
      Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止；用量已经按分钟落盘');
  RefreshBoard(True);
end;

procedure TFormQuotaServer.HostLog(const S: string);
begin
  FLog.Post(S);
end;

{ ---- buckets ------------------------------------------------------------ }

function TFormQuotaServer.BucketOf(const nm: string): TBucket;
var
  key: string;
begin
  key := Trim(nm);
  if key = '' then
      key := 'anonymous';
  if FBuckets.TryGetValue(key, Result) then
      Exit;
  if FBuckets.Count >= CTenantMax then
    begin
      Result := nil;
      Exit;
    end;
  Result := TBucket.Create;
  Result.Name := key;
  Result.Tokens := FCap;
  Result.LastFill := GetTickCount;
  Result.LastSeen := FormatDateTime('hh:nn:ss', Now);
  FBuckets.Add(key, Result);
end;

{ Tokens refill by elapsed * rate, capped at capacity.  Time-based, not
  per-request: that is what makes a burst of fifty requests all land at once
  and the fifty-first get refused rather than all fifty being evenly thinned. }
procedure TFormQuotaServer.Refill(b: TBucket);
var
  nowTick: Cardinal;
  dt: Double;
begin
  nowTick := GetTickCount;
  if nowTick < b.LastFill then
      b.LastFill := nowTick;
  dt := (nowTick - b.LastFill) / 1000;
  if dt <= 0 then
      Exit;
  b.Tokens := b.Tokens + dt * FRate;
  if b.Tokens > FCap then
      b.Tokens := FCap;
  b.LastFill := nowTick;
end;

{ ---- clock -------------------------------------------------------------- }

procedure TFormQuotaServer.TimerTick(Sender: TObject);
begin
  FLog.Drain;
  if not FHost.Running then
      Exit;
  FHost.Pump;
  if GetTickCount - FLastSec >= 1000 then
    begin
      FLastSec := GetTickCount;
      SecondTick;
    end;
  if GetTickCount - FLastBoard >= 500 then
      RefreshBoard(False);
  if FNeedFlush and (GetTickCount >= FFlushAt) then
    begin
      FNeedFlush := False;
      if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
        begin
          FSvc.FS3_Lite.Flush;
          FStoreBytes := FSvc.FS3_Lite.Database_Size;
        end;
    end;
end;

{ One point per second on the curve, then roll a block every minute.  The block
  carries both the curve tail and every tenant's counters, so a restart
  resumes the same day's usage instead of handing out a fresh quota. }
procedure TFormQuotaServer.SecondTick;
var
  pt: TSecPoint;
begin
  FLock.Enter;
  try
    pt.Time_ := FormatDateTime('hh:nn:ss', Now);
    pt.Allow := FAllowSec;
    pt.Deny := FDenySec;
    FCurve.Add(pt);
    while FCurve.Count > CCurveMax do
        FCurve.Delete(0);
    FAllowSec := 0;
    FDenySec := 0;
    if FCurve.Count > 0 then
        Inc(FSecSinceRoll);
    if FSecSinceRoll >= CRollEvery then
      begin
        FSecSinceRoll := 0;
        RollBlock;
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormQuotaServer.RollBlock;
var
  body: TStringBuilder;
  b8: TBytes;
  ms: TMS64;
  nm: string;
  i, from_: Integer;
  pt: TSecPoint;
  b: TBucket;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  Inc(FBlockSeq);
  nm := BlockName(FBlockSeq);

  body := TStringBuilder.Create;
  try
    body.Append('seq=' + IntToStr(FBlockSeq)).Append(#13#10);
    body.Append(Format('cfg=%.3f,%.3f,%d', [FCap, FRate, FQuotaDay])).Append(#13#10);
    from_ := FCurve.Count - CRollEvery;
    if from_ < 0 then
        from_ := 0;
    for i := from_ to FCurve.Count - 1 do
      begin
        pt := FCurve[i];
        body.Append(Format('s=%s,%d,%d', [pt.Time_, pt.Allow, pt.Deny])).Append(#13#10);
      end;
    for b in FBuckets.Values do
        body.Append(Format('b=%s,%.3f,%d,%d,%d',
          [b.Name, b.Tokens, b.Used, b.Allowed, b.Denied])).Append(#13#10);

    b8 := TBytesOf(body.ToString);
    ms := TMS64.Create;
    try
      if Length(b8) > 0 then
          ms.Write(b8[0], Length(b8));
      try
        FSvc.FS3_Lite.Sync_Post_Data(ms, False, nm, Now, 0);
        FSvc.FS3_Lite.Flush;
        FStoreBytes := FSvc.FS3_Lite.Database_Size;
        { The post is still settling inside the file system when the call
          returns, so the flush above commits everything *except* the block
          just written - and that block is the only one carrying the new
          counters.  Ask for one more flush a moment later, otherwise a
          restart drops the newest block and the day's usage rewinds. }
        FNeedFlush := True;
        FFlushAt := GetTickCount + 800;
        FLog.Post(Format('落盘 %s：%d 个租户 / %d 秒曲线',
          [nm, FBuckets.Count, CRollEvery]));
      except
        on E: Exception do
          begin
            Dec(FBlockSeq);
            FLog.Post('落盘失败 ' + nm + '：' + E.ClassName + ' ' + E.Message);
          end;
      end;
    finally
      DisposeObject(ms);
    end;
  finally
    body.Free;
  end;
end;

{ ---- store -------------------------------------------------------------- }

procedure TFormQuotaServer.DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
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
  { 'quota-' is six characters; asking for seven matches nothing. }
  if Copy(nm, 1, 6) = 'quota-' then
      FGetNames.Add(nm);
end;

procedure TFormQuotaServer.DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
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

procedure TFormQuotaServer.DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
begin
  if not Successed then
      FGetOK := False;
end;

procedure TFormQuotaServer.RememberCurve(const tm: string; allow, deny: Integer);
var
  pt: TSecPoint;
begin
  pt.Time_ := tm;
  pt.Allow := allow;
  pt.Deny := deny;
  FCurve.Add(pt);
  while FCurve.Count > CCurveMax do
      FCurve.Delete(0);
end;

{ A block is plain UTF-8 text, one record per line:

    seq=1
    cfg=<cap>,<rate>,<quota>
    s=hh:nn:ss,allow,deny
    b=<name>,<tokens>,<used>,<allowed>,<denied>

  Parsing is by line prefix rather than by splitting the whole text, because
  this RTL's TStringList treats a bare CR as a line break. }
function TFormQuotaServer.ReadBlock(const nm: string; out seq_: Integer): Boolean;
var
  fi: TZDB2_FS3_FileInfo;
  raw, ln, tag: string;
  b8: TBytes;
  i, start: Integer;
  parts: TArray<string>;
  b: TBucket;
  c1, c2, c3: Double;
  n1, n2, n3: Int64;
begin
  Result := False;
  seq_ := 0;
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
  if fi = nil then
      Exit;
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
      Exit;
  if FGetBuf.Size <= 0 then
      Exit;
  SetLength(b8, FGetBuf.Size);
  FGetBuf.Position := 0;
  FGetBuf.Read(b8[0], FGetBuf.Size);
  raw := TEncoding.UTF8.GetString(b8);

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
          if Copy(ln, 1, 4) = 'seq=' then
              seq_ := StrToIntDef(Copy(ln, 5, MaxInt), 0)
          else if Copy(ln, 1, 4) = 'cfg=' then
            begin
              parts := Copy(ln, 5, MaxInt).Split([',']);
              if Length(parts) = 3 then
                begin
                  FCap := StrToFloatDef(parts[0], FCap);
                  FRate := StrToFloatDef(parts[1], FRate);
                  FQuotaDay := StrToInt64Def(parts[2], FQuotaDay);
                end;
            end
          else if Copy(ln, 1, 2) = 's=' then
            begin
              parts := Copy(ln, 3, MaxInt).Split([',']);
              if Length(parts) = 3 then
                  RememberCurve(parts[0], StrToIntDef(parts[1], 0), StrToIntDef(parts[2], 0));
            end
          else if Copy(ln, 1, 2) = 'b=' then
            begin
              parts := Copy(ln, 3, MaxInt).Split([',']);
              if Length(parts) = 5 then
                begin
                  if FBuckets.ContainsKey(parts[0]) then
                      b := FBuckets[parts[0]]
                  else
                    begin
                      b := TBucket.Create;
                      b.Name := parts[0];
                      b.LastFill := GetTickCount;
                      FBuckets.Add(b.Name, b);
                    end;
                  c1 := StrToFloatDef(parts[1], 0);
                  n1 := StrToInt64Def(parts[2], 0);
                  n2 := StrToInt64Def(parts[3], 0);
                  n3 := StrToInt64Def(parts[4], 0);
                  b.Tokens := c1;
                  b.Used := n1;
                  b.Allowed := n2;
                  b.Denied := n3;
                  b.LastSeen := FormatDateTime('hh:nn:ss', fi.Time_);
                end;
            end;
        end;
      Inc(i);
    end;
  Result := True;
end;

procedure TFormQuotaServer.LoadFromStore;
var
  i, seq: Integer;
  total: Integer;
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
  FGetNames.Sort;
  if FGetNames.Count = 0 then
    begin
      FLog.Post('库里还没有配额块，今天从零开始记');
      Exit;
    end;

  FLock.Enter;
  try
    FCurve.Clear;
    for i := 0 to FGetNames.Count - 1 do
      begin
        { The name is the ground truth for the sequence: if the newest block
          cannot be read back the counters still have to continue past it,
          otherwise the next write reuses its name and overwrites history. }
        if TryStrToInt(Copy(FGetNames[i], 7, 6), seq) and (seq > FBlockSeq) then
            FBlockSeq := seq;
        if not ReadBlock(FGetNames[i], seq) then
            Continue;
        if seq > FBlockSeq then
            FBlockSeq := seq;
      end;
    total := FBuckets.Count;
  finally
    FLock.Leave;
  end;

  FStoreBytes := FSvc.FS3_Lite.Database_Size;
  FLog.Post(Format('从库里恢复 %d 个块：%d 个租户、%d 秒曲线，下一块从 %s 开始',
    [FGetNames.Count, total, FCurve.Count, BlockName(FBlockSeq + 1)]));
  RefreshBoard(True);
end;

{ ---- board -------------------------------------------------------------- }

procedure TFormQuotaServer.RefreshBoard(force_: Boolean);
var
  rows: TArray<TRowItem>;
  trows: TArray<TRowItem>;
  list: TList<TBucket>;
  i, n: Integer;
  b: TBucket;
  sig: string;
  allow, deny: Integer;
begin
  FLastBoard := GetTickCount;
  list := TList<TBucket>.Create;
  FLock.Enter;
  try
    n := FBuckets.Count;
    for b in FBuckets.Values do
        list.Add(b);
    allow := FAllowSec;
    deny := FDenySec;
  finally
    FLock.Leave;
  end;
  sig := Format('%d/%d/%d/%d', [n, FBlockSeq, allow, deny]);
  list.Sort(TComparer<TBucket>.Construct(CompareBucketByUsed));

  SetLength(rows, 3);
  rows[0].Text := Format('桶容量 %.0f 个令牌 · 每秒补 %.1f 个 · 一次请求扣 1 个', [FCap, FRate]);
  rows[0].Color := clInk;
  rows[1].Text := Format('每日配额 %d 次（0 = 不限）；到顶之后令牌再多也一律拒绝', [FQuotaDay]);
  rows[1].Color := clInkSoft;
  rows[2].Text := Format('速率是「每秒补几个」，不是「每秒放几个」：桶满时允许一次突发 %d 个', [Trunc(FCap)]);
  rows[2].Color := clInkFaint;

  SetLength(trows, list.Count);
  for i := 0 to list.Count - 1 do
    begin
      b := list[i];
      trows[i].Text := Format('%-14s 余 %5.1f 令牌  今日 %d/%d  放行 %d  拒绝 %d  最后 %s',
        [b.Name, b.Tokens, b.Used, FQuotaDay, b.Allowed, b.Denied, b.LastSeen]);
      if (FQuotaDay > 0) and (b.Used >= FQuotaDay) then
          trows[i].Color := clBad
      else if b.Denied > 0 then
          trows[i].Color := clWarn
      else
          trows[i].Color := clInk;
      if i = 0 then
          trows[i].Bold := True;
    end;
  list.Free;

  if (not force_) and (sig = FShownSig) then
      Exit;
  FShownSig := sig;

  if FPolView <> nil then
      FPolView.SetRows(rows);
  if FTenView <> nil then
      FTenView.SetRows(trows);
  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(n);
      FStatVals[1].Caption := IntToStr(allow);
      FStatVals[2].Caption := IntToStr(deny);
      FStatVals[3].Caption := IntToStr(FBlockSeq);
      FStatVals[4].Caption := FmtBytes(FStoreBytes);
    end;
  FBadge.Caption := Format('%d 租户 · %d 块 · 本秒 %d/%d',
        [n, FBlockSeq, allow, deny]);
end;

{ ---- commands ----------------------------------------------------------- }

procedure TFormQuotaServer.cmd_Quota(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoPolicy(InData, OutData);
    1: DoAcquire(InData, OutData);
    2: DoStats(InData, OutData);
    3: DoReset(InData, OutData);
    4: DoPing(OutData);
  end;
end;

procedure TFormQuotaServer.DoPolicy(InData, OutData: TDFE);
var
  cap_, rate_: Double;
  quota_: Int64;
  b: TBucket;
begin
  cap_ := InData.R.ReadDouble;
  rate_ := InData.R.ReadDouble;
  quota_ := InData.R.ReadInt64;
  if cap_ < 1 then
      cap_ := 1;
  if cap_ > 10000 then
      cap_ := 10000;
  if rate_ < 0.1 then
      rate_ := 0.1;
  if rate_ > 1000 then
      rate_ := 1000;
  if quota_ < 0 then
      quota_ := 0;

  FLock.Enter;
  try
    FCap := cap_;
    FRate := rate_;
    FQuotaDay := quota_;
    { A smaller bucket must not leave anybody holding more tokens than it can
      hold; clamp on the way in rather than waiting for the next refill. }
    for b in FBuckets.Values do
      begin
        if b.Tokens > FCap then
            b.Tokens := FCap;
        b.LastFill := GetTickCount;
      end;
  finally
    FLock.Leave;
  end;

  FLog.Post(Format('策略改成：桶 %.0f、每秒补 %.2f、日配额 %d',
    [FCap, FRate, FQuotaDay]));
  OutData.WriteDouble(FCap);
  OutData.WriteDouble(FRate);
  OutData.WriteInt64(FQuotaDay);
  RefreshBoard(True);
end;

procedure TFormQuotaServer.DoAcquire(InData, OutData: TDFE);
var
  nm, reason: string;
  b: TBucket;
  allowed: Integer;
  tokens, used: Double;
begin
  nm := string(InData.R.ReadString);
  allowed := 0;
  reason := '';
  tokens := 0;
  used := 0;

  FLock.Enter;
  try
    b := BucketOf(nm);
    if b = nil then
      begin
        reason := '租户太多，先清一批';
        OutData.WriteInteger(0);
        OutData.WriteDouble(0);
        OutData.WriteInt64(0);
        OutData.WriteString(reason);
        Exit;
      end;
    Refill(b);
    b.LastSeen := FormatDateTime('hh:nn:ss', Now);
    if (FQuotaDay > 0) and (b.Used >= FQuotaDay) then
      begin
        Inc(b.Denied);
        Inc(FDenySec);
        reason := '今日配额用完';
      end
    else if b.Tokens < 1 then
      begin
        Inc(b.Denied);
        Inc(FDenySec);
        reason := '令牌不够，等补充';
      end
    else
      begin
        b.Tokens := b.Tokens - 1;
        Inc(b.Used);
        Inc(b.Allowed);
        Inc(FAllowSec);
        allowed := 1;
      end;
    tokens := b.Tokens;
    used := b.Used;
  finally
    FLock.Leave;
  end;

  OutData.WriteInteger(allowed);
  OutData.WriteDouble(tokens);
  OutData.WriteInt64(Trunc(used));
  OutData.WriteString(reason);
end;

procedure TFormQuotaServer.DoStats(InData, OutData: TDFE);
var
  want, i, n, from_: Integer;
  b: TBucket;
  pt: TSecPoint;
begin
  want := InData.R.ReadInteger;
  if want <= 0 then
      want := 120;
  if want > CCurveMax then
      want := CCurveMax;

  FLock.Enter;
  try
    n := FCurve.Count;
    if n > want then
        from_ := n - want
    else
        from_ := 0;
    OutData.WriteInteger(FBuckets.Count);
    for b in FBuckets.Values do
      begin
        OutData.WriteString(b.Name);
        OutData.WriteDouble(b.Tokens);
        OutData.WriteInt64(b.Used);
        OutData.WriteInt64(b.Allowed);
        OutData.WriteInt64(b.Denied);
        OutData.WriteString(b.LastSeen);
      end;
    OutData.WriteInteger(n - from_);
    for i := from_ to n - 1 do
      begin
        pt := FCurve[i];
        OutData.WriteInteger(pt.Allow);
        OutData.WriteInteger(pt.Deny);
      end;
    OutData.WriteDouble(FCap);
    OutData.WriteDouble(FRate);
    OutData.WriteInt64(FQuotaDay);
    OutData.WriteInteger(FBlockSeq);
  finally
    FLock.Leave;
  end;
end;

procedure TFormQuotaServer.DoReset(InData, OutData: TDFE);
var
  nm: string;
  b: TBucket;
  keys: TArray<string>;
  ids: TZDB2_Lite_Sequence_ID_Array;
  i, removed: Integer;
begin
  nm := Trim(string(InData.R.ReadString));
  removed := 0;
  FLock.Enter;
  try
    if nm = '' then
      begin
        removed := FBuckets.Count;
        FBuckets.Clear;
        FCurve.Clear;
        FBlockSeq := 0;
        FAllowSec := 0;
        FDenySec := 0;
      end
    else if FBuckets.TryGetValue(nm, b) then
      begin
        b.Used := 0;
        b.Allowed := 0;
        b.Denied := 0;
        b.Tokens := FCap;
        b.LastFill := GetTickCount;
        removed := 1;
      end;
  finally
    FLock.Leave;
  end;

  if nm = '' then
    begin
      { Every block must go, otherwise the next start restores the counters
        that were just cleared. }
      if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
        begin
          FGetNames.Clear;
          FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
          try
            FSvc.FS3_Lite.FileInfo_Pool.For_M(DoIterPair);
          finally
            FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
          end;
          SetLength(keys, FGetNames.Count);
          for i := 0 to FGetNames.Count - 1 do
              keys[i] := FGetNames[i];
          SetLength(ids, 0);
          for i := 0 to High(keys) do
            begin
              if FSvc.FS3_Lite.FileInfo_Pool[keys[i]] = nil then
                  Continue;
              SetLength(ids, Length(ids) + 1);
              ids[Length(ids) - 1] := FSvc.FS3_Lite.FileInfo_Pool[keys[i]].Sequence_ID;
            end;
          if Length(ids) > 0 then
              FSvc.FS3_Lite.Remove_M(ids, nil);
          FSvc.FS3_Lite.Flush;
        end;
      FLog.Post('清空：租户、曲线、库里的配额块都删了');
    end
  else
    begin
      FLog.Post('清零租户 ' + nm + '：今日用量、放行、拒绝都归零');
      { A cleared tenant has to reach the disk at once.  Only the memory copy
        was zeroed above, and the next start replays the old blocks - without
        this block the tenant would come back with its whole day's usage. }
      RollBlock;
    end;

  OutData.WriteInteger(removed);
  RefreshBoard(True);
end;

procedure TFormQuotaServer.DoPing(OutData: TDFE);
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FBuckets.Count);
    OutData.WriteInteger(FBlockSeq);
    OutData.WriteInteger(FCurve.Count);
    OutData.WriteDouble(FCap);
    OutData.WriteDouble(FRate);
    OutData.WriteInt64(FQuotaDay);
  finally
    FLock.Leave;
  end;
end;

end.