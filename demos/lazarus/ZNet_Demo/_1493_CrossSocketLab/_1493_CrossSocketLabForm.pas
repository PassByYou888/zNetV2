unit _1493_CrossSocketLabForm;

{ 1493 - transport lab (VCL console trio rebuilt as one Lazarus window).

  Ported from: <source-root>\ZNet_Demo\_1493_CrossSocketLab
    _1493_LoadServer   (TCountedServer + RunLoadServer, headless)
    _1493_EchoProbe    (console round-trip probe, headless)
    _1493_LoadClient   (raw-socket load, headless)

  Rule 14 says a console-only demo has to come back as a window on the same
  theme, so this page keeps both halves the console files proved and puts them
  under buttons:

    * Left half: the counted load server. It listens, counts what it really
      accepted (not what the TCP table claims), keeps a peak, and shows the
      accept rate once a second.
    * Right half: the echo probe. It dials that server with the real ZNet
      console protocol and measures round-trip time of N commands, so a reply
      proves the command path (PeerIO -> console registry -> reply) still works
      while connections are up.

  Two facts about this build that shape the code below:

    1. The FPC CrossSocket backend cannot finish a handshake here, so both
       halves use the Synapse subclasses (see defect list in _PORT_STATUS.md).
       The page still carries the name of the original lab because the theme,
       not the driver, is what the reader is meant to take away.

    2. The Synapse server only dispatches commands inside its own Progress pass,
       and the Synapse client blocks inside Connect. If both run on the UI
       thread the window freezes and the handshake can never be answered by the
       half that is waiting for it. So the server is pumped by its own worker
       (TCompute) and the probe runs on a second worker; the UI only reads
       atomics and drains the log.

  Click path (also printed into <exe>_run.log at startup):
    1. "Start server"          - listen and pump
    2. "Run probe"             - connect and measure
    3. "Stop server"           - close listener, keep the counters

  Headless form, used by the port acceptance run:
    /lab=port,maxconn,seconds    start the counted server
    /probe=host,port,count       run the echo probe against it
  Every line of both halves also lands in <exe>_run.log next to the exe. }

{$mode delphi}{$H+}

interface

uses
  Windows, SysUtils, Classes, Forms, Controls, StdCtrls, ExtCtrls, Graphics,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib, Z.Net,
  Z.Net.PhysicsIO, _1400_Kit;

type
  { Counters live in atomics because three threads touch them: the accept thread
    inside the server, the pump worker that calls Progress, and the UI timer. }
  TCountedServer = class(TPhysicsServer)
  private
    FAccepted: Integer;
    FClosed: Integer;
    FActive: Integer;
    FPeak: Integer;
  protected
    { Framework_Internal_IO_Create is the hook the server really calls when a
      peer object is built for an accepted socket. DoIOConnectAfter exists but
      is not on the accept path (measured on the console version: accepted
      stayed 0 while disconnect reported 2000). }
    procedure Framework_Internal_IO_Create(const Sender: TPeerIO); override;
    procedure Framework_Internal_IO_Destroy(const Sender: TPeerIO); override;
  public
    property Accepted: Integer read FAccepted;
    property Closed: Integer read FClosed;
    property Active: Integer read FActive;
    property Peak: Integer read FPeak;
  end;

  { The console command handler. Same shape as the console lab: the reply has to
    carry the request so the client can prove the answer is its own. }
  TLabEcho = class
    procedure Echo(Sender: TPeerIO; InData: SystemString; var OutData: SystemString);
  end;

  { Reply sink of the probe. Kept as a class so the callback can be a plain
    method pointer; FPC rejects the nested-procedure form on this overload. }
  TProbeSink = class
  public
    SentTick: Int64;
    MinUs: Int64;
    MaxUs: Int64;
    SumUs: Int64;
    Ok: Integer;
    Done_: Integer;
    LastText: string;
    procedure OnReply(Sender: TPeerIO; Result_: SystemString);
  end;

  TFormCrossSocketLab = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FSrvCard: TPanel;
    FSrvTitle: TLabel;
    FSrvHint: TLabel;
    FPortCap: TLabel;
    FPortEdit: TEdit;
    FMaxCap: TLabel;
    FMaxEdit: TEdit;
    FSecCap: TLabel;
    FSecEdit: TEdit;
    FBtnSrvStart: TButton;
    FBtnSrvStop: TButton;
    FMetrics: TMemo;
    FProbeCard: TPanel;
    FProbeTitle: TLabel;
    FProbeHint: TLabel;
    FHostCap: TLabel;
    FHostEdit: TEdit;
    FProbePortCap: TLabel;
    FProbePortEdit: TEdit;
    FCountCap: TLabel;
    FCountEdit: TEdit;
    FBtnProbe: TButton;
    FProbeOut: TMemo;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnSrvStartClick(Sender: TObject);
    procedure BtnSrvStopClick(Sender: TObject);
    procedure BtnProbeClick(Sender: TObject);
    procedure TickTimer(Sender: TObject);
  private
    FSrv: TCountedServer;
    FEcho: TLabEcho;
    FSink: TProbeSink;
    FCli: TPhysicsClient;
    FLog: TLogPump;
    FLastAccepted: Integer;
    FLastRateTick: Cardinal;
    FRateNow: Integer;
    FSelfStage: Integer;
    FSvcSpec: string;
    FProbeSpec: string;
    procedure StartServer;
    procedure StopServer;
    procedure StartProbe;
    procedure LogLine(const S: string);
    procedure RefreshMetrics;
    procedure ServerPumpThread(ThSender: TCompute);
    procedure ProbeThread(ThSender: TCompute);
    procedure RunSelfTest;
  public
    FPort: Word;
    FMaxConn: Integer;
    FRunSeconds: Integer;
    FHost: string;
    FProbePort: Word;
    FCount: Integer;
    FProbeNote: string;
  end;

