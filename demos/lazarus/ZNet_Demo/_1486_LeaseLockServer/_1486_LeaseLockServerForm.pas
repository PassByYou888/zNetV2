{$mode delphi}{$H+}
unit _1486_LeaseLockServerForm;

{ 1486 - lease lock server.  Partner: 1487.

  A lease lock is the smallest piece of coordination that is actually useful:
  one holder at a time, a deadline the holder must keep renewing, and a
  fencing token that grows on every hand-over so a stalled holder that wakes
  up late cannot write over the new one.

  Transport is c4-vm (TC40_NoAuth_VM_Service), one stream command 'Lock'.
  The whole lock table is a few KB of text, so it is snapshotted to a plain
  file on change instead of going through FS3 - a 1 GB body pool for ten
  lines would be a worse demonstration, not a better one.

  Contract with 1487, stream command 'Lock', first field is the kind:

    0 acquire - name, holder, ttl ms
                -> code (1 got / 3 already held / 0 queued / 2 full),
                   token, remain ms, current holder, my queue position (1..n
                   or 0), queue length
    1 renew   - name, holder, token, ttl ms -> same reply shape
    2 release - name, holder, token -> same shape, holder field = next holder
    3 query   - name -> exists, holder, token, remain ms, queue len, names
    4 list    - count, then (name, holder, token, remain ms, queue len)
    5 stats   - grants, expired, queued, rejects, releases, locks, uptime s
    6 setttl  - ms -> ok
    7 drop    - everything -> count dropped }

interface

uses
  Windows, SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4.VM,
  Z.UnicodeMixedLib, Z.MemoryStream,
  LCLType, SyncObjs, Math, Generics.Collections,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1400_Kit, _1440_Page;

const
  CDefaultPort = 10430;
  CDefaultTTLMs = 5000;
  CMaxWaiters = 32;
  CSnapshotFile = 'lease.state';

