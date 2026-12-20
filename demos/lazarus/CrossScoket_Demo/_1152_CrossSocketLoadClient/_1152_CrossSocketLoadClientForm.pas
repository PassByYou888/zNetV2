unit _1152_CrossSocketLoadClientForm;

{ Demo 1152 - CrossSocket load client, standalone process (Lazarus / FPC port).

  Client only: it ramps up to the target connection count against 1151 (or any
  peer that answers) and keeps exactly one payload in flight per connection, so
  the reply rate is the round trip rate.

  It also runs on its own. When the probe dial brings no answer and the target is
  a loopback address, the demo starts an echo listener on that same port for the
  duration of the run and says so in the log, then ramps. Against a peer on
  another machine there is nothing to fall back to: the run stops with one line
  naming the missing peer instead of counting thousands of failed dials.
  -external turns the fallback off, which is what the 1151 + 1152 pair uses.

  Click path
    1. Fill [Server] [Port] [Target] [Bytes] [Source] [Count]
    2. press [Start] -> the curve climbs, counters move
    3. press [Stop and close]

  Why the source address matters: one local address only owns about 55k
  ephemeral ports, so anything above that needs several source addresses.
  Prefix "127.0.0." with Count 8 gives 127.0.0.1 .. 127.0.0.8.

  Files, always next to the .exe and named after it:
    _1152_CrossSocketLoadClient_run.log
    _1152_CrossSocketLoadClient_screen.png

  Command line: -host:IP -port:N -scale:N -payload:N -sources:PREFIX -span:N
                -external -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - System.Diagnostics.TStopwatch does not exist; CS_Tick_Us is the same
      monotonic microsecond counter the rest of the suite uses.
    - The Delphi peer probe used raw Winsock in non blocking mode. Here the
      probe is two short calls on a throw away TCrossSocket engine, so no
      Winsock unit (and no Windows namespace) enters a form unit; the observable
      behaviour is the same one connect and close, 400 ms budget.
    - TCriticalSection -> TCritical, TInterlocked -> Atomic_*, StartsText ->
      CS_Starts, PaintTo/TPngImage -> CS_Save_Shot.
    - ICrossConnection.UserData is a plain Pointer here, so the per connection
      state is stored and read back with an explicit cast. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  Z.FP.Net.SocketAPI,
  Z.FP.Net.CrossSocket.Base,
  Z.FP.Net.CrossSocket,
  _CS_Kit, _CS_EngineKit;

type
  { FPC will not accept an unnamed "array of string" as a function result type,
    so the source address list gets a name of its own. }
  TCSSources = array of string;

  { Per connection receive bookkeeping. The peer answers in whole payloads, but
    TCP may split or merge them, so each connection counts bytes until it has a
    full payload again. }
  TConnState = class
  public
    Lock: TCritical;
    Recv: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

  TFormLoad = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblHost: TLabel;
    lblPort: TLabel;
    lblTarget: TLabel;
    lblPayload: TLabel;
    lblSrc: TLabel;
    lblSpan: TLabel;
    lblState: TLabel;
    edHost: TEdit;
    edPort: TEdit;
    edTarget: TEdit;
    edPayload: TEdit;
    edSrc: TEdit;
    edSpan: TEdit;
    btnStart: TButton;
    btnStop: TButton;
    shpState: TShape;
    pnlStats: TPanel;
    pnlCell1: TPanel;
    lblCap1: TLabel;
    lblVal1: TLabel;
    pnlCell2: TPanel;
    lblCap2: TLabel;
    lblVal2: TLabel;
    pnlCell3: TPanel;
    lblCap3: TLabel;
    lblVal3: TLabel;
    pnlCell4: TPanel;
    lblCap4: TLabel;
    lblVal4: TLabel;
    pnlCell5: TPanel;
    lblCap5: TLabel;
    lblVal5: TLabel;
    pnlCell6: TPanel;
    lblCap6: TLabel;
    lblVal6: TLabel;
    pnlChart: TPanel;
    lblChartCap: TLabel;
    pbChart: TPaintBox;
    pnlLog: TPanel;
    lblLogCap: TLabel;
    mmoLog: TMemo;
    tmrRefresh: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormResize(Sender: TObject);
    procedure btnStartClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure tmrRefreshTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
  private
    FStatVal: array [0 .. 5] of TLabel;
    FSeries: TBenchSeries;

    FEngine: ICrossSocket;
    FActive: Boolean;
    FTarget, FPayload, FThreads, FPort: Integer;
    FHost, FSrcPrefix: string;
    FSources: TCSSources;
    FSrcIdx: Integer;

    FAlive, FPeak, FConnecting, FFailed: Integer;
    FReplies, FBytesIn, FBytesOut: Int64;
    FRttUs: Integer;
    FProbe: ICrossConnection;
    FProbeSentTick: UInt64;

    FStartTick, FLastProgress: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;
    FReached: Boolean;

    { Standalone fallback: loopback target, no peer seen yet. }
    FExternal: Boolean;
    FSelfHost: Boolean;
    FLocal: TMiniServer;

    FLog: TBenchLog;

    procedure Build_Index;
    procedure Layout_Stats;
    procedure Log(const S: string);
    procedure Start_Load;
    procedure Stop_Load;
    procedure Recover_No_Peer;
    procedure Update_Stats;
    procedure Pump_Slice(AMax: Integer);
    function Build_Sources: TCSSources;
    procedure Dump_Files;

    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure On_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
  public
  end;

  { Is anything listening at AHost:APort right now? A throw away engine dials
    once and the caller pumps the message queue for at most ATimeoutMs, so a run
    against an empty address never reaches the failure counter at all. }
  TPortProbe = class
  private
    FDone: Integer;
    FAnswer: Boolean;
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Done(AConnection: ICrossConnection; ASuccess: Boolean);
  public
    function Probe(const AHost: string; APort: Integer; ATimeoutMs: Integer): Boolean;
  end;

var
  FormLoad: TFormLoad;

implementation

{$R *.lfm}

const
  { Never let more than this many connects sit unanswered at once: asking the
    stack for 20k connections in one burst just fills the failure counter. }
  CMax_Pending = 1536;
  { Connects issued per 250 ms tick while ramping. 1024 reaches 20k in ~5 s. }
  CRamp_Per_Tick = 1024;

var
  GPayload: array [0 .. 65535] of Byte;
  GPayloadReady: Boolean = False;

procedure Init_Payload;
var
  i: Integer;
begin
  if GPayloadReady then
    Exit;
  for i := 0 to High(GPayload) do
    GPayload[i] := Byte(Ord('A') + (i mod 26));
  GPayloadReady := True;
end;

constructor TConnState.Create;
begin
  inherited Create;
  Lock := TCritical.Create('1152-conn');
end;

destructor TConnState.Destroy;
begin
  FreeAndNil(Lock);
  inherited Destroy;
end;

{ ------------------------------------------------------------------ probe }

procedure TPortProbe.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  FAnswer := True;
  Atomic_Inc(FDone);
end;

procedure TPortProbe.On_Done(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  if ASuccess then
    FAnswer := True;
  Atomic_Inc(FDone);
end;

function TPortProbe.Probe(const AHost: string; APort: Integer; ATimeoutMs: Integer): Boolean;
var
  LEngine: ICrossSocket;
  LDeadline: UInt64;
begin
  FDone := 0;
  FAnswer := False;
  LEngine := TCrossSocket.Create(1);
  try
    LEngine.OnConnected := @On_Connected;
    LEngine.Connect(AHost, Word(APort), @On_Done);
    LDeadline := CS_Tick_Ms + UInt64(ATimeoutMs);
    { The dial result arrives on an engine thread, so the main thread has to
      keep the queue alive instead of sleeping on the socket. ProcessMessages is
      what makes the answer visible here without blocking the window. }
    while (FDone = 0) and (CS_Tick_Ms < LDeadline) do
      begin
        Sleep(10);
        Application.ProcessMessages;
      end;
    LEngine.CloseAll;
    LEngine.Shutdown;
  finally
    LEngine := nil;
  end;
  Result := FAnswer;
end;

{ ------------------------------------------------------------------ lifetime }

procedure TFormLoad.FormCreate(Sender: TObject);
var
  i: Integer;
  P: string;
begin
  Init_Payload;

  FStatVal[0] := lblVal1;
  FStatVal[1] := lblVal2;
  FStatVal[2] := lblVal3;
  FStatVal[3] := lblVal4;
  FStatVal[4] := lblVal5;
  FStatVal[5] := lblVal6;

  FSeries := TBenchSeries.Create($00C06000, 'connected');
  FSeries.Reset(0);

  FHost := '127.0.0.1';
  FPort := 9400;
  FTarget := 20000;
  FPayload := 64;
  FThreads := 4;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-host:', P) then
        FHost := Copy(P, 7, MaxInt)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-scale:', P) then
        FTarget := StrToIntDef(Copy(P, 8, MaxInt), FTarget)
      else if CS_Starts('-payload:', P) then
        FPayload := StrToIntDef(Copy(P, 10, MaxInt), FPayload)
      else if CS_Starts('-sources:', P) then
        FSrcPrefix := Copy(P, 10, MaxInt)
      else if CS_Starts('-span:', P) then
        edSpan.Text := Copy(P, 7, MaxInt)
      else if SameText(P, '-external') then
        FExternal := True
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edHost.Text := FHost;
  edPort.Text := IntToStr(FPort);
  edTarget.Text := IntToStr(FTarget);
  edPayload.Text := IntToStr(FPayload);
  edSrc.Text := FSrcPrefix;

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: target %s connections to %s:%d',
    [CS_Int(FTarget), FHost, FPort]));
  Log('tip: above 55k connections pack several source addresses into [Source] ' +
    'and set [Count] accordingly.');
