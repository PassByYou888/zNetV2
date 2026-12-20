unit _115x_BenchKit;

{ Shared, non-visual helpers for the CrossSocket bench demos.

  Rule of the house: every control is declared in the .dfm, never created here.
  This unit only supplies behaviour that would otherwise be copied into every
  form - a rolling sample buffer with its chart painter, a timestamped log
  writer and a state-light helper. Keeping it free of TControl.Create keeps the
  forms designer-friendly and the layout declarative.

  All comments and runtime strings are English on purpose: the sources stay
  plain ASCII, so no code page can ever turn them into garbage. }

{$D-}
{$H+}

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Math, System.Types, System.SyncObjs,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  { Memo plus log file in one object: one call writes the timestamped line to
    the window and to <exe>_run.log, so a program that dies keeps a trace and a
    user that copies the .exe still finds its own log next to it.

    The file is opened with share-deny-write only, which means an external
    editor or tail can read it while the demo is running. }
  TBenchLog = class
  private
    FMemo: TMemo;
    FWriter: TStreamWriter;
    FStream: TFileStream;
    FLock: TCriticalSection;
    FMax: Integer;
  public
    constructor Create(AMemo: TMemo; const APath: string; AMax: Integer = 400);
    destructor Destroy; override;
    procedure Line(const S: string);
    procedure Clear;
  end;

  { A fixed-length rolling series plus the painter used by the chart paint box.
    One instance per form; the paint box lives in the .dfm and only points its
    OnPaint at Paint. }
  TBenchSeries = class
  private
    FSamples: TArray<Integer>;
    FTarget: Integer;
    FColor: TColor;
    FCaption: string;
  public
    constructor Create(AColor: TColor; const ACaption: string);
    { Drop every sample and set the reference line drawn as a dotted target. }
    procedure Reset(ATarget: Integer);
    { Append one sample, dropping the oldest when the window is full. }
    procedure Push(V: Integer);
    procedure Paint(ABox: TPaintBox);

    property Target: Integer read FTarget;
    property Color: TColor read FColor write FColor;
    property Caption: string read FCaption write FCaption;
  end;

{ Device independent pixel: the .dfm is authored at 96 dpi with Scaled=False,
  so any coordinate computed at runtime has to go through this to stay aligned
  with the designer layout on a high dpi monitor. }
function Dp(const V: Integer): Integer;

{ Append one timestamped line and keep the memo bounded. }
procedure Bench_Log(AMemo: TMemo; const S: string; AMaxLines: Integer = 400);

{ Text plus lamp colour in one call, so the two can never disagree. }
procedure Bench_State(ALabel: TLabel; ALamp: TShape;
  const ACaption: string; AColor: TColor);

{ Signed integer with an explicit '+' for positives.

  Delphi's Format does NOT support the C style '%+d': the RTL silently stops
  emitting anything from that specifier on, so a log line built with it is cut
  in half with no exception and no hint. Every delta in a benchmark has to go
  through this helper instead. }
function Bench_Signed(const V: Int64): string;

{ Same idea for a slope: explicit sign, fixed decimals. Delphi has no '%+f'
  either, and the failure mode is the silent truncation described above. }
function Bench_SignedF(const V: Double; ADigits: Integer = 1): string;

implementation

const
  CMax_Samples = 260;

function Dp(const V: Integer): Integer;
begin
  Result := MulDiv(V, Screen.PixelsPerInch, 96);
end;

{ ------------------------------------------------------------------- TBenchLog }

constructor TBenchLog.Create(AMemo: TMemo; const APath: string; AMax: Integer);
begin
  inherited Create;
  FMemo := AMemo;
  FMax := AMax;
  FLock := TCriticalSection.Create;
  FStream := TFileStream.Create(APath, fmCreate or fmShareDenyWrite);
  FWriter := TStreamWriter.Create(FStream, TEncoding.UTF8);
  FWriter.AutoFlush := True;
end;

destructor TBenchLog.Destroy;
begin
  FreeAndNil(FWriter);
  FreeAndNil(FStream);
  FreeAndNil(FLock);
  inherited Destroy;
end;

procedure TBenchLog.Line(const S: string);
var
  L: string;
begin
  L := FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S;
  FLock.Acquire;
  try
    if FWriter <> nil then
      FWriter.WriteLine(L);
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
end;

