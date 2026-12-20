{$mode delphi}{$H+}
unit _1487_LeaseLockClientForm;

{ 1487 - lease lock client.  Partner: 1486.

  One process is one contender.  It asks for the lock, renews while it holds
  it, and gives it back when done.  Everything interesting about a lease lock
  shows up when several of these run at once:

    - only one of them is inside the critical section at a time;
    - the ones that lose the race are queued in arrival order;
    - a holder that stops renewing (or dies) loses the lock on its lease;
    - every hand-over bumps the fencing token, so a late wake-up can tell it
      has been fenced out (renew comes back 0 and the lock is not its).

  The critical section is deliberately dumb: read counter.txt, sleep a little,
  write it back.  Without a working lock that loses updates; with one it never
  does.  Three windows at 20 rounds each must land on exactly 60.

  Main channel is c4-vm (TC40_NoAuth_VM_Client), one stream command 'Lock'.

  Unattended entry (used for multi-instance tests, the UI only ever binds to
  one window):
    /host=127.0.0.1 /port=10430 /name=t1 /lock=counter /rounds=20
    /ttl=5000 /dir=LeaseLock1487
  Same keys are read from _1487_auto.ini next to the exe when no switch is
  given. }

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
  CAskGapMs = 700;
  CRoot = '_1487_LeaseLockClient_store';

type
  TFormLeaseLockClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FEdName: TEdit;
    FEdLock: TEdit;
    FEdTTL: TEdit;
    FEdRounds: TEdit;
    FBtnConn: TButton;
    FBtnDisc: TButton;
    FBtnTake: TButton;
    FBtnRenew: TButton;
    FBtnRelease: TButton;
    FBtnAuto: TButton;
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
    FCard1Ctl5: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FCard2Ctl1: TLabel;
    FCard2Ctl3: TLabel;
    FCard2Ctl5: TLabel;
    FCard2Ctl12: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FStatGrid1: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid2: TPanel;
    FStatCap5: TLabel;
    FStatVal5: TLabel;
    FStatCap6: TLabel;
    FStatVal6: TLabel;
    FStatCap7: TLabel;
    FStatVal7: TLabel;
    FStatCap8: TLabel;
    FStatVal8: TLabel;
    FStatCap9: TLabel;
    FStatVal9: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure BtnTakeClick(Sender: TObject);
    procedure BtnRenewClick(Sender: TObject);
    procedure BtnReleaseClick(Sender: TObject);
    procedure BtnAutoClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FVM: TC40_NoAuth_VM_Client;
    FTimer: TTimer;
    FLinked: Boolean;
    FAskPending: Boolean;
  FAskAt: Cardinal;
  FLastLink: string;
    FReleasing: Boolean;
    FUnattended: Boolean;
    FReleaseToken: Int64;
    FWant: Boolean;
    FHeld: Boolean;
    FBusy: Boolean;
    FAuto: Boolean;
    FToken: Int64;
    FExpire: TDateTime;
    FQueuePos: Integer;
    FQueueLen: Integer;
    FTtl: Integer;
    FNextAsk: Cardinal;
    FNextRenew: Cardinal;
    FLastUI: Cardinal;
    /// /diag=1 adds a trace around Progress and Drain, the only two calls in the
    /// UI timer that can block. Off by default so a normal run stays quiet.
    FDiag: Boolean;
    FGot: Integer;
    FQueued: Integer;
    FFailed: Integer;
    FBumps: Integer;
    FDone: Integer;
    FRounds: Integer;
    FDataDir: string;
    FLogPath: string;
    FCounterPath: string;
    FShownCounter: Integer;

    function GetSwitch(const Key: string): string;
    function IniValue(const Fn, Key, Def: string): string;
    procedure Post(const s: string);
    procedure TimerTick(Sender: TObject);
    procedure DoAcquire;
    procedure DoRenew;
    procedure DoRelease;
    procedure OnAcquire(Sender: TPeerIO; Result_: TDFE);
    procedure OnRenew(Sender: TPeerIO; Result_: TDFE);
    procedure OnRelease(Sender: TPeerIO; Result_: TDFE);
    function CriticalBump(var Before: Integer): Integer;
    procedure DoBumpAndRelease;
    procedure ReleaseLocal(const why: string);
    procedure RefreshUI(Force: Boolean);
    function MyName: string;
    function LockName: string;
  public
  end;