type
  TLockRec = class
    Name: string;
    Holder: string;
    Token: Int64;
    ExpireAt: TDateTime;
    AcquiredAt: TDateTime;
    Renews: Integer;
    Grants: Integer;
    Contends: Integer;
    Waiters: TStringList;
    constructor Create(const nm: string);
    destructor Destroy; override;
  end;

  TFormLeaseLockServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FEdTTL: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FBtnTTL: TButton;
    FBtnDrop: TButton;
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
    FCard2Ctl1: TLabel;
    FCard2Ctl5: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FLockViewBox: TPaintBox;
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
    procedure BtnTTLClick(Sender: TObject);
    procedure BtnDropClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FVM: TC40_NoAuth_VM_Service;
    FTimer: TTimer;
    FLockView: TRowList;
    FLock: TCriticalSection;
    FLocks: TObjectDictionary<string, TLockRec>;
    FTokenSeq: Int64;
    FDefaultTTLMs: Integer;
    FGrants: Integer;
    FExpired: Integer;
    FQueued: Integer;
    FRejects: Integer;
    FReleases: Integer;
    FRunning: Boolean;
    FStartedAt: TDateTime;
    FDirty: Boolean;
    FSaveAt: Cardinal;
    FLastBoard: Cardinal;
    FShownSig: string;
    FSnapshotPath: string;

    procedure TimerTick(Sender: TObject);
    procedure cmd_Lock(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoAcquire(InData, OutData: TDFE);
    procedure DoRenew(InData, OutData: TDFE);
    procedure DoRelease(InData, OutData: TDFE);
    procedure DoQuery(InData, OutData: TDFE);
    procedure DoList(OutData: TDFE);
    procedure DoStats(OutData: TDFE);
    procedure DoSetTTL(InData, OutData: TDFE);
    procedure DoDropAll(OutData: TDFE);
    function EnsureLock(const nm: string): TLockRec;
    procedure GrantLock(lk: TLockRec; const holder: string);
    procedure Reclaim(lk: TLockRec);
    procedure ReplyState(OutData: TDFE; code: Integer; lk: TLockRec; const asker: string);
    procedure ExpireLocks;
    procedure RefreshBoard(Force: Boolean);
    procedure SaveSnapshot;
    procedure LoadSnapshot;
    procedure Post(const s: string);
  public
  end;

var
  FormLeaseLockServer: TFormLeaseLockServer;

implementation

{ FPC has no System.IOUtils: these two small helpers are the whole of it. }
procedure AppendLineUtf8(const Fn, S: string);
var
  fs: TFileStream;
  buf: TBytes;
begin
  if FileExists(Fn) then
      fs := TFileStream.Create(Fn, fmOpenReadWrite or fmShareDenyNone)
  else
      fs := TFileStream.Create(Fn, fmCreate);
  try
    fs.Seek(0, soEnd);
    buf := TEncoding.UTF8.GetBytes(S + sLineBreak);
    if Length(buf) > 0 then
        fs.WriteBuffer(buf[0], Length(buf));
  finally
    FreeAndNil(fs);
  end;
end;

function ReadAllTextU8(const Fn: string): string;
var
  sl: TStringList;
begin
  Result := '';
  if not FileExists(Fn) then
      Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(Fn);
    Result := Trim(sl.Text);
  finally
    FreeAndNil(sl);
  end;
end;
{$R *.lfm}

const
  CRoot = '_1486_LeaseLockServer_store';

constructor TLockRec.Create(const nm: string);
begin
  inherited Create;
  Name := nm;
  Waiters := TStringList.Create;
  Waiters.Duplicates := dupIgnore;
  Waiters.CaseSensitive := False;
end;

destructor TLockRec.Destroy;
begin
  FreeAndNil(Waiters);
  inherited Destroy;
end;

procedure TFormLeaseLockServer.FormCreate(Sender: TObject);
var
  { C40_RootPath is a U_String, and FPC cannot implicitly convert it back into a
    plain string, so the path is composed in string land and assigned once. }
  storeRoot: string;
begin
  storeRoot := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  ForceDirectories(storeRoot);
  FSnapshotPath := IncludeTrailingPathDelimiter(storeRoot) + CSnapshotFile;
  C40_RootPath := storeRoot;
  FLock := TCriticalSection.Create;
  FLocks := TObjectDictionary<string, TLockRec>.Create([doOwnsValues]);
  FDefaultTTLMs := CDefaultTTLMs;
  FShownSig := '';
  FLog := TLogPump.Create(FLogMemo);
  FLockView := TRowList.CreateOn(FLockViewBox, '还没有人申请过锁', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  LoadSnapshot;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);

end;

procedure TFormLeaseLockServer.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  SaveSnapshot;
  if FVM <> nil then
    begin
      FVM.StopService;
      DisposeObject(FVM);
      FVM := nil;
    end;
  FreeAndNil(FLocks);
  FreeAndNil(FLock);
end;


procedure TFormLeaseLockServer.Post(const s: string);
var
  fn: string;
begin
  FLog.Post(s);
  { Same reasoning as 1485: unattended rounds leave nobody watching the
    window, so every line also goes to a file next to the exe. }
  try
    fn := ExeSideFile('_log.txt');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + s + sLineBreak);
  except
  end;
end;

{ ---- service ---------------------------------------------------------- }