end;

procedure TFormLoad.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Load;
  FreeAndNil(FLocal);
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormLoad.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Load;
end;

procedure TFormLoad.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the run that just ended: stopping the
    load first would reset the state lamp to Idle and the picture would say
    nothing about what happened. }
  Dump_Files;
  Stop_Load;
end;

procedure TFormLoad.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormLoad.Layout_Stats;
var
  i, LW, LRest: Integer;
  LCells: array [0 .. 5] of TPanel;
begin
  LCells[0] := pnlCell1;
  LCells[1] := pnlCell2;
  LCells[2] := pnlCell3;
  LCells[3] := pnlCell4;
  LCells[4] := pnlCell5;
  LCells[5] := pnlCell6;

  if pnlStats = nil then
    Exit;
  LW := pnlStats.ClientWidth div 6;
  LRest := pnlStats.ClientWidth - LW * 5;
  for i := 0 to 5 do
    if LCells[i] <> nil then
      if i < 5 then
        LCells[i].Width := LW
      else
        LCells[i].Width := LRest;
end;

procedure TFormLoad.Build_Index;
begin
  lblCap1.Caption := 'Alive';
  lblCap2.Caption := 'Peak';
  lblCap3.Caption := 'Connecting';
  lblCap4.Caption := 'Failed';
  lblCap5.Caption := 'msg/s';
  lblCap6.Caption := 'Round trip us';