var
  FormLeaseLockClient: TFormLeaseLockClient;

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

procedure TFormLeaseLockClient.FormCreate(Sender: TObject);
var
  d: string;
  n: string;
  lk: string;
  rd: string;
  tt: string;
  autoIni: string;
begin
  FDataDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + CRoot);
  ForceDirectories(FDataDir);
  FDiag := GetSwitch('diag') = '1';
  FLog := TLogPump.Create(FLogMemo);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5, FStatVal6, FStatVal7, FStatVal8, FStatVal9];
  autoIni := ExeSideFile('_auto.ini');
  if GetSwitch('host') <> '' then
      FEdHost.Text := GetSwitch('host')
  else if FileExists(autoIni) then
      FEdHost.Text := IniValue(autoIni, 'host', Trim(FEdHost.Text));
  if GetSwitch('port') <> '' then
      FEdPort.Text := GetSwitch('port')
  else if FileExists(autoIni) then
      FEdPort.Text := IniValue(autoIni, 'port', Trim(FEdPort.Text));
  if GetSwitch('name') <> '' then
      FEdName.Text := GetSwitch('name')
  else if FileExists(autoIni) then
      FEdName.Text := IniValue(autoIni, 'name', Trim(FEdName.Text));
  if GetSwitch('lock') <> '' then
      FEdLock.Text := GetSwitch('lock')
  else if FileExists(autoIni) then
      FEdLock.Text := IniValue(autoIni, 'lock', Trim(FEdLock.Text));
  if GetSwitch('ttl') <> '' then
      FEdTTL.Text := GetSwitch('ttl')
  else if FileExists(autoIni) then
      FEdTTL.Text := IniValue(autoIni, 'ttl', Trim(FEdTTL.Text));
  if GetSwitch('dir') <> '' then
    begin
      FDataDir := GetSwitch('dir');
  if ExtractFileDrive(FDataDir) = '' then
          FDataDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + FDataDir;
  ForceDirectories(FDataDir);
  end;
  FCounterPath := IncludeTrailingPathDelimiter(FDataDir) + 'counter.txt';
  FLogPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    Format('_1487_%s.log', [MyName]);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  d := GetSwitch('rounds');
  if d = '' then
      d := '0';
  n := FEdRounds.Text;
  lk := FEdLock.Text;
  rd := Trim(d);
  tt := FEdTTL.Text;
  Post(Format('下载端已就绪：%s:%s，我叫 %s，锁 %s，数据目录 %s',
    [Trim(FEdHost.Text), Trim(FEdPort.Text), MyName, Trim(FEdLock.Text), FDataDir]));
  if StrToIntDef(rd, 0) > 0 then
    begin
      FUnattended := True;
  FRounds := StrToIntDef(rd, 20);
  FEdRounds.Text := IntToStr(FRounds);
  Post(Format('无人值守：连上后自动跑 %d 轮', [FRounds]));
  BtnConnClick(nil);
  FAuto := True;
  FWant := True;
  FNextAsk := GetTickCount + 2500;
  end;
  FEdName.Text := Format('lock-%.4X', [GetTickCount and $FFFF]);
end;

procedure TFormLeaseLockClient.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  if (FVM <> nil) and FHeld then
      DoRelease;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
end;


function TFormLeaseLockClient.MyName: string;
begin
  Result := Trim(FEdName.Text);
  if Result = '' then
      Result := 'lock-anon';
end;

function TFormLeaseLockClient.LockName: string;
begin
  Result := Trim(FEdLock.Text);
  if Result = '' then
      Result := 'counter';
end;

procedure TFormLeaseLockClient.Post(const s: string);
var
  fn: string;
