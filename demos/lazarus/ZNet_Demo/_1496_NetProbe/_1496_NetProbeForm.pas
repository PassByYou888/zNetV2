unit _1496_NetProbeForm;

{ 1496 - loopback probe, rebuilt as a window.

  Ported from: <source-root>\ZNet_Demo\_1496_NetProbe\_1496_NetProbe.dpr (console only).

  The console original answers one question: after the cipher handshake, can a
  plain stream command still travel both ways between a physics server and a
  physics client that live in the same process? That question is worth a window
  because everything it touches - registration of a stream command, the reply
  path, the byte counters of both halves - is what every higher level demo in
  this family silently relies on.

  Shape of a run:
    * the server registers one stream command, "probe", and answers "pong";
    * the client dials it, waits for "remote inited", then sends one probe and
      repeats every four seconds up to five times;
    * after each beat both sides' byte counters are printed, which is how the
      reader sees that traffic really moved and did not come from a cached
      reply;
    * the run is bounded, so a scripted acceptance run cannot leave a zombie
      behind.

  Click path (also printed into <exe>_run.log at startup):
    1. "Start loopback"  - listen, dial, probe
    2. "Stop"            - close both halves and keep the counters
  Headless: /loop=port,seconds  starts it and closes the window when done. }

{$mode delphi}{$H+}

interface

uses
  Windows, SysUtils, Classes, SyncObjs, Forms, Controls, StdCtrls, ExtCtrls, Graphics,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, _1400_Kit;

type
  { Both halves of the probe. Everything here runs inside the worker; the UI only
    reads the counters after the fact, so no field of this class is touched from
    two threads at once except the statistics of the framework objects, which is
    why those go through atomics on the way to the screen. }
  TProbeWorker = class
  public
    procedure OnServerExec(Sender: TPeerIO; InData, OutData: TDFE);
    procedure OnClientResult(Sender: TPeerIO; Result_: TDFE);
  end;

  TFormNetProbe = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCard: TPanel;
    FCardTitle: TLabel;
    FHint: TLabel;
    FPortCap: TLabel;
    FPortEdit: TEdit;
    FSecCap: TLabel;
    FSecEdit: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FCounters: TMemo;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure TickTimer(Sender: TObject);
  private
    FSrv: TPhysicsServer;
    FCli: TPhysicsClient;
    FWorker: TProbeWorker;
    FLog: TLogPump;
    FSelfStage: Integer;
    FLoopSpec: string;
    procedure StartLoop;
    procedure StopLoop;
    procedure LoopThread(ThSender: TCompute);
    procedure ServerPumpThread(ThSender: TCompute);
    procedure RefreshCounters;
    procedure LogLine(const S: string);
    procedure RunSelfTest;
  public
    FPort: Word;
    FSeconds: Integer;
  end;

var
  FormNetProbe: TFormNetProbe;

implementation

{ The form resource. Without this directive the exe builds and runs but the .lfm
  is never linked, so CreateForm hands back a blank window and no event fires. }
{$R *.lfm}

const
  { Same port as the console probe, so an old transcript still lines up. }
  CDefaultPort = 10341;

var
  { Worker gates. Integer on purpose: the pump reads them from another thread. }
  GLoopRun: Integer = 0;
  GLoopLive: Integer = 0;
  GServerRun: Integer = 0;
  GServerLive: Integer = 0;
  GRemoteInited: Integer = 0;
  GProbesSent: Integer = 0;
  GProbesBack: Integer = 0;
  GLastReply: string = '';
  { Guards GLastReply: the worker writes it, the UI timer reads it, and a managed
    string cannot be shared that way without a lock. }
  GReplyLock: TCriticalSection = nil;

function AtomicGet(var V: Integer): Integer; inline;
begin
  Result := InterLockedExchangeAdd(V, 0);
end;

procedure TProbeWorker.OnServerExec(Sender: TPeerIO; InData, OutData: TDFE);
begin
  { Same reply shape as the console probe: the answer names itself so the client
    can tell its own response from a stray packet. }
  OutData.WriteString('pong');
end;

procedure TProbeWorker.OnClientResult(Sender: TPeerIO; Result_: TDFE);
var
  s: string;
begin
  s := '';
  try
    if Result_ <> nil then
        s := Result_.Reader.ReadString;
  except
    on E: Exception do
        s := '<raise ' + E.ClassName + '>';
  end;
  if GReplyLock <> nil then
      GReplyLock.Enter;
  try
    GLastReply := s;
  finally
    if GReplyLock <> nil then
        GReplyLock.Leave;
  end;
  InterLockedExchangeAdd(GProbesBack, 1);
end;