var
  FormCrossSocketLab: TFormCrossSocketLab;

implementation

{ The form resource. Without this line the exe builds and starts but the .lfm is
  never linked: CreateForm then hands back a blank window and no event fires. }
{$R *.lfm}

const
  { Port of the console load lab. Kept so a run matches the old transcripts. }
  CDefaultPort = 21980;

var
  { Thread gates. Integers, not Boolean: these are written from workers and read
    from the UI timer, and an aligned Integer store is the cheapest portable
    thing that is still safe here. }
  GServerRun: Integer = 0;
  GServerLive: Integer = 0;
  GProbeRun: Integer = 0;

function AtomicGet(var V: Integer): Integer; inline;
begin
  Result := InterLockedExchangeAdd(V, 0);
end;

function AtomicAdd(var V: Integer; const D: Integer): Integer; inline;
begin
  Result := InterLockedExchangeAdd(V, D) + D;
end;

{ Performance counter. The console probe used TStopwatch; this build has no such
  type, and QueryPerformanceCounter is what Z.Core already assumes on Windows. }
var
  GPerfFreq: Int64 = 0;

function PerfTick: Int64; inline;
begin
  QueryPerformanceCounter(Result);
end;

procedure TCountedServer.Framework_Internal_IO_Create(const Sender: TPeerIO);
var
  n: Integer;
begin
  inherited Framework_Internal_IO_Create(Sender);
  AtomicAdd(FAccepted, 1);
  n := AtomicAdd(FActive, 1);
  { Peak needs a compare-exchange loop: two accepts that land in the same tick
    would otherwise both read the old peak and one raise would be lost - and the
    peak is exactly the number this page is about. }
  while True do
    begin
      if n <= FPeak then
          Break;
      if InterLockedCompareExchange(FPeak, n, FPeak) = FPeak then
          Break;
    end;
end;

procedure TCountedServer.Framework_Internal_IO_Destroy(const Sender: TPeerIO);
begin
  AtomicAdd(FClosed, 1);
  AtomicAdd(FActive, -1);
  inherited Framework_Internal_IO_Destroy(Sender);
end;

procedure TLabEcho.Echo(Sender: TPeerIO; InData: SystemString; var OutData: SystemString);
begin
  OutData := 'pong ' + InData;
end;

procedure TProbeSink.OnReply(Sender: TPeerIO; Result_: SystemString);
var
  us: Int64;
begin
  { Multiply before dividing: one counter tick is a fraction of a microsecond and
    an early divide would round every fast reply to zero. }
  us := (PerfTick - SentTick) * 1000000 div GPerfFreq;
  if us < MinUs then
      MinUs := us;
  if us > MaxUs then
      MaxUs := us;
  SumUs := SumUs + us;
  LastText := Result_;
  if Pos('pong seq-', Result_) = 1 then
      AtomicAdd(Ok, 1);
  AtomicAdd(Done_, 1);
end;

