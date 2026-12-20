{$mode delphi}{$H+}
unit _1485_ImageClientForm;

{ 1485 - image client, DOWNLOADER side.  Partner: 1484.

  One window plays two roles at once, and that is the point of the pair:

    - it is a *downloader*: asks the station for the block list, pulls blocks,
      checks every 64 KiB against the CRC the station published, and writes
      them into place only after they pass;
    - it is also a *seed*: once it holds blocks it opens its own little
      service and lets other downloaders take them, so a second window starts
      pulling from this one instead of from the station.

  Two channels are involved and they are deliberately different:

    main    c4-vm client (TC40_NoAuth_VM_Client) to 1484 - the same P2PVM
            double tunnel the whole line-up uses;
    peer    plain TZNet stable session (stableio) to another 1485.  A seed on
            a flaky link keeps its session; the transfer resumes instead of
            restarting.

  Disk side is "stable" in the boring sense: blocks land in a .part file, each
  one is followed by a buffer flush, and a .resume log records what survived.
  Killing the process mid-download and starting it again must continue from
  the last good block rather than from zero - that is the only honest way to
  demo a transfer that is really resumable.

  Contract with 1484: stream command 'Image', first field is the kind
  (0 list / 1 meta / 2 block / 3 register / 4 whohas / 5 ping / 6 stats).
  Peer channel: stream command 'blk', fields are image name and block index,
  answered by 1 + the raw block, or 0 when this seed does not have it. }

interface

uses
  Windows, SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4.VM,
  Z.UnicodeMixedLib, Z.MemoryStream,
  LCLType, SyncObjs, Math, Generics.Collections,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls,
  _1400_Kit, _1440_Page;

const
  CDefaultPort = 10420;
  CPeerPort = 10421;
  CBlockSize = 65536;
  CMaxBlocks = 256;