function MakeProbeData: TDFE;
begin
  { The console probe sent one string, "hi", and expected "pong" back. Keep the
    payload identical so an old transcript still lines up with a new run. }
  Result := TDFE.Create;
  Result.WriteString('hi');
end;

procedure TFormNetProbe.FormCreate(Sender: TObject);
begin
  GReplyLock := TCriticalSection.Create;
  FLog := TLogPump.Create(FLogMemo);
  FLog.FileName := ExeSideFile('_run.log');
  FLog.Post('回环探针就绪');
  FLog.Post('点击路径：1) 起回环  2) 停');

  FWorker := TProbeWorker.Create;
  FSrv := nil;
  FCli := nil;
  FPort := CDefaultPort;
  FSeconds := 24;
  FPortEdit.Text := IntToStr(FPort);
  FSecEdit.Text := IntToStr(FSeconds);

  RefreshCounters;
  RunSelfTest;
end;

procedure TFormNetProbe.FormDestroy(Sender: TObject);
begin
  FTick.Enabled := False;
  StopLoop;
  FreeAndNil(FWorker);
  FreeAndNil(FLog);
  FreeAndNil(GReplyLock);
end;

procedure TFormNetProbe.LogLine(const S: string);
begin
  if FLog <> nil then
      FLog.Post(S);
end;

procedure TFormNetProbe.StartLoop;
begin
  if AtomicGet(GLoopRun) <> 0 then
    begin
      LogLine('已经在跑了');
      Exit;
    end;

  FPort := Word(StrToIntDef(FPortEdit.Text, CDefaultPort));
  FSeconds := StrToIntDef(FSecEdit.Text, 24);

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterStream('probe').OnExecute := FWorker.OnServerExec;
  if not FSrv.StartService('127.0.0.1', FPort) then
    begin
      LogLine('端口 ' + IntToStr(FPort) + ' 监听失败');
      FreeAndNil(FSrv);
      Exit;
    end;
  LogLine('已监听 127.0.0.1:' + IntToStr(FPort));

  GRemoteInited := 0;
  GProbesSent := 0;
  GProbesBack := 0;
  GLastReply := '';
  GServerRun := 1;
  { Two workers, not one: a Synapse client blocks inside Connect until the
    handshake answer arrives, and that answer can only be produced by the servers
    own Progress pass. Pumping both from one thread would dead-lock the pair, so
    the listener gets a pump of its own and the probe gets the other. }
  TCompute.RunM(nil, nil, ServerPumpThread);
  GLoopRun := 1;
  { The client half is created inside the worker: it blocks in Connect, and both
    halves are pumped from that same thread, which is exactly the shape the
    console probe had. Doing it on the UI thread would starve the listener that
    has to answer the handshake. }
  TCompute.RunM(nil, nil, LoopThread);
  FBadge.Caption := '运行中';
  FBadge.Font.Color := clOk;
end;

procedure TFormNetProbe.StopLoop;
var
  spin: Integer;
begin
  if (FSrv = nil) and (FCli = nil) then
      Exit;
  GLoopRun := 0;
  GServerRun := 0;
  for spin := 0 to 8000 do
    begin
      if (AtomicGet(GLoopLive) = 0) and (AtomicGet(GLoopRun) = 0) then
          Break;
      TCompute.Sleep(1);
    end;
  for spin := 0 to 4000 do
    begin
      if GServerLive = 0 then
          Break;
      TCompute.Sleep(1);
    end;
  if FSrv <> nil then
    begin
      FSrv.StopService;
      FreeAndNil(FSrv);
    end;
  FCli := nil;
  FBadge.Caption := '已停止';
  FBadge.Font.Color := clIdle;
  RefreshCounters;
end;

procedure TFormNetProbe.ServerPumpThread(ThSender: TCompute);
begin
  GServerLive := 1;
  try
    while AtomicGet(GServerRun) <> 0 do
      begin
        try
            FSrv.Progress;
        except
        end;
        TCompute.Sleep(1);
      end;
  finally
    GServerLive := 0;
  end;
end;

procedure TFormNetProbe.LoopThread(ThSender: TCompute);
var
  sent: Boolean;
  t0, nextBeat: Cardinal;
  beats: Integer;
  s: string;