begin
  FLog.Post(s);
  try
    fn := FLogPath;
    if fn = '' then
        fn := ExeSideFile('_log.txt');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + s + sLineBreak);
  except
  end;
end;

function TFormLeaseLockClient.GetSwitch(const Key: string): string;
var
  i: Integer;
  s, head: string;
begin
  Result := '';
  head := '/' + Key + '=';
  for i := 1 to ParamCount do
    begin
      s := ParamStr(i);
      if SameText(Copy(s, 1, Length(head)), head) then
        begin
          Result := Copy(s, Length(head) + 1, Length(s));
          Exit;
        end;
    end;
end;

function TFormLeaseLockClient.IniValue(const Fn, Key, Def: string): string;
var
  sl: TStringList;
  i: Integer;
  s, k: string;
begin
  Result := Def;
  if not FileExists(Fn) then
      Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(Fn);
    except
      Exit;
    end;
    for i := 0 to sl.Count - 1 do
      begin
        s := Trim(sl[i]);
        if (s = '') or (s[1] = ';') or (s[1] = '#') then
            Continue;
        if Pos('=', s) = 0 then
            Continue;
        k := Trim(Copy(s, 1, Pos('=', s) - 1));
        if SameText(k, Key) then
          begin
            Result := Trim(Copy(s, Pos('=', s) + 1, Length(s)));
            Exit;
          end;
      end;
  finally
    sl.Free;
  end;
end;

{ ---- connection ------------------------------------------------------- }

procedure TFormLeaseLockClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked then
      Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FTtl := StrToIntDef(Trim(FEdTTL.Text), CDefaultTTLMs);
  if (FTtl < 1000) or (FTtl > 600000) then
    begin
      FTtl := CDefaultTTLMs;
      FEdTTL.Text := IntToStr(FTtl);
    end;

  { The default physics backend never finishes its handshake on this machine;
    the cross-socket one does.  Same reason 1485 pins it before connecting. }
  C40_PhysicsClientClass := TPhysicsClient;
  FVM := TC40_NoAuth_VM_Client.Create('');
  { Auto-reconnect stays off, and this is a deliberate, measured decision.

    TDT_P2PVM_NoAuth_Client.Progress reconnects by itself once a link has been
    up (Reconnection becomes True after the first handshake). On this FPC build
    the physics client's AsyncConnectM is a blocking Connect that busy-waits up
    to 5 s for RemoteInited, so every Progress after the peer disappears pins
    the UI thread for seconds - measured 4 s per call, forever, and the window
    never gets a chance to repaint or close. With this switch off, Progress only
    drains the queues (sub-millisecond), the lamp turns off, and the user
    reconnects with the button that the demo puts in front of them anyway. }
  FVM.Client.AutomatedConnection := False;
  FVM.Connect(host, IntToStr(port), '');
  FLinked := True;
  FBtnConn.Enabled := False;
  FBtnDisc.Enabled := True;
  FLamp.Brush.Color := clWarn;
  FLamp.Pen.Color := clWarn;
  FState.Caption := Format('正在握手 %s:%d …', [host, port]);
  FState.Font.Color := clWarn;
  Post(Format('连接 %s:%d（c4-vm：TC40_NoAuth_VM_Client），我是 %s', [host, port, MyName]));
end;

procedure TFormLeaseLockClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
      Exit;
  FAuto := False;
  FWant := False;
  if FHeld then
      DoRelease;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
  FLinked := False;
  FHeld := False;
  FBtnConn.Enabled := True;
  FBtnDisc.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  Post('已断开主通道');
  RefreshUI(True);
end;

{ ---- lock ops --------------------------------------------------------- }

procedure TFormLeaseLockClient.DoAcquire;
var
  d: TDFE;
