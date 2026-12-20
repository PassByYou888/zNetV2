program fdcycle_win;

{ *
  * fdcycle_win - start/stop cycle test for the FPC Windows build of the
  * CrossSocket engine (Z.FP.Net.* family), counting kernel handles.
  *
  * Why this exists: the IOCP defect that was fixed in the Delphi units is
  * "a pre-posted AcceptEx socket is orphaned when the listener is closed".
  * The FPC family is a separate implementation, so nothing measured on the
  * Delphi binaries says anything about it. This program drives the same
  * scenario (create engine -> Listen -> tear down, N rounds) and prints the
  * process handle count after every round.
  *
  * Why the self test: a counter that cannot move is not evidence. Round 0
  * opens a file handle and requires the count to rise by exactly one; if the
  * measurement is broken the program exits with code 3 instead of reporting
  * a clean run.
  *
  * English output, line based, exit code 0 only when the count never grew
  * across the whole run.
}

{$H+}
{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}

uses
  Windows, SysUtils, Classes, DateUtils,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Status,
  Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base,
  Z.FP.Net.CrossSocket;

type
  TNoop = class
    FOk: Integer;
    FFail: Integer;
    procedure On_Listened(AListen: ICrossListen; ASuccessed: Boolean);
    procedure Reset;
  end;

procedure TNoop.On_Listened(AListen: ICrossListen; ASuccessed: Boolean);
begin
  { the cycle only cares about descriptors, but a bind that fails on one address
    family and succeeds on another is exactly the case that used to leak, so the
    outcome is counted instead of ignored }
  if ASuccessed then
    Inc(FOk)
  else
    Inc(FFail);
end;

procedure TNoop.Reset;
begin
  FOk := 0;
  FFail := 0;
end;

{ FPC 3.2.2's Windows unit does not declare GetProcessHandleCount, and there is
  no ntdll unit in the shipped RTL, so the one call the test needs is imported
  directly. ProcessHandleCount is information class 20 and returns a ULONG. }
function NtQueryInformationProcess(ProcessHandle: THandle;
  ProcessInformationClass: LongWord; ProcessInformation: Pointer;
  ProcessInformationLength: LongWord;
  ReturnLength: PLongWord): LongInt; stdcall; external 'ntdll.dll';

const
  C_PROCESS_HANDLE_COUNT = 20;

function Handle_Count: Integer;
var
  LCnt: LongWord;
  LStatus: LongInt;
begin
  LCnt := 0;
  LStatus := NtQueryInformationProcess(GetCurrentProcess, C_PROCESS_HANDLE_COUNT,
    @LCnt, SizeOf(LCnt), nil);
  if LStatus <> 0 then
    begin
      WriteLn(Format('MEASURE broken: NtQueryInformationProcess=%d', [LStatus]));
      Halt(3);
    end;
  Result := Integer(LCnt);
end;

{ A handle count alone cannot tell which object leaked, so every round samples
  three points: right after the engine is created, right after Listen returns,
  and after the engine is destroyed. }

function Measure_Works: Boolean;
var
  LBefore, LDuring, LAfter: Integer;
  LStream: TFileStream;
  LPath: string;
begin
  Result := False;
  LPath := ExtractFilePath(ParamStr(0)) + 'fdcycle_win.tmp';
  LBefore := Handle_Count;
  LStream := TFileStream.Create(LPath, fmCreate);
  try
    LDuring := Handle_Count;
  finally
    LStream.Free;
  end;
  LAfter := Handle_Count;
  WriteLn(Format('MEASURE before=%d during=%d after=%d', [LBefore, LDuring, LAfter]));
  Result := (LDuring = LBefore + 1) and (LAfter = LBefore);
  if FileExists(LPath) then
    DeleteFile(LPath);
end;

procedure Pump(Ms: Integer);
var
  LEnd: TDateTime;
begin
  LEnd := IncMilliSecond(Now, Ms);
  while Now < LEnd do
    Check_Soft_Thread_Synchronize(5);
end;

function Drain(const Eng: ICrossSocket): Boolean;
var
  LSpin: Integer;
begin
  LSpin := 0;
  while (Eng.ConnectionsCount > 0) or (Eng.ListensCount > 0) do
    begin
      Check_Soft_Thread_Synchronize(10);
      Inc(LSpin);
      if LSpin > 3000 then
        begin
          WriteLn('WARNING drain timeout');
          Exit(False);
        end;
    end;
  Result := True;
end;

var
  LRounds, LPort, I, LBase, LNow, LPeak, LCreate, LListen, LListens: Integer;
  LQuiet: TNoop;
  LEng: ICrossSocket;
begin
  LRounds := StrToIntDef(ParamStr(1), 50);
  LPort := StrToIntDef(ParamStr(2), 22100);

  if not Measure_Works then
    begin
      WriteLn('MEASURE BROKEN');
      Halt(3);
    end;

  Pump(200);
  LBase := Handle_Count;
  LPeak := LBase;
  WriteLn(Format('BASE handles=%d rounds=%d port=%d',
    [LBase, LRounds, LPort]));

  LQuiet := TNoop.Create;
  try
    for I := 1 to LRounds do
      begin
        LEng := TCrossSocket.Create(0);
        LCreate := Handle_Count;
        LQuiet.Reset;
        LEng.Listen('', Word(LPort), LQuiet.On_Listened);
        { sampled right after Listen so a handle that belongs to the failed setup
          can be told apart from one that outlives the engine }
        LListen := Handle_Count;
        LListens := LEng.ListensCount;
        Pump(300);
        LEng.CloseAll;
        if not Drain(LEng) then
          begin
            WriteLn(Format('round=%d DRAIN FAILED handles=%d', [I, Handle_Count]));
            Halt(4);
          end;
        { interface reference: dropping the last reference destroys the engine }
        LEng := nil;
        Pump(120);
        LNow := Handle_Count;
        if LNow > LPeak then
          LPeak := LNow;
        WriteLn(Format('round=%d create=%d listen=%d free=%d delta=%d ok=%d fail=%d listens=%d',
          [I, LCreate - LBase, LListen - LBase, LNow - LBase, LNow - LBase,
           LQuiet.FOk, LQuiet.FFail, LListens]));
      end;
  finally
    LQuiet.Free;
  end;

  WriteLn(Format('RESULT base=%d peak=%d final=%d growth=%d',
    [LBase, LPeak, Handle_Count, LPeak - LBase]));
  if LPeak > LBase then
    Halt(1);
  WriteLn('ENGINE clean');
  { 'hold' keeps the process alive after the engine is gone, so an outside
    observer can check whether the port is still bound - i.e. whether the
    listener really died with the engine }
  if (ParamCount >= 3) and (SameText(ParamStr(3), 'hold')) then
    begin
      WriteLn('HOLDING');
      Sleep(25000);
    end;
end.