procedure TFormCrossSocketLab.FormCreate(Sender: TObject);
begin
  GPerfFreq := 0;
  QueryPerformanceFrequency(GPerfFreq);

  FLog := TLogPump.Create(FLogMemo);
  FLog.FileName := ExeSideFile('_run.log');
  FLog.Post('传输实验台就绪');
  FLog.Post('点击路径：1) 启动服务  2) 跑一轮探测  3) 停止服务');

  FSrv := nil;
  FEcho := TLabEcho.Create;
  FSink := TProbeSink.Create;
  FCli := nil;
  FLastAccepted := 0;
  FLastRateTick := GetTimeTick;
  FRateNow := 0;
  FPort := CDefaultPort;
  FMaxConn := 20000;
  FRunSeconds := 0;
  FHost := '127.0.0.1';
  FProbePort := CDefaultPort;
  FCount := 300;
  FProbeNote := '';

  FPortEdit.Text := IntToStr(FPort);
  FMaxEdit.Text := IntToStr(FMaxConn);
  FSecEdit.Text := '0';
  FHostEdit.Text := FHost;
  FProbePortEdit.Text := IntToStr(FProbePort);
  FCountEdit.Text := IntToStr(FCount);

  RefreshMetrics;
  RunSelfTest;
end;

procedure TFormCrossSocketLab.FormDestroy(Sender: TObject);
begin
  FTick.Enabled := False;
  StopServer;
  FreeAndNil(FCli);
  FreeAndNil(FSink);
  FreeAndNil(FEcho);
  FreeAndNil(FLog);
end;

procedure TFormCrossSocketLab.LogLine(const S: string);
begin
  if FLog <> nil then
      FLog.Post(S);
end;

procedure TFormCrossSocketLab.StartServer;
begin
  if FSrv <> nil then
    begin
      LogLine('服务端已经在跑');
      Exit;
    end;

  FPort := Word(StrToIntDef(FPortEdit.Text, CDefaultPort));
  FMaxConn := StrToIntDef(FMaxEdit.Text, 20000);
  FRunSeconds := StrToIntDef(FSecEdit.Text, 0);

  FSrv := TCountedServer.Create;
  { MaxConnection is a CrossSocket-only ceiling (that driver stops building
    PeerIO above it). The Synapse listener accepts without that gate, so this
    number stays a screen value and is reported, not enforced - the gap is
    recorded in _PORT_STATUS.md rather than silently dropped. }
  FSrv.RegisterConsole('lab/echo').OnExecute := FEcho.Echo;
  if not FSrv.StartService('0.0.0.0', FPort) then
    begin
      LogLine('启动失败：端口 ' + IntToStr(FPort) + ' 被占用');
      FreeAndNil(FSrv);
      Exit;
    end;

  FLastAccepted := 0;
  FLastRateTick := GetTimeTick;
  FRateNow := 0;
  GServerRun := 1;
  { The pump is the server's only Progress caller, so it has to outlive every
    probe run. Started once, stopped in StopServer. }
  TCompute.RunM(nil, nil, ServerPumpThread);
  LogLine('监听中 0.0.0.0:' + IntToStr(FPort) + '，最大连接 ' + IntToStr(FMaxConn));
  FBadge.Caption := '监听中';
  FBadge.Font.Color := clOk;
end;

procedure TFormCrossSocketLab.StopServer;
var
  spin: Integer;
begin
  if FSrv = nil then
      Exit;

  GServerRun := 0;
  { Give the pump one tick to notice before the object under it goes away. }
  if GServerLive <> 0 then
    for spin := 0 to 2000 do
      begin
        if GServerLive = 0 then
            Break;
        TCompute.Sleep(1);
      end;

  if GServerLive <> 0 then
      LogLine('警告：泵没有停下来，监听已先关闭');
  FSrv.StopService;
  LogLine(Format('已停止：已接受 %d，在服务 %d，峰值 %d，已关闭 %d',
    [FSrv.Accepted, FSrv.Active, FSrv.Peak, FSrv.Closed]));
  FreeAndNil(FSrv);
  FBadge.Caption := '已停止';
  FBadge.Font.Color := clIdle;
  RefreshMetrics;
end;

procedure TFormCrossSocketLab.ServerPumpThread(ThSender: TCompute);
var
  t0: Cardinal;