end;

procedure TFormLoad.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormLoad.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ load }

function TFormLoad.Build_Sources: TCSSources;
var
  i, n, dot, base: Integer;
  prefix: string;
begin
  { Source prefix + count: with count 1 only that address is used; above that
    the last dotted octet is incremented, the same rule the console lab uses. }
  SetLength(Result, 0);
  if Trim(FSrcPrefix) = '' then
    Exit;                       { empty = let the system pick the source }
  n := StrToIntDef(Trim(edSpan.Text), 1);
  if n < 1 then
    n := 1;
  if n > 64 then
    n := 64;
  SetLength(Result, n);
  Result[0] := FSrcPrefix;
  if n = 1 then
    Exit;
  dot := LastDelimiter('.', FSrcPrefix);
  if dot = 0 then
    begin
      for i := 1 to n - 1 do
        Result[i] := FSrcPrefix;
      Exit;
    end;
  prefix := Copy(FSrcPrefix, 1, dot);
  base := StrToIntDef(Copy(FSrcPrefix, dot + 1, MaxInt), 1);
  for i := 0 to n - 1 do
    Result[i] := prefix + IntToStr(base + i);
end;

procedure TFormLoad.Start_Load;
var
  LProbe: TPortProbe;
  LAnswered: Boolean;
