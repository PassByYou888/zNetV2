unit _1152_CrossSocketLoadClientForm;

{ Demo 1152 - CrossSocket load client, standalone process.

  Client only: it ramps up to the target connection count against 1151 (or any
  peer that answers) and keeps exactly one payload in flight per connection, so
  the reply rate is the round trip rate.

  It also runs on its own. When the first two seconds bring no connection at all
  and the target is a loopback address, the demo starts an echo listener on that
  same port for the duration of the run and says so in the log, then ramps
  again. Against a peer on another machine there is nothing to fall back to:
  the run stops with one line naming the missing peer instead of counting
  thousands of failed dials. -external turns the fallback off, which is what the
  1151 + 1152 pair uses.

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
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.Winsock2,
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils, System.Math,
  System.SyncObjs, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _115x_BenchKit, _115x_EngineKit;

type
  { Per connection receive bookkeeping. The peer answers in whole payloads, but
    TCP may split or merge them, so each connection counts bytes until it has a
    full payload again. }
  TConnState = class
  public
    Lock: TCriticalSection;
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
    grdStats: TGridPanel;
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
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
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
    FSources: TArray<string>;
    FSrcIdx: Integer;

    FAlive, FPeak, FConnecting, FFailed: Int64;
    FReplies, FBytesIn, FBytesOut: Int64;
    FRttUs: Integer;
    FProbe: ICrossConnection;
    FProbeSent: Int64;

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
    procedure Log(const S: string);
    procedure Start_Load;
    procedure Stop_Load;
    procedure Recover_No_Peer;
    procedure Update_Stats;
    procedure Pump_Slice(AMax: Integer);
    function Build_Sources: TArray<string>;
    procedure Dump_Files;

    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure On_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
  public
  end;

var
  FormLoad: TFormLoad;

implementation

{$R *.dfm}

const
  { Never let more than this many connects sit unanswered at once: asking the
    stack for 20k connections in one burst just fills the failure counter. }
  CMax_Pending = 1536;
  { Connects issued per 250 ms tick while ramping. 1024 reaches 20k in ~5 s. }
  CRamp_Per_Tick = 1024;

var
  GPayload: array [0 .. 65535] of Byte;
  GPayloadReady: Boolean = False;

function Port_Answers(const AHost: string; APort: Word; ATimeoutMs: Integer): Boolean; forward;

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

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

constructor TConnState.Create;
begin
  inherited Create;
  Lock := TCriticalSection.Create;
end;

destructor TConnState.Destroy;
begin
  Lock.Free;
  inherited Destroy;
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
      else if StartsText('-host:', P) then
        FHost := Copy(P, 7, MaxInt)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-scale:', P) then
        FTarget := StrToIntDef(Copy(P, 8, MaxInt), FTarget)
      else if StartsText('-payload:', P) then
        FPayload := StrToIntDef(Copy(P, 10, MaxInt), FPayload)
      else if StartsText('-sources:', P) then
        FSrcPrefix := Copy(P, 10, MaxInt)
      else if StartsText('-span:', P) then
        edSpan.Text := Copy(P, 7, MaxInt)
      else if SameText(P, '-external') then
        FExternal := True
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edHost.Text := FHost;
  edPort.Text := IntToStr(FPort);
  edTarget.Text := IntToStr(FTarget);
  edPayload.Text := IntToStr(FPayload);
  edSrc.Text := FSrcPrefix;

  Build_Index;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log(Format('ready: target %s connections to %s:%d',
    [FormatFloat('#,##0', FTarget), FHost, FPort]));
  Log('tip: above 55k connections pack several source addresses into [Source] ' +
    'and set [Count] accordingly.');
end;

procedure TFormLoad.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Load;
  if FLocal <> nil then
    FreeAndNil(FLocal);
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormLoad.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Load;
end;

procedure TFormLoad.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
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
var
  Bmp: TBitmap;
  Png: TPngImage;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.Width := ClientWidth;
    Bmp.Height := ClientHeight;
    PaintTo(Bmp.Canvas, 0, 0);
    Png := TPngImage.Create;
    try
      Png.Assign(Bmp);
      Png.SaveToFile(Own_File('_screen.png'));
    finally
      Png.Free;
    end;
  finally
    Bmp.Free;
  end;
end;

{ ------------------------------------------------------------------ load }

function TFormLoad.Build_Sources: TArray<string>;
var
  i, n, dot, base: Integer;
  prefix: string;
begin
  { Source prefix + count: with count 1 only that address is used; above that
    the last dotted octet is incremented, the same rule the console lab uses. }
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
  FRttUs := 0; FProbe := nil; FProbeSent := 0;
  FReached := False;
  FSelfHost := SameText(FHost, 'localhost') or StartsText('127.', FHost);
  FStartTick := Now;
  FLastProgress := Now;

  { A previous run may have left its fallback listener behind; the port has to
    be free for the peer this run is going to talk to. }
  if FLocal <> nil then
    FreeAndNil(FLocal);

  { Nothing on the other end is the one case the client cannot paper over: say
    it once, then either host the peer here (loopback) or do not start at all. }
  if Port_Answers(FHost, Word(FPort), 400) then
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
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;

  FActive := True;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(FTarget);
  if FLocal <> nil then
    Bench_State(lblState, shpState, Format('local peer %d, ramping', [FPort]), $00C06000)
  else
    Bench_State(lblState, shpState, Format('ramping to %s', [FormatFloat('#,##0', FTarget)]),
      $00D08000);

  if Length(FSources) > 0 then
    Log(Format('load %s:%d, target %s, %d source address(es) from %s',
      [FHost, FPort, FormatFloat('#,##0', FTarget), Length(FSources), FSources[0]]))
  else
    Log(Format('load %s:%d, target %s, source chosen by the system',
      [FHost, FPort, FormatFloat('#,##0', FTarget)]));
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
  if FLocal <> nil then
    FreeAndNil(FLocal);
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, shpState, 'Idle', $00606060);
  Log(Format('stopped: peak %s, failed %s',
    [FormatFloat('#,##0', FPeak), FormatFloat('#,##0', FFailed)]));