type
  TFormImageClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConn: TButton;
    FBtnDisc: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FImgHint: TLabel;
    FEdImage: TEdit;
    FEdDir: TEdit;
    FEdPeerPort: TEdit;
    FBtnStart: TButton;
    FBtnPause: TButton;
    FBtnSeed: TButton;
    FBar: TProgressBar;
    FProgText: TLabel;
    FStatLine: TLabel;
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
    FCard2Ctl3: TLabel;
    FCard2Ctl5: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FPeerViewBox: TPaintBox;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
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
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnPauseClick(Sender: TObject);
    procedure BtnSeedClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FVM: TC40_NoAuth_VM_Client;
    FPeerSrv: TPhysicsServer;
    FPeerStable: TZNet_StableServer;
    FPullCli: TPhysicsClient;
    FPullStable: TZNet_StableClient;
    FTimer: TTimer;
    FSeekBuf: TMS64;



    FPeerView: TRowList;

    FLinked: Boolean;
    FSeedOn: Boolean;
    FDownloading: Boolean;
    FBusy: Boolean;
    FLastReq: Cardinal;
    FLastUi: Cardinal;

    FImgName: string;
    FBlocks: Integer;
    FBlockSize: Integer;
    FCrc: array[0..CMaxBlocks - 1] of Cardinal;
    FHave: array[0..CMaxBlocks - 1] of Boolean;
    FHaveCount: Integer;
    FFromStation: Integer;
    FFromPeer: Integer;
    FBadBlocks: Integer;
    FRetries: Integer;
    FScanAt: Integer;

    FLocal: TFileStream;
    FPartPath: string;
    FFinalPath: string;
    FResumePath: string;
    FPeerName: string;
    FPeerPort: Integer;
    FPeerConnIdx: Integer;

    FPullAddr: string;
    FPullPort: Integer;

    FStartedAt: TDateTime;

    { 无人值守：命令行带 /host= /port= /peer= /dir= /img= 就自己连、自己开下。 }
    FAutoMode: Boolean;
    FAutoStage: Integer;
    FAutoAt: Cardinal;
    FListAsked: Boolean;
    FListTries: Integer;
    FLastReg: Cardinal;
    FMetaAt: Cardinal;
    FMetaTries: Integer;

    function GetSwitch(const Key: string): string;
    function IniValue(const Fn, Key, Def: string): string;

    procedure TimerTick(Sender: TObject);

    procedure cmd_Image(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Blk(Sender: TPeerIO; InData, OutData: TDFE);

    procedure DoAskList;
    procedure DoAskMeta;
    procedure AskWhoHas(Idx: Integer);
    procedure PullFromStation(Idx: Integer);
    procedure PullFromPeer(const Addr: string; Port, Idx: Integer);
    procedure RequestNext;

    procedure OnList(Sender: TPeerIO; Result_: TDFE);
    procedure OnMeta(Sender: TPeerIO; Result_: TDFE);
    procedure OnWhoHas(Sender: TPeerIO; Result_: TDFE);
    procedure OnStationBlock(Sender: TPeerIO; Result_: TDFE);
    procedure OnPeerBlock(Sender: TPeerIO; Result_: TDFE);
    procedure OnSayFail(Sender: TPeerIO; const Error: string);
    procedure PeerConnResult(const ok: Boolean);
    procedure AskPeerBlock(Idx: Integer);

    procedure AcceptBlock(Idx: Integer; p: PByte; Len: Integer; FromPeer: Boolean);
    procedure FailBlock(Idx: Integer; const Why: string);
    function LoadResume: Boolean;
    procedure AppendResume(Idx: Integer);
    procedure RegisterSelf;
    procedure FinishDownload;
    procedure RefreshStat;
    procedure Post(const s: string);
    procedure StartSeed;
    procedure StopSeed;
  public
  end;

var
  FormImageClient: TFormImageClient;

implementation

{ FPC has no System.IOUtils: the side log is appended by hand, UTF-8, so a
  redirected run and a clicked run leave the same file. }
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
{$R *.lfm}

function ReadBlockField(InData: TDFE; out p: PByte; out Len: Integer): Boolean;
var
  ms: TMS64;
begin
  Result := False;
  p := nil;
  Len := 0;
  ms := TMS64.Create;
  try
    InData.R.ReadStream(ms);
    Len := ms.Size;
    if Len <= 0 then
        Exit;
    GetMem(p, Len);
    Move(ms.Memory^, p^, Len);
    Result := True;
  finally
    DisposeObject(ms);
  end;
end;

procedure TFormImageClient.FormCreate(Sender: TObject);
var
  card: TCard;
  i: Integer;
begin
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + '_1485_ImageClient_store';
  FPeerName := Format('seed-%.4x', [GetTickCount and $FFFF]);
  FBlockSize := CBlockSize;
  FScanAt := 0;
  FPullPort := 0;
  FSeekBuf := TMS64.Create;
  for i := 0 to CMaxBlocks - 1 do
      FHave[i] := False;
  FLog := TLogPump.Create(FLogMemo);
  FPeerView := TRowList.CreateOn(FPeerViewBox, '供块没开：点「开放供块」让别人从我这里拿', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FBar := TProgressBar.Create(Self);
  FBar.Parent := FCard5Body;
  FBar.SetBounds(0, 6, 1040, 26);
  FBar.Min := 0;
  FBar.Max := 100;
  FBar.Position := 0;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 40;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshStat;
  Post('下载端已就绪：先连 1484 的服务，再选镜像开始下载');
end;

procedure TFormImageClient.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  StopSeed;
  if FPullStable <> nil then
    begin
      FPullStable.Disconnect;
      DisposeObject(FPullStable);
      FPullStable := nil;
    end;
  if FPullCli <> nil then
    begin
      DisposeObject(FPullCli);
      FPullCli := nil;
    end;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
  if FLocal <> nil then
      FreeAndNil(FLocal);
  if FSeekBuf <> nil then
      DisposeObject(FSeekBuf);
end;


procedure TFormImageClient.Post(const s: string);
var
  fn: string;
begin
  FLog.Post(s);
  { 无人值守时没人看界面，日志同时落一份到 exe 旁边，出问题好查。 }
  try
    { The suffix only carries the purpose; ExeSideFile prepends the exe base
      name so the file always matches the program that produced it. }
    fn := ExeSideFile('_log.txt');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss', Now) + '  ' + s);
  except
  end;
end;

function TFormImageClient.GetSwitch(const Key: string): string;
var
  i: Integer;
  s: string;
  head: string;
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

function TFormImageClient.IniValue(const Fn, Key, Def: string): string;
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

procedure TFormImageClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked then
      Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FState.Caption := '正在连接 …';
  FState.Font.Color := clWarn;

  // C4 builds its own tunnel engine from this global class; left at the default
  // it picks the backend whose handshake never finishes on this machine.
  C40_PhysicsClientClass := TPhysicsClient;
  FListAsked := False;
  FListTries := 0;
  FVM := TC40_NoAuth_VM_Client.Create('');
  { No auto-reconnect: the P2PVM client retries by itself from Progress once a
    link has been up, and that retry ends in the blocking Synapse connect, so a
    dead peer would freeze this window for seconds per tick (defect #10). The
    Connect button is the demo's reconnect path. }
  FVM.Client.AutomatedConnection := False;
  FVM.Connect(host, IntToStr(port), '');
  FLinked := True;
  FBtnConn.Enabled := False;
  FBtnDisc.Enabled := True;
  FLamp.Brush.Color := clWarn;
  FLamp.Pen.Color := clWarn;
  FState.Caption := Format('正在握手 %s:%d …', [host, port]);
  FState.Font.Color := clWarn;
  Post(Format('连接 %s:%d（c4-vm：TC40_NoAuth_VM_Client）', [host, port]));
end;

procedure TFormImageClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
      Exit;
  FDownloading := False;
  FBusy := False;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
  FLinked := False;
  FListAsked := False;
  FListTries := 0;
  FBtnConn.Enabled := True;
  FBtnDisc.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  Post('已断开主通道');
end;

procedure TFormImageClient.BtnStartClick(Sender: TObject);
var
  dir: string;
  i: Integer;
begin
  if not FLinked then
    begin
      Post('还没连上：先点「连接」');
      Exit;
    end;

  if FBlocks = 0 then
    begin
      FMetaTries := 0;
      FMetaAt := GetTickCount;
      FDownloading := True;
      DoAskMeta;
      Post('先向站里要清单，拿到之后自动开始');
      Exit;
    end;

  dir := Trim(FEdDir.Text);
  if ExtractFileDrive(dir) = '' then
      dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + dir;
  ForceDirectories(dir);

  FPartPath := IncludeTrailingPathDelimiter(dir) + '.' + FImgName + '.part';
  FFinalPath := IncludeTrailingPathDelimiter(dir) + FImgName;
  FResumePath := IncludeTrailingPathDelimiter(dir) + '.' + FImgName + '.resume';

  if FLocal <> nil then
      FreeAndNil(FLocal);
  FHaveCount := 0;
  for i := 0 to FBlocks - 1 do
      FHave[i] := False;

  if LoadResume then
      Post(Format('接着上次下：已经有 %d 块', [FHaveCount]));

  { fmCreate truncates.  Resuming with fmCreate wipes every block the resume
    log just vouched for, and the download then "finishes" with the front of
    the file full of zeros - CRC never notices because those blocks are never
    fetched again.  Reopen the existing .part instead. }
  if (FHaveCount > 0) and FileExists(FPartPath) then
    begin
      FLocal := TFileStream.Create(FPartPath, fmOpenReadWrite or fmShareDenyNone);
      if FLocal.Size < Int64(FBlocks) * FBlockSize then
          FLocal.Size := Int64(FBlocks) * FBlockSize;
      Post('沿用已有的 .part，前面的块不动');
    end
  else
    begin
      if FHaveCount > 0 then
        begin
          FHaveCount := 0;
          for i := 0 to FBlocks - 1 do
              FHave[i] := False;
          Post('续传记录还在，但 .part 不见了，这次从头下');
        end;
      FLocal := TFileStream.Create(FPartPath, fmCreate or fmShareDenyNone);
      FLocal.Size := Int64(FBlocks) * FBlockSize;
    end;

  FFromStation := 0;
  FFromPeer := 0;
  FBadBlocks := 0;
  FRetries := 0;
  FScanAt := 0;
  FDownloading := True;
  FBusy := False;
  FStartedAt := Now;
  FBtnStart.Enabled := False;
  FBtnPause.Enabled := True;
  Post(Format('开始下载 %s：%d 块，每块 %s', [FImgName, FBlocks, FmtBytes(FBlockSize)]));

  if not FSeedOn then
      StartSeed;
  RegisterSelf;
  RefreshStat;
end;

procedure TFormImageClient.BtnPauseClick(Sender: TObject);
begin
  if not FDownloading then
      Exit;
  FDownloading := False;
  FBtnStart.Enabled := True;
  FBtnPause.Enabled := False;
  Post('已暂停；已经落盘的块都在，随时可以接着下');
end;

procedure TFormImageClient.BtnSeedClick(Sender: TObject);
begin
  if FSeedOn then
      StopSeed
  else
      StartSeed;
end;

procedure TFormImageClient.StartSeed;
var
  port: Integer;
begin
  if FSeedOn then
      Exit;
  port := StrToIntDef(Trim(FEdPeerPort.Text), CPeerPort);
  if (port <= 0) or (port > 65535) then
    begin
      Post('供块端口不合法');
      Exit;
    end;
  { 这个端口要报给站里，别人才能来拿块；之前漏了赋值，站里一直记成 0。 }
  FPeerPort := port;

  { stableio: the seed is a physics server with the stable layer attached, so a
    downloader whose link blinks keeps the session and the transfer instead of
    failing.  The same handler has to be registered on both command tables -
    a stable session is hosted by its own server instance. }
  FPeerSrv := TPhysicsServer.Create;
  FPeerSrv.RegisterStream('blk').OnExecute := cmd_Blk;
  FPeerStable := FPeerSrv.StableIO;
  if FPeerStable <> nil then
      FPeerStable.RegisterStream('blk').OnExecute := cmd_Blk;

  if not FPeerSrv.StartService('0.0.0.0', Word(port)) then
    begin
      Post(Format('供块端口 %d 起不来（多半被占用）', [port]));
      FPeerStable := nil;
      DisposeObject(FPeerSrv);
      FPeerSrv := nil;
      Exit;
    end;

  FSeedOn := True;
  FBtnSeed.Caption := '关闭供块';
  Post(Format('供块已开放：0.0.0.0:%d（稳定会话，断了会自己接回）', [port]));
  RefreshStat;
end;

procedure TFormImageClient.StopSeed;
begin
  if not FSeedOn then
      Exit;
  FPeerStable := nil;
  if FPeerSrv <> nil then
    begin
      FPeerSrv.StopService;
      DisposeObject(FPeerSrv);
      FPeerSrv := nil;
    end;
  FSeedOn := False;
  FBtnSeed.Caption := '开放供块';
  Post('供块已关闭');
  RefreshStat;
end;

procedure TFormImageClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  autoIni: string;
begin
  if FVM <> nil then
      FVM.Progress;
  if FPeerSrv <> nil then
      FPeerSrv.Progress;
  if FPullStable <> nil then
      FPullStable.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  nowTick := GetTickCount;

  { 无人值守：带 /dir= 启动就自己连、自己开下。 }
  if FAutoStage = 0 then
    begin
      autoIni := ExeSideFile('_auto.ini');
      if FileExists(autoIni) then
        begin
          FAutoMode := True;
          FEdHost.Text := IniValue(autoIni, 'host', Trim(FEdHost.Text));
          FEdPort.Text := IniValue(autoIni, 'port', Trim(FEdPort.Text));
          FEdPeerPort.Text := IniValue(autoIni, 'peer', Trim(FEdPeerPort.Text));
          FEdDir.Text := IniValue(autoIni, 'dir', Trim(FEdDir.Text));
          FEdImage.Text := IniValue(autoIni, 'img', Trim(FEdImage.Text));
          Post(Format('无人值守（_1485_auto.ini）：%s:%s，镜像 %s，目录 %s，供块 %s',
            [Trim(FEdHost.Text), Trim(FEdPort.Text), Trim(FEdImage.Text),
             Trim(FEdDir.Text), Trim(FEdPeerPort.Text)]));
          FAutoStage := 1;
        end
      else if GetSwitch('dir') <> '' then
        begin
          FAutoMode := True;
          if GetSwitch('host') <> '' then
              FEdHost.Text := GetSwitch('host');
          if GetSwitch('port') <> '' then
              FEdPort.Text := GetSwitch('port');
          if GetSwitch('peer') <> '' then
              FEdPeerPort.Text := GetSwitch('peer');
          FEdDir.Text := GetSwitch('dir');
          if GetSwitch('img') <> '' then
              FEdImage.Text := GetSwitch('img');
          Post(Format('无人值守：%s:%s，镜像 %s，目录 %s，供块 %s',
            [Trim(FEdHost.Text), Trim(FEdPort.Text), Trim(FEdImage.Text),
             Trim(FEdDir.Text), Trim(FEdPeerPort.Text)]));
          FAutoStage := 1;
        end
      else
          FAutoStage := -1;
      FAutoAt := nowTick;
    end
  else if FAutoMode then
    begin
      if (FAutoStage = 1) and (nowTick - FAutoAt > 600) then
        begin
          FAutoStage := 2;
          FAutoAt := nowTick;
          BtnConnClick(nil);
        end
      else if (FAutoStage = 2) and FLinked and (nowTick - FAutoAt > 2500) then
        begin
          FAutoStage := 3;
          BtnStartClick(nil);
        end;
    end;

  { 清单只问一次：FListAsked 由 OnList 置位，问不到就最多补问 8 次。
    以前这个布尔量从头到尾没人置位，定时器每 1.2 秒重问一次，服务端每次都答，
    日志就被"站上有 N 个镜像"刷满、真正的连上结果反而看不见。 }
  if FLinked and (FBlocks = 0) and (not FDownloading) and (not FListAsked)
    and (FListTries < 8) and (nowTick - FLastReq > 1200) then
    begin
      FLastReq := nowTick;
      DoAskList;
    end;

  { 清单没回来就再要，最多 8 次（隧道刚连上时头一两个包可能丢）。 }
  if FDownloading and (FBlocks = 0) and (FImgName <> '') and (FMetaTries < 8)
    and (nowTick - FMetaAt > 1500) then
    begin
      FMetaAt := nowTick;
      Inc(FMetaTries);
      DoAskMeta;
    end;

  if FDownloading and (not FBusy) and (FLocal <> nil) and (nowTick - FLastReq > 20) then
    begin
      FLastReq := nowTick;
      RequestNext;
    end;

  { 每隔一分钟跟站里报一次「我还持着哪些块」，不然 120 秒后会被当掉线摘掉。 }
  if (FImgName <> '') and (FHaveCount > 0) and (nowTick - FLastReg > 60000) then
    begin
      FLastReg := nowTick;
      RegisterSelf;
    end;

  if nowTick - FLastUi >= 200 then
    begin
      FLastUi := nowTick;
      RefreshStat;
    end;
end;

procedure TFormImageClient.cmd_Image(Sender: TPeerIO; InData, OutData: TDFE);
begin

end;

procedure TFormImageClient.cmd_Blk(Sender: TPeerIO; InData, OutData: TDFE);
var
  nm: string;
  idx: Integer;
  fs: TFileStream;
  n: Int64;
begin
  nm := string(InData.R.ReadString);
  idx := InData.R.ReadInteger;
  if (nm <> FImgName) or (idx < 0) or (idx >= FBlocks) or (not FHave[idx]) then
    begin
      OutData.WriteInteger(0);
      Exit;
    end;

  fs := nil;
  try
    try
      if FileExists(FFinalPath) then
          fs := TFileStream.Create(FFinalPath, fmOpenRead or fmShareDenyNone)
      else if FileExists(FPartPath) then
          fs := TFileStream.Create(FPartPath, fmOpenRead or fmShareDenyNone)
      else
        begin
          OutData.WriteInteger(0);
          Exit;
        end;
      fs.Seek(Int64(idx) * FBlockSize, soBeginning);
      n := FBlockSize;
      if fs.Size - fs.Position < n then
          n := fs.Size - fs.Position;
      if n <= 0 then
        begin
          OutData.WriteInteger(0);
          Exit;
        end;
      FSeekBuf.Clear;
      FSeekBuf.CopyFrom(fs, n);
      OutData.WriteInteger(1);
      OutData.WriteStream(FSeekBuf, 0, n);
    except
      OutData.WriteInteger(0);
    end;
  finally
    if fs <> nil then
        fs.Free;
  end;
end;

procedure TFormImageClient.DoAskList;
var
  d: TDFE;
begin
  if FVM = nil then
      Exit;
  Inc(FListTries);
  d := TDFE.Create;
  d.WriteInteger(0);
  try
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Image', d, OnList);
  except
    on e: Exception do
        Post('要清单失败：' + e.Message);
  end;
end;

procedure TFormImageClient.DoAskMeta;
var
  d: TDFE;
  nm: string;
begin
  if FVM = nil then
      Exit;
  nm := Trim(FEdImage.Text);
  if nm = '' then
    begin
      FDownloading := False;
      Post('镜像名不能为空');
      Exit;
    end;
  FImgName := nm;
  d := TDFE.Create;
  d.WriteInteger(1);
  d.WriteString(nm);
  try
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Image', d, OnMeta);
  except
    on e: Exception do
        Post('要清单失败：' + e.Message);
  end;
end;

procedure TFormImageClient.AskWhoHas(Idx: Integer);
var
  d: TDFE;
begin
  if FVM = nil then
    begin
      FBusy := False;
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(4);
  d.WriteString(FImgName);
  d.WriteInteger(Idx);
  d.WriteString(FPeerName);
  FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Image', d, OnWhoHas);
end;

procedure TFormImageClient.RequestNext;
var
  i: Integer;
begin
  if FHaveCount >= FBlocks then
    begin
      FinishDownload;
      Exit;
    end;
  for i := FScanAt to FBlocks - 1 do
      if not FHave[i] then
        begin
          FScanAt := i;
          FBusy := True;
          AskWhoHas(i);
          Exit;
        end;
  for i := 0 to FScanAt - 1 do
      if not FHave[i] then
        begin
          FScanAt := i;
          FBusy := True;
          AskWhoHas(i);
          Exit;
        end;
  FBusy := True;
  FinishDownload;
end;

procedure TFormImageClient.PullFromStation(Idx: Integer);
var
  d: TDFE;
begin
  if FVM = nil then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(2);
  d.WriteString(FImgName);
  d.WriteInteger(Idx);
  FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Image', d, OnStationBlock);
end;

procedure TFormImageClient.PullFromPeer(const Addr: string; Port, Idx: Integer);
var
  d: TDFE;
begin
  if (FPullStable = nil) or (not SameText(Addr, FPullAddr)) or (Port <> FPullPort) then
    begin
      if FPullStable <> nil then
        begin
          FPullStable.Disconnect;
          DisposeObject(FPullStable);
          FPullStable := nil;
        end;
      if FPullCli <> nil then
        begin
          DisposeObject(FPullCli);
          FPullCli := nil;
        end;
      FPullCli := TPhysicsClient.Create;
      FPullStable := TZNet_StableClient.Create;
      FPullStable.OwnerIOClient := FPullCli;
      FPullStable.AutoProgressOwnerIOClient := True;
      FPullStable.AutomatedConnection := True;
      FPullAddr := Addr;
      FPullPort := Port;
      FPeerConnIdx := Idx;
      { FPC cannot hand a method to TOnState_P, which is a nested procedure type here.
        The peer sits on loopback and answers in milliseconds, so the connect is
        synchronous and the same result method runs either way. }
      if FPullStable.Connect(Addr, Word(Port)) then
          PeerConnResult(True)
      else
          PeerConnResult(False);
      FBusy := True;
      Exit;
    end;

  if (FPullStable <> nil) and FPullStable.Connected then
      AskPeerBlock(Idx)
  else
      PullFromStation(Idx);
end;

procedure TFormImageClient.OnList(Sender: TPeerIO; Result_: TDFE);
var
  n, i: Integer;
  nm, ttl: string;
  blocks, bs: Integer;
  all: string;
begin
  if Result_ = nil then
      Exit;
  FListAsked := True;
  n := Result_.R.ReadInteger;
  all := '';
  for i := 0 to n - 1 do
    begin
      nm := string(Result_.R.ReadString);
      ttl := string(Result_.R.ReadString);
      blocks := Result_.R.ReadInteger;
      bs := Result_.R.ReadInteger;
      if all <> '' then
          all := all + ' · ';
      all := all + Format('%s（%d 块）', [nm, blocks]);
    end;
  FImgHint.Caption := '镜像清单：' + all;
  FBadge.Caption := '已连上 · ' + IntToStr(n) + ' 个镜像';
  FBadge.Font.Color := clOk;
  FLamp.Brush.Color := clOk;
  FLamp.Pen.Color := clOk;
  FState.Caption := '已连上 1484';
  FState.Font.Color := clOk;
  Post(Format('已连上 1484：站上有 %d 个镜像，填好名字点「开始下载」', [n]));
end;

procedure TFormImageClient.OnMeta(Sender: TPeerIO; Result_: TDFE);
var
  ok, i: Integer;
  nm: string;
begin
  if Result_ = nil then
    begin
      FDownloading := False;
      Exit;
    end;
  ok := Result_.R.ReadInteger;
  if ok = 0 then
    begin
      FDownloading := False;
      Post(Format('站上没有镜像 %s', [FImgName]));
      Exit;
    end;
  nm := string(Result_.R.ReadString);
  FImgName := nm;
  FBlocks := Result_.R.ReadInteger;
  FBlockSize := Result_.R.ReadInteger;
  if FBlocks > CMaxBlocks then
      FBlocks := CMaxBlocks;
  for i := 0 to FBlocks - 1 do
      FCrc[i] := Cardinal(Result_.R.ReadInteger);
  Post(Format('清单到手：%s，%d 块 × %s', [FImgName, FBlocks, FmtBytes(FBlockSize)]));
  if FDownloading then
    begin
      FBlocks := FBlocks;
      BtnStartClick(nil);
    end;
end;

procedure TFormImageClient.OnWhoHas(Sender: TPeerIO; Result_: TDFE);
var
  n, i: Integer;
  addr, nm: string;
  port: Integer;
begin
  if Result_ = nil then
    begin
      FBusy := False;
      FailBlock(FScanAt, '问「谁有」没回话');
      Exit;
    end;
  n := Result_.R.ReadInteger;
  if n > 0 then
    begin
      addr := string(Result_.R.ReadString);
      port := Result_.R.ReadInteger;
      nm := string(Result_.R.ReadString);
      for i := 1 to n - 1 do
        begin
          Result_.R.ReadString;
          Result_.R.ReadInteger;
          Result_.R.ReadString;
        end;
      { 站里给的可能是自己（本机同一个端口），连自己没意义，直接找站里要。 }
      if (port = FPeerPort) and ((addr = '127.0.0.1') or (addr = '0.0.0.0')
        or SameText(addr, Trim(FEdHost.Text))) then
          PullFromStation(FScanAt)
      else
          PullFromPeer(addr, port, FScanAt);
    end
  else
      PullFromStation(FScanAt);
end;

procedure TFormImageClient.OnStationBlock(Sender: TPeerIO; Result_: TDFE);
var
  ok: Integer;
  p: PByte;
  len: Integer;
begin
  if Result_ = nil then
    begin
      FBusy := False;
      FailBlock(FScanAt, '站里没回话');
      Exit;
    end;
  ok := Result_.R.ReadInteger;
  if ok = 0 then
    begin
      FBusy := False;
      FailBlock(FScanAt, '站里说没有这块');
      Exit;
    end;
  if not ReadBlockField(Result_, p, len) then
    begin
      FBusy := False;
      FailBlock(FScanAt, '块是空的');
      Exit;
    end;
  try
    AcceptBlock(FScanAt, p, len, False);
  finally
    FreeMem(p);
  end;
end;

procedure TFormImageClient.OnPeerBlock(Sender: TPeerIO; Result_: TDFE);
var
  ok: Integer;
  p: PByte;
  len: Integer;
begin
  if Result_ = nil then
    begin
      FBusy := False;
      FailBlock(FScanAt, '种子没回话');
      Exit;
    end;
  ok := Result_.R.ReadInteger;
  if ok = 0 then
    begin
      FBusy := False;
      FailBlock(FScanAt, '种子说没有这块');
      Exit;
    end;
  if not ReadBlockField(Result_, p, len) then
    begin
      FBusy := False;
      FailBlock(FScanAt, '种子给的是空块');
      Exit;
    end;
  try
    AcceptBlock(FScanAt, p, len, True);
  finally
    FreeMem(p);
  end;
end;

procedure TFormImageClient.PeerConnResult(const ok: Boolean);
begin
  if ok then
    begin
      Post(Format('和种子 %s:%d 的稳定会话已建立', [FPullAddr, FPullPort]));
      AskPeerBlock(FPeerConnIdx);
    end
  else
    begin
      Post(Format('连不上种子 %s:%d，这一块回站里拿', [FPullAddr, FPullPort]));
      PullFromStation(FPeerConnIdx);
    end;
end;

procedure TFormImageClient.AskPeerBlock(Idx: Integer);
var
  d: TDFE;
begin
  if (FPullStable = nil) or (not FPullStable.Connected) then
    begin
      PullFromStation(Idx);
      Exit;
    end;
  d := TDFE.Create;
  d.WriteString(FImgName);
  d.WriteInteger(Idx);
  FPullStable.SendStreamCmdM('blk', d, OnPeerBlock);
end;
procedure TFormImageClient.OnSayFail(Sender: TPeerIO; const Error: string);
begin
  FBusy := False;
  FailBlock(FScanAt, '通道报错：' + Error);
end;

procedure TFormImageClient.AcceptBlock(Idx: Integer; p: PByte; Len: Integer;
  FromPeer: Boolean);
var
  crc: Cardinal;
begin
  if Len <> FBlockSize then
    begin
      FailBlock(Idx, Format('块长度不对：%d ≠ %d', [Len, FBlockSize]));
      Exit;
    end;
  crc := umlCRC32(p, Len);
  if crc <> FCrc[Idx] then
    begin
      Inc(FBadBlocks);
      FailBlock(Idx, Format('校验不对：%0.8x ≠ %0.8x', [crc, FCrc[Idx]]));
      Exit;
    end;
  if FLocal = nil then
      Exit;

  FLocal.Seek(Int64(Idx) * FBlockSize, soBeginning);
  FLocal.WriteBuffer(p^, Len);
  FlushFileBuffers(FLocal.Handle);

  if not FHave[Idx] then
    begin
      FHave[Idx] := True;
      Inc(FHaveCount);
      if FromPeer then
          Inc(FFromPeer)
      else
          Inc(FFromStation);
      AppendResume(Idx);
    end;
  FBusy := False;
  { Tell the station what we hold every so often, otherwise a later downloader
    never learns this window is a seed. }
  if (FHaveCount mod 8) = 0 then
      RegisterSelf;
  if FHaveCount >= FBlocks then
      FinishDownload;
end;

procedure TFormImageClient.FailBlock(Idx: Integer; const Why: string);
begin
  Inc(FRetries);
  Post(Format('第 %d 块没成：%s（第 %d 次重试）', [Idx, Why, FRetries]));
end;

function TFormImageClient.LoadResume: Boolean;
var
  fs: TFileStream;
  buf: TBytes;
  i, idx: Integer;
  acc: string;
  ch: AnsiChar;
begin
  Result := False;
  if not FileExists(FResumePath) then
      Exit;
  { Byte level on purpose: the resume log is plain ASCII, and TStringList
    would guess the encoding wrong for a file that has no BOM. }
  SetLength(buf, 0);
  fs := nil;
  try
    try
      fs := TFileStream.Create(FResumePath, fmOpenRead or fmShareDenyNone);
      SetLength(buf, fs.Size);
      if fs.Size > 0 then
          fs.ReadBuffer(buf[0], fs.Size);
    except
      SetLength(buf, 0);
    end;
  finally
    if fs <> nil then
        fs.Free;
  end;
  acc := '';
  for i := 0 to High(buf) do
    begin
      ch := AnsiChar(buf[i]);
      if (ch = #13) or (ch = #10) or (ch = #0) then
        begin
          idx := StrToIntDef(Trim(acc), -1);
          if (idx >= 0) and (idx < FBlocks) and (not FHave[idx]) then
            begin
              FHave[idx] := True;
              Inc(FHaveCount);
            end;
          acc := '';
        end
      else if (ch >= '0') and (ch <= '9') then
          acc := acc + Char(ch);
    end;
  idx := StrToIntDef(Trim(acc), -1);
  if (idx >= 0) and (idx < FBlocks) and (not FHave[idx]) then
    begin
      FHave[idx] := True;
      Inc(FHaveCount);
    end;
  Result := True;
end;

procedure TFormImageClient.AppendResume(Idx: Integer);
var
  fs: TFileStream;
  s: UTF8String;
begin
  fs := nil;
  try
    if FileExists(FResumePath) then
        fs := TFileStream.Create(FResumePath, fmOpenWrite or fmShareDenyNone)
    else
        fs := TFileStream.Create(FResumePath, fmCreate or fmShareDenyNone);
    fs.Seek(0, soEnd);
    { UTF8String of digits is one byte per char - Length() is the byte count
      there, unlike a UnicodeString where it is the character count. }
    s := UTF8String(IntToStr(Idx) + #13#10);
    if Length(s) > 0 then
        fs.WriteBuffer(s[1], Length(s));
    FlushFileBuffers(fs.Handle);
  finally
    if fs <> nil then
        fs.Free;
  end;
end;

procedure TFormImageClient.RegisterSelf;
var
  d: TDFE;
  i: Integer;
  parts: string;
  runStart: Integer;
  runEnd: Integer;

  procedure CloseRun;
  begin
    if parts <> '' then
        parts := parts + ',';
    if runStart = runEnd then
        parts := parts + IntToStr(runStart)
    else
        parts := parts + Format('%d-%d', [runStart, runEnd]);
    runStart := -1;
  end;

begin
  if FVM = nil then
      Exit;
  parts := '';
  runStart := -1;
  runEnd := -1;
  for i := 0 to FBlocks - 1 do
    begin
      if FHave[i] then
        begin
          if runStart < 0 then
            begin
              runStart := i;
              runEnd := i;
            end
          else
              runEnd := i;
        end
      else if runStart >= 0 then
          CloseRun;
    end;
  if runStart >= 0 then
      CloseRun;

  d := TDFE.Create;
  d.WriteInteger(3);
  d.WriteString(FPeerName);
  d.WriteString('127.0.0.1');
  d.WriteInteger(FPeerPort);
  d.WriteString(parts);
  FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Image', d, nil);
end;

procedure TFormImageClient.FinishDownload;
var
  ok: Boolean;
begin
  if FHaveCount < FBlocks then
      Exit;
  FDownloading := False;
  FBtnStart.Enabled := True;
  FBtnPause.Enabled := False;
  if FLocal <> nil then
    begin
      FLocal.Free;
      FLocal := nil;
    end;
  ok := True;
  if FileExists(FFinalPath) then
      DeleteFile(FFinalPath);
  if FileExists(FPartPath) then
      ok := RenameFile(FPartPath, FFinalPath);
  if FileExists(FResumePath) then
      DeleteFile(FResumePath);
  if ok then
      Post(Format('下载完成：%s（站里 %d 块、种子 %d 块，校验失败 %d）',
        [FFinalPath, FFromStation, FFromPeer, FBadBlocks]))
  else
      Post('下载完成，但改名失败（文件被别的程序占着？）');
  { Keep FImgName/FBlocks/FHave: the window is still a seed, and a second
    downloader will ask this one for blocks it already holds. }
  RegisterSelf;
  RefreshStat;
end;

procedure TFormImageClient.RefreshStat;
var
  pct: Integer;
  secs: Int64;
  s: string;
  rows: TArray<TRowItem>;
begin
  if FBlocks > 0 then
      pct := Round(FHaveCount * 100 / FBlocks)
  else
      pct := 0;
  FBar.Position := pct;
  if FBlocks > 0 then
      FProgText.Caption := Format('%d / %d 块（%d%%）  %s',
        [FHaveCount, FBlocks, pct, FImgName])
  else
      FProgText.Caption := '还没有开始';

  FStatLine.Caption := Format('来自站 %d 块 · 来自种子 %d 块 · 校验失败 %d 块 · 重试 %d 次',
    [FFromStation, FFromPeer, FBadBlocks, FRetries]);

  FStatVals[0].Caption := IntToStr(FHaveCount);
  FStatVals[1].Caption := IntToStr(FBlocks);
  FStatVals[2].Caption := IntToStr(FFromPeer);
  FStatVals[3].Caption := IntToStr(FBadBlocks);
  if FStartedAt > 0 then
    begin
      secs := Round((Now - FStartedAt) * SecsPerDay);
      FStatVals[4].Caption := Format('%d 分 %d 秒', [secs div 60, secs mod 60]);
    end
  else
      FStatVals[4].Caption := '－';

  if FSeedOn then
      s := Format('供块中 0.0.0.0:%d   我在这群里的名字：%s', [FPeerPort, FPeerName])
  else
      s := '供块没开';
  if FPullStable <> nil then
      s := s + '    对等通道：' + FPullAddr + ':' + IntToStr(FPullPort);
  SetLength(rows, 1);
  rows[0].Text := s;
  rows[0].Color := clInk;
  rows[0].Bold := False;
  FPeerView.SetRows(rows);
end;

end.