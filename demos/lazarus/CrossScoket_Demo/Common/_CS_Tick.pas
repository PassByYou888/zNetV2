unit _CS_Tick;

{ High resolution clock, isolated in its own unit.

  Why this file exists at all: FPC 3.2.2 has no TStopwatch, and sysutils offers
  only millisecond ticks, while the demos report loopback round trip time in
  microseconds. The only portable-enough source is QueryPerformanceCounter,
  which lives in the Windows unit.

  The Windows unit also declares TBitmap, Rect, TSize and a pile of other names
  that silently shadow the LCL ones, so it is confined here: any unit that needs
  the clock uses this unit and never sees the Windows namespace.

  No LCL, no Z, no other dependency: this unit can be used from a console tool,
  a service or a form without dragging anything along. }

{$mode objfpc}{$H+}

interface

{ Monotonic microsecond clock. On Windows the value comes from
  QueryPerformanceCounter; on Unix it comes from gettimeofday, which is
  microsecond resolution as well. Both are wall clock based, so a mid-run clock
  step would show up as one wild sample and nothing else. }
function CS_Tick_Us: UInt64;

{ Monotonic millisecond clock, never wraps in practice. }
function CS_Tick_Ms: UInt64;

{ Working set of this process in megabytes, 0 when the platform cannot tell.
  The Delphi demos used Winapi.PsAPI directly, which would drag the Windows
  namespace (and its TBitmap) into a form unit; it lives here for that reason. }
function CS_Mem_MB: Integer;

