unit _1150_CrossSocketDemoEngine;

{ *
  * Demo 1150 - engine side (Lazarus / FPC port).
  *
  * A small wrapper around two Z.FP.Net.CrossSocket engines:
  *   - one listener (echo),
  *   - one load generator that opens N connections from this machine.
  *
  * Everything the UI needs is exposed as plain counters, updated with the
  * Atomic_* helpers from the engine I/O threads. The UI never touches engine
  * objects directly; it only reads the counters and calls Pump() from its own
  * timer, which keeps the form code free of threading rules.
  *
  * Two details matter for scale:
  *   - the payload is one shared, constant buffer, so a connection costs no
  *     application memory at all;
  *   - clients bind to several loopback source addresses (Connect_From) because
  *     one source address only owns one ephemeral port range, which caps a
  *     single machine at roughly 55k sockets.
  *
  * Port notes (FPC 3.2.2):
  *   - TInterlocked is gone, so every counter goes through Atomic_*;
  *   - the Delphi version started the ramp with
  *     TThread.CreateAnonymousThread; here the ramp is one Z.Core TCompute
  *     task, which is the house thread system and keeps the demo free of an
  *     extra TThread subclass;
  *   - TCompute sets IsExit itself (False on task start, True when the task
  *     body returns), so it cannot be used as a stop signal: the loop watches
  *     FRampStop instead and the task simply returns.
}

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Math,
  Z.Core,
  Z.FP.Net.SocketAPI,
  Z.FP.Net.CrossSocket.Base,
  Z.FP.Net.CrossSocket,
  _CS_Kit;

const
  C_Demo_Payload_Max = 65536;
  C_Demo_Log_Lines   = 200;
  C_Demo_Max_Pending = 1536;

type
  { Local alias: the FPC RTL has no ready made string array type that both
    TStringList and the Z units agree on. }
  TDemoStrings = array of string;

  { Per connection state of the load generator. }
  TClientConn = class
  public
    Lock: TCritical;
    Recv: Integer;
    Probe: Boolean;
    constructor Create(const AProbe: Boolean);
    destructor Destroy; override;
  end;

  TDemoEngine = class
  private
    FServer: ICrossSocket;
    FClient: ICrossSocket;
    FServerPort: Integer;
    FServerThreads: Integer;

    FHost: string;
    FTarget: Integer;
    FPayload: Integer;
    FLoadThreads: Integer;
    FSources: TDemoStrings;
    FSourceIdx: Integer;

    FServerActive: Boolean;
    FLoadActive: Boolean;
    FStopping: Boolean;

    FAlive: Integer;
    FConnecting: Integer;
    FPeak: Integer;
    FFailed: Int64;
    FSrvAlive: Integer;
    FSrvPeak: Integer;

    FBytesIn: Int64;
    FBytesOut: Int64;
    FReplies: Int64;

    FProbe: ICrossConnection;
    FProbeSent: UInt64;
    FProbeRttUs: Integer;
    FLastPumpMs: Integer;
    FIssued: Int64;
    FIter: Int64;
    FIterMs: Integer;

    FLock: TCritical;
    FRampStop: Boolean;
    FHoldRamp: Boolean;
    FRampBusy: Boolean;

    FLogLock: TCritical;
    FLog: TStringList;

    procedure Log(const S: string);
    procedure Server_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure Server_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure Server_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure Client_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure Client_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure Client_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure Client_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure Server_Listened(AListen: ICrossListen; ASuccess: Boolean);

    procedure Note_Peak;
    function Pump_Slice(AMax: Integer): Integer;
    procedure Ramp_Run(Sender: TCompute);
  public
    constructor Create;
    destructor Destroy; override;

    procedure Start_Server(APort, AThreads: Integer);
    procedure Stop_Server;
    procedure Start_Load(const AHost: string; APort, AConns, APayload,
      AThreads: Integer; const ASources: TDemoStrings);
    procedure Stop_Load;
    procedure Stop_All;
    { Freeze the ramp where it stands: the sockets already open stay open and
      no further connects are issued. Used when the local port range is full
      and extra attempts can only fail. }
    procedure Hold_Scale;
    procedure Pump;
    function Drain_Log: TDemoStrings;

    property ServerActive: Boolean read FServerActive;
    property LoadActive: Boolean read FLoadActive;
    property Alive: Integer read FAlive;
    property Connecting: Integer read FConnecting;
    property Peak: Integer read FPeak;
    property Failed: Int64 read FFailed;
    property SrvAlive: Integer read FSrvAlive;
    property SrvPeak: Integer read FSrvPeak;
    property BytesIn: Int64 read FBytesIn;
    property BytesOut: Int64 read FBytesOut;
    property Replies: Int64 read FReplies;
    property ProbeRttUs: Integer read FProbeRttUs;
    property LastPumpMs: Integer read FLastPumpMs;
    property Issued: Int64 read FIssued;
    property Iter: Int64 read FIter;
    property IterMs: Integer read FIterMs;
    property Target: Integer read FTarget;
    property Payload: Integer read FPayload;
    property ServerPort: Integer read FServerPort;
  end;

