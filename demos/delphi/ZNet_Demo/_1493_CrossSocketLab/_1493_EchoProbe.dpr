program _1493_EchoProbe;
{ ZNet client probe used during the connection load test.

  Why it exists: the 100k sockets are opened with raw Winsock, which speaks no
  ZNet framing at all, so they can prove "accepted and kept open" but not "the
  service still answers". This probe speaks the real console protocol against
  the same listener while the socket load is up, so a reply there means the
  command path (PeerIO -> console registry -> reply) still works under load.

  The reply callback is a class method (SendConsoleCmdM) rather than an inline
  anonymous method: the anonymous form would not bind to this overload from a
  program body, and a named method is easier to step through anyway.

  Args: host port count }

{$APPTYPE CONSOLE}

uses
  SysUtils, Windows, System.Diagnostics, System.SyncObjs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib, Z.Net, Z.Net.PhysicsIO;

type
  TEchoProbe = class
  public
    SendTs: Int64;
    SumUs: Int64;
    MinUs: Int64;
    MaxUs: Int64;
    Ok: Integer;
    Done: Integer;
    procedure OnReply(Sender: TPeerIO; Result_: string);
  end;

function UsBetween(A, B: Int64): Int64;
begin
  // Multiply before dividing: TStopwatch counts 10MHz ticks, and integer
  // division first would round every sub-100us reply to zero.
  Result := (B - A) * 1000000 div TStopwatch.Frequency;
end;

procedure TEchoProbe.OnReply(Sender: TPeerIO; Result_: string);
var
  us: Int64;
begin
  us := UsBetween(SendTs, TStopwatch.GetTimeStamp);
  if us < MinUs then
    MinUs := us;
  if us > MaxUs then
    MaxUs := us;
  SumUs := SumUs + us;
  if Pos('pong seq-', Result_) = 1 then
    Inc(Ok);
  Inc(Done);
end;

var
  Host: string;
  Port, Count, I: Integer;
  cli: TPhysicsClient;
  probe: TEchoProbe;
  Linked: Integer;
  Issued: Integer;
  Deadline: Cardinal;
begin
  Host := ParamStr(1);
  if Host = '' then
    Host := '127.0.0.1';
  Port := StrToIntDef(ParamStr(2), 21980);
  Count := StrToIntDef(ParamStr(3), 500);

  Linked := 0;
  Issued := 0;
  probe := TEchoProbe.Create;
  probe.MinUs := High(Int64);

  cli := TPhysicsClient.Create;
  try
    cli.AsyncConnectP(Host, Port,
      procedure(const State: Boolean)
      begin
        if State then
          TInterlocked.Exchange(Linked, 1)
        else
          TInterlocked.Exchange(Linked, -1);
      end);

    Deadline := GetTickCount + 60000;
    while (TInterlocked.CompareExchange(Linked, 0, 0) = 0) and
      (Integer(GetTickCount - Deadline) < 0) do
      begin
        cli.Progress;
        Check_Soft_Thread_Synchronize;
        Sleep(1);
      end;

    if TInterlocked.CompareExchange(Linked, 0, 0) <> 1 then
      begin
        WriteLn('connect_failed');
        // A plain Halt here leaves the physics thread spinning during
        // finalisation, so the probe would hang after saying its piece.
        Windows.TerminateProcess(GetCurrentProcess, 3);
      end;

    for I := 0 to Count - 1 do
      begin
        Inc(Issued);
        probe.SendTs := TStopwatch.GetTimeStamp;
        cli.SendConsoleCmdM('lab/echo', 'seq-' + IntToStr(I), probe.OnReply);

        Deadline := GetTickCount + 15000;
        while (probe.Done <= I) and (Integer(GetTickCount - Deadline) < 0) do
          begin
            cli.Progress;
            Check_Soft_Thread_Synchronize;
            Sleep(0);
          end;
        if probe.Done <= I then
          begin
            WriteLn(Format('timeout at seq=%d done=%d', [I, probe.Done]));
            Break;
          end;
      end;

    if probe.Ok > 0 then
      WriteLn(Format('echo ok=%d of %d  min=%.2fms avg=%.2fms max=%.2fms',
        [probe.Ok, Issued, probe.MinUs / 1000, (probe.SumUs / probe.Ok) / 1000,
        probe.MaxUs / 1000]))
    else
      WriteLn(Format('echo ok=0 issued=%d done=%d', [Issued, probe.Done]));
  finally
    cli.Free;
    probe.Free;
  end;
end.
