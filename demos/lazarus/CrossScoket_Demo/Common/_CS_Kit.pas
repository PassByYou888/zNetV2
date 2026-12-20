unit _CS_Kit;

{ Shared, non visual helpers for the Lazarus/FPC CrossSocket demo family.

  This is the FPC port of Common\_115x_BenchKit.pas from the Delphi tree. The
  behaviour is kept identical on purpose, so both trees read the same way:

    TBenchLog    - one timestamped line goes to the memo and to <exe>_run.log
    TBenchSeries - rolling sample buffer plus the chart painter
    Bench_State  - lamp colour and text in one call
    Bench_Signed - explicit '+' for positive numbers

  What had to change for FPC 3.2.2, and why it is centralised here:

    1) TInterlocked does not exist. FPC only offers the flat System functions,
       and they are typed strictly: InterLockedExchangeAdd is LongWord, the
       64 bit variant is a separate InterLockedExchangeAdd64. Calling the wrong
       one is a hard compile error, so every counter now goes through the
       Atomic_* helpers below and the demo code never picks the overload.
    2) A PNG capture needs IntfGraphics/FPImage; GetFormImage is the only
       capture path that does not depend on an external grabber.
    3) All file I/O is anchored to the .exe directory, never to a fixed path,
       so a user can copy the .exe plus its data files anywhere and run it.

  Rule of the house kept from the Delphi tree: every control is declared in the
  .lfm; nothing here creates a control.

  All comments and runtime strings are English so the sources stay plain ASCII. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, _CS_Tick;

const
  C_Kit_Log_Lines = 400;
  C_Kit_Samples   = 260;

{ ------------------------------------------------------------------ paths -- }

{ Directory of the running .exe, with a trailing backslash. }
function CS_Exe_Dir: string;

{ <exe dir><exe base name><ASuffix>.
  Example: ...\binary\_1150_CrossSocketDemo_run.log }
function CS_Own_File(const ASuffix: string): string;

{ Command line helpers, all shaped like the Delphi demos: -auto, -port:9300. }
function CS_Has_Switch(const AName: string): Boolean;
function CS_Param_Str(const AName, ADefault: string): string;
function CS_Param_Int(const AName: string; ADefault: Integer): Integer;

{ ------------------------------------------------------- first call hazard -- }

{ Must be the first statement of every program, before any form or string list
  is touched.

  FPC 3.2.2 defect, measured on this box: as soon as the LCL win32 widgetset is
  linked, the first locale aware comparison in a process (AnsiCompareText, and
  everything built on it - StartsText, AnsiEndsText, a case insensitive
  TStringList.Sort) raises EOSError (OS Code 6, invalid handle). The call after
  it works, and SetThreadLocale does not change that. Nothing in the process has
  a locale handle yet, and the RTL hands 0 to CompareStringW.

  One absorbed call is enough: measured 5/5 clean afterwards, in a plain
  AnsiCompareText loop and in a case insensitive Sort loop. So every .lpr calls
  this once and the rest of the program can use the normal RTL routines.

  Delphi never showed this, which is why the Delphi demos have no such line. }
procedure CS_Init_Strings;

{ Case insensitive prefix test that never goes through the locale aware path,
  for code that would rather not depend on the warm up above. }
function CS_Starts(const APrefix, AText: string): Boolean;

{ ------------------------------------------------------------------ ticks -- }

{ Monotonic millisecond and microsecond clocks. The demos report latency in
  microseconds, and Now has only 1..15 ms resolution, which would round every
  loopback round trip to zero. }
function CS_Tick_Ms: UInt64;
function CS_Tick_Us: UInt64;

{ ------------------------------------------------------------- formatting -- }

{ Device independent pixel: .lfm coordinates are authored at 96 dpi, so any
  position computed at runtime has to be scaled to stay aligned on a high dpi
  monitor. }
function CS_Dp(const V: Integer): Integer;

{ 1234567 -> '1,234,567' }
function CS_Int(const V: Int64): string;

{ Working set of this process in MB, 0 when the platform cannot tell. }
function CS_Mem_MB: Integer;

{ Open handle count of this process, 0 when the platform cannot tell. The
  handle regression demo reads it once per 250 ms sample. }
function CS_Handles_Now: Cardinal;

{ Private bytes (commit) of this process in MB, 0 when the platform cannot
  tell. Different from CS_Mem_MB on purpose: the idle close bench reports the
  commit, so a per round growth is visible even while pages stay resident. }