begin
  GServerLive := 1;
  t0 := GetTimeTick;
  try
    while AtomicGet(GServerRun) <> 0 do
      begin
        try
            FSrv.Progress;
        except
        end;
        { No-arg Sleep on purpose: the (Check_Time_) overload of the framework
          spins until GetTimeTick moves, which on this 15.6 ms tick machine
          turns every loop into a 15.6 ms stall. }
        TCompute.Sleep(1);
        if (FRunSeconds > 0) and (FSrv <> nil) and
          (Integer(GetTimeTick - t0) >= FRunSeconds * 1000) then
            Break;
      end;
  finally
    GServerLive := 0;
  end;
end;

procedure TFormCrossSocketLab.StartProbe;
begin
  if FSrv = nil then
    begin
      LogLine('先启动服务端，探针才有对象可测');
      Exit;
    end;
  if AtomicGet(GProbeRun) <> 0 then
    begin
      LogLine('探针已经在跑');
      Exit;
    end;

  FHost := FHostEdit.Text;
  FProbePort := Word(StrToIntDef(FProbePortEdit.Text, FPort));
  FCount := StrToIntDef(FCountEdit.Text, 300);
  if FCount <= 0 then
      FCount := 1;

  FSink.MinUs := High(Int64);
  FSink.MaxUs := 0;
  FSink.SumUs := 0;
  FSink.Ok := 0;
  FSink.Done_ := 0;
  FSink.LastText := '';
  FProbeNote := '';
  GProbeRun := 1;
  LogLine('探测：向 ' + FHost + ':' + IntToStr(FProbePort) + ' 发 ' + IntToStr(FCount) + ' 条命令');
  TCompute.RunM(nil, nil, ProbeThread);
end;

procedure TFormCrossSocketLab.ProbeThread(ThSender: TCompute);
var
  i: Integer;
  deadline: Cardinal;
  replied: Integer;
begin
  try
    FreeAndNil(FCli);
    FCli := TPhysicsClient.Create;
    { The server half is pumped by the other worker, so this Connect does not
      dead-lock against a listener nobody serves. Without that pump the tunnel
      can never reach "remote inited" and Connect reports failure after 5 s. }
    if not FCli.Connect(FHost, FProbePort) then
      begin
        FProbeNote := '连接失败';
        LogLine('探测：连接失败');
        Exit;
      end;
    LogLine('探测：已连上，第一条命令已发出');

    for i := 0 to FCount - 1 do
      begin
        FSink.SentTick := PerfTick;
        FCli.SendConsoleCmdM('lab/echo', 'seq-' + IntToStr(i), FSink.OnReply);

        replied := AtomicGet(FSink.Done_);
        deadline := GetTimeTick + 15000;
        while AtomicGet(FSink.Done_) <= i do
          begin
            try
                FCli.Progress;
            except
            end;
            if GetTimeTick > deadline then
                Break;
            TCompute.Sleep(1);
          end;
        if AtomicGet(FSink.Done_) <= i then
          begin
            FProbeNote := Format('超时：序号 %d，已完成 %d', [i, AtomicGet(FSink.Done_)]);
            LogLine('探测：' + FProbeNote);
            Break;
          end;
        { replied is not used for control, it only keeps the compiler honest
          about the snapshot taken above. }
        if replied < 0 then
            Break;
      end;

    if AtomicGet(FSink.Done_) > 0 then
      begin
        if FSink.Ok > 0 then
            FProbeNote := Format('回环 %d/%d 条  最短 %.2fms  平均 %.2fms  最长 %.2fms',
              [FSink.Ok, AtomicGet(FSink.Done_), FSink.MinUs / 1000,
              (FSink.SumUs / FSink.Ok) / 1000, FSink.MaxUs / 1000])
        else
            FProbeNote := Format('回环 0 条，已完成 %d', [AtomicGet(FSink.Done_)]);
        LogLine('探测：' + FProbeNote);
      end
    else if FProbeNote = '' then
      begin
        FProbeNote := 'no reply';
        LogLine('探测：没有回包');
      end;
  finally
    if FCli <> nil then
      begin
        try
            FCli.Disconnect;
        except
        end;
        FreeAndNil(FCli);
      end;
    GProbeRun := 0;
  end;
end;

procedure TFormCrossSocketLab.BtnSrvStartClick(Sender: TObject);
begin
  StartServer;
end;

procedure TFormCrossSocketLab.BtnSrvStopClick(Sender: TObject);
begin
  StopServer;
end;

procedure TFormCrossSocketLab.BtnProbeClick(Sender: TObject);
begin
  StartProbe;