procedure TFormLeaseLockServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
      Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  FVM := TC40_NoAuth_VM_Service.Create('');
  FVM.DTNoAuth.RecvTunnel.RegisterStream('Lock').OnExecute := cmd_Lock;
  FVM.DTNoAuth.RecvTunnel.SyncOnResult := True;
  FVM.DTNoAuth.SendTunnel.SyncOnResult := True;

  try
    FVM.StartService(Trim(FEdHost.Text), Trim(FEdPort.Text), '');
  except
    on e: Exception do
      begin
        FState.Caption := Format('启动失败：%s', [e.Message]);
        FState.Font.Color := clBad;
        Post('启动失败：' + e.Message);
        DisposeObject(FVM);
        FVM := nil;
        Exit;
      end;
  end;

  FRunning := True;
  FStartedAt := Now;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FLamp.Brush.Color := clOk;
  FLamp.Pen.Color := clOk;
  FState.Caption := Format('运行中 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]);
  FState.Font.Color := clOk;
  Post(Format('VM 服务已启动 %s:%s，命令 Lock 已挂上（P2PVM 双隧道）',
    [Trim(FEdHost.Text), Trim(FEdPort.Text)]));
end;

procedure TFormLeaseLockServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
      Exit;
  SaveSnapshot;
  if FVM <> nil then
    begin
      FVM.StopService;
      DisposeObject(FVM);
      FVM := nil;
    end;
  FRunning := False;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  Post('服务已停止（锁表现状已落盘）');
end;

procedure TFormLeaseLockServer.BtnTTLClick(Sender: TObject);
var
  v: Integer;
begin
  v := StrToIntDef(Trim(FEdTTL.Text), CDefaultTTLMs);
  if (v < 1000) or (v > 600000) then
    begin
      Post('租约要求 1000..600000 毫秒');
      Exit;
    end;
  FDefaultTTLMs := v;
  FDirty := True;
  Post(Format('默认租约改为 %d ms（新授予按这个来）', [v]));
end;

procedure TFormLeaseLockServer.BtnDropClick(Sender: TObject);
var
  n: Integer;
begin
  FLock.Enter;
  try
    n := FLocks.Count;
    FLocks.Clear;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  Post(Format('已清空 %d 把锁（客户端手里的令牌随之作废）', [n]));
  RefreshBoard(True);
end;

procedure TFormLeaseLockServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if (FVM <> nil) and FRunning then
      FVM.Progress;
  FLog.Drain;

  nowTick := GetTickCount;
  if nowTick - FLastBoard >= 600 then
    begin
      FLastBoard := nowTick;
      ExpireLocks;
      RefreshBoard(False);
    end;

  if FDirty and (nowTick >= FSaveAt) then
    begin
      FDirty := False;
      FSaveAt := nowTick + 1500;
      SaveSnapshot;
    end;
end;

{ ---- lock table ------------------------------------------------------- }

function TFormLeaseLockServer.EnsureLock(const nm: string): TLockRec;
begin
  if not FLocks.TryGetValue(nm, Result) then
    begin
      Result := TLockRec.Create(nm);
      FLocks.Add(nm, Result);
      Post(Format('新建锁：%s', [nm]));
      FDirty := True;
    end;
end;

procedure TFormLeaseLockServer.GrantLock(lk: TLockRec; const holder: string);
begin
  Inc(FTokenSeq);
  lk.Holder := holder;
  lk.Token := FTokenSeq;
  lk.AcquiredAt := Now;
  lk.Renews := 0;
  Inc(FGrants);
  Inc(lk.Grants);
  FDirty := True;
end;

{ Give the lock to the next waiter, or leave it empty.  Called on release and
  on lease expiry, so both paths hand over in exactly the same way. }
procedure TFormLeaseLockServer.Reclaim(lk: TLockRec);
var
  nxt: string;
begin
  while lk.Waiters.Count > 0 do
    begin
      nxt := lk.Waiters[0];
      lk.Waiters.Delete(0);
      if nxt = lk.Holder then
          Continue;
      GrantLock(lk, nxt);
      lk.ExpireAt := IncMilliSecond(Now, FDefaultTTLMs);
      Post(Format('移交：%s 拿到 %s，令牌 %d，队里还剩 %d',
        [nxt, lk.Name, lk.Token, lk.Waiters.Count]));
      Exit;
    end;
  lk.Holder := '';
  lk.Token := 0;
  lk.ExpireAt := 0;
end;

procedure TFormLeaseLockServer.ExpireLocks;
var
  lk: TLockRec;
  nm: string;
begin
  FLock.Enter;
  try
    for lk in FLocks.Values do
        if (lk.Holder <> '') and (Now >= lk.ExpireAt) then
          begin
            nm := lk.Holder;
            Inc(FExpired);
            { Say it happened before saying what happened next; the other way
              round the log reads as if a lock was handed over before it was
              taken away. Reclaim posts the hand-over itself. }
            Post(Format('租约到期：%s 没再续，%s 的令牌 %d 作废，收回',
              [nm, lk.Name, lk.Token]));
            Reclaim(lk);
            if lk.Holder = '' then
                Post(Format('  %s 暂时空着，没人排队', [lk.Name]));
          end;
  finally
    FLock.Leave;
  end;
end;

{ ---- command ---------------------------------------------------------- }

procedure TFormLeaseLockServer.cmd_Lock(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoAcquire(InData, OutData);
    1: DoRenew(InData, OutData);
    2: DoRelease(InData, OutData);
    3: DoQuery(InData, OutData);
    4: DoList(OutData);
    5: DoStats(OutData);
    6: DoSetTTL(InData, OutData);
    7: DoDropAll(OutData);
  else
    OutData.WriteInteger(-1);
  end;
end;

procedure TFormLeaseLockServer.ReplyState(OutData: TDFE; code: Integer;
  lk: TLockRec; const asker: string);
var
  remain: Int64;
  pos: Integer;
begin
  remain := MilliSecondsBetween(Now, lk.ExpireAt);
  if remain < 0 then
      remain := 0;
  OutData.WriteInteger(code);
  OutData.WriteInt64(lk.Token);
  OutData.WriteInteger(Integer(remain));
  OutData.WriteString(lk.Holder);
  pos := lk.Waiters.IndexOf(asker);
  OutData.WriteInteger(pos + 1);
  OutData.WriteInteger(lk.Waiters.Count);
end;

procedure TFormLeaseLockServer.DoAcquire(InData, OutData: TDFE);
var
  nm, holder: string;
  ttl, pos: Integer;
  lk: TLockRec;
begin
  nm := Trim(string(InData.R.ReadString));
  holder := Trim(string(InData.R.ReadString));
  ttl := InData.R.ReadInteger;
  if (nm = '') or (holder = '') then
    begin
      OutData.WriteInteger(-1);
      Exit;
    end;
  if (ttl < 1000) or (ttl > 600000) then
      ttl := FDefaultTTLMs;

  FLock.Enter;
  try
    lk := EnsureLock(nm);

    if (lk.Holder <> '') and (Now >= lk.ExpireAt) then
      begin
        Inc(FExpired);
        Post(Format('租约到期：%s 的 %s 超时（令牌 %d），先收回', [lk.Holder, nm, lk.Token]));
        Reclaim(lk);
        FDirty := True;
      end;

    if lk.Holder = holder then
      begin
        { Same holder asking again is a renewal in disguise; answer 3 so the
          client knows it still owns the lock. }
        lk.ExpireAt := IncMilliSecond(Now, ttl);
        Inc(lk.Renews);
        ReplyState(OutData, 3, lk, holder);
        Exit;
      end;

    if lk.Holder = '' then
      begin
        GrantLock(lk, holder);
        lk.ExpireAt := IncMilliSecond(Now, ttl);
        Post(Format('授予：%s 拿到 %s，令牌 %d，租约 %d ms', [holder, nm, lk.Token, ttl]));
        ReplyState(OutData, 1, lk, holder);
        Exit;
      end;

    pos := lk.Waiters.IndexOf(holder);
    if pos < 0 then
      begin
        if lk.Waiters.Count >= CMaxWaiters then
          begin
            Inc(FRejects);
            OutData.WriteInteger(2);
            OutData.WriteInt64(lk.Token);
            OutData.WriteInteger(Integer(MilliSecondsBetween(Now, lk.ExpireAt)));
            OutData.WriteString(lk.Holder);
            OutData.WriteInteger(0);
            OutData.WriteInteger(lk.Waiters.Count);
            Exit;
          end;
        lk.Waiters.Add(holder);
        pos := lk.Waiters.Count - 1;
        Inc(FQueued);
        Inc(lk.Contends);
        FDirty := True;
        Post(Format('排队：%s 等 %s（第 %d 位，现在就 %s 一个人拿着，令牌 %d）',
          [holder, nm, pos + 1, lk.Holder, lk.Token]));
      end;
    ReplyState(OutData, 0, lk, holder);
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoRenew(InData, OutData: TDFE);
var
  nm, holder: string;
  token: Int64;
  ttl: Integer;
  lk: TLockRec;
begin
  nm := Trim(string(InData.R.ReadString));
  holder := Trim(string(InData.R.ReadString));
  token := InData.R.ReadInt64;
  ttl := InData.R.ReadInteger;
  if (ttl < 1000) or (ttl > 600000) then
      ttl := FDefaultTTLMs;

  FLock.Enter;
  try
    if not FLocks.TryGetValue(nm, lk) then
      begin
        OutData.WriteInteger(0);
        OutData.WriteInt64(0);
        OutData.WriteInteger(0);
        OutData.WriteString('');
        OutData.WriteInteger(0);
        OutData.WriteInteger(0);
        Exit;
      end;
    if (lk.Holder <> holder) or (lk.Token <> token) or (Now >= lk.ExpireAt) then
      begin
        Post(Format('续租被拒：%s 以为还拿着 %s（令牌 %d），实际是 %s 令牌 %d',
          [holder, nm, token, lk.Holder, lk.Token]));
        ReplyState(OutData, 0, lk, holder);
        Exit;
      end;
    lk.ExpireAt := IncMilliSecond(Now, ttl);
    Inc(lk.Renews);
    FDirty := True;
    ReplyState(OutData, 1, lk, holder);
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoRelease(InData, OutData: TDFE);
var
  nm, holder: string;
  token: Int64;
  lk: TLockRec;
begin
  nm := Trim(string(InData.R.ReadString));
  holder := Trim(string(InData.R.ReadString));
  token := InData.R.ReadInt64;

  FLock.Enter;
  try
    if not FLocks.TryGetValue(nm, lk) then
      begin
        OutData.WriteInteger(0);
        OutData.WriteInt64(0);
        OutData.WriteInteger(0);
        OutData.WriteString('');
        OutData.WriteInteger(0);
        OutData.WriteInteger(0);
        Exit;
      end;
    if (lk.Holder <> holder) or (lk.Token <> token) then
      begin
        { A stale holder trying to release must not free someone else's lock. }
        Post(Format('释放被拒：%s 的令牌 %d 不是当前的 %s/%d',
          [holder, token, lk.Holder, lk.Token]));
        ReplyState(OutData, 0, lk, holder);
        Exit;
      end;
    Inc(FReleases);
    Post(Format('放手：%s 交还 %s（令牌 %d）', [holder, nm, token]));
    Reclaim(lk);
    if lk.Holder <> '' then
        lk.ExpireAt := IncMilliSecond(Now, FDefaultTTLMs);
    ReplyState(OutData, 1, lk, holder);
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoQuery(InData, OutData: TDFE);
var
  nm: string;
  lk: TLockRec;
  i: Integer;
  remain: Int64;
begin
  nm := Trim(string(InData.R.ReadString));
  FLock.Enter;
  try
    if not FLocks.TryGetValue(nm, lk) then
      begin
        OutData.WriteInteger(0);
        Exit;
      end;
    remain := MilliSecondsBetween(Now, lk.ExpireAt);
    if remain < 0 then
        remain := 0;
    OutData.WriteInteger(1);
    OutData.WriteString(lk.Holder);
    OutData.WriteInt64(lk.Token);
    OutData.WriteInteger(Integer(remain));
    OutData.WriteInteger(lk.Waiters.Count);
    for i := 0 to lk.Waiters.Count - 1 do
        OutData.WriteString(lk.Waiters[i]);
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoList(OutData: TDFE);
var
  lk: TLockRec;
  remain: Int64;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FLocks.Count);
    for lk in FLocks.Values do
      begin
        remain := MilliSecondsBetween(Now, lk.ExpireAt);
        if remain < 0 then
            remain := 0;
        OutData.WriteString(lk.Name);
        OutData.WriteString(lk.Holder);
        OutData.WriteInt64(lk.Token);
        OutData.WriteInteger(Integer(remain));
        OutData.WriteInteger(lk.Waiters.Count);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoStats(OutData: TDFE);
var
  held: Integer;
  lk: TLockRec;
begin
  FLock.Enter;
  try
    held := 0;
    for lk in FLocks.Values do
        if lk.Holder <> '' then
            Inc(held);
    OutData.WriteInteger(FGrants);
    OutData.WriteInteger(FExpired);
    OutData.WriteInteger(FQueued);
    OutData.WriteInteger(FRejects);
    OutData.WriteInteger(FReleases);
    OutData.WriteInteger(FLocks.Count);
    OutData.WriteInteger(held);
    if FRunning then
        OutData.WriteInt64(Round((Now - FStartedAt) * SecsPerDay))
    else
        OutData.WriteInt64(0);
  finally
    FLock.Leave;
  end;
end;

procedure TFormLeaseLockServer.DoSetTTL(InData, OutData: TDFE);
var
  v: Integer;
begin
  v := InData.R.ReadInteger;
  if (v < 1000) or (v > 600000) then
    begin
      OutData.WriteInteger(0);
      Exit;
    end;
  FDefaultTTLMs := v;
  FDirty := True;
  OutData.WriteInteger(1);
end;

procedure TFormLeaseLockServer.DoDropAll(OutData: TDFE);
var
  n: Integer;
begin
  FLock.Enter;
  try
    n := FLocks.Count;
    FLocks.Clear;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  OutData.WriteInteger(n);
end;

{ ---- board / snapshot ------------------------------------------------- }

procedure TFormLeaseLockServer.RefreshBoard(Force: Boolean);
var
  sig, s, who: string;
  lk: TLockRec;
  remain: Int64;
  lines: TList<string>;
  i: Integer;
  rows: TArray<TRowItem>;
  up: Int64;
begin
  lines := TList<string>.Create;
  try
    FLock.Enter;
    try
      for lk in FLocks.Values do
        begin
          remain := MilliSecondsBetween(Now, lk.ExpireAt);
          if remain < 0 then
              remain := 0;
          if lk.Holder = '' then
              who := '(空)'
          else
              who := lk.Holder;
          { Hand-rolled padding instead of Format('%-20s'): the alignment has
            to survive Chinese names (double width) and Int64 tokens, and a
            broken format argument silently produced a one-word row. }
          s := lk.Name;
          while Length(s) < 16 do
              s := s + ' ';
          s := s + '  ' + who;
          while Length(s) < 30 do
              s := s + ' ';
          s := s + '  令牌 ' + IntToStr(lk.Token);
          if lk.ExpireAt = 0 then
              s := s + '  空闲      '
          else
              s := s + Format('  剩 %5.1f 秒', [remain / 1000]);
          s := s + Format('  排队 %d', [lk.Waiters.Count]);
          if lk.Waiters.Count > 0 then
              s := s + '  (' + lk.Waiters.CommaText + ')';
          lines.Add(s);
        end;
    finally
      FLock.Leave;
    end;
    lines.Sort;

    sig := IntToStr(lines.Count) + '|';
    for i := 0 to lines.Count - 1 do
        sig := sig + lines[i] + #1;
    if (not Force) and (sig = FShownSig) then
        Exit;
    FShownSig := sig;

    SetLength(rows, lines.Count);
    for i := 0 to lines.Count - 1 do
      begin
        rows[i].Text := lines[i];
        rows[i].Color := clInk;
        rows[i].Bold := False;
      end;
    if lines.Count = 0 then
      begin
        SetLength(rows, 1);
        rows[0].Text := '还没有人申请过锁';
        rows[0].Color := clInkFaint;
        rows[0].Bold := False;
      end;
    FLockView.SetRows(rows);

    FStatVals[0].Caption := IntToStr(FGrants);
    FStatVals[1].Caption := IntToStr(FExpired);
    FStatVals[2].Caption := IntToStr(FQueued);
    FStatVals[3].Caption := IntToStr(FRejects);
    if FRunning then
      begin
        up := Round((Now - FStartedAt) * SecsPerDay);
        FStatVals[4].Caption := Format('%d 分 %d 秒', [up div 60, up mod 60]);
      end
    else
        FStatVals[4].Caption := '－';
  finally
    lines.Free;
  end;
end;

procedure TFormLeaseLockServer.SaveSnapshot;
var
  sl: TStringList;
  lk: TLockRec;
  ms: Int64;
  tmp: string;
begin
  sl := TStringList.Create;
  try
    sl.Add('v1');
    sl.Add('ttl=' + IntToStr(FDefaultTTLMs));
    sl.Add('seq=' + IntToStr(FTokenSeq));
    sl.Add(Format('stat=%d,%d,%d,%d,%d', [FGrants, FExpired, FQueued, FRejects, FReleases]));
    FLock.Enter;
    try
      for lk in FLocks.Values do
        begin
          if lk.Holder = '' then
              ms := 0
          else
              ms := DateTimeToUnix(lk.ExpireAt, False) * 1000 + MilliSecondOf(lk.ExpireAt);
          sl.Add(Format('L|%s|%s|%d|%d|%d|%d|%d|%s',
            [lk.Name, lk.Holder, lk.Token, ms, lk.Grants, lk.Contends,
             lk.Waiters.Count, lk.Waiters.CommaText]));
        end;
    finally
      FLock.Leave;
    end;
    tmp := FSnapshotPath + '.tmp';
    sl.SaveToFile(tmp, TEncoding.UTF8);
    if FileExists(FSnapshotPath) then
        DeleteFile(FSnapshotPath);
    RenameFile(tmp, FSnapshotPath);
  finally
    sl.Free;
  end;
end;

procedure TFormLeaseLockServer.LoadSnapshot;
var
  sl, seg, wl: TStringList;
  i, k: Integer;
  ln, nm, holder, wcsv: string;
  lk: TLockRec;
  ms: Int64;
  exp: TDateTime;

  function FieldOf(ix: Integer): string;
  begin
    if (ix >= 0) and (ix < seg.Count) then
        Result := seg[ix]
    else
        Result := '';
  end;

begin
  if not FileExists(FSnapshotPath) then
      Exit;
  sl := TStringList.Create;
  seg := TStringList.Create;
  wl := TStringList.Create;
  try
    try
      sl.LoadFromFile(FSnapshotPath, TEncoding.UTF8);
    except
      Exit;
    end;
    for i := 0 to sl.Count - 1 do
      begin
        ln := sl[i];
        if Copy(ln, 1, 2) = 'ttl=' then
            FDefaultTTLMs := StrToIntDef(Copy(ln, 5, 20), CDefaultTTLMs)
        else if Copy(ln, 1, 4) = 'seq=' then
            FTokenSeq := StrToInt64Def(Copy(ln, 5, 20), 0)
        else if Copy(ln, 1, 5) = 'stat=' then
          begin
            seg.Clear;
            seg.Delimiter := ',';
            seg.StrictDelimiter := True;
            seg.DelimitedText := Copy(ln, 6, Length(ln));
            if seg.Count >= 5 then
              begin
                FGrants := StrToIntDef(FieldOf(0), 0);
                FExpired := StrToIntDef(FieldOf(1), 0);
                FQueued := StrToIntDef(FieldOf(2), 0);
                FRejects := StrToIntDef(FieldOf(3), 0);
                FReleases := StrToIntDef(FieldOf(4), 0);
              end;
          end
        else if Copy(ln, 1, 2) = 'L|' then
          begin
            seg.Clear;
            seg.Delimiter := '|';
            seg.StrictDelimiter := True;
            seg.DelimitedText := ln;
            if seg.Count >= 9 then
              begin
                nm := FieldOf(1);
                holder := FieldOf(2);
                ms := StrToInt64Def(FieldOf(4), 0);
                lk := TLockRec.Create(nm);
                lk.Token := StrToInt64Def(FieldOf(3), 0);
                lk.Grants := StrToIntDef(FieldOf(5), 0);
                lk.Contends := StrToIntDef(FieldOf(6), 0);
                wcsv := FieldOf(8);
                if wcsv <> '' then
                  begin
                    wl.Clear;
                    wl.Delimiter := ',';
                    wl.StrictDelimiter := True;
                    wl.DelimitedText := wcsv;
                    for k := 0 to wl.Count - 1 do
                        if Trim(wl[k]) <> '' then
                            lk.Waiters.Add(Trim(wl[k]));
                  end;
                if holder <> '' then
                  begin
                    exp := UnixToDateTime(ms div 1000, False) +
                      EncodeTime(0, 0, 0, ms mod 1000);
                    if Now >= exp then
                      begin
                        Inc(FExpired);
                        holder := '';
                      end
                    else
                      lk.ExpireAt := exp;
                  end;
                lk.Holder := holder;
                if holder = '' then
                    lk.Token := 0;
                FLocks.AddOrSetValue(nm, lk);
              end;
          end;
      end;
    if FLocks.Count > 0 then
        Post(Format('从快照恢复 %d 把锁，令牌序号到 %d', [FLocks.Count, FTokenSeq]));
  finally
    wl.Free;
    seg.Free;
    sl.Free;
  end;
end;

end.