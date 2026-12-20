unit _1493_LoadServerMain;
{ Server side of the CrossSocket load lab.

  Why a subclass instead of a demo page: the point is to prove the shared
  library under 100k sockets, so the server has to run headless, count what it
  really accepted, and be measurable from the outside. TZNet_Server already
  calls DoIOConnectAfter / DoIODisconnect on every peer, so the counters cost
  nothing extra and reflect the framework's own view of the connection set
  rather than a guess made from the TCP table. }

interface

uses
  SysUtils, Classes, System.SyncObjs, System.Diagnostics,
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib, Z.DFE, Z.Net,
  Z.Net.PhysicsIO;

type
  TCountedServer = class(TPhysicsServer)
  private
    FACcepted: Integer;
    FClosed: Integer;
    FActive: Integer;
    FPeak: Integer;
  protected
    // Framework_Internal_IO_Create is the hook the server actually calls when a
    // peer object is built for an accepted socket; DoIOConnectAfter exists but
    // is never invoked on the accept path (measured: accepted stayed 0 while
    // DoIODisconnect reported 2000), so the counter has to hang here.
    procedure Framework_Internal_IO_Create(const Sender: TPeerIO); override;
    procedure Framework_Internal_IO_Destroy(const Sender: TPeerIO); override;
  public
    property Accepted: Integer read FACcepted;
    property Closed: Integer read FClosed;
    property Active: Integer read FActive;
    property Peak: Integer read FPeak;
  end;

  TLabEcho = class
    procedure Echo(Sender: TPeerIO; InData: string; var OutData: string);
  end;

function RunLoadServer(APort: Word; ARunSeconds, AMaxConn: Integer): Integer;

implementation

procedure TCountedServer.Framework_Internal_IO_Create(const Sender: TPeerIO);
var
  n: Integer;
begin
  inherited Framework_Internal_IO_Create(Sender);
  TInterlocked.Increment(FAccepted);
  n := TInterlocked.Increment(FActive);
  // Peak has to be raised under a compare-exchange loop: two accepts landing at
  // the same instant would otherwise both read the old peak and one would be
  // lost, which is exactly the number the test is about.
  while True do
    begin
      if n <= FPeak then
        Break;
      if TInterlocked.CompareExchange(FPeak, n, FPeak) = FPeak then
        Break;
    end;
end;

procedure TCountedServer.Framework_Internal_IO_Destroy(const Sender: TPeerIO);
begin
  TInterlocked.Increment(FClosed);
  TInterlocked.Decrement(FActive);
  inherited Framework_Internal_IO_Destroy(Sender);
end;

function NowMs: Cardinal;
begin
  // Portable millisecond clock: GetTickCount does not exist outside Windows, and
  // the Linux build of this lab is part of the point.
  {$IFDEF MSWINDOWS}
  Result := GetTickCount;
  {$ELSE}
  Result := Cardinal(TStopwatch.GetTimeStamp * 1000 div TStopwatch.Frequency);
  {$ENDIF}
end;

function HandleCountOfSelf: Cardinal;
begin
  {$IFDEF MSWINDOWS}
  GetProcessHandleCount(GetCurrentProcess, Result);
  {$ELSE}
  Result := 0; // no cheap equivalent; /proc/<pid>/fd is the caller's job
  {$ENDIF}
end;

procedure TLabEcho.Echo(Sender: TPeerIO; InData: string; var OutData: string);
begin
  // Same shape as the 1492 page: the reply has to carry the request so the
  // client can prove it is its own answer and not a stray packet.
  OutData := 'pong ' + InData;
end;

function RunLoadServer(APort: Word; ARunSeconds, AMaxConn: Integer): Integer;
var
  srv: TCountedServer;
  echo: TLabEcho;
  
  hCount: Cardinal;
  t0, tPrint: Cardinal;
  lastAccepted: Integer;
begin
  Result := 1;
  echo := TLabEcho.Create;
  srv := TCountedServer.Create;
  try
    // The framework default is 20000, and at exactly that count the accept gate
    // closes: new TCP handshakes still complete, but no PeerIO is built for them.
    // Measured at 20k before this was raised. The lab asks for its own ceiling.
    srv.MaxConnection := AMaxConn;
    srv.RegisterConsole('lab/echo').OnExecute := echo.Echo;
    if not srv.StartService('0.0.0.0', APort) then
      begin
        WriteLn(Format('start_failed port=%d', [APort]));
        Exit;
      end;
    WriteLn(Format('listening port=%d run_seconds=%d max_conn=%d', [APort, ARunSeconds, AMaxConn]));
    Flush(Output);

    t0 := NowMs;
    tPrint := t0;
    lastAccepted := 0;
    while True do
      begin
        srv.Progress;
        // No-arg overload on purpose: the (Check_Time_) overload spins until
        // GetTimeTick moves, which on a 15.6ms tick machine turns every loop
        // into a 15.6ms stall. The no-arg one drains the sync queue and returns.
        Check_Soft_Thread_Synchronize;
        Sleep(1);

        if NowMs - tPrint >= 1000 then
          begin
            tPrint := NowMs;
            hCount := HandleCountOfSelf;
            WriteLn(Format('t=%d accepted=%d active=%d peak=%d closed=%d rate=%d/s handles=%d',
              [NowMs - t0, srv.Accepted, srv.Active, srv.Peak, srv.Closed,
              srv.Accepted - lastAccepted, hCount]));
            Flush(Output);
            lastAccepted := srv.Accepted;
          end;

        if (ARunSeconds > 0) and (Integer(NowMs - t0) >= ARunSeconds * 1000) then
          Break;
      end;

    WriteLn(Format('stopping accepted=%d active=%d peak=%d closed=%d',
      [srv.Accepted, srv.Active, srv.Peak, srv.Closed]));
    Flush(Output);
    srv.StopService;
    // Give the physics threads a moment to unwind so the handle count printed
    // here describes the stopped state, not the middle of CloseAll.
    Sleep(1500);
    hCount := HandleCountOfSelf;
    WriteLn(Format('stopped handles=%d', [hCount]));
    Flush(Output);
    Result := 0;
  finally
    srv.Free;
    echo.Free;
  end;
end;

end.