begin
  if FVM = nil then
      Exit;
  { One ask in flight at a time.  The reply can take longer than the 700 ms
    retry gap, and a second reply arriving after the lock has already moved on
    used to push a bump through without holding anything - that is how the
    shared counter lost updates. }
  if FAskPending or FReleasing then
      Exit;
  FAskPending := True;
  FAskAt := GetTickCount;
  d := TDFE.Create;
  d.WriteInteger(0);
  d.WriteString(LockName);
  d.WriteString(MyName);
  d.WriteInteger(FTtl);
  try
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Lock', d, OnAcquire);
  except
    on e: Exception do
      begin
        FAskPending := False;
        Post('抢锁请求发不出去：' + e.Message);
      end;
  end;
end;

procedure TFormLeaseLockClient.DoRenew;
var
  d: TDFE;
begin
  if (FVM = nil) or (not FHeld) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(1);
  d.WriteString(LockName);
  d.WriteString(MyName);
  d.WriteInt64(FToken);
  d.WriteInteger(FTtl);
  try
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Lock', d, OnRenew);
  except
    on e: Exception do
        Post('续租发不出去：' + e.Message);
  end;
end;

procedure TFormLeaseLockClient.DoRelease;
var
  d: TDFE;
begin
  if (FVM = nil) or (not FHeld) then
      Exit;
  { Drop the local claim the moment the request goes out.  Waiting for the
    ack would leave a window where a late acquire reply still thinks this
    process owns the lock and bumps the counter outside the critical section. }
  FReleaseToken := FToken;
  FToken := 0;
  FHeld := False;
  FReleasing := True;
  d := TDFE.Create;
  d.WriteInteger(2);
  d.WriteString(LockName);
  d.WriteString(MyName);
  d.WriteInt64(FReleaseToken);
  try
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Lock', d, OnRelease);
  except
    on e: Exception do
      begin
        FReleasing := False;
        Post('放手请求发不出去：' + e.Message);
      end;
  end;
end;

procedure TFormLeaseLockClient.OnAcquire(Sender: TPeerIO; Result_: TDFE);
var
  code, remain, pos, qlen, half: Integer;
  token: Int64;
  holder: string;
begin
  if Result_ = nil then
    begin
      FAskPending := False;
      Exit;
    end;
  FAskPending := False;
  code := Result_.R.ReadInteger;
  token := Result_.R.ReadInt64;
  remain := Result_.R.ReadInteger;
  holder := string(Result_.R.ReadString);
  pos := Result_.R.ReadInteger;
  qlen := Result_.R.ReadInteger;

  { A reply that arrives after we already handed the lock back (or after the
    same lock is already in hand) must not start a second critical section. }
  if FReleasing then
      Exit;
  if FHeld and (token = FToken) then
    begin
      FExpire := IncMilliSecond(Now, remain);
      Exit;
    end;

  if (code = 1) or (code = 3) then
    begin
      if not FHeld then
        begin
          Inc(FGot);
          if code = 3 then
              Post(Format('已经在手上：%s 令牌 %d，租约顺延到 %d ms', [LockName, token, remain]))
          else
              Post(Format('拿到 %s：令牌 %d，租约 %d ms', [LockName, token, remain]));
        end;
      FHeld := True;
      FWant := True;
      FToken := token;
      FQueuePos := 0;
      FQueueLen := 0;
      FExpire := IncMilliSecond(Now, remain);
      half := remain div 2;
      if half < 500 then
          half := 500;
      FNextRenew := GetTickCount + Cardinal(half);
      if FAuto and (not FBusy) then
          DoBumpAndRelease;
    end
  else if code = 0 then
    begin
      if FQueuePos = 0 then
        begin
          Inc(FQueued);
          Post(Format('还没轮到：%s 拿着（令牌 %d），我排第 %d，队里共 %d',
            [holder, token, pos, qlen]));
        end;
      FQueuePos := pos;
      FQueueLen := qlen;
      FHeld := False;
    end
  else if code = 2 then
    begin
      Inc(FFailed);
      Post(Format('队满了，先不收我：%s 拿着，队里 %d 个', [holder, qlen]));
    end
  else
      Post('服务端拒了这个请求');
end;