{ Private bytes (PagefileUsage) of this process in megabytes: the commit the
  process is holding, which is what the Delphi demos called "private bytes".
  Working set answers "how much is resident now", private bytes answer "how much
  did the allocator take"; a leak shows up in the second one first. }
function CS_Private_MB: Int64;

{ Open handle count of this process, 0 when the platform cannot tell. Same
  reason as CS_Mem_MB: GetProcessHandleCount lives in the Windows unit, and the
  handle regression demo must read it without importing that namespace. }
function CS_Handles_Now: Cardinal;

implementation

uses
  SysUtils
  {$IFDEF MSWINDOWS}, Windows{$ELSE}
  { On FPC 3.2.2 the gettimeofday wrapper is declared by the unix unit, not by
    BaseUnix (verified on Debian 13 with fpc 3.2.2: BaseUnix alone does not
    expose fpgettimeofday). BaseUnix is kept for the time value types. }
  {$IFDEF UNIX}, unix, BaseUnix{$ENDIF}{$ENDIF};

{$IFDEF UNIX}
const
  { /proc is a Linux mount. Where it is absent (FreeBSD by default) every
    reader below returns 0, which the demos print as "n/a" territory rather
    than inventing a number. }
  CS_PROC_STATUS = '/proc/self/status';
  CS_PROC_FD_DIR = '/proc/self/fd/*';

{ Read one "Key:  1234 kB" line out of /proc/self/status and return it in
  kilobytes. 0 when the file, the key or the mount is missing. }
function Proc_Status_Kb(const AKey: string): Int64;
var
  F: TextFile;
  S: string;
  P: Integer;
begin
  Result := 0;
  if not FileExists(CS_PROC_STATUS) then
    Exit;
  AssignFile(F, CS_PROC_STATUS);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then
    Exit;
  try
    while not Eof(F) do
    begin
      ReadLn(F, S);
      if Pos(AKey + ':', S) = 1 then
      begin
        P := Pos(':', S);
        Result := StrToInt64Def(Trim(StringReplace(Copy(S, P + 1, MaxInt), 'kB', '', [rfReplaceAll])), 0);
        Exit;
      end;
    end;
  finally
    CloseFile(F);
  end;
end;

{ Count the descriptors this process holds. FindFirst itself takes one, so the
  result is corrected by one to stay comparable with GetProcessHandleCount. }
function Fd_Count: Cardinal;
var
  SR: TSearchRec;
begin
  Result := 0;
  if FindFirst(CS_PROC_FD_DIR, faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        Inc(Result);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  if Result > 0 then
    Dec(Result);
end;
{$ENDIF}

{$IFDEF MSWINDOWS}
type
  { FPC 3.2.2 ships PsAPI only as the JEDI unit jwapsapi, which drags a whole
    translated header set in for one call. The struct and the import below are
    the documented ones, so the dependency stays at psapi.dll itself. }
  TCSProcessMemoryCounters = record
    cb: DWORD;
    PageFaultCount: DWORD;
    PeakWorkingSetSize: PtrUInt;
    WorkingSetSize: PtrUInt;
    QuotaPeakPagedPoolUsage: PtrUInt;
    QuotaPagedPoolUsage: PtrUInt;
    QuotaPeakNonPagedPoolUsage: PtrUInt;
    QuotaNonPagedPoolUsage: PtrUInt;
    PagefileUsage: PtrUInt;
    PeakPagefileUsage: PtrUInt;
  end;

function GetProcessMemoryInfo(AProcess: THandle; ACounters: Pointer;
  ACb: DWORD): BOOL; stdcall; external 'psapi.dll' name 'GetProcessMemoryInfo';

{ FPC 3.2.2's Windows unit does not declare GetProcessHandleCount at all, so it
  is imported straight from kernel32 (documented signature, BOOL + DWORD). }
function GetProcessHandleCount(AProcess: THandle; var ACount: DWORD): BOOL;
  stdcall; external 'kernel32.dll' name 'GetProcessHandleCount';
{$ENDIF}

function CS_Tick_Us: UInt64;
{$IFDEF MSWINDOWS}
var
  LCount, LFreq: Int64;
{$ELSE}
var
  LNow: TTimeVal;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  QueryPerformanceFrequency(LFreq);
  QueryPerformanceCounter(LCount);
  if LFreq > 0 then
    Result := UInt64(LCount) * 1000000 div UInt64(LFreq)
  else
    Result := GetTickCount64 * 1000;
  {$ELSE}
  {$IFDEF UNIX}
  fpgettimeofday(@LNow, nil);
  Result := UInt64(LNow.tv_sec) * 1000000 + UInt64(LNow.tv_usec);
  {$ELSE}
  Result := GetTickCount64 * 1000;
  {$ENDIF}
  {$ENDIF}
end;

function CS_Tick_Ms: UInt64;
begin
  Result := GetTickCount64;
end;

function CS_Mem_MB: Integer;
{$IFDEF MSWINDOWS}
var
  LCounters: TCSProcessMemoryCounters;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  FillChar(LCounters, SizeOf(LCounters), 0);
  LCounters.cb := SizeOf(LCounters);
  if GetProcessMemoryInfo(GetCurrentProcess, @LCounters, LCounters.cb) then
    Result := LCounters.WorkingSetSize div (1024 * 1024)
  else
    Result := 0;
  {$ELSE}
  {$IFDEF UNIX}
  Result := Integer(Proc_Status_Kb('VmRSS') div 1024);
  {$ELSE}
  Result := 0;
  {$ENDIF}
  {$ENDIF}
end;

function CS_Private_MB: Int64;
{$IFDEF MSWINDOWS}
var
  LCounters: TCSProcessMemoryCounters;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  FillChar(LCounters, SizeOf(LCounters), 0);
  LCounters.cb := SizeOf(LCounters);
  if GetProcessMemoryInfo(GetCurrentProcess, @LCounters, LCounters.cb) then
    Result := Int64(LCounters.PagefileUsage) div (1024 * 1024)
  else
    Result := 0;
  {$ELSE}
  {$IFDEF UNIX}
  { VmData is the private data segment: the closest Linux analogue of the
    Windows commit charge this demo calls "private bytes". }
  Result := Proc_Status_Kb('VmData') div 1024;
  {$ELSE}
  Result := 0;
  {$ENDIF}
  {$ENDIF}
end;

function CS_Handles_Now: Cardinal;
{$IFDEF MSWINDOWS}
var
  LH: DWORD;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  LH := 0;
  if GetProcessHandleCount(GetCurrentProcess, LH) then
    Result := LH
  else
    Result := 0;
  {$ELSE}
  {$IFDEF UNIX}
  Result := Fd_Count;
  {$ELSE}
  Result := 0;
  {$ENDIF}
  {$ENDIF}
end;

end.