procedure TBenchSeries.Reset(ATarget: Integer);
begin
  SetLength(FSamples, 0);
  FTarget := ATarget;
end;

procedure TBenchSeries.Push(V: Integer);
var
  n: Integer;
begin
  n := Length(FSamples);
  if n >= CMax_Samples then
    begin
      Move(FSamples[1], FSamples[0], (CMax_Samples - 1) * SizeOf(Integer));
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
  C.FillRect(Rect(0, 0, W, H));
  if (W < Dp(120)) or (H < Dp(90)) then
    Exit;

  { Plot area: left gutter for the scale, top strip for the summary line. }
  PL := Dp(58);
  PT := Dp(40);
  PR := W - Dp(12);
  PB := H - Dp(24);
  if (PR - PL < Dp(40)) or (PB - PT < Dp(30)) then
    Exit;

  n := Length(FSamples);
  MaxRaw := Max(FTarget, 1);
  for i := 0 to n - 1 do
    if FSamples[i] > MaxRaw then
      MaxRaw := FSamples[i];

  { Snap the scale to a 1/2/5 x 10^n step, then to the first multiple of that
    step that covers the data. Rounding 1262 up to a flat 2000 wastes a third
    of the box, so the top is only pulled to the next step, not to 4 x step. }
  StepV := Max(1, Nice_Step(MaxRaw / 4));
  MaxV := StepV * ((MaxRaw + StepV - 1) div StepV);
  if MaxV < StepV then
    MaxV := StepV;

  PW := PR - PL;
  PH := PB - PT;

  C.Font.Name := 'Microsoft YaHei UI';
  C.Font.Size := 10;
  C.Brush.Style := bsSolid;
  for i := 0 to 4 do
    begin
      gv := StepV * i;
      if (i > 0) and (gv > MaxV) then
        Break;
      gy := PB - PH * gv div MaxV;
      C.Pen.Color := $00E6E6E6;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      if MaxV >= 10000 then
        Lbl := FormatFloat('0.#', gv / 1000) + 'k'
      else
        Lbl := IntToStr(gv);
      C.Font.Color := $00909090;
      C.TextOut(Dp(6), Max(0, gy - Dp(16)), Lbl);
    end;

  C.Pen.Color := $00CFCFCF;
  C.MoveTo(PL, PB);
  C.LineTo(PR, PB);
  C.MoveTo(PL, PT);
  C.LineTo(PL, PB);

  TLbl := '';
  if FTarget > 0 then
    begin
      gy := PB - PH * FTarget div MaxV;
      C.Pen.Color := $00B0B0B0;
      C.Pen.Style := psDot;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      C.Pen.Style := psSolid;
      { The target tag is drawn after the curve on a white pad, otherwise the
        curve climbs over the text and both become unreadable. }
      TLbl := 'target ' + FormatFloat('#,##0', FTarget);
      TLblX := PR - C.TextWidth(TLbl) - Dp(6);
      TLblY := Min(PB - Dp(18), Max(PT, gy - Dp(18)));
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
      C.FillRect(Rect(TLblX - Dp(4), TLblY - Dp(2), PR + 1, TLblY + Dp(20)));
      C.Font.Color := $00909090;
      C.TextOut(TLblX, TLblY, TLbl);
    end;

  C.Font.Size := 11;
  C.Font.Color := $00303030;
  if n > 0 then
    C.TextOut(PL, Dp(6), Format('now %s / max %s   (%s)',
      [FormatFloat('#,##0', FSamples[n - 1]), FormatFloat('#,##0', MaxV), FCaption]))
  else
    C.TextOut(PL, Dp(6), 'waiting for samples   (' + FCaption + ')');
end;

procedure Bench_Log(AMemo: TMemo; const S: string; AMaxLines: Integer);
begin
  if AMemo = nil then
    Exit;
  AMemo.Lines.Add(FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S);
  while AMemo.Lines.Count > AMaxLines do
    AMemo.Lines.Delete(0);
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
    ALamp.Brush.Color := AColor;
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
    Result := FormatFloat('0', Abs(V), TFormatSettings.Invariant)
  else
    Result := FormatFloat('0.' + StringOfChar('0', ADigits), Abs(V), TFormatSettings.Invariant);
  if V > 0 then
    Result := '+' + Result
  else if V < 0 then
    Result := '-' + Result;
end;

end.