function CS_Private_MB: Int64;

{ Signed value with an explicit '+' for positives. FPC's Format also rejects
  the C style '%+d', it stops emitting at the bad specifier, so every delta
  goes through here. }
function Bench_Signed(const V: Int64): string;
function Bench_SignedF(const V: Double; ADigits: Integer = 1): string;

{ ---------------------------------------------------------------- atomics -- }

{ Typed wrappers around the FPC System interlocked functions. Demo code calls
  these names only, which keeps the 32/64 bit overload choice in one place. }
function Atomic_Inc(var V: Integer): Integer; inline;
function Atomic_Dec(var V: Integer): Integer; inline;
function Atomic_Inc64(var V: Int64): Int64; inline;
function Atomic_Dec64(var V: Int64): Int64; inline;
function Atomic_Add64(var V: Int64; ADelta: Int64): Int64; inline;
procedure Atomic_Max(var V: Integer; AValue: Integer);
procedure Atomic_Max64(var V: Int64; AValue: Int64);

{ Store and return the previous value, and the compare-exchange used as a
  thread safe read of a one writer flag. Delphi spells these
  TInterlocked.Exchange / TInterlocked.CompareExchange; FPC has the flat
  InterLocked* functions only, and they take LongInt, so both stay here. }
function Atomic_Exchange(var V: Integer; AValue: Integer): Integer;
function Atomic_Cas(var V: Integer; ANew, AComparand: Integer): Integer;

{ ------------------------------------------------------------------- text -- }

{ Text plus lamp colour in one call, so the two can never disagree. }
procedure Bench_State(ALabel: TLabel; ALamp: TShape;
  const ACaption: string; AColor: TColor);

{ ------------------------------------------------------------------- file -- }

{ Append one line to a text file, creating it when needed. Used by the demos
  that keep a verdict file next to the .exe. }
procedure CS_Append_Text(const APath, AText: string);

{ Capture the whole window into a PNG without any external tool. The form
  paints itself into a bitmap; the PNG writer comes from FPImage. }
procedure CS_Save_Shot(AForm: TCustomForm; const APath: string;
  ALog: TObject = nil);

{ ------------------------------------------------------------------ types -- }

type
  { Memo plus log file in one object: one call writes the timestamped line to
    the window and to <exe>_run.log, so a program that dies keeps a trace and a
    user that copies the .exe still finds its own log next to it.

    The file is opened share-deny-write, so an external tail can read it while
    the demo is running. }
  TBenchLog = class
  private
    FMemo: TMemo;
    FStream: TFileStream;
    FLock: TCritical;
    FMax: Integer;
    procedure Write_Raw(const S: string);
  public
    constructor Create(AMemo: TMemo; const APath: string; AMax: Integer = C_Kit_Log_Lines);
    destructor Destroy; override;
    procedure Line(const S: string);
    procedure Clear;
  end;

  { A fixed length rolling series plus the painter used by a paint box. One
    instance per form; the paint box lives in the .lfm and only points its
    OnPaint at Paint. }
  TBenchSeries = class
  private
    FSamples: array of Integer;
    FTarget: Integer;
    FColor: TColor;
    FCaption: string;
    FDrawTarget: Boolean;
  public
    constructor Create(AColor: TColor; const ACaption: string);
    { Drop every sample and set the reference line drawn as a dotted target. }
    procedure Reset(ATarget: Integer);
    { Move the dotted target without losing the samples already drawn. Used by
      the demos that restart their baseline after a warm-up cycle: the line and
      the Baseline cell then name the same number. }
    procedure Retarget(ATarget: Integer);
    { Append one sample, dropping the oldest when the window is full. }
    procedure Push(V: Integer);
    procedure Paint(ABox: TPaintBox);

    property Target: Integer read FTarget;
    property Color: TColor read FColor write FColor;
    property Caption: string read FCaption write FCaption;
    property DrawTarget: Boolean read FDrawTarget write FDrawTarget;
  end;

implementation

function CS_Exe_Dir: string;
begin
  Result := ExtractFilePath(ExpandFileName(ParamStr(0)));
end;

function CS_Own_File(const ASuffix: string): string;
begin
  Result := CS_Exe_Dir + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + ASuffix;
end;

function CS_Has_Switch(const AName: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), AName) then
      Exit(True);
end;