procedure TFormLeaseLockClient.OnRenew(Sender: TPeerIO; Result_: TDFE);
var
  ok, remain, half: Integer;
  token: Int64;
  holder: string;
begin
  if Result_ = nil then
      Exit;
  ok := Result_.R.ReadInteger;
  token := Result_.R.ReadInt64;
  remain := Result_.R.ReadInteger;
  holder := string(Result_.R.ReadString);
  if not FHeld then
      Exit;
  if (ok = 1) and (token = FToken) then
    begin
      FExpire := IncMilliSecond(Now, remain);
      half := remain div 2;
      if half < 500 then
          half := 500;
      FNextRenew := GetTickCount + Cardinal(half);
    end
  else
    begin
      { Fenced out: the lease expired or someone else owns it now.  Whatever
        this process is doing inside the critical section must stop talking
        about "holding" the lock. }
      Post(Format('续租失败：锁已经不在我手上（现在 %s 令牌 %d）', [holder, token]));
      ReleaseLocal('续租失败');
    end;
end;

procedure TFormLeaseLockClient.OnRelease(Sender: TPeerIO; Result_: TDFE);
var
  ok, remain, qlen, pos: Integer;
  token: Int64;
  nextHolder: string;
begin
  if Result_ = nil then
    begin
      FReleasing := False;
      Exit;
    end;
  FReleasing := False;
  ok := Result_.R.ReadInteger;
  token := Result_.R.ReadInt64;
  remain := Result_.R.ReadInteger;
  nextHolder := string(Result_.R.ReadString);
  pos := Result_.R.ReadInteger;
  qlen := Result_.R.ReadInteger;
  if ok = 1 then
    begin
      if nextHolder <> '' then
          Post(Format('已放手，锁交给了排在最前面的 %s（令牌 %d，队里还剩 %d）',
            [nextHolder, token, qlen]))
      else
          Post('已放手，锁空出来了');
    end
  else
      Post('放手被拒：令牌已经不是我的（说明期间被回收过）');
  ReleaseLocal('已放手');
end;

procedure TFormLeaseLockClient.ReleaseLocal(const why: string);
begin
  FHeld := False;
  FToken := 0;
  FExpire := 0;
  FQueuePos := 0;
  if FAuto and (FDone < FRounds) then
    begin
      FWant := True;
      { a short gap keeps the log readable and lets the next waiter actually
        get its turn instead of the same window grabbing it back }
      FNextAsk := GetTickCount + 180;
    end
  else
      FWant := False;
  if (not FAuto) and (why = '续租失败') then
      FWant := False;
end;

{ ---- critical section ------------------------------------------------- }

function TFormLeaseLockClient.CriticalBump(var Before: Integer): Integer;
var
  fs: TFileStream;
  buf: TBytes;
  s: string;
  u: UTF8String;
  v: Integer;