begin
  if FActive then
    Exit;

  FHost := Trim(edHost.Text);
  FPort := StrToIntDef(Trim(edPort.Text), 9400);
  FTarget := StrToIntDef(Trim(edTarget.Text), 20000);
  FPayload := StrToIntDef(Trim(edPayload.Text), 64);
  FSrcPrefix := Trim(edSrc.Text);

  if FTarget < 1 then
    FTarget := 1;
  if FTarget > 100000 then
    FTarget := 100000;
  if FPayload < 8 then
    FPayload := 8;
  if FPayload > 65536 then
    FPayload := 65536;

  FSources := Build_Sources;
  FSrcIdx := 0;
  FAlive := 0; FPeak := 0; FConnecting := 0; FFailed := 0;
  FReplies := 0; FBytesIn := 0; FBytesOut := 0;
  FRttUs := 0; FProbe := nil; FProbeSentTick := 0;
  FReached := False;
  FSelfHost := SameText(FHost, 'localhost') or CS_Starts('127.', FHost);
  FStartTick := Now;
  FLastProgress := Now;

  { A previous run may have left its fallback listener behind; the port has to
    be free for the peer this run is going to talk to. }
  FreeAndNil(FLocal);

  { Nothing on the other end is the one case the client cannot paper over: say
    it once, then either host the peer here (loopback) or do not start at all. }
  LProbe := TPortProbe.Create;
  try
    LAnswered := LProbe.Probe(FHost, FPort, 400);
  finally
    LProbe.Free;
  end;

  if LAnswered then
    Log('peer answered the probe dial (one short connect and close on its side) - starting the load')
  else
    begin
      if FSelfHost and (not FExternal) then
        Recover_No_Peer
      else
        begin
          if FExternal then
            Log(Format('no peer answered at %s:%d - -external was given, so this run stops here',
              [FHost, FPort]))
          else
            Log(Format('no peer answered at %s:%d - start 1151 on that machine, ' +
              'or use a loopback address to let this demo host its own listener', [FHost, FPort]));
          Stop_Load;
          Exit;
        end;
    end;

  FEngine := TCrossSocket.Create(FThreads);
  FEngine.OnConnected := @On_Connected;
  FEngine.OnDisconnected := @On_Disconnected;
  FEngine.OnReceived := @On_Received;

  FActive := True;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(FTarget);
  if FLocal <> nil then
    Bench_State(lblState, shpState, Format('local peer %d, ramping', [FPort]), $00C06000)
  else
    Bench_State(lblState, shpState, Format('ramping to %s', [CS_Int(FTarget)]), $00D08000);

  if Length(FSources) > 0 then
    Log(Format('load %s:%d, target %s, %d source address(es) from %s',
      [FHost, FPort, CS_Int(FTarget), Length(FSources), FSources[0]]))
  else
    Log(Format('load %s:%d, target %s, source chosen by the system',
      [FHost, FPort, CS_Int(FTarget)]));
end;

procedure TFormLoad.Stop_Load;
var
  LEngine: ICrossSocket;
begin
  if not FActive then
    Exit;
  FActive := False;

  LEngine := FEngine;
  FEngine := nil;
  if LEngine <> nil then
    begin
      LEngine.CloseAll;
      LEngine.Shutdown;
    end;

  FAlive := 0;
  FConnecting := 0;
  FProbe := nil;
  { The fallback listener only lives as long as the run that needed it. }
  FreeAndNil(FLocal);
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, shpState, 'Idle', $00606060);
  Log(Format('stopped: peak %s, failed %s', [CS_Int(FPeak), CS_Int(FFailed)]));
end;

procedure TFormLoad.btnStartClick(Sender: TObject);
begin
  Start_Load;
end;

procedure TFormLoad.btnStopClick(Sender: TObject);
begin
  Stop_Load;
  Close;
end;

{ Puts an echo listener on the port for this run, so the demo can be watched on
  its own: the client path is the same one 1151 serves, only the peer is local. }
procedure TFormLoad.Recover_No_Peer;
var
  LBind: string;
begin
  LBind := FHost;
  if not CS_Starts('127.', LBind) then
    LBind := '127.0.0.1';

  FLocal := TMiniServer.Create(4, smEcho);
  FLocal.Start(LBind, Word(FPort));
  Log(Format('no peer answered at %s:%d - started an echo listener on %s:%d for this run',
    [FHost, FPort, LBind, FPort]));
  Log('the client path below is the same one 1151 serves; the peer just lives in this process');
  Bench_State(lblState, shpState, Format('local peer on %d', [FPort]), $00C06000);
end;

procedure TFormLoad.Pump_Slice(AMax: Integer);
var
  LNeed, i: Integer;
  LEngine: ICrossSocket;