function CS_Param_Str(const AName, ADefault: string): string;
var
  i: Integer;
  P: string;
begin
  Result := ADefault;
  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if (Length(P) > Length(AName)) and SameText(Copy(P, 1, Length(AName)), AName) and
        (P[Length(AName) + 1] = ':') then
        Result := Copy(P, Length(AName) + 2, MaxInt);
    end;
end;

function CS_Param_Int(const AName: string; ADefault: Integer): Integer;
begin
  Result := StrToIntDef(Trim(CS_Param_Str(AName, '')), ADefault);
end;

procedure CS_Init_Strings;
begin
  try
    AnsiCompareText('a', 'a');
  except
    { the failure itself is the warm up; swallowing it is the whole point, and
      it must not be logged as a program error because it is expected once }
  end;
end;

function CS_Starts(const APrefix, AText: string): Boolean;
begin
  Result := (Length(AText) >= Length(APrefix)) and
    (CompareText(Copy(AText, 1, Length(APrefix)), APrefix) = 0);
end;

{ The clock itself lives in _CS_Tick, which keeps the Windows unit out of every
  form unit (Windows also declares TBitmap and Rect, which would shadow LCL). }
function CS_Tick_Us: UInt64;
begin
  Result := _CS_Tick.CS_Tick_Us;
end;

function CS_Tick_Ms: UInt64;
begin
  Result := _CS_Tick.CS_Tick_Ms;
end;

{ MulDiv lives in the Windows unit on FPC, which this unit deliberately avoids,
  so the same rounding is done in plain arithmetic. }
function CS_Dp(const V: Integer): Integer;
begin
  Result := Round(V * Screen.PixelsPerInch / 96);
end;

function CS_Int(const V: Int64): string;
begin
  Result := FormatFloat('#,##0', V);
end;

function CS_Mem_MB: Integer;
begin
  Result := _CS_Tick.CS_Mem_MB;
end;

function CS_Handles_Now: Cardinal;
begin
  Result := _CS_Tick.CS_Handles_Now;
end;

function CS_Private_MB: Int64;
begin
  Result := _CS_Tick.CS_Private_MB;
end;

function Bench_Signed(const V: Int64): string;
begin
  if V > 0 then
    Result := '+' + IntToStr(V)
  else
    Result := IntToStr(V);
end;

function Bench_SignedF(const V: Double; ADigits: Integer): string;
begin
  if ADigits < 0 then
    ADigits := 0;
  if ADigits = 0 then
    Result := FormatFloat('0', Abs(V), DefaultFormatSettings)
  else
    Result := FormatFloat('0.' + StringOfChar('0', ADigits), Abs(V), DefaultFormatSettings);
  // FormatFloat already emits '-' for negatives; only the plus has to be added.
  if V > 0 then
    Result := '+' + Result;
end;

function Atomic_Inc(var V: Integer): Integer;
begin
  Result := InterLockedIncrement(V);
end;

function Atomic_Dec(var V: Integer): Integer;
begin
  Result := InterLockedDecrement(V);
end;

function Atomic_Inc64(var V: Int64): Int64;
begin
  Result := InterLockedIncrement64(V);
end;

function Atomic_Dec64(var V: Int64): Int64;
begin
  Result := InterLockedDecrement64(V);
end;

function Atomic_Add64(var V: Int64; ADelta: Int64): Int64;
begin
  Result := InterLockedExchangeAdd64(V, ADelta) + ADelta;
end;

procedure Atomic_Max(var V: Integer; AValue: Integer);
var
  LOld: Integer;
begin
  LOld := V;
  while (AValue > LOld) and (InterLockedCompareExchange(V, AValue, LOld) <> LOld) do
    LOld := V;
end;

procedure Atomic_Max64(var V: Int64; AValue: Int64);
var
  LOld: Int64;
begin
  LOld := V;
  while (AValue > LOld) and (InterLockedCompareExchange64(V, AValue, LOld) <> LOld) do
    LOld := V;
end;

function Atomic_Exchange(var V: Integer; AValue: Integer): Integer;
begin
  Result := InterLockedExchange(V, AValue);
end;

function Atomic_Cas(var V: Integer; ANew, AComparand: Integer): Integer;
begin
  Result := InterLockedCompareExchange(V, ANew, AComparand);
end;

{ ------------------------------------------------------------------ TBenchLog }