begin
  v := 0;
  if FileExists(FCounterPath) then
    begin
      fs := TFileStream.Create(FCounterPath, fmOpenRead or fmShareDenyNone);
      try
        SetLength(buf, fs.Size);
        if fs.Size > 0 then
            fs.ReadBuffer(buf[0], Length(buf));
      finally
        fs.Free;
      end;
      if Length(buf) > 0 then
        begin
          s := TEncoding.ASCII.GetString(buf);
          s := StringReplace(s, #0, '', [rfReplaceAll]);
          v := StrToIntDef(Trim(s), 0);
        end;
    end;
  Before := v;

  { The gap is the whole point: without the lock held, two processes read the
    same value here and one increment disappears. }
  Sleep(35);

  v := v + 1;
  s := IntToStr(v);
  fs := TFileStream.Create(FCounterPath, fmCreate);
  try
    { Length() of a UnicodeString is the character count, not the byte count.
      Writing that many bytes cuts every digit after the first one in half:
      "10" lands as "1" + #0 and the next reader sees 1.  Same trap as the
      resume log in 1485 - go through UTF8String, where Length() is bytes. }
    u := UTF8String(s);
    if Length(u) > 0 then
        fs.WriteBuffer(u[1], Length(u));
    FlushFileBuffers(fs.Handle);
  finally
    fs.Free;
  end;
  Result := v;
end;

procedure TFormLeaseLockClient.DoBumpAndRelease;
var
  v, before: Integer;
begin
  if FBusy then
      Exit;
  FBusy := True;
  try
    before := 0;
    v := CriticalBump(before);
    Inc(FBumps);
    Inc(FDone);
    Post(Format('临界区：%d → %d（令牌 %d，本轮第 %d/%d）',
      [before, v, FToken, FDone, FRounds]));
  finally
    FBusy := False;
  end;

  DoRelease;

  if FAuto and (FDone >= FRounds) then
    begin
      FAuto := False;
      FWant := False;
      Post(Format('自动循环跑完：%d 轮都进了临界区', [FDone]));
      Sleep(120);
      Post(Format('结束：共享计数 = %d', [StrToIntDef(Trim(ReadAllTextU8(FCounterPath)), 0)]));
      { Unattended runs are usually three or four instances fired off in a
        script; leaving their windows behind hides the next run's windows. }
      if FUnattended then
        begin
          Post('无人值守跑完，3 秒后自己关掉；要看现场请用 /rounds= 以外的参数起');
          Sleep(3000);
          Application.Terminate;
        end;
    end;
  RefreshUI(True);
end;

{ ---- buttons ---------------------------------------------------------- }

procedure TFormLeaseLockClient.BtnTakeClick(Sender: TObject);
begin
  if not FLinked then
    begin
      Post('还没连上：先点「连接」');
      Exit;
    end;
  FTtl := StrToIntDef(Trim(FEdTTL.Text), CDefaultTTLMs);
  FAuto := False;
  FWant := True;
  FQueuePos := 0;
  FNextAsk := GetTickCount;
  Post(Format('我要 %s（租约 %d ms），名字 %s', [LockName, FTtl, MyName]));
end;

procedure TFormLeaseLockClient.BtnRenewClick(Sender: TObject);
begin
  if not FHeld then
    begin
      Post('现在没拿着锁，续租无从谈起');
      Exit;
    end;
  DoRenew;
  Post('手动续租一次');
end;

procedure TFormLeaseLockClient.BtnReleaseClick(Sender: TObject);
begin
  FAuto := False;
  FWant := False;
  if not FHeld then
    begin
      Post('本来就没拿着');
      Exit;
    end;
  DoRelease;
end;

procedure TFormLeaseLockClient.BtnAutoClick(Sender: TObject);
begin
  if not FLinked then
    begin
      Post('还没连上：先点「连接」');
      Exit;
    end;
  FRounds := StrToIntDef(Trim(FEdRounds.Text), 20);
  if (FRounds <= 0) or (FRounds > 500) then
    begin
      Post('轮数要在 1..500 之间');
      Exit;
    end;
  FTtl := StrToIntDef(Trim(FEdTTL.Text), CDefaultTTLMs);
  if (FTtl < 1000) or (FTtl > 600000) then
    begin
      FTtl := CDefaultTTLMs;
      FEdTTL.Text := IntToStr(FTtl);
    end;
  FDone := 0;
  FAuto := True;
  FWant := True;
  FNextAsk := GetTickCount;
  Post(Format('自动循环开始：%d 轮，每轮 抢锁 → 加一 → 放手', [FRounds]));
end;

procedure TFormLeaseLockClient.BtnStopClick(Sender: TObject);
begin
  if not FAuto and not FWant and not FHeld then
    begin
      Post('现在没在跑');
      Exit;
    end;
  FAuto := False;
  FWant := False;
  Post(Format('手动停：已做 %d 轮', [FDone]));
  if FHeld then
      DoRelease;
end;

{ ---- timer / ui ------------------------------------------------------- }

procedure TFormLeaseLockClient.TimerTick(Sender: TObject);
var
  tk: Cardinal;
begin
  if FVM <> nil then
    begin
      { /diag=1 traces the two calls that can block the UI thread. A peer that
        dies mid-run used to freeze the window with nothing in the log, so the
        switch is what tells the two apart: the last "enter" without a "leave"
        is the call that never came back. }
      if FDiag then
          Post('diag: progress enter');
      FVM.Progress;
      if FDiag then
          Post('diag: progress leave');
      if BoolToStr(FVM.Connected, True) <> FLastLink then
        begin
          FLastLink := BoolToStr(FVM.Connected, True);
          Post('link state=' + FLastLink);
        end;
    end;
  if FDiag then
      Post('diag: drain enter');
  FLog.Drain;
  if FDiag then
      Post('diag: drain leave');

  tk := GetTickCount;
  { A request that never gets an answer used to leave FAskPending set forever,
    so one lost ask at connect time stopped the demo for good.  Retry after 2.5 s. }
  if FAskPending and (not FReleasing) and (tk - FAskAt > 2500) then
    begin
      FAskPending := False;
      FNextAsk := tk;
      Post('抢锁请求 2.5 s 没回音，重发一次');
    end;
  if FLinked and FWant and (not FHeld) and (not FBusy) and (tk >= FNextAsk) then
    begin
      FNextAsk := tk + CAskGapMs;
      DoAcquire;
    end;

  if FLinked and FHeld and (tk >= FNextRenew) and (not FBusy) then
    begin
      FNextRenew := tk + Cardinal(FTtl div 2);
      DoRenew;
    end;

  if tk - FLastUI >= 300 then
    begin
      FLastUI := tk;
      RefreshUI(False);
    end;
end;

procedure TFormLeaseLockClient.RefreshUI(Force: Boolean);
var
  remain: Int64;
  st: string;
  cur: Integer;
begin
  if FHeld then
    begin
      remain := MilliSecondsBetween(Now, FExpire);
      if remain < 0 then
          remain := 0;
      st := '持有中';
      FStatVals[1].Caption := '#' + IntToStr(FToken);
      FStatVals[2].Caption := Format('%.1f 秒', [remain / 1000]);
      FStatVals[3].Caption := Format('0 / %d', [FQueueLen]);
    end
  else if FWant and (FQueuePos > 0) then
    begin
      st := '排队中';
      FStatVals[1].Caption := '－';
      FStatVals[2].Caption := '－';
      FStatVals[3].Caption := Format('%d / %d', [FQueuePos, FQueueLen]);
    end
  else
    begin
      if not FLinked then
          st := '未连接'
      else
          st := '空闲';
      FStatVals[1].Caption := '－';
      FStatVals[2].Caption := '－';
      FStatVals[3].Caption := '－';
    end;
  FStatVals[0].Caption := st;

  cur := 0;
  if FileExists(FCounterPath) then
    begin
      try
        cur := StrToIntDef(Trim(ReadAllTextU8(FCounterPath)), 0);
      except
        cur := FShownCounter;
      end;
    end;
  FShownCounter := cur;

  FStatVals[4].Caption := IntToStr(FGot);
  FStatVals[5].Caption := IntToStr(FQueued);
  FStatVals[6].Caption := IntToStr(FFailed);
  FStatVals[7].Caption := IntToStr(FBumps);
  FStatVals[8].Caption := IntToStr(cur);

  if FHeld then
    begin
      FLamp.Brush.Color := clOk;
      FLamp.Pen.Color := clOk;
    end
  else if FWant then
    begin
      FLamp.Brush.Color := clWarn;
      FLamp.Pen.Color := clWarn;
    end
  else if FLinked then
    begin
      FLamp.Brush.Color := clAccent;
      FLamp.Pen.Color := clAccent;
    end
  else
    begin
      FLamp.Brush.Color := clIdle;
      FLamp.Pen.Color := clIdle;
    end;
  FState.Caption := Format('%s · %s', [st, MyName]);
  if FHeld then
      FState.Font.Color := clOk
  else if FWant then
      FState.Font.Color := clWarn
  else
      FState.Font.Color := clInkSoft;
end;

end.