implementation

var
  { One constant payload shared by every connection: the content never changes,
    so there is no reason to keep a copy per socket. }
  GPayload: array [0 .. C_Demo_Payload_Max - 1] of Byte;
  GPayloadReady: Boolean = False;

procedure Init_Payload;
var
  i: Integer;
begin
  if GPayloadReady then
    Exit;
  for i := 0 to C_Demo_Payload_Max - 1 do
    GPayload[i] := Byte(Ord('A') + (i mod 26));
  GPayloadReady := True;
end;

{ TClientConn }

constructor TClientConn.Create(const AProbe: Boolean);
begin
  inherited Create;
  Lock := TCritical.Create('client conn');
  Probe := AProbe;
end;

destructor TClientConn.Destroy;
begin
  Lock.Free;
  inherited Destroy;
end;

{ TDemoEngine }

constructor TDemoEngine.Create;
begin
  inherited Create;
  FLock := TCritical.Create('engine');
  FLogLock := TCritical.Create('engine log');
  FLog := TStringList.Create;
  Init_Payload;
end;

destructor TDemoEngine.Destroy;
begin
  Stop_All;
  FLog.Free;
  FLogLock.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TDemoEngine.Log(const S: string);
begin
  FLogLock.Acquire;
  try
    FLog.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + S);
    while FLog.Count > C_Demo_Log_Lines do
      FLog.Delete(0);
  finally
    FLogLock.Release;
  end;
end;

function TDemoEngine.Drain_Log: TDemoStrings;
var
  i: Integer;
begin
  FLogLock.Acquire;
  try
    SetLength(Result, FLog.Count);
    for i := 0 to FLog.Count - 1 do
      Result[i] := FLog[i];
    FLog.Clear;
  finally
    FLogLock.Release;
  end;
end;

procedure TDemoEngine.Note_Peak;
begin
  Atomic_Max(FPeak, FAlive);
  Atomic_Max(FSrvPeak, FSrvAlive);
end;

{ ---------------------------------------------------------------- server ---- }

procedure TDemoEngine.Server_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  if ASuccess then
    Log(Format('listener ready on port %d, %d io threads', [FServerPort, FServerThreads]))
  else
    Log(Format('listen failed on port %d, probably already in use', [FServerPort]));
end;

procedure TDemoEngine.Server_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  Atomic_Inc(FSrvAlive);
end;

procedure TDemoEngine.Server_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LLen: Integer;
begin
  if ALen <= 0 then
    Exit;
  LLen := ALen;
  if LLen > C_Demo_Payload_Max then
    LLen := C_Demo_Payload_Max;
  Atomic_Add64(FBytesIn, ALen);
  { Echo straight from the shared buffer: no per connection allocation, and the
    buffer stays valid for as long as the send is pending. }
  AConnection.SendBuf(@GPayload[0], LLen, nil);
end;

procedure TDemoEngine.Server_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  Atomic_Dec(FSrvAlive);
end;

procedure TDemoEngine.Start_Server(APort, AThreads: Integer);
begin
  if FServerActive then
    Exit;
  FServerPort := APort;
  FServerThreads := AThreads;
  FStopping := False;
  FSrvAlive := 0;
  FSrvPeak := 0;
  FServer := TCrossSocket.Create(AThreads * 2);
  FServer.OnConnected := @Server_Connected;
  FServer.OnReceived := @Server_Received;
  FServer.OnDisconnected := @Server_Disconnected;
  FServerActive := True;
  Log('starting the listener');
  FServer.Listen('0.0.0.0', APort, @Server_Listened);