constructor TBenchLog.Create(AMemo: TMemo; const APath: string; AMax: Integer);
begin
  inherited Create;
  FMemo := AMemo;
  FMax := AMax;
  FLock := TCritical.Create('bench log');
  FStream := TFileStream.Create(APath, fmCreate or fmShareDenyWrite);
end;

destructor TBenchLog.Destroy;
begin
  FreeAndNil(FStream);
  FreeAndNil(FLock);
  inherited Destroy;
end;

{ Raw UTF-8 write: TStreamWriter/TEncoding in FPC 3.2 differ between the RTL
  and Delphi, and this writer must be shared by every demo, so the encoding is
  done by hand and the call is serialised by one lock. }
procedure TBenchLog.Write_Raw(const S: string);
var
  LBuf: UTF8String;
begin
  if FStream = nil then
    Exit;
  LBuf := UTF8String(S + LineEnding);
  if Length(LBuf) > 0 then
    FStream.WriteBuffer(LBuf[1], Length(LBuf));
end;

procedure TBenchLog.Line(const S: string);
var
  L: string;
begin
  L := FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S;
  FLock.Acquire;
  try
    Write_Raw(L);
  finally
    FLock.Release;
  end;
  if FMemo <> nil then
    begin
      FMemo.Lines.Add(L);
      while FMemo.Lines.Count > FMax do
        FMemo.Lines.Delete(0);
    end;
end;

procedure TBenchLog.Clear;
begin
  if FMemo <> nil then
    FMemo.Lines.Clear;
end;

procedure CS_Append_Text(const APath, AText: string);
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    if FileExists(APath) then
      L.LoadFromFile(APath);
    L.Add(AText);
    L.SaveToFile(APath);
  finally
    L.Free;
  end;
end;

procedure CS_Save_Shot(AForm: TCustomForm; const APath: string; ALog: TObject);
var
  LBmp: TBitmap;
  LPng: TPortableNetworkGraphic;
