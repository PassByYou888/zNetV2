unit _115x_EngineKit;

{ Shared engine wrappers for the demos that need a peer inside one process.

  Two small classes only:
    1) TMiniServer - starts one listener and either echoes or swallows;
    2) TMiniClient - ramps to a target connection count, keeps one payload in
       flight per connection, counts bytes, replies and failures.

  The forms only read counters every 250 ms; nothing in here touches the UI.
  Every counter is updated with TInterlocked because callbacks run on the engine
  I/O threads, not on the main thread. }

{$D-}
{$H+}

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Math,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket;

type
  TServerMode = (smEcho, smSink);

  { Per connection receive accumulator. A 256 KB payload arrives in many TCP
    reads; without this counter every read would trigger a new full payload and
    the "throughput" would be nothing but send amplification. }
  TBenchConn = class
  public
    Lock: TCriticalSection;
    Recv: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

  { One listener, many answered connections. }
  TMiniServer = class
  private
    FEngine: ICrossSocket;
    FMode: TServerMode;
    FKickOnK: Boolean;
    FBytes: Int64;
    FReplies: Int64;
    FAlive: Int64;
    FPeak: Int64;
    FAccepted: Int64;
    FClosed: Int64;
    FKicked: Int64;
    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
  public
    FBuf: TBytes;
    constructor Create(AThreads: Integer; AMode: TServerMode);
    destructor Destroy; override;
    procedure Start(const AHost: string; APort: Word);
    procedure Stop;
    procedure Reset_Stat;

    property Mode: TServerMode read FMode write FMode;
    { When on, a payload starting with 'K' is answered and the connection is
      dropped right after, which is how the reconnect demo forces a retry. }
    property Kick_On_K: Boolean read FKickOnK write FKickOnK;
    property Alive: Int64 read FAlive;
    property Peak: Int64 read FPeak;
    property Accepted: Int64 read FAccepted;
    property Closed: Int64 read FClosed;
    property Kicked: Int64 read FKicked;
    property Bytes: Int64 read FBytes;
    property Replies: Int64 read FReplies;
  end;

  { Load client: ramps to a target, then one payload out per payload in. }
  TMiniClient = class
  private
    FEngine: ICrossSocket;
    FHost: string;
    FPort: Word;
    FTarget: Integer;
    FPayload: Integer;
    FRate: Integer;
    FAutoReconnect: Boolean;
    FWant: Int64;
    FCreated: Int64;
    FAlive: Int64;
    FPeak: Int64;
    FClosed: Int64;
    FFailed: Int64;
    FReplied: Int64;
    FReconnect: Int64;
    FBytesIn: Int64;
    FBytesOut: Int64;
    FRunning: Boolean;
    FBuf: TBytes;
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure On_Send_Done(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure On_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure Issue_One;
  public
    Send0: Byte;
    Kick: Byte;
    { Send a 'K' payload every N replies to provoke a peer side drop. 0 = never. }
    Kick_Every: Integer;
    Recv_Total: Int64;
    constructor Create(AThreads: Integer);
    destructor Destroy; override;
    procedure Start(const AHost: string; APort: Word; ATarget, APayload, ARate: Integer);
    procedure Stop;
    procedure Reset_Stat;
    { Called from the form timer: tops the connection count up to the target.
      One tick adds at most Rate/4 connections, so the stack is never flooded. }
    procedure Tick;
    { Raise the target while running; the next ticks add the difference. }
    procedure Aim(ATarget: Integer);

    property Running: Boolean read FRunning;
    property Auto_Reconnect: Boolean read FAutoReconnect write FAutoReconnect;
    property Target: Integer read FTarget;
    property Alive: Int64 read FAlive;
    property Peak: Int64 read FPeak;
    property Created: Int64 read FCreated;
    property Closed: Int64 read FClosed;
    property Failed: Int64 read FFailed;
    property Replies: Int64 read FReplied;
    property Reconnects: Int64 read FReconnect;
    property BytesIn: Int64 read FBytesIn;
    property BytesOut: Int64 read FBytesOut;
  end;

implementation

constructor TBenchConn.Create;
begin
  inherited Create;
  Lock := TCriticalSection.Create;
end;

destructor TBenchConn.Destroy;
begin
  Lock.Free;
  inherited Destroy;
end;

{ ------------------------------------------------------------------- server }

constructor TMiniServer.Create(AThreads: Integer; AMode: TServerMode);
var
  i: Integer;
begin
  inherited Create;
  FMode := AMode;
  SetLength(FBuf, 262144);
  for i := 0 to High(FBuf) do
    FBuf[i] := Byte(Ord('a') + (i mod 26));
  FEngine := TCrossSocket.Create(Max(1, AThreads));
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;
end;

destructor TMiniServer.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TMiniServer.Start(const AHost: string; APort: Word);
begin
  FEngine.Listen(AHost, APort, On_Listened);
end;

procedure TMiniServer.Stop;
var
  L: ICrossSocket;
begin
  L := FEngine;
  FEngine := nil;
  if L <> nil then
    begin
      L.CloseAll;
      L.Shutdown;
    end;
  FAlive := 0;
end;

procedure TMiniServer.Reset_Stat;
begin
  FBytes := 0; FReplies := 0; FAccepted := 0; FClosed := 0; FKicked := 0;
  FPeak := FAlive;
end;

procedure TMiniServer.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  { Success is read back by the form from Alive/Accepted; nothing to do here. }
end;

procedure TMiniServer.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := TInterlocked.Increment(FAlive);
  TInterlocked.Increment(FAccepted);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);
end;

procedure TMiniServer.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  TInterlocked.Decrement(FAlive);
  TInterlocked.Increment(FClosed);