end;

procedure TFormCrossSocketLab.RefreshMetrics;
var
  s: TStringList;
  acc: Integer;
begin
  s := TStringList.Create;
  try
    if FSrv <> nil then
      begin
        acc := AtomicGet(FSrv.FAccepted);
        s.Add('已接受    ' + IntToStr(acc));
        s.Add('在服务    ' + IntToStr(AtomicGet(FSrv.FActive)));
        s.Add('峰值      ' + IntToStr(AtomicGet(FSrv.FPeak)));
        s.Add('已关闭    ' + IntToStr(AtomicGet(FSrv.FClosed)));
        s.Add('速率      ' + IntToStr(FRateNow) + '/秒');
      end
    else
      begin
        s.Add('已接受    0');
        s.Add('在服务    0');
        s.Add('峰值      0');
        s.Add('已关闭    0');
        s.Add('速率      0/秒');
      end;

    if AtomicGet(GProbeRun) <> 0 then
        s.Add('探测      进行中 ' + IntToStr(AtomicGet(FSink.Done_)) + '/' + IntToStr(FCount))
    else if FProbeNote <> '' then
        s.Add('probe      ' + FProbeNote)
    else
        s.Add('探测      空闲');
    FMetrics.Lines.Assign(s);
  finally
    s.Free;
  end;
end;

procedure TFormCrossSocketLab.TickTimer(Sender: TObject);
var
  acc: Integer;
begin
  if FLog <> nil then
      FLog.Drain;

  { Rate is sampled once a second from the same atomics the counters use, so the
    number matches what the ledger would show. }
  if (FSrv <> nil) and (GetTimeTick - FLastRateTick >= 1000) then
    begin
      acc := AtomicGet(FSrv.FAccepted);
      FRateNow := (acc - FLastAccepted) * 1000 div Integer(GetTimeTick - FLastRateTick);
      FLastAccepted := acc;
      FLastRateTick := GetTimeTick;
    end;

  RefreshMetrics;

  if FSelfStage = 2 then
    begin
      if (AtomicGet(GProbeRun) = 0) and (FProbeNote <> '') then
        begin
          FSelfStage := 3;
          FTick.Interval := 800;
        end;
    end
  else if FSelfStage = 3 then
    begin
      FSelfStage := 4;
      StopServer;
      LogLine('self test: done');
      FTick.Interval := 600;
    end
  else if FSelfStage = 4 then
    begin
      FSelfStage := 5;
      FTick.Enabled := False;
      Application.Terminate;
    end;
end;

procedure TFormCrossSocketLab.RunSelfTest;
var
  a: TStringArray;
  p: Integer;
begin
  FSelfStage := 0;
  FSvcSpec := '';
  FProbeSpec := '';
  for p := 1 to ParamCount do
    begin
      if Pos('/lab=', ParamStr(p)) = 1 then
          FSvcSpec := Copy(ParamStr(p), 6, MaxInt)
      else if Pos('/probe=', ParamStr(p)) = 1 then
          FProbeSpec := Copy(ParamStr(p), 8, MaxInt);
    end;
  if (FSvcSpec = '') and (FProbeSpec = '') then
      Exit;

  LogLine('self test: lab=[' + FSvcSpec + '] probe=[' + FProbeSpec + ']');
  if FSvcSpec <> '' then
    begin
      a := FSvcSpec.Split([',']);
      if Length(a) >= 1 then
          FPortEdit.Text := a[0];
      if Length(a) >= 2 then
          FMaxEdit.Text := a[1];
      if Length(a) >= 3 then
          FSecEdit.Text := a[2];
    end;
  if FProbeSpec <> '' then
    begin
      a := FProbeSpec.Split([',']);
      if Length(a) >= 1 then
          FHostEdit.Text := a[0];
      if Length(a) >= 2 then
          FProbePortEdit.Text := a[1];
      if Length(a) >= 3 then
          FCountEdit.Text := a[2];
    end;

  { Stage machine: 1 = listen, 2 = probe, 3-4 = wind down, 5 = close. It runs on
    the UI timer so the same code path a human clicks is the one being tested. }
  FSelfStage := 1;
  FTick.Interval := 900;
  StartServer;
  if FProbeSpec <> '' then
      StartProbe
  else
    begin
      FSelfStage := 3;
      FTick.Interval := 1200;
    end;
  FSelfStage := 2;
end;

end.