begin
  try
    LBmp := AForm.GetFormImage;
    if LBmp = nil then
      begin
        if ALog is TBenchLog then
          TBenchLog(ALog).Line('screen capture failed: the form returned no bitmap');
        Exit;
      end;
    try
      LPng := TPortableNetworkGraphic.Create;
      try
        LPng.Assign(LBmp);
        LPng.SaveToFile(APath);
      finally
        LPng.Free;
      end;
    finally
      LBmp.Free;
    end;
  except
    on E: Exception do
      if ALog is TBenchLog then
        TBenchLog(ALog).Line('screen capture failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ Round a raw axis span up to the next 1/2/5 x 10^n step. }
function Nice_Step(const Raw: Double): Integer;
var
  p, n: Double;
begin
  if Raw <= 1 then
    Exit(1);
  p := Power(10, Floor(Log10(Raw)));
  n := Raw / p;
  if n <= 1 then
    Result := Round(p)
  else if n <= 2 then
    Result := Round(2 * p)
  else if n <= 5 then
    Result := Round(5 * p)
  else
    Result := Round(10 * p);
  if Result < 1 then
    Result := 1;
end;

constructor TBenchSeries.Create(AColor: TColor; const ACaption: string);
begin
  inherited Create;
  FColor := AColor;
  FCaption := ACaption;
  FDrawTarget := True;
end;

procedure TBenchSeries.Reset(ATarget: Integer);
begin
  SetLength(FSamples, 0);
  FTarget := ATarget;
end;

procedure TBenchSeries.Retarget(ATarget: Integer);
begin
  FTarget := ATarget;
end;

procedure TBenchSeries.Push(V: Integer);
var
  n: Integer;
begin
  n := Length(FSamples);
  if n >= C_Kit_Samples then
    begin
      Move(FSamples[1], FSamples[0], (C_Kit_Samples - 1) * SizeOf(Integer));
      Dec(n);
    end;
  SetLength(FSamples, n + 1);
  FSamples[n] := V;
end;

procedure TBenchSeries.Paint(ABox: TPaintBox);
var
  C: TCanvas;
  W, H, i, n, MaxRaw, MaxV, x, y: Integer;
  PL, PT, PR, PB, PW, PH, gy, gv, StepV: Integer;
  Lbl, TLbl: string;
  TLblX, TLblY: Integer;
begin
  TLblX := 0;
  TLblY := 0;
  C := ABox.Canvas;
  W := ABox.Width;
  H := ABox.Height;
  C.Brush.Color := clWhite;
  C.Brush.Style := bsSolid;
  C.FillRect(Rect(0, 0, W, H));
  if (W < CS_Dp(120)) or (H < CS_Dp(90)) then
    Exit;

  { Plot area: left gutter for the scale, top strip for the summary line. }
  PL := CS_Dp(58);
  PT := CS_Dp(40);
  PR := W - CS_Dp(12);
  PB := H - CS_Dp(24);
  if (PR - PL < CS_Dp(40)) or (PB - PT < CS_Dp(30)) then
    Exit;

  n := Length(FSamples);
  MaxRaw := Max(FTarget, 1);
  for i := 0 to n - 1 do
    if FSamples[i] > MaxRaw then
      MaxRaw := FSamples[i];

  { Snap the scale to a 1/2/5 x 10^n step, then to the first multiple of that
    step that covers the data. Rounding 1262 up to a flat 2000 wastes a third
    of the box, so the top is only pulled to the next step. }
  StepV := Max(1, Nice_Step(MaxRaw / 4));
  MaxV := StepV * ((MaxRaw + StepV - 1) div StepV);
  if MaxV < StepV then
    MaxV := StepV;

  PW := PR - PL;
  PH := PB - PT;

  C.Font.Name := 'Segoe UI';
  C.Font.Size := 10;
  for i := 0 to 4 do
    begin
      gv := StepV * i;
      if (i > 0) and (gv > MaxV) then
        Break;
      gy := PB - PH * gv div MaxV;
      C.Pen.Color := $00E6E6E6;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      { Thousands are abbreviated, but zero stays a plain 0: "0k" reads like a
        bug to anyone looking at the axis. }
      if (gv = 0) or (MaxV < 10000) then
        Lbl := IntToStr(gv)
      else
        Lbl := FormatFloat('0.#', gv / 1000) + 'k';
      C.Font.Color := $00909090;
      C.TextOut(CS_Dp(6), Max(0, gy - CS_Dp(16)), Lbl);
    end;

  C.Pen.Color := $00CFCFCF;
  C.MoveTo(PL, PB);
  C.LineTo(PR, PB);
  C.MoveTo(PL, PT);
  C.LineTo(PL, PB);

  TLbl := '';
  if FDrawTarget and (FTarget > 0) then
    begin
      gy := PB - PH * FTarget div MaxV;
      C.Pen.Color := $00B0B0B0;
      C.Pen.Style := psDot;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      C.Pen.Style := psSolid;
      { The target tag is drawn after the curve on a white pad, otherwise the
        curve climbs over the text and both become unreadable. }
      TLbl := 'target ' + CS_Int(FTarget);
      TLblX := PR - C.TextWidth(TLbl) - CS_Dp(6);
      TLblY := Min(PB - CS_Dp(18), Max(PT, gy - CS_Dp(18)));
    end;

  if n >= 2 then
    begin
      C.Pen.Color := FColor;
      C.Pen.Width := 2;
      for i := 0 to n - 1 do
        begin
          x := PL + PW * i div (n - 1);
          y := PB - PH * FSamples[i] div MaxV;
          if i = 0 then
            C.MoveTo(x, y)
          else
            C.LineTo(x, y);
        end;
      C.Pen.Width := 1;
    end;

  if TLbl <> '' then
    begin
      C.Brush.Color := clWhite;
      C.FillRect(Rect(TLblX - CS_Dp(4), TLblY - CS_Dp(2), PR + 1, TLblY + CS_Dp(20)));
      C.Font.Color := $00909090;
      C.TextOut(TLblX, TLblY, TLbl);
    end;

  C.Font.Size := 11;
  C.Font.Color := $00303030;
  if n > 0 then
    C.TextOut(PL, CS_Dp(6), Format('now %s / max %s   (%s)',
      [CS_Int(FSamples[n - 1]), CS_Int(MaxV), FCaption]))
  else
    C.TextOut(PL, CS_Dp(6), 'waiting for samples   (' + FCaption + ')');
end;

procedure Bench_State(ALabel: TLabel; ALamp: TShape;
  const ACaption: string; AColor: TColor);
begin
  if ALabel <> nil then
    begin
      ALabel.Caption := ACaption;
      ALabel.Font.Color := AColor;
    end;
  if ALamp <> nil then
    begin
      ALamp.Brush.Color := AColor;
      ALamp.Pen.Color := AColor;
    end;
end;

end.