end;

procedure TFormLoad.btnStartClick(Sender: TObject);
begin
  Start_Load;
end;

procedure TFormLoad.btnStopClick(Sender: TObject);
begin
  Stop_Load;
end;

{ Is anything listening at AHost:APort right now? One blocking socket with a
  short select timeout answers that before the load engine exists, so a run
  against an empty address never reaches the failure counter at all. }
function Port_Answers(const AHost: string; APort: Word; ATimeoutMs: Integer): Boolean;
var
  LWsa: TWSAData;
  LSocket: TSocket;
  LAddr: TSockAddrIn;
  LNonBlock: u_long;
  LSet: TFDSet;
  LTime: TTimeVal;
  LErr, LOptLen, LCmd: Integer;
begin
  Result := False;
  if WSAStartup($0202, LWsa) <> 0 then
    Exit;
  try
    LSocket := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if LSocket = INVALID_SOCKET then
      Exit;
    try
      FillChar(LAddr, SizeOf(LAddr), 0);
      LAddr.sin_family := AF_INET;
      LAddr.sin_port := htons(APort);
      LAddr.sin_addr.S_addr := inet_addr(PAnsiChar(AnsiString(AHost)));
      if LAddr.sin_addr.S_addr = INADDR_NONE then
        Exit;

      LNonBlock := 1;
      { FIONBIO is $8004667E, which does not fit a signed Longint, so it is
        written through its address instead of a range checked constant. }
      PDWord(@LCmd)^ := FIONBIO;
      ioctlsocket(LSocket, LCmd, LNonBlock);
      if connect(LSocket, PSockAddr(@LAddr)^, SizeOf(LAddr)) <> 0 then
        begin
          if WSAGetLastError <> WSAEWOULDBLOCK then
            Exit;
          FD_ZERO(LSet);
          LSet.fd_count := 1;
          LSet.fd_array[0] := LSocket;
          LTime.tv_sec := ATimeoutMs div 1000;
          LTime.tv_usec := (ATimeoutMs mod 1000) * 1000;
          if select(0, nil, @LSet, nil, @LTime) <= 0 then
            Exit;
          LErr := 0;
          LOptLen := SizeOf(LErr);
          if getsockopt(LSocket, SOL_SOCKET, SO_ERROR, MarshaledAString(@LErr), LOptLen) <> 0 then
            Exit;
          if LErr <> 0 then
            Exit;
        end;
      Result := True;
    finally
      closesocket(LSocket);
    end;
  finally
    WSACleanup;
  end;
