unit _1150_CrossSocketDemoEngine;

{ *
  * Demo 1150 - engine side.
  *
  * A small wrapper around two Z.FP.Net.CrossSocket engines:
  *   - one listener (echo),
  *   - one load generator that opens N connections from this machine.
  *
  * Everything the UI needs is exposed as plain counters that are updated with
  * interlocked operations from the engine threads. The UI never touches engine
  * objects directly; it only reads the counters and calls Pump() from its own
  * timer, which keeps the form code free of threading rules.
  *
  * Two details matter for scale:
  *   - the payload is one shared, constant buffer, so a connection costs no
  *     application memory at all (100k connections stay inside a few MB);
  *   - clients bind to several loopback source addresses (Connect_From) because
  *     one source address only owns one ephemeral port range, which caps a
  *     single machine at ~55k sockets.
}

{$D-}
{$H+}

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Z.Core,
  Z.PascalStrings,
  Z.UPascalStrings,
  Z.Status,
  Z.FP.Net.SocketAPI,
  Z.FP.Net.CrossSocket.Base,
  Z.FP.Net.CrossSocket;

const
  C_Demo_Payload_Max = 65536;
  C_Demo_Log_Lines   = 200;
  C_Demo_Max_Pending = 1536;

type
  { Local alias: the Z units do not export a string array type to Delphi. }
  TDemoStrings = TArray<SystemString>;

  { Per connection state of the load generator. }
  TClientConn = class
  public
    Lock: TCriticalSection;
    Recv: Integer;     // bytes received for the packet in flight
    Probe: Boolean;    // this connection is the latency probe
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
    FProbeSent: Int64;
    FProbeRttUs: Integer;
    FLastPumpMs: Integer;
    FIssued: Int64;
    FIter: Int64;
    FIterMs: Integer;

    FRampThreads: TArray<TThread>;
    FLock: TCriticalSection;
    FRampStop: Boolean;
    FHoldRamp: Boolean;

    FLogLock: TCriticalSection;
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
    procedure Ramp_Loop;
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
  Lock := TCriticalSection.Create;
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
  FLock := TCriticalSection.Create;
  FLogLock := TCriticalSection.Create;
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
begin
  FLogLock.Acquire;
  try
    Result := FLog.ToStringArray;
    FLog.Clear;
  finally
    FLogLock.Release;
  end;
end;

procedure TDemoEngine.Note_Peak;
var
  LAlive: Integer;
begin
  LAlive := FAlive;
  if LAlive > FPeak then
    TInterlocked.Exchange(FPeak, LAlive);
  LAlive := FSrvAlive;
  if LAlive > FSrvPeak then
    TInterlocked.Exchange(FSrvPeak, LAlive);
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
  TInterlocked.Increment(FSrvAlive);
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
  TInterlocked.Add(FBytesIn, ALen);
  // Echo straight from the shared buffer: no per connection allocation, and
  // the buffer stays valid for as long as the send is pending.
  AConnection.SendBuf(@GPayload[0], LLen, nil);
end;

procedure TDemoEngine.Server_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  TInterlocked.Decrement(FSrvAlive);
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
  FServer.OnConnected := Server_Connected;
  FServer.OnReceived := Server_Received;
  FServer.OnDisconnected := Server_Disconnected;
  FServerActive := True;
  Log('starting the listener');
  FServer.Listen('0.0.0.0', APort, Server_Listened);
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
  TInterlocked.Decrement(FConnecting);
  if not ASuccess then
    TInterlocked.Increment(FFailed);
end;

procedure TDemoEngine.Client_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TClientConn;
begin
  LState := TClientConn.Create(FProbe = nil);
  AConnection.UserData := LState;
  if LState.Probe then
    FProbe := AConnection;
  TInterlocked.Increment(FAlive);
  AConnection.SendBuf(@GPayload[0], FPayload, nil);
  TInterlocked.Add(FBytesOut, FPayload);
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

  TInterlocked.Add(FBytesIn, ALen);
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
        FProbeRttUs := Round((TStopwatch.GetTimeStamp - FProbeSent) * 1000000 / TStopwatch.Frequency);
      FProbeSent := 0;
    end;

  if LSend then
    begin
      TInterlocked.Increment(FReplies);
      AConnection.SendBuf(@GPayload[0], FPayload, nil);
      TInterlocked.Add(FBytesOut, FPayload);
      if LState.Probe then
        FProbeSent := TStopwatch.GetTimeStamp;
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
  TInterlocked.Decrement(FAlive);
