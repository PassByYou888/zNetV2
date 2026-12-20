program fdcycle;
{*
  fdcycle - listener start/stop cycle probe for the POSIX backends (epoll,
  kqueue) of the FPC CrossSocket port.

  Why this program exists: on Windows/IOCP every listen/shutdown cycle used to
  leak the sockets pre-posted with AcceptEx (C_Cross_Accept_Depth per
  listener). That one was found and fixed on the Windows side. The POSIX
  backends take a different route (accept() driven by the event loop), so the
  defect should not be there - but "should not" is not a test result. This
  measures it in a way that cannot be argued with: it counts open file
  descriptors before and after N full create -> Listen -> CloseAll -> destroy
  cycles and fails if the count grows.

  Expected: identical fd count on every cycle. Growth proportional to the cycle
  count means a leaked listener, eventfd or pipe.

  Usage:  fdcycle [cycles] [port] [threads]
          fdcycle 50 9400 4
*}
{$mode objfpc}{$H+}

{ cthreads must be the first unit, otherwise the RTL initialises the threading
  layer itself and FPC aborts with "Threading has been used before cthreads". }
uses
  { UNIX}cthreads,{}
  SysUtils, Classes,
  BaseUnix, Z.Core, Z.PascalStrings, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket;

const
  C_Base_Port = 9400;
  C_Spins = 500;        // 500 x 10 ms = 5 s ceiling per wait

type
  { FPC cannot build a closure for the library's "of object" callback types,
    so the callbacks live on a plain object, same shape cslab uses. }
  TSink = class
  public
    Listened: Integer;
    Failed: Integer;
    procedure On_Listened(AListen: ICrossListen; ASuccessed: Boolean);
  end;

procedure TSink.On_Listened(AListen: ICrossListen; ASuccessed: Boolean);
begin
  if ASuccessed then
    Inc(Listened)
  else
    Inc(Failed);
end;

{ Open_Fd_Count - count the descriptors that are actually open.

  Why not read /proc/self/fd: that is Linux only. FreeBSD has no `fd` node in
  procfs (its /proc/<pid> carries cmdline/status/map/file, and `file` is a
  binary blob), while /dev/fd there is a static directory holding the device
  nodes 0, 1 and 2 - counting it returns 3 forever and would have reported a
  bogus PASS. macOS does mount fdescfs on /dev/fd, so the directory trick works
  there but not on FreeBSD. F_GETFD probing works on all of them: it asks the
  kernel whether this descriptor number is open, needs no filesystem and no
  external tool.

  Cost is one syscall per probe number; 4096 probes per sample is noise next to
  a 10 ms sleep. }
function Open_Fd_Count: Integer;
var
  I, LRc: Integer;
begin
  Result := 0;
  for I := 0 to 4095 do
    begin
      LRc := fpFcntl(I, 1, 0);   // 1 = F_GETFD
      if LRc <> -1 then
        Inc(Result);
    end;
end;
function Run_Cycle(ASink: TSink; APort: Cardinal; AThreads: Integer; out AOpen_Fds: Integer): Integer;
var
  LEngine: ICrossSocket;
  LSpin, LBefore: Integer;
begin
  LBefore := ASink.Listened;
  LEngine := TCrossSocket.Create(AThreads);
  try
    LEngine.Listen('', APort, @ASink.On_Listened);
    LSpin := 0;
    while (ASink.Listened = LBefore) and (LSpin < C_Spins) do
      begin
        Check_Soft_Thread_Synchronize(10);
        Inc(LSpin);
      end;
    Result := LSpin;
    // sample while the listener is up: proves the cycle really opened sockets,
    // so a flat count afterwards is a real close and not a no-op cycle
    AOpen_Fds := Open_Fd_Count;
    LEngine.CloseAll;
    LSpin := 0;
    while ((LEngine.ConnectionsCount > 0) or (LEngine.ListensCount > 0)) and (LSpin < C_Spins) do
      begin
        Check_Soft_Thread_Synchronize(10);
        Inc(LSpin);
      end;
    if LSpin > Result then
      Result := LSpin;
  finally
    LEngine := nil;
  end;
end;

var
  LCycles, LThreads, I, LPort, LBaseline, LNow, LFirst, LStuck, LFail, LOpen: Integer;
  LProbe: TFileStream;
  LSink: TSink;
begin
  LCycles := 50;
  LThreads := 4;
  LPort := C_Base_Port;
  if ParamCount >= 1 then
    LCycles := StrToIntDef(ParamStr(1), 50);
  if ParamCount >= 2 then
    LPort := StrToIntDef(ParamStr(2), C_Base_Port);
  if ParamCount >= 3 then
    LThreads := StrToIntDef(ParamStr(3), 4);

  LSink := TSink.Create;
  try
    LBaseline := Open_Fd_Count;
    WriteLn(Format('fdcycle cycles=%d port=%d threads=%d fds_start=%d',
      [LCycles, LPort, LThreads, LBaseline]));

    { Liveness check: open one known descriptor and make sure the counter sees
      it. Without this, a platform whose counting method silently returns a
      constant would produce a perfect PASS - which is exactly what FreeBSD did
      when the counter read /dev/fd. }
    LProbe := TFileStream.Create('/tmp/.fdcycle_probe', fmCreate);
    try
      LNow := Open_Fd_Count;
    finally
      LProbe.Free;
    end;
    if LNow <> LBaseline + 1 then
      begin
        WriteLn(Format('MEASURE BROKEN: counter did not see the extra fd (%d -> %d)',
          [LBaseline, LNow]));
        Halt(3);
      end;
    WriteLn('counter check: extra fd was seen (+1), measurement is live');

    LFirst := -1;
    LFail := 0;
    for I := 1 to LCycles do
      begin
        LOpen := -1;
        LStuck := Run_Cycle(LSink, LPort, LThreads, LOpen);
        LNow := Open_Fd_Count;
        if I = 1 then
          LFirst := LNow;
        if LNow > LFirst then
          Inc(LFail);
        // printed every cycle: a leak that only shows late must still be visible
        WriteLn(Format('cycle %3d  fds_open=%3d  fds_after=%3d  delta_vs_first=%d  stuck_spins=%d',
          [I, LOpen, LNow, LNow - LFirst, LStuck]));
      end;

    WriteLn(Format('RESULT cycles=%d listens_ok=%d listens_failed=%d fds_start=%d fds_first=%d fds_end=%d',
      [LCycles, LSink.Listened, LSink.Failed, LBaseline, LFirst, Open_Fd_Count]));
    if LFail > 0 then
      begin
        WriteLn(Format('FAIL: fd count grew on %d of %d cycles', [LFail, LCycles]));
        Halt(1);
      end;
    WriteLn('PASS: fd count flat across listen/stop cycles');
  finally
    LSink.Free;
  end;
end.
