unit _1164_IntegrityKit;

{ Demo 1164 engine: byte exact echo, checked on the way back.
  (Lazarus / FPC port)

  Every other bench answers "does it connect, how fast". This one answers
  "is it still the same bytes". Each client connection sends one packet of a
  fixed pattern (every offset carries its own byte), the server echoes exactly
  what it received, and the client compares length first, then bytes.

  Why not reuse TMiniClient: that one only counts packets, never looks inside
  them, and its smEcho server sends its own 'a..z' buffer - same length, wrong
  content. So this unit carries its own pair:

    TIntegClient - fixed pattern, one packet in flight per connection, so the
                   replies line up with the sends by construction;
    TIntegServer - echo the received bytes verbatim, with one buffer per
                   connection so a pending send can never be overwritten by the
                   next connection's reply.

  What changed for FPC, and why
    - TInterlocked does not exist: the counters go through the Atomic_* wrappers
      in _CS_Kit, which pick the 32/64 bit interlocked call in one place.
    - An engine event is a method property here; FPC refuses a plain procedure,
      so every handler is a class method and is assigned with @. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Math,
  Z.Core,
  Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _CS_Kit;

type
  { One echo buffer, owned by the connection state until the engine reports the
    send complete.

    The engine does not copy: TEpollCrossSocket.Send queues the caller's pointer
    and only hands it back in the completion callback. A single shared buffer per
    connection is therefore wrong as soon as a packet arrives in more than one
    read - the second reply would overwrite the first one while it is still
    queued. One chunk object per received piece is the only shape that stays
    correct on every platform. }
  TEchoBuf = class
  public
    Data: TBytes;
    constructor Create(ASize: Integer);
  end;

  { Per connection bookkeeping on the server. Pending holds the chunks that are
    still queued in the engine, in submission order, so the completion callback
    can release the oldest one first. }
  TConnState = class
  public
    Pending: TList;
    Lock: TCritical;
    constructor Create;
    destructor Destroy; override;
    procedure Push(AChunk: TEchoBuf);
    function Pop: TEchoBuf;
  end;

  { Client side reassembly buffer.

    A TCP read does not have to return one whole send. On Windows loopback the
    256 KB echo usually arrives in one OnReceived; on Linux epoll it arrives in
    several reads, and a demo that compares every callback against the full
    packet would then report garbage ("bad length") while the bytes are in fact
    perfect. This buffer collects the pieces until the packet is complete, so
    the check stays about the data and not about the segmentation. }
  TRecvBuf = class
  public
    Data: TBytes;
    Fill: Integer;
    constructor Create(ASize: Integer);
  end;

  TIntegClient = class
  private
    FEngine: ICrossSocket;
    FHost: string;
    FPort: Word;
    FTarget: Integer;
    FPayload: Integer;
    FBuf: TBytes;
    FRunning: Boolean;
    FWant, FAlive, FPeak, FCreated, FClosed, FFailed: Int64;
    FOk, FBadLen, FBadData: Int64;
    FBytesOut, FBytesIn: Int64;
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure On_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure Issue_One;
  public
    constructor Create(AThreads, APayload: Integer);
    destructor Destroy; override;
    procedure Start(const AHost: string; APort: Word; ATarget: Integer);
    procedure Stop;
    procedure Tick;
    procedure Reset_Stat;

    property Running: Boolean read FRunning;
    property Payload: Integer read FPayload;
    property Alive: Int64 read FAlive;
    property Peak: Int64 read FPeak;
    property Created: Int64 read FCreated;
    property Closed: Int64 read FClosed;
    property Failed: Int64 read FFailed;
    property Ok: Int64 read FOk;
    property Bad_Len: Int64 read FBadLen;
    property Bad_Data: Int64 read FBadData;
    property Bytes_In: Int64 read FBytesIn;
    property Bytes_Out: Int64 read FBytesOut;
  end;

  TIntegServer = class
  private
    FEngine: ICrossSocket;
    FCap: Integer;
    FAlive, FPeak, FAccepted, FClosed, FBytes, FReplies, FDropped: Int64;
    { Connection states are released on a later pass instead of inside the
      disconnect callback: a send completion may still be in flight on another
      I/O thread at that moment, and freeing the state under it would be a use
      after free. The list is emptied once the engine is shut down. }
    FRetired: TList;
    FRetiredLock: TCritical;
    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
    procedure On_Sent(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure Retire(AState: TConnState);
    procedure Drain_Retired;
  public
    constructor Create(AThreads, ACap: Integer);
    destructor Destroy; override;
    procedure Start(const AHost: string; APort: Word);
    procedure Stop;
    property Cap: Integer read FCap;
    property Alive: Int64 read FAlive;
    property Accepted: Int64 read FAccepted;
    property Bytes: Int64 read FBytes;
    property Replies: Int64 read FReplies;
    property Dropped: Int64 read FDropped;
  end;

implementation

{ ---------------------------------------------------------------- echo buffer }

constructor TEchoBuf.Create(ASize: Integer);
begin
  inherited Create;
  SetLength(Data, Max(64, ASize));
end;

constructor TConnState.Create;
begin
  inherited Create;
  Pending := TList.Create;
  Lock := TCritical.Create('1164-pending');
end;

destructor TConnState.Destroy;
var
  i: Integer;
begin
  for i := 0 to Pending.Count - 1 do
    TEchoBuf(Pending[i]).Free;
  FreeAndNil(Pending);
  FreeAndNil(Lock);
  inherited Destroy;
end;

procedure TConnState.Push(AChunk: TEchoBuf);
begin
  Lock.Acquire;
  try
    Pending.Add(AChunk);
  finally
    Lock.Release;
  end;
end;

function TConnState.Pop: TEchoBuf;
begin
  Result := nil;
  Lock.Acquire;
  try
    if Pending.Count > 0 then
      begin
        Result := TEchoBuf(Pending[0]);
        Pending.Delete(0);
      end;
  finally
    Lock.Release;
  end;
end;

constructor TRecvBuf.Create(ASize: Integer);
begin
  inherited Create;
  SetLength(Data, Max(64, ASize));
  Fill := 0;
end;

{ -------------------------------------------------------------------- server }

constructor TIntegServer.Create(AThreads, ACap: Integer);
begin
  inherited Create;
  FCap := Max(64, ACap);
  FRetired := TList.Create;
  FRetiredLock := TCritical.Create('1164-retired');
  FEngine := TCrossSocket.Create(Max(1, AThreads));
  FEngine.OnConnected := @On_Connected;
  FEngine.OnDisconnected := @On_Disconnected;
  FEngine.OnReceived := @On_Received;
end;

destructor TIntegServer.Destroy;
begin
  Stop;
  FreeAndNil(FRetired);
  FreeAndNil(FRetiredLock);
  inherited Destroy;
end;

procedure TIntegServer.Start(const AHost: string; APort: Word);
begin
  FEngine.Listen(AHost, APort, @On_Listened);
end;

procedure TIntegServer.Stop;
var
  L: ICrossSocket;
begin
  { Move the reference out first: Shutdown runs on this thread while the engine
    I/O threads may still call the handlers, and the local keeps the object
    alive until both calls are done. }
  L := FEngine;
  FEngine := nil;
  if L <> nil then
    begin
      L.CloseAll;
      L.Shutdown;
    end;
  FAlive := 0;
  Drain_Retired;
end;

procedure TIntegServer.Retire(AState: TConnState);
begin
  FRetiredLock.Acquire;
  try
    FRetired.Add(AState);
  finally
    FRetiredLock.Release;
  end;
end;

procedure TIntegServer.Drain_Retired;
var
  i: Integer;
  LList: TList;
begin
  { Only called once the engine is shut down, so no callback can observe a
    state while it is being freed. }
  LList := TList.Create;
  FRetiredLock.Acquire;
  try
    for i := 0 to FRetired.Count - 1 do
      LList.Add(FRetired[i]);
    FRetired.Clear;
  finally
    FRetiredLock.Release;
  end;
  try
    for i := 0 to LList.Count - 1 do
      TConnState(LList[i]).Free;
  finally
    LList.Free;
  end;
end;

procedure TIntegServer.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  { Nothing to do: accept counting happens in On_Connected. }
end;

procedure TIntegServer.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := Atomic_Inc64(FAlive);
  Atomic_Inc64(FAccepted);
  Atomic_Max64(FPeak, LNow);
  { The state lives as long as the connection object does; it is retired, not
    freed, when the connection drops. }
  AConnection.UserData := TConnState.Create;
end;

procedure TIntegServer.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LState: TConnState;
begin
  Atomic_Dec64(FAlive);
  Atomic_Inc64(FClosed);
  LState := TConnState(AConnection.UserData);
  AConnection.UserData := nil;
  if LState <> nil then
    Retire(LState);
end;

procedure TIntegServer.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LState: TConnState;
  LChunk: TEchoBuf;
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  Atomic_Add64(FBytes, ALen);

  LState := TConnState(AConnection.UserData);
  if LState = nil then
    Exit;

  if ALen > FCap then
    begin
      { Bigger than the agreed packet size: cannot echo it verbatim, and a
        silent short reply would be a lie. Count it and say nothing back. }
      Atomic_Inc64(FDropped);
      Exit;
    end;

  { A fresh buffer per received piece: the engine keeps the pointer queued until
    the send completes, and this packet may well arrive as several reads. }
  LChunk := TEchoBuf.Create(ALen);
  Move(ABuf^, LChunk.Data[0], ALen);
  { Push before sending: the completion callback can fire on another thread the
    moment the send is queued. }
  LState.Push(LChunk);
  AConnection.SendBuf(@LChunk.Data[0], ALen, @On_Sent);
  Atomic_Inc64(FReplies);
end;

procedure TIntegServer.On_Sent(AConnection: ICrossConnection; ASuccess: Boolean);
var
  LState: TConnState;
  LChunk: TEchoBuf;
begin
  LState := TConnState(AConnection.UserData);
  if LState = nil then
    Exit;
  { Sends on one connection complete in submission order, so the oldest chunk on
    the queue is the one that just finished. }
  LChunk := LState.Pop;
  if LChunk <> nil then
    LChunk.Free;
end;

{ -------------------------------------------------------------------- client }

constructor TIntegClient.Create(AThreads, APayload: Integer);
var
  i: Integer;
begin
  inherited Create;
  FPayload := Max(16, APayload);
  SetLength(FBuf, FPayload);
  { The pattern: a different byte at every offset, so a shift, a truncation or a
    cross wired packet cannot survive the compare. }
  for i := 0 to FPayload - 1 do
    FBuf[i] := Byte((i * 31 + 7) and $FF);

  FEngine := TCrossSocket.Create(Max(1, AThreads));
  FEngine.OnConnected := @On_Connected;
  FEngine.OnDisconnected := @On_Disconnected;
  FEngine.OnReceived := @On_Received;
end;

destructor TIntegClient.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TIntegClient.Reset_Stat;
begin
  FCreated := 0;
  FClosed := 0;
  FFailed := 0;
  FOk := 0;
  FBadLen := 0;
  FBadData := 0;
  FBytesIn := 0;
  FBytesOut := 0;
  FPeak := FAlive;
end;

procedure TIntegClient.Start(const AHost: string; APort: Word; ATarget: Integer);
begin
  FHost := AHost;
  FPort := APort;
  FTarget := Max(1, ATarget);
  FWant := 0;
  FRunning := True;
end;

procedure TIntegClient.Stop;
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

procedure TIntegClient.Tick;
var
  i, LBudget: Integer;
  LDeficit: Int64;
begin
  if (not FRunning) or (FEngine = nil) then
    Exit;

  LDeficit := Int64(FTarget) - FWant;
  if LDeficit <= 0 then
    Exit;

  LBudget := Max(1, FTarget div 4);
  if LDeficit < LBudget then
    LBudget := Integer(LDeficit);

  { A quarter of the target per tick: the batch fills in a few hundred ms
    without one tick trying to post thousands of connects at once. }
  for i := 1 to LBudget do
    begin
      Atomic_Inc64(FWant);
      Issue_One;
    end;
end;

procedure TIntegClient.Issue_One;
begin
  if FEngine = nil then
    Exit;
  FEngine.Connect(FHost, FPort, @On_Connect_Result);
end;

procedure TIntegClient.On_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  if not ASuccess then
    begin
      Atomic_Inc64(FFailed);
      if FRunning and (FWant > 0) then
        Atomic_Dec64(FWant);
    end;
end;

procedure TIntegClient.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := Atomic_Inc64(FAlive);
  Atomic_Inc64(FCreated);
  Atomic_Max64(FPeak, LNow);

  { One reassembly buffer per connection: replies from different connections
    must never be mixed into the same packet. }
  AConnection.UserData := TRecvBuf.Create(FPayload);

  AConnection.SendBuf(@FBuf[0], FPayload, nil);
  Atomic_Add64(FBytesOut, FPayload);
end;

procedure TIntegClient.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LBuf: TRecvBuf;
begin
  Atomic_Dec64(FAlive);
  Atomic_Inc64(FClosed);
  LBuf := TRecvBuf(AConnection.UserData);
  AConnection.UserData := nil;
  if LBuf <> nil then
    LBuf.Free;
end;

procedure TIntegClient.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LBuf: TRecvBuf;
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  LBuf := TRecvBuf(AConnection.UserData);
  if LBuf = nil then
    Exit;
  Atomic_Add64(FBytesIn, ALen);

  { More bytes than the packet can hold means the stream lost its framing:
    count it as a length error and start over instead of corrupting the next
    packet with the leftovers. }
  if ALen > FPayload - LBuf.Fill then
    begin
      Atomic_Inc64(FBadLen);
      LBuf.Fill := 0;
      Exit;
    end;

  Move(ABuf^, LBuf.Data[LBuf.Fill], ALen);
  Inc(LBuf.Fill, ALen);
  if LBuf.Fill < FPayload then
    Exit;                       { wait for the remaining pieces }

  LBuf.Fill := 0;
  if CompareMem(@LBuf.Data[0], @FBuf[0], FPayload) then
    Atomic_Inc64(FOk)
  else
    Atomic_Inc64(FBadData);

  { Exactly one packet in flight per connection: send the next one only after the
    reply is complete, so the sequence stays aligned without any header. }
  if FRunning and (FEngine <> nil) then
    begin
      AConnection.SendBuf(@FBuf[0], FPayload, nil);
      Atomic_Add64(FBytesOut, FPayload);
    end;
end;

end.