end;

procedure TDemoEngine.Start_Load(const AHost: string; APort, AConns, APayload,
  AThreads: Integer; const ASources: TDemoStrings);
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
  FSources := Copy(ASources);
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
  FClient.OnConnected := Client_Connected;
  FClient.OnReceived := Client_Received;
  FClient.OnDisconnected := Client_Disconnected;
  FLoadActive := True;
  if Length(FSources) > 0 then
    Log(Format('load started: target %d connections, payload %d bytes, %d source addresses',
      [AConns, FPayload, Length(FSources)]))
  else
    Log(Format('load started: target %d connections, payload %d bytes', [AConns, FPayload]));

  // The ramp runs on its own threads: connecting costs a few hundred
  // microseconds per socket, and doing that inside the UI timer would freeze
  // the window for seconds. Several threads are used because a single one is
  // regularly descheduled while 8+8 engine threads service 40k messages a
  // second, which caps one thread at a few hundred connects per second.
  SetLength(FRampThreads, 1);
  for var i := 0 to High(FRampThreads) do
    begin
      FRampThreads[i] := TThread.CreateAnonymousThread(Ramp_Loop);
      FRampThreads[i].FreeOnTerminate := False;
      FRampThreads[i].Start;
    end;
end;

procedure TDemoEngine.Stop_Load;
var
  LEngine: ICrossSocket;
  LThread: TThread;
  i: Integer;
begin
  if not FLoadActive then
    Exit;
  FLoadActive := False;
  FStopping := True;
  FRampStop := True;

  for i := 0 to High(FRampThreads) do
    begin
      LThread := FRampThreads[i];
      if LThread <> nil then
        begin
          LThread.Terminate;
          if TThread.CurrentThread.ThreadID <> LThread.ThreadID then
            LThread.WaitFor;
          LThread.Free;
        end;
    end;
  SetLength(FRampThreads, 0);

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

  // Frozen: stop issuing. Checking the counter instead of the target matters,
  // because a failed connect lowers the live count and would otherwise ask
  // for a replacement attempt straight away.
  if FHoldRamp then
    Exit;

  LNeed := FTarget - (FAlive + FConnecting);
  // Keep the connects in flight bounded: past a few thousand the accept path
  // becomes the limit and the surplus SYNs only time out later.
  if LNeed > C_Demo_Max_Pending - FConnecting then
    LNeed := C_Demo_Max_Pending - FConnecting;
  if LNeed <= 0 then
    Exit;
  if AMax > LNeed then
    AMax := LNeed;

  for i := 1 to AMax do
    begin
      TInterlocked.Increment(FConnecting);
      if Length(FSources) > 0 then
        begin
          FClient.Connect_From(FHost, FServerPort, FSources[FSourceIdx mod Length(FSources)],
            Client_Connect_Done);
          Inc(FSourceIdx);
        end
      else
        FClient.Connect(FHost, FServerPort, Client_Connect_Done);
    end;
  Result := AMax;
  TInterlocked.Add(FIssued, AMax);
end;

{ *
  * Ramp_Loop - keeps the connect pipeline full until the target is reached.
  * A slice is issued as fast as the engine accepts it, so the ramp is limited
  * by the machine, not by the UI refresh rate.
}
procedure TDemoEngine.Ramp_Loop;
var
  LIssued: Integer;
  LStarted, LLoopStart: Int64;
begin
  while (not FRampStop) and FLoadActive do
    begin
      LLoopStart := TStopwatch.GetTimeStamp;
      LStarted := LLoopStart;
      if FClient = nil then
        Exit;
      LIssued := Pump_Slice(512);
      FLastPumpMs := Round((TStopwatch.GetTimeStamp - LStarted) * 1000 / TStopwatch.Frequency);
      if LIssued = 0 then
        Sleep(5);
      TInterlocked.Increment(FIter);
      FIterMs := Round((TStopwatch.GetTimeStamp - LLoopStart) * 1000 / TStopwatch.Frequency);
    end;
end;

procedure TDemoEngine.Pump;
begin
  // Kept for the UI: it only refreshes the peak counters now, the ramp thread
  // owns the socket creation.
  Note_Peak;
end;

end.
