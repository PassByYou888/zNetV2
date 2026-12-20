unit _1164_IntegrityKit;

{ Demo 1164 engine: byte exact echo, checked on the way back.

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
}

{$D-}
{$H+}

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Math,
  Z.Core,
  Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket;

type
  { Owned by the connection object, freed when it disconnects: the engine keeps
    the pointer until the send completes, so the buffer must outlive the call
    but not the connection. }
  TEchoBuf = class
  public
    Data: TBytes;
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
    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);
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

{ -------------------------------------------------------------------- server }

constructor TIntegServer.Create(AThreads, ACap: Integer);
begin
  inherited Create;
  FCap := Max(64, ACap);
  FEngine := TCrossSocket.Create(Max(1, AThreads));
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;
end;

destructor TIntegServer.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TIntegServer.Start(const AHost: string; APort: Word);
begin
  FEngine.Listen(AHost, APort, On_Listened);
end;

procedure TIntegServer.Stop;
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

procedure TIntegServer.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  { Nothing to do: accept counting happens in On_Connected. }
end;

procedure TIntegServer.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := TInterlocked.Increment(FAlive);
  TInterlocked.Increment(FAccepted);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);
  { One buffer per connection: a reply waiting to go out can never be clobbered
    by another connection's reply. }
  AConnection.UserData := TEchoBuf.Create(FCap);
end;

procedure TIntegServer.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LBuf: TEchoBuf;
begin
  TInterlocked.Decrement(FAlive);
  TInterlocked.Increment(FClosed);
  LBuf := TEchoBuf(AConnection.UserData);
  AConnection.UserData := nil;
  LBuf.Free;
end;

procedure TIntegServer.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LBuf: TEchoBuf;
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  TInterlocked.Add(FBytes, ALen);

  LBuf := TEchoBuf(AConnection.UserData);
  if (LBuf = nil) or (ALen > Length(LBuf.Data)) then
    begin
      { Bigger than the agreed packet size: cannot echo it verbatim, and a
        silent short reply would be a lie. Count it and say nothing back. }
      TInterlocked.Increment(FDropped);
      Exit;
    end;

  Move(ABuf^, LBuf.Data[0], ALen);
  AConnection.SendBuf(@LBuf.Data[0], ALen, nil);
  TInterlocked.Increment(FReplies);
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
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;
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

  for i := 1 to LBudget do
    begin
      TInterlocked.Increment(FWant);
      Issue_One;
    end;
end;

procedure TIntegClient.Issue_One;
begin
  if FEngine = nil then
    Exit;
  FEngine.Connect(FHost, FPort, On_Connect_Result);
end;

procedure TIntegClient.On_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  if not ASuccess then
    begin
      TInterlocked.Increment(FFailed);
      if FRunning and (FWant > 0) then
        TInterlocked.Decrement(FWant);
    end;
end;

procedure TIntegClient.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := TInterlocked.Increment(FAlive);
  TInterlocked.Increment(FCreated);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);

  AConnection.SendBuf(@FBuf[0], FPayload, nil);
  TInterlocked.Add(FBytesOut, FPayload);
end;

procedure TIntegClient.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  TInterlocked.Decrement(FAlive);
  TInterlocked.Increment(FClosed);
end;

procedure TIntegClient.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  TInterlocked.Add(FBytesIn, ALen);

  if ALen <> FPayload then
    TInterlocked.Increment(FBadLen)
  else if CompareMem(ABuf, @FBuf[0], FPayload) then
    TInterlocked.Increment(FOk)
  else
    TInterlocked.Increment(FBadData);

  { Exactly one packet in flight per connection: send the next one only after the
    reply is back, so the sequence stays aligned without any header. }
  if FRunning and (FEngine <> nil) then
    begin
      AConnection.SendBuf(@FBuf[0], FPayload, nil);
      TInterlocked.Add(FBytesOut, FPayload);
    end;
end;

end.