end;

procedure TDemoEngine.Stop_Server;
var
  LEngine: ICrossSocket;
begin
  if not FServerActive then
    Exit;
  FServerActive := False;
  LEngine := FServer;
  FServer := nil;
  if LEngine <> nil then
    begin
      LEngine.CloseAll;
      LEngine.Shutdown;
    end;
  FSrvAlive := 0;
  Log('listener stopped');
end;

{ ---------------------------------------------------------------- client ---- }

procedure TDemoEngine.Client_Connect_Done(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  Atomic_Dec(FConnecting);
  if not ASuccess then
    Atomic_Inc64(FFailed);
end;

procedure TDemoEngine.Client_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TClientConn;
begin
  LState := TClientConn.Create(FProbe = nil);
  AConnection.UserData := LState;
  if LState.Probe then
    FProbe := AConnection;
  Atomic_Inc(FAlive);
  AConnection.SendBuf(@GPayload[0], FPayload, nil);
  Atomic_Add64(FBytesOut, FPayload);
end;

procedure TDemoEngine.Client_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LState: TClientConn;
  LSend: Boolean;
begin
  LState := TClientConn(AConnection.UserData);
  if LState = nil then
    Exit;

  Atomic_Add64(FBytesIn, ALen);
  LSend := False;
  LState.Lock.Acquire;
  try
    Inc(LState.Recv, ALen);
    if LState.Recv >= FPayload then
      begin
        LState.Recv := LState.Recv - FPayload;
        LSend := True;
      end;
  finally
    LState.Lock.Release;
  end;

  if LState.Probe then
    begin
      if FProbeSent <> 0 then
        FProbeRttUs := Integer(CS_Tick_Us - FProbeSent);
      FProbeSent := 0;
    end;

  if LSend then
    begin
      Atomic_Inc64(FReplies);
      AConnection.SendBuf(@GPayload[0], FPayload, nil);
      Atomic_Add64(FBytesOut, FPayload);
      if LState.Probe then
        FProbeSent := CS_Tick_Us;
    end;
end;

procedure TDemoEngine.Client_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TClientConn;
begin
  LState := TClientConn(AConnection.UserData);
  if LState <> nil then
    begin
      AConnection.UserData := nil;
      if LState.Probe and (FProbe = AConnection) then
        FProbe := nil;
      LState.Free;
    end;
  Atomic_Dec(FAlive);
end;

procedure TDemoEngine.Start_Load(const AHost: string; APort, AConns, APayload,
  AThreads: Integer; const ASources: TDemoStrings);
var
  i: Integer;
begin
  if FLoadActive then
    Exit;
  FHost := AHost;
  FServerPort := APort;
  FTarget := AConns;
  FPayload := APayload;
  if FPayload < 8 then
    FPayload := 8;
  if FPayload > C_Demo_Payload_Max then
    FPayload := C_Demo_Payload_Max;
  FLoadThreads := AThreads;
  SetLength(FSources, Length(ASources));
  for i := 0 to High(ASources) do
    FSources[i] := ASources[i];
  FSourceIdx := 0;
  FAlive := 0;
  FConnecting := 0;
  FPeak := 0;
  FFailed := 0;
  FBytesIn := 0;
  FBytesOut := 0;
  FReplies := 0;
  FProbe := nil;
  FProbeSent := 0;
  FProbeRttUs := 0;
  FStopping := False;
  FRampStop := False;
  FHoldRamp := False;

  FClient := TCrossSocket.Create(AThreads);
  FClient.OnConnected := @Client_Connected;
  FClient.OnReceived := @Client_Received;
  FClient.OnDisconnected := @Client_Disconnected;
  FLoadActive := True;
  if Length(FSources) > 0 then
    Log(Format('load started: target %d connections, payload %d bytes, %d source addresses',
      [AConns, FPayload, Length(FSources)]))
  else
    Log(Format('load started: target %d connections, payload %d bytes', [AConns, FPayload]));

  { The ramp runs on a Z.Core compute thread: connecting costs a few hundred
    microseconds per socket, and doing that inside the UI timer would freeze the
    window for seconds. }
  FRampBusy := True;
  TCompute.RunM(nil, nil, @Ramp_Run);
  Log('ramp task posted');
end;

procedure TDemoEngine.Stop_Load;
var
  LEngine: ICrossSocket;
  LWaited: Integer;
begin
  if not FLoadActive then
    Exit;
  FLoadActive := False;
  FStopping := True;
  FRampStop := True;

  { The ramp task owns no engine handle of its own, it only calls Pump_Slice,
    so stopping is: raise the flag, wait for the task to leave the loop, then
    close the engine. Waiting matters, otherwise the task can issue a connect
    into an engine that is being freed. }
  LWaited := 0;
  while FRampBusy and (LWaited < 5000) do
    begin
      Sleep(2);
      Inc(LWaited, 2);
    end;
  if FRampBusy then
    Log('warn: the ramp task did not stop within 5 s, closing anyway');

  FLock.Acquire;
  try
    LEngine := FClient;
    FClient := nil;
  finally
    FLock.Release;
  end;
  if LEngine <> nil then
    begin
      LEngine.CloseAll;
      LEngine.Shutdown;
    end;
  FAlive := 0;
  FConnecting := 0;
  FProbe := nil;
  Log('load stopped');
end;

procedure TDemoEngine.Stop_All;
begin
  Stop_Load;
  Stop_Server;
end;

procedure TDemoEngine.Hold_Scale;
begin
  FLock.Acquire;
  try
    if FLoadActive then
      begin
        FHoldRamp := True;
        FTarget := FAlive + FConnecting;
        Log(Format('ramp frozen at %d connections', [FTarget]));
      end;
  finally
    FLock.Release;
  end;
end;

{ *
  * Pump_Slice - open at most AMax connections. Returns how many were issued.
  * Must be called with FLock held by the caller.
}
function TDemoEngine.Pump_Slice(AMax: Integer): Integer;
var
  LNeed, i: Integer;
begin
  Result := 0;
  Note_Peak;

  { Frozen: stop issuing. Checking the counter instead of the target matters,
    because a failed connect lowers the live count and would otherwise ask for a
    replacement attempt straight away. }
  if FHoldRamp then
    Exit;

  LNeed := FTarget - (FAlive + FConnecting);
  { Keep the connects in flight bounded: past a few thousand the accept path
    becomes the limit and the surplus SYNs only time out later. }
  if LNeed > C_Demo_Max_Pending - FConnecting then
    LNeed := C_Demo_Max_Pending - FConnecting;
  if LNeed <= 0 then
    Exit;
  if AMax > LNeed then
    AMax := LNeed;

  for i := 1 to AMax do
    begin
      Atomic_Inc(FConnecting);
      if Length(FSources) > 0 then
        begin
          FClient.Connect_From(FHost, FServerPort, FSources[FSourceIdx mod Length(FSources)],
            @Client_Connect_Done);
          Inc(FSourceIdx);
        end
      else
        FClient.Connect(FHost, FServerPort, @Client_Connect_Done);
    end;
  Result := AMax;
  Atomic_Add64(FIssued, AMax);
end;

{ *
  * Ramp_Run - keeps the connect pipeline full until the target is reached.
  * A slice is issued as fast as the engine accepts it, so the ramp is limited
  * by the machine, not by the UI refresh rate.
  *
  * Runs as a Z.Core TCompute task; FRampBusy is the handshake with Stop_Load.
}
procedure TDemoEngine.Ramp_Run(Sender: TCompute);
var
  LIssued: Integer;
  LStarted, LLoopStart: UInt64;
begin
  try
    while (not FRampStop) and FLoadActive do
      begin
        LLoopStart := CS_Tick_Us;
        LStarted := LLoopStart;
        if FClient = nil then
          Break;
        LIssued := Pump_Slice(512);
        FLastPumpMs := Integer((CS_Tick_Us - LStarted) div 1000);
        if LIssued = 0 then
          Sleep(5);
        Atomic_Inc64(FIter);
        FIterMs := Integer((CS_Tick_Us - LLoopStart) div 1000);
      end;
  finally
    FRampBusy := False;
  end;
end;

procedure TDemoEngine.Pump;
begin
  { Kept for the UI: it only refreshes the peak counters now, the ramp task owns
    the socket creation. }
  Note_Peak;
end;

end.