begin
  GLoopLive := 1;
  sent := False;
  beats := 0;
  t0 := GetTimeTick;
  nextBeat := t0;
  try
    FCli := TPhysicsClient.Create;
    try
      if not FCli.Connect('127.0.0.1', FPort) then
        begin
          LogLine('连接失败');
          Exit;
        end;
      LogLine('已连上，等对端就绪');

      while AtomicGet(GLoopRun) <> 0 do
        begin
          { The server runs on its own pump; only the client is advanced here. }
          try
              FCli.Progress;
          except
          end;

          if (not sent) and FCli.RemoteInited then
            begin
              sent := True;
              InterLockedExchangeAdd(GRemoteInited, 1);
              InterLockedExchangeAdd(GProbesSent, 1);
              LogLine('对端就绪，发出第一条探针');
              FCli.SendStreamCmdM('probe', MakeProbeData, FWorker.OnClientResult);
              nextBeat := GetTimeTick;
            end
          else if sent and (GetTimeTick - nextBeat > 4000) and (beats < 5) then
            begin
              nextBeat := GetTimeTick;
              Inc(beats);
              InterLockedExchangeAdd(GProbesSent, 1);
              LogLine(Format('第 %d 拍 收=%d 发=%d 执行=%d 回=%d',
                [beats, FCli.Statistics[stReceiveSize], FCli.Statistics[stSendSize],
                FCli.Statistics[stExecStream], AtomicGet(GProbesBack)]));
              FCli.SendStreamCmdM('probe', MakeProbeData, FWorker.OnClientResult);
            end;

          if (FSeconds > 0) and (Integer(GetTimeTick - t0) >= FSeconds * 1000) then
              Break;
          TCompute.Sleep(10);
        end;

      s := Format('final client rx=%d tx=%d exec=%d | server rx=%d tx=%d exec=%d',
        [FCli.Statistics[stReceiveSize], FCli.Statistics[stSendSize],
        FCli.Statistics[stExecStream],
        FSrv.Statistics[stReceiveSize], FSrv.Statistics[stSendSize],
        FSrv.Statistics[stExecStream]]);
      LogLine(s);
      if GReplyLock <> nil then
          GReplyLock.Enter;
      try
        s := GLastReply;
      finally
        if GReplyLock <> nil then
            GReplyLock.Leave;
      end;
      LogLine(Format('探针 发出=%d 收回=%d 最后=[%s]',
        [AtomicGet(GProbesSent), AtomicGet(GProbesBack), s]));
    finally
      try
          FCli.Disconnect;
      except
      end;
      FreeAndNil(FCli);
    end;
  finally
    GLoopLive := 0;
    { RunM returns the running state here; clear it so StopLoop can tell the
      worker has really finished rather than just been asked to. }
    GLoopRun := 0;
  end;
end;

procedure TFormNetProbe.RefreshCounters;
var
  s: TStringList;
begin
  s := TStringList.Create;
  try
    if AtomicGet(GLoopRun) <> 0 then
        s.Add('状态        运行中')
    else
        s.Add('状态        已停止');
    if AtomicGet(GRemoteInited) <> 0 then
        s.Add('对端就绪    是')
    else
        s.Add('对端就绪    否');
    s.Add('已发探针    ' + IntToStr(AtomicGet(GProbesSent)));
    s.Add('已收回包    ' + IntToStr(AtomicGet(GProbesBack)));
    if GReplyLock <> nil then
        GReplyLock.Enter;
    try
      s.Add('最后回包    [' + GLastReply + ']');
    finally
      if GReplyLock <> nil then
          GReplyLock.Leave;
    end;
    FCounters.Lines.Assign(s);
  finally
    s.Free;
  end;
end;

procedure TFormNetProbe.BtnStartClick(Sender: TObject);
begin
  StartLoop;
end;

procedure TFormNetProbe.BtnStopClick(Sender: TObject);
begin
  StopLoop;
end;

procedure TFormNetProbe.TickTimer(Sender: TObject);
begin
  if FLog <> nil then
      FLog.Drain;
  RefreshCounters;
  if FSelfStage = 2 then
    begin
      if (AtomicGet(GLoopRun) = 0) and (AtomicGet(GLoopLive) = 0) then
        begin
          FSelfStage := 3;
          FTick.Interval := 700;
        end;
    end
  else if FSelfStage = 3 then
    begin
      FSelfStage := 4;
      StopLoop;
      LogLine('自检：完成');
      FTick.Interval := 600;
    end
  else if FSelfStage = 4 then
    begin
      FSelfStage := 5;
      FTick.Enabled := False;
      Application.Terminate;
    end;
end;

procedure TFormNetProbe.RunSelfTest;
var
  a: TStringArray;
  p: Integer;
begin
  FSelfStage := 0;
  FLoopSpec := '';
  for p := 1 to ParamCount do
      if Pos('/loop=', ParamStr(p)) = 1 then
          FLoopSpec := Copy(ParamStr(p), 7, MaxInt);
  if FLoopSpec = '' then
      Exit;

  a := FLoopSpec.Split([',']);
  if Length(a) >= 1 then
      FPortEdit.Text := a[0];
  if Length(a) >= 2 then
      FSecEdit.Text := a[1];

  LogLine('自检：回环参数=[' + FLoopSpec + ']');
  FSelfStage := 2;
  FTick.Interval := 500;
  StartLoop;
end;

end.