end;

{ Puts an echo listener on the port for this run, so the demo can be watched on
  its own: the client path is the same one 1151 serves, only the peer is local. }
procedure TFormLoad.Recover_No_Peer;
var
  LBind: string;
begin
  LBind := FHost;
  if not StartsText('127.', LBind) then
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
      TInterlocked.Increment(FConnecting);
      if Length(FSources) > 0 then
        begin
          LEngine.Connect_From(FHost, FPort,
            FSources[FSrcIdx mod Length(FSources)], On_Connect_Done);
          Inc(FSrcIdx);
        end
      else
        LEngine.Connect(FHost, FPort, On_Connect_Done);
    end;
end;

{ ------------------------------------------------------------------ callbacks }

procedure TFormLoad.On_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  TInterlocked.Decrement(FConnecting);
  if not ASuccess then
    TInterlocked.Increment(FFailed);
end;

procedure TFormLoad.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TConnState;
  LNow: Int64;
begin
  LState := TConnState.Create;
  AConnection.UserData := LState;

  { The first connection becomes the round trip probe: it carries a timestamp
    so the UI can show a measured latency, not an estimate. }
  if FProbe = nil then
    begin
      FProbe := AConnection;
      FProbeSent := TStopwatch.GetTimeStamp;
    end;

  LNow := TInterlocked.Increment(FAlive);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);

  AConnection.SendBuf(@GPayload[0], FPayload, nil);
  TInterlocked.Add(FBytesOut, FPayload);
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
  TInterlocked.Decrement(FAlive);
end;

procedure TFormLoad.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LState: TConnState;
  LSend: Boolean;
begin
  LState := TConnState(AConnection.UserData);
  if LState = nil then
    Exit;
  TInterlocked.Add(FBytesIn, ALen);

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
      if FProbeSent <> 0 then
        FRttUs := Round((TStopwatch.GetTimeStamp - FProbeSent) * 1000000 /
          TStopwatch.Frequency);
      FProbeSent := TStopwatch.GetTimeStamp;
    end;

  if LSend then
    begin
      TInterlocked.Increment(FReplies);
      AConnection.SendBuf(@GPayload[0], FPayload, nil);
      TInterlocked.Add(FBytesOut, FPayload);
    end;
end;

{ ------------------------------------------------------------------ refresh }

procedure TFormLoad.Update_Stats;
var
  LElapsed: Double;
begin
  FStatVal[0].Caption := FormatFloat('#,##0', FAlive);
  FStatVal[1].Caption := FormatFloat('#,##0', FPeak);
  FStatVal[2].Caption := FormatFloat('#,##0', FConnecting);
  FStatVal[3].Caption := FormatFloat('#,##0', FFailed);

  LElapsed := MilliSecondsBetween(Now, FStartTick) / 1000;
  if LElapsed < 0.1 then
    LElapsed := 0.1;
  FStatVal[4].Caption := FormatFloat('#,##0', FReplies / LElapsed);
  FStatVal[5].Caption := FormatFloat('#,##0', FRttUs);
  FSeries.Caption := Format('connected %s', [FormatFloat('#,##0', FAlive)]);

  if (not FReached) and (FAlive >= FTarget) then
    begin
      FReached := True;
      Bench_State(lblState, shpState, Format('reached %s', [FormatFloat('#,##0', FTarget)]),
        $0040A040);
      Log(Format('target reached: %s connections', [FormatFloat('#,##0', FTarget)]));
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
  FSeries.Paint(pbChart);
end;

end.