end;

procedure TMiniServer.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LKick: Boolean;
  LLen: Integer;
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  TInterlocked.Add(FBytes, ALen);

  if FMode = smSink then
    Exit;

  LLen := ALen;
  if LLen > Length(FBuf) then
    LLen := Length(FBuf);

  { The answer uses the member buffer: no allocation per message, and the buffer
    stays valid while the send is in flight. }
  AConnection.SendBuf(@FBuf[0], LLen, nil);
  TInterlocked.Increment(FReplies);

  LKick := FKickOnK and (PByte(ABuf)^ = Ord('K'));
  if LKick then
    begin
      TInterlocked.Increment(FKicked);
      AConnection.Disconnect;
    end;
end;

{ ------------------------------------------------------------------- client }

constructor TMiniClient.Create(AThreads: Integer);
begin
  inherited Create;
  Send0 := Ord('a');
  Kick := Ord('K');
  FEngine := TCrossSocket.Create(Max(1, AThreads));
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;
end;

destructor TMiniClient.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TMiniClient.Reset_Stat;
begin
  FCreated := 0; FClosed := 0; FFailed := 0; FReplied := 0; FReconnect := 0;
  FBytesIn := 0; FBytesOut := 0; FPeak := FAlive; Recv_Total := 0;
end;

procedure TMiniClient.Start(const AHost: string; APort: Word;
  ATarget, APayload, ARate: Integer);
begin
  FHost := AHost;
  FPort := APort;
  FTarget := Max(1, ATarget);
  FPayload := Max(1, APayload);
  FRate := Max(1, ARate);
  FWant := 0;
  SetLength(FBuf, FPayload);
  FillChar(FBuf[0], FPayload, Send0);
  FRunning := True;
end;

procedure TMiniClient.Stop;
var
  L: ICrossSocket;
begin
  FRunning := False;
  L := FEngine;
  FEngine := nil;
  if L <> nil then
    begin
      L.CloseAll;
      L.Shutdown;
    end;
  FAlive := 0;
end;

procedure TMiniClient.Tick;
var
  i, LBudget: Integer;
  LDeficit: Int64;
begin
  if (not FRunning) or (FEngine = nil) then
    Exit;

  LDeficit := FTarget - FWant;
  if LDeficit <= 0 then
    Exit;

  LBudget := Max(1, FRate div 4);
  if LDeficit < LBudget then
    LBudget := Integer(LDeficit);

  for i := 1 to LBudget do
    begin
      TInterlocked.Increment(FWant);
      Issue_One;
    end;
end;

procedure TMiniClient.Aim(ATarget: Integer);
begin
  FTarget := Max(1, ATarget);
end;

procedure TMiniClient.Issue_One;
begin
  if FEngine = nil then
    Exit;
  FEngine.Connect(FHost, FPort, On_Connect_Result);
end;

procedure TMiniClient.On_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  if not ASuccess then
    begin
      TInterlocked.Increment(FFailed);
      { While ramping, give the slot back so the next tick retries it. }
      if FRunning and (FWant > 0) then
        TInterlocked.Decrement(FWant);
    end;
end;

procedure TMiniClient.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
  LConn: TBenchConn;
begin
  LNow := TInterlocked.Increment(FAlive);
  TInterlocked.Increment(FCreated);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);

  LConn := TBenchConn.Create;
  AConnection.UserData := LConn;

  { First payload goes out on connect; after that the replies drive the loop,
    so each connection keeps exactly one payload in flight. }
  AConnection.SendBuf(@FBuf[0], FPayload, On_Send_Done);
  TInterlocked.Add(FBytesOut, FPayload);
end;

procedure TMiniClient.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LConn: TBenchConn;
begin
  LConn := TBenchConn(AConnection.UserData);
  if LConn <> nil then
    begin
      AConnection.UserData := nil;
      LConn.Free;
    end;

  TInterlocked.Decrement(FAlive);
  TInterlocked.Increment(FClosed);
  { Auto reconnect: put this slot back into the queue. }
  if FRunning and FAutoReconnect then
    begin
      TInterlocked.Increment(FReconnect);
      TInterlocked.Decrement(FWant);
    end;
end;

procedure TMiniClient.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LN: Int64;
  LConn: TBenchConn;
  LReply, LKick: Boolean;
begin
  if ALen <= 0 then
    Exit;
  TInterlocked.Add(FBytesIn, ALen);
  if not FRunning then
    Exit;

  LConn := TBenchConn(AConnection.UserData);
  if LConn = nil then
    Exit;

  { Reply only when a whole payload has arrived, otherwise large payloads turn
    into one send per read and the counters lie. }
  LReply := False;
  LConn.Lock.Acquire;
  try
    Inc(LConn.Recv, ALen);
    if (FPayload <= 1) or (LConn.Recv >= FPayload) then
      begin
        LConn.Recv := 0;
        LReply := True;
      end;
  finally
    LConn.Lock.Release;
  end;

  if not LReply then
    Exit;

  { One count per whole payload, not per socket read: a 256 KB answer arrives
    in several reads and would otherwise inflate the reply counter. }
  TInterlocked.Increment(FReplied);
  LN := TInterlocked.Increment(Recv_Total);
  LKick := (Kick_Every > 0) and ((LN mod Kick_Every) = 0);
  if LKick then
    AConnection.SendBuf(@Kick, 1, On_Send_Done)
  else
    AConnection.SendBuf(@FBuf[0], FPayload, On_Send_Done);
  TInterlocked.Add(FBytesOut, FPayload);
end;

procedure TMiniClient.On_Send_Done(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  { Nothing to do: the answer arriving is what drives the next send. }
end;

end.