begin
  LEngine := FEngine;
  if LEngine = nil then
    Exit;

  LNeed := FTarget - (FAlive + FConnecting);
  if LNeed > CMax_Pending - FConnecting then
    LNeed := CMax_Pending - FConnecting;
  if LNeed <= 0 then
    Exit;
  if AMax > LNeed then
    AMax := LNeed;

  for i := 1 to AMax do
    begin
      Atomic_Inc(FConnecting);
      if Length(FSources) > 0 then
        begin
          LEngine.Connect_From(FHost, Word(FPort), FSources[FSrcIdx mod Length(FSources)],
            @On_Connect_Done);
          Inc(FSrcIdx);
        end
      else
        LEngine.Connect(FHost, Word(FPort), @On_Connect_Done);
    end;
end;

{ ------------------------------------------------------------------ callbacks }

procedure TFormLoad.On_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  Atomic_Dec(FConnecting);
  if not ASuccess then
    Atomic_Inc(FFailed);
end;

procedure TFormLoad.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TConnState;
  LNow: Integer;
begin
  LState := TConnState.Create;
  AConnection.UserData := Pointer(LState);

  { The first connection becomes the round trip probe: it carries a timestamp
    so the UI can show a measured latency, not an estimate. }
  if FProbe = nil then
    begin
      FProbe := AConnection;
      FProbeSentTick := CS_Tick_Us;
    end;

  LNow := Atomic_Inc(FAlive);
  Atomic_Max(FPeak, LNow);

  AConnection.SendBuf(@GPayload[0], FPayload, nil);
  Atomic_Add64(FBytesOut, FPayload);
end;

procedure TFormLoad.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TConnState;
begin
  LState := TConnState(AConnection.UserData);
  if LState <> nil then
    begin
      AConnection.UserData := nil;
      if FProbe = AConnection then
        FProbe := nil;
      LState.Free;
    end;
  Atomic_Dec(FAlive);
end;

procedure TFormLoad.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LState: TConnState;
  LSend: Boolean;
  LNowTick: UInt64;
begin
  LState := TConnState(AConnection.UserData);
  if LState = nil then
    Exit;
  Atomic_Add64(FBytesIn, ALen);

  { Count whole payloads: the peer may answer in pieces or in bunches. }
  LSend := False;
  LState.Lock.Acquire;
  try
    Inc(LState.Recv, ALen);
    if LState.Recv >= FPayload then
      begin
        Dec(LState.Recv, FPayload);
        LSend := True;
      end;
  finally
    LState.Lock.Release;
  end;

  if FProbe = AConnection then
    begin
      LNowTick := CS_Tick_Us;
      if FProbeSentTick <> 0 then
        FRttUs := Integer(LNowTick - FProbeSentTick);
      FProbeSentTick := LNowTick;
    end;

  if LSend then
    begin
      Atomic_Inc64(FReplies);
      AConnection.SendBuf(@GPayload[0], FPayload, nil);
      Atomic_Add64(FBytesOut, FPayload);
    end;
end;

{ ------------------------------------------------------------------ refresh }

procedure TFormLoad.Update_Stats;
var
  LElapsed: Double;
begin
  FStatVal[0].Caption := CS_Int(FAlive);
  FStatVal[1].Caption := CS_Int(FPeak);
  FStatVal[2].Caption := CS_Int(FConnecting);
  FStatVal[3].Caption := CS_Int(FFailed);

  LElapsed := MilliSecondsBetween(Now, FStartTick) / 1000;
  if LElapsed < 0.1 then
    LElapsed := 0.1;
  FStatVal[4].Caption := CS_Int(Round(FReplies / LElapsed));
  FStatVal[5].Caption := CS_Int(FRttUs);
  FSeries.Caption := Format('connected %s', [CS_Int(FAlive)]);

  if (not FReached) and (FAlive >= FTarget) then
    begin
      FReached := True;
      Bench_State(lblState, shpState, Format('reached %s', [CS_Int(FTarget)]), $0040A040);
      Log(Format('target reached: %s connections', [CS_Int(FTarget)]));
    end;
end;

procedure TFormLoad.tmrRefreshTimer(Sender: TObject);
begin
  if FClosing then
    Exit;

  if FActive then
    begin
      Pump_Slice(CRamp_Per_Tick);
      FSeries.Push(FAlive);
      pbChart.Invalidate;
      Update_Stats;

      if MilliSecondsBetween(Now, FLastProgress) >= 1000 then
        begin
          FLastProgress := Now;
          Log(Format('progress: alive %d / target %d, connecting %d, failed %d, rtt %d us',
            [FAlive, FTarget, FConnecting, FFailed, FRttUs]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormLoad.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
