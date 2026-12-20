unit _1158_CrossPlatformLeakBoardForm;

{ Demo 1158 - cross platform leak board (Lazarus / FPC port).

  This one connects nothing; it reads the leaklab logs recorded on Windows,
  Linux, FreeBSD and macOS and turns them into one picture plus a verdict.

  What the numbers mean
    handle delta  fd count at the end of a cycle minus the baseline. Must stay
                  at 0, at most a small jitter.
    heap delta    FPC heap minus baseline. A steady rise of the same amount
                  every cycle means a per-connection residual.
    rss delta     resident set minus baseline, the cross check for allocations
                  that live outside the heap.

  Where the data comes from: every file next to the .exe whose name starts with
  this .exe's own name and ends with .log, i.e.
    _1158_CrossPlatformLeakBoard_windows_x64_1000x8.log
    _1158_CrossPlatformLeakBoard_linux_x64_25cycles.log
  The run log this demo writes for itself matches that mask too, so it is
  skipped by name: only recorded leaklab output is read.
  Copy the .exe and those logs anywhere together and it still works: nothing
  here knows an absolute path.

  Click path
    1. drop the logs next to the .exe -> 2. press [Reload]
    -> 3. switch [Handle delta] / [Heap delta] / [RSS delta]
    -> 4. read the verdict at the bottom -> 5. press [Export snapshot] to keep
    the picture and the verdict as files next to the .exe.

  Files next to the .exe, named after it:
    _1158_CrossPlatformLeakBoard_<platform>.log   (input)
    _1158_CrossPlatformLeakBoard_run.log          (this run)
    _1158_CrossPlatformLeakBoard_screen.png       (export)
    _1158_CrossPlatformLeakBoard_verdict.txt      (export, verdict block only)

  Command line: -run:<seconds> -auto

  What changed for FPC, and why
    - TGridPanel does not exist in the LCL: the six cells are alLeft panels
      inside pnlStats and FormResize splits the width, same as every other demo
      of this family.
    - System.IOUtils (TDirectory.GetFiles, TArray.Sort) and Vcl.Imaging.pngimage
      do not exist here: the folder scan uses FindFirst/FindNext and the capture
      goes through CS_Save_Shot, which is the same FPImage writer the family
      already uses.
    - TLabel has no EllipsisPosition: long captions clip instead of showing
      "...", so MinWidth is pinned to the design width (1280) where every
      control still has room.
    - StartsText -> CS_Starts, Dp -> CS_Dp, and no unit here mentions the
      Windows namespace (it would shadow TBitmap and Rect). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  _CS_Kit;

type
  TRow = record
    Cyc: Integer;
    DeltaFd, DeltaHeap, DeltaRss: Int64;
    Fd, Heap, Rss: Int64;
  end;

  TRowArr = array of TRow;

  { One platform log plus everything parsed out of it. A class rather than the
    Delphi record: the row array is managed and a TList of records would copy
    it on every access. }
  TLeakSeries = class
  public
    Name: string;
    Platform: string;
    Color: TColor;
    Conns: Integer;
    PeakFd: Int64;
    Blocked: Boolean;
    BlockNote: string;
    Rows: TRowArr;
    constructor Create;
  end;

  TFormLeakBoard = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblSrc: TLabel;
    lblState: TLabel;
    btnReload: TButton;
    btnFd: TButton;
    btnHeap: TButton;
    btnRss: TButton;
    btnExport: TButton;
    pnlStats: TPanel;
    pnlCell1: TPanel;
    lblCap1: TLabel;
    lblVal1: TLabel;
    pnlCell2: TPanel;
    lblCap2: TLabel;
    lblVal2: TLabel;
    pnlCell3: TPanel;
    lblCap3: TLabel;
    lblVal3: TLabel;
    pnlCell4: TPanel;
    lblCap4: TLabel;
    lblVal4: TLabel;
    pnlCell5: TPanel;
    lblCap5: TLabel;
    lblVal5: TLabel;
    pnlCell6: TPanel;
    lblCap6: TLabel;
    lblVal6: TLabel;
    pnlChart: TPanel;
    lblChartCap: TLabel;
    pbChart: TPaintBox;
    pnlLog: TPanel;
    lblLogCap: TLabel;
    mmoLog: TMemo;
    tmrRefresh: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormResize(Sender: TObject);
    procedure btnReloadClick(Sender: TObject);
    procedure btnMetricClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure tmrRefreshTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
  private
    FStatVal: array [0 .. 5] of TLabel;
    FMetric: Integer;
    FSeries: TList;
    FVerdict: TStringList;
    FLog: TBenchLog;
    FLoaded: Boolean;
    FClosing: Boolean;
    FLogDumped: Boolean;
    FStopAt: TDateTime;

    procedure Build_Index;
    procedure Layout_Stats;
    procedure Log_Line(const S: string);
    procedure Load_All;
    procedure Load_File(const APath: string; const S: TLeakSeries);
    procedure Refresh_Stats;
    procedure Say_Case(const S: TLeakSeries);
    function Count_Rows: Integer;
    function Metric_Value(const R: TRow): Int64;
    procedure Dump_Files(const AWithLog: Boolean);
  public
  end;

var
  FormLeakBoard: TFormLeakBoard;

implementation

{$R *.lfm}

const
  CMetricFd = 0;
  CMetricHeap = 1;
  CMetricRss = 2;

{ Read "key=value" out of a log line. The key has to start after a space, so
  'fd=' never matches the tail of 'delta_fd='. A key in the very first column
  ("cycle 1 done ...") cannot be found this way - Say_Case does not need it,
  and the cycle number is taken from the line head in Load_File. }
function TokInt(const S: string; const AKey: string; ADef: Int64): Int64;
var
  p, i: Integer;
  v: string;
begin
  Result := ADef;
  p := Pos(' ' + AKey + '=', S);
  if p = 0 then
    Exit;
  i := p + Length(AKey) + 2;
  v := '';
  while (i <= Length(S)) and (S[i] <> ' ') and (S[i] <> #9) do
    begin
      v := v + S[i];
      Inc(i);
    end;
  if v = '' then
    Exit;
  if not TryStrToInt64(v, Result) then
    Result := ADef;
end;

{ Least squares slope of the heap delta over the cycle index. A per connection
  leak shows up as a constant positive slope; a one off allocation shows up as
  a step and then a flat tail, which is why three points are the minimum. }
function Slope_Of(const S: TLeakSeries): Double;
var
  i, n: Integer;
  sx, sy, sxx, sxy, x, y: Double;
begin
  Result := 0;
  n := Length(S.Rows);
  if n < 3 then
    Exit;
  sx := 0;
  sy := 0;
  sxx := 0;
  sxy := 0;
  for i := 0 to n - 1 do
    begin
      x := i + 1;
      y := S.Rows[i].DeltaHeap;
      sx := sx + x;
      sy := sy + y;
      sxx := sxx + x * x;
      sxy := sxy + x * y;
    end;
  if (n * sxx - sx * sx) <> 0 then
    Result := (n * sxy - sx * sy) / (n * sxx - sx * sx);
end;

constructor TLeakSeries.Create;
begin
  inherited Create;
  SetLength(Rows, 0);
end;

{ ------------------------------------------------------------------ lifetime }

procedure TFormLeakBoard.FormCreate(Sender: TObject);
var
  i: Integer;
  P: string;
begin
  FStatVal[0] := lblVal1;
  FStatVal[1] := lblVal2;
  FStatVal[2] := lblVal3;
  FStatVal[3] := lblVal4;
  FStatVal[4] := lblVal5;
  FStatVal[5] := lblVal6;

  FSeries := TList.Create;
  FVerdict := TStringList.Create;
  FMetric := CMetricHeap;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay
      else if SameText(P, '-auto') and (FStopAt = 0) then
        { Unattended run: let the first paint land, then capture and exit.
          1.5 seconds, in days because Now counts days. }
        FStopAt := Now + 1.5 / SecsPerDay;
    end;

  Build_Index;
  Layout_Stats;

  btnFd.Tag := CMetricFd;
  btnHeap.Tag := CMetricHeap;
  btnRss.Tag := CMetricRss;
  btnHeap.Font.Style := [fsBold];

  { Show the mask, not the resolved folder: the demo must work wherever the
    .exe is copied to, so there is no folder worth pinning in the UI. }
  lblSrc.Caption := 'Files: ' + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_*.log';
  Bench_State(lblState, nil, 'Nothing loaded yet', $00606060);
  mmoLog.Lines.Clear;

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
end;

procedure TFormLeakBoard.FormDestroy(Sender: TObject);
var
  i: Integer;
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  for i := 0 to FSeries.Count - 1 do
    TLeakSeries(FSeries[i]).Free;
  FreeAndNil(FSeries);
  FreeAndNil(FVerdict);
  FreeAndNil(FLog);
end;

procedure TFormLeakBoard.FormShow(Sender: TObject);
begin
  Load_All;
end;

procedure TFormLeakBoard.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  Dump_Files(True);
end;

procedure TFormLeakBoard.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormLeakBoard.Layout_Stats;
var
  i, LW, LRest: Integer;
  LCells: array [0 .. 5] of TPanel;
begin
  LCells[0] := pnlCell1;
  LCells[1] := pnlCell2;
  LCells[2] := pnlCell3;
  LCells[3] := pnlCell4;
  LCells[4] := pnlCell5;
  LCells[5] := pnlCell6;

  if pnlStats = nil then
    Exit;
  LW := pnlStats.ClientWidth div 6;
  LRest := pnlStats.ClientWidth - LW * 5;
  for i := 0 to 5 do
    if LCells[i] <> nil then
      if i < 5 then
        LCells[i].Width := LW
      else
        LCells[i].Width := LRest;
end;

procedure TFormLeakBoard.Build_Index;
begin
  lblCap1.Caption := 'Log files';
  lblCap2.Caption := 'Cycles read';
  lblCap3.Caption := 'Max handle delta';
  lblCap4.Caption := 'Max heap delta KB';
  lblCap5.Caption := 'Max RSS delta KB';
  lblCap6.Caption := 'Blocked platforms';
end;

procedure TFormLeakBoard.Log_Line(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

{ ------------------------------------------------------------------- load }

procedure TFormLeakBoard.btnReloadClick(Sender: TObject);
begin
  Load_All;
end;

procedure TFormLeakBoard.Load_All;
const
  CPalette: array [0 .. 4] of TColor = ($003070D0, $00209A50, $00C05010,
    $00803090, $00606060);
var
  LDir, LMask, LBase: string;
  LNames: TStringList;
  SR: TSearchRec;
  i: Integer;
  S: TLeakSeries;
begin
  FLog.Clear;
  FVerdict.Clear;
  for i := 0 to FSeries.Count - 1 do
    TLeakSeries(FSeries[i]).Free;
  FSeries.Clear;
  FLoaded := False;

  LDir := CS_Exe_Dir;
  LBase := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
  LMask := LBase + '_*.log';

  { FindFirst instead of TDirectory.GetFiles: System.IOUtils does not exist in
    FPC 3.2.2. Collected names are sorted so the legend order is stable. }
  LNames := TStringList.Create;
  try
    if FindFirst(LDir + LMask, faAnyFile, SR) = 0 then
      try
        repeat
          if (SR.Attr and faDirectory) = 0 then
            LNames.Add(SR.Name);
        until FindNext(SR) <> 0;
      finally
        FindClose(SR);
      end;
    LNames.Sort;

    for i := 0 to LNames.Count - 1 do
      begin
        { The demo writes its own run log next to itself, and that name matches
          the input mask. It is not a leak lab recording, so skip it. }
        if CompareText(LNames[i], LBase + '_run.log') = 0 then
          Continue;

        S := TLeakSeries.Create;
        FSeries.Add(S);

        S.Name := ChangeFileExt(LNames[i], '');
        { Strip the shared prefix so the legend shows the platform, not the exe
          name repeated five times. }
        if CS_Starts(LBase + '_', S.Name) then
          S.Name := Copy(S.Name, Length(LBase) + 2, MaxInt);
        S.Platform := '';
        S.Blocked := False;
        S.BlockNote := '';
        S.Conns := 0;
        S.PeakFd := 0;
        S.Color := CPalette[(FSeries.Count - 1) mod 5];

        Load_File(LDir + LNames[i], S);
      end;
  finally
    LNames.Free;
  end;

  Refresh_Stats;
  pbChart.Invalidate;

  if FSeries.Count = 0 then
    begin
      Bench_State(lblState, nil, 'No log files found', $00606060);
      Log_Line('No input found. Copy the leaklab logs next to this .exe and');
      Log_Line('name them like the example below, then press [Reload].');
      Log_Line('  ' + LMask);
      Exit;
    end;

  FLoaded := True;
  Bench_State(lblState, nil, Format('Loaded %d files / %d cycles',
    [FSeries.Count, Count_Rows]), $0060B000);
  FVerdict.Add('--- verdict ---');
  Log_Line('--- verdict ---');
  for i := 0 to FSeries.Count - 1 do
    Say_Case(TLeakSeries(FSeries[i]));
end;

procedure TFormLeakBoard.Load_File(const APath: string; const S: TLeakSeries);
var
  LText: TStringList;
  i, k, P: Integer;
  L: string;
  R: TRow;
begin
  LText := TStringList.Create;
  try
    { The leaklab output is plain ASCII, no BOM, so the RTL reader is exact. }
    LText.LoadFromFile(APath);
    for i := 0 to LText.Count - 1 do
      begin
        L := LText[i];

        P := Pos('platform=', L);
        if P > 0 then
          S.Platform := Trim(Copy(L, P + 9, 24));
        if Pos(' conns=', L) > 0 then
          S.Conns := TokInt(L, 'conns', 0);

        if Pos('still holds', L) > 0 then
          begin
            S.Blocked := True;
            S.BlockNote := Trim(L);
          end;

        if (Pos('cycle ', L) = 1) and (Pos(' done ', L) > 0) then
          begin
            { Taken from the head of the line: TokInt requires the key to follow
              a space, and here "cycle" is the first column. }
            R.Cyc := StrToIntDef(Copy(L, 7, Pos(' ', L, 7) - 7), 0);
            R.Fd := TokInt(L, 'fd', 0);
            R.DeltaFd := TokInt(L, 'delta_fd', 0);
            R.Heap := TokInt(L, 'heap', 0);
            R.DeltaHeap := TokInt(L, 'delta_heap', 0);
            R.Rss := TokInt(L, 'rss', 0);
            R.DeltaRss := TokInt(L, 'delta_rss', 0);
            k := Length(S.Rows);
            SetLength(S.Rows, k + 1);
            S.Rows[k] := R;
          end;

        if Pos('peak_fd=', L) > 0 then
          begin
            k := TokInt(L, 'peak_fd', 0);
            if k > S.PeakFd then
              S.PeakFd := k;
          end;
      end;
  finally
    LText.Free;
  end;
end;

{ ------------------------------------------------------------------ verdict }

procedure TFormLeakBoard.Say_Case(const S: TLeakSeries);
var
  sl: Double;
  maxFd: Int64;
  i: Integer;
  L: string;
begin
  maxFd := 0;
  for i := 0 to High(S.Rows) do
    if S.Rows[i].DeltaFd > maxFd then
      maxFd := S.Rows[i].DeltaFd;

  if S.Blocked or (Length(S.Rows) = 0) then
    begin
      L := Format('[BLOCKED] %-28s %s', [S.Name, S.BlockNote]);
      Log_Line(L);
      FVerdict.Add(L);
      Exit;
    end;

  sl := Slope_Of(S);
  if sl > 5.0 then
    L := Format('[SUSPECT] %-28s %d conns x %d cycles, heap %s KB/cycle, max fd delta %d',
      [S.Name, S.Conns, Length(S.Rows), Bench_SignedF(sl, 0), maxFd])
  else
    L := Format('[OK]      %-28s %d conns x %d cycles, heap slope %s KB/cycle, max fd delta %d',
      [S.Name, S.Conns, Length(S.Rows), Bench_SignedF(sl, 1), maxFd]);
  Log_Line(L);
  FVerdict.Add(L);
end;

procedure TFormLeakBoard.Refresh_Stats;
var
  i, j, total, blocked: Integer;
  S: TLeakSeries;
  maxFd, maxHeap, maxRss: Int64;
begin
  total := 0;
  blocked := 0;
  maxFd := 0;
  maxHeap := 0;
  maxRss := 0;
  for i := 0 to FSeries.Count - 1 do
    begin
      S := TLeakSeries(FSeries[i]);
      Inc(total, Length(S.Rows));
      if S.Blocked or (Length(S.Rows) = 0) then
        Inc(blocked);
      for j := 0 to High(S.Rows) do
        begin
          if S.Rows[j].DeltaFd > maxFd then
            maxFd := S.Rows[j].DeltaFd;
          if S.Rows[j].DeltaHeap > maxHeap then
            maxHeap := S.Rows[j].DeltaHeap;
          if S.Rows[j].DeltaRss > maxRss then
            maxRss := S.Rows[j].DeltaRss;
        end;
    end;

  FStatVal[0].Caption := IntToStr(FSeries.Count);
  FStatVal[1].Caption := IntToStr(total);
  FStatVal[2].Caption := Bench_Signed(maxFd);
  FStatVal[3].Caption := Bench_Signed(maxHeap);
  FStatVal[4].Caption := Bench_Signed(maxRss);
  FStatVal[5].Caption := IntToStr(blocked);
  if blocked > 0 then
    FStatVal[5].Font.Color := $002020C0
  else
    FStatVal[5].Font.Color := $00202020;
end;

{ ------------------------------------------------------------------ metric }

procedure TFormLeakBoard.btnMetricClick(Sender: TObject);
begin
  FMetric := TButton(Sender).Tag;
  case FMetric of
    CMetricFd:
      lblChartCap.Caption := '   Handle delta per cycle (count, relative to baseline)';
    CMetricHeap:
      lblChartCap.Caption := '   Heap delta per cycle (KB, relative to baseline)';
  else
    lblChartCap.Caption := '   RSS delta per cycle (KB, relative to baseline)';
  end;
  btnFd.Font.Style := [];
  btnHeap.Font.Style := [];
  btnRss.Font.Style := [];
  TButton(Sender).Font.Style := [fsBold];
  pbChart.Invalidate;
end;

function TFormLeakBoard.Metric_Value(const R: TRow): Int64;
begin
  case FMetric of
    CMetricFd:
      Result := R.DeltaFd;
    CMetricHeap:
      Result := R.DeltaHeap;
  else
    Result := R.DeltaRss;
  end;
end;

function TFormLeakBoard.Count_Rows: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FSeries.Count - 1 do
    Inc(Result, Length(TLeakSeries(FSeries[i]).Rows));
end;

{ ------------------------------------------------------------------ chart }

procedure TFormLeakBoard.pbChartPaint(Sender: TObject);
var
  C: TCanvas;
  W, H, i, j, n, x, y, cnt, PL, PT, PR, PB, PW, PH, gy, lx, ly, LColW: Integer;
  v, vmin, vmax: Int64;
  S: TLeakSeries;
  Lbl: string;
begin
  C := pbChart.Canvas;
  W := pbChart.Width;
  H := pbChart.Height;
  C.Brush.Color := clWhite;
  C.Brush.Style := bsSolid;
  C.FillRect(Rect(0, 0, W, H));
  if (W < CS_Dp(160)) or (H < CS_Dp(110)) then
    Exit;

  { Left gutter for the scale, top strip for the summary line and legend. }
  PL := CS_Dp(70);
  PT := CS_Dp(44);
  PR := W - CS_Dp(14);
  PB := H - CS_Dp(22);
  if (PR - PL < CS_Dp(80)) or (PB - PT < CS_Dp(50)) then
    Exit;

  vmin := 0;
  vmax := 10;
  cnt := 0;
  for i := 0 to FSeries.Count - 1 do
    begin
      S := TLeakSeries(FSeries[i]);
      for j := 0 to High(S.Rows) do
        begin
          v := Metric_Value(S.Rows[j]);
          if v < vmin then
            vmin := v;
          if v > vmax then
            vmax := v;
          Inc(cnt);
        end;
    end;

  C.Font.Name := 'Segoe UI';
  if cnt = 0 then
    begin
      C.Font.Size := 11;
      C.Font.Color := $00808080;
      C.TextOut(PL, PT, 'No cycle data yet (no "cycle N done" line in the logs).');
      Exit;
    end;
  if vmax = vmin then
    vmax := vmin + 10;

  PW := PR - PL;
  PH := PB - PT;

  C.Font.Size := 10;
  for i := 0 to 4 do
    begin
      gy := PB - PH * i div 4;
      C.Pen.Color := $00EAEAEA;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      Lbl := IntToStr(Round(vmin + (vmax - vmin) * i / 4));
      C.Font.Color := $00909090;
      C.TextOut(Max(CS_Dp(2), PL - CS_Dp(8) - C.TextWidth(Lbl)),
        Max(0, gy - CS_Dp(16)), Lbl);
    end;

  C.Pen.Color := $00CFCFCF;
  C.MoveTo(PL, PB);
  C.LineTo(PR, PB);
  C.MoveTo(PL, PT);
  C.LineTo(PL, PB);

  { Zero line: the whole point of the chart is "does it stay on zero". }
  if (vmin < 0) and (vmax > 0) then
    begin
      gy := PB - Round(PH * (0 - vmin) / (vmax - vmin));
      C.Pen.Color := $00BBBBBB;
      C.Pen.Style := psDot;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      C.Pen.Style := psSolid;
    end;

  for i := 0 to FSeries.Count - 1 do
    begin
      S := TLeakSeries(FSeries[i]);
      n := Length(S.Rows);
      if n < 1 then
        Continue;
      C.Pen.Color := S.Color;
      C.Pen.Width := 2;
      for j := 0 to n - 1 do
        begin
          x := PL + Round(PW * j / Max(1, n - 1));
          v := Metric_Value(S.Rows[j]);
          y := PB - Round(PH * (v - vmin) / (vmax - vmin));
          if j = 0 then
            C.MoveTo(x, y)
          else
            C.LineTo(x, y);
          C.Ellipse(x - 3, y - 3, x + 3, y + 3);
        end;
      C.Pen.Width := 1;
    end;

  { Legend: fixed columns instead of measured text. TextWidth and the actually
    rendered glyphs disagree by a few pixels for this font, which put the next
    swatch on top of the previous name; fixed columns cannot drift. }
  C.Font.Size := 10;
  if FSeries.Count > 0 then
    begin
      { 4 per row, 2 rows of 17 px fit inside the 44 px top strip. }
      LColW := (PR - PL) div 4;
      for i := 0 to FSeries.Count - 1 do
        begin
          S := TLeakSeries(FSeries[i]);
          lx := PL + (i mod 4) * LColW;
          ly := CS_Dp(2) + (i div 4) * CS_Dp(17);
          C.Brush.Style := bsSolid;
          C.Brush.Color := S.Color;
          C.Pen.Color := S.Color;
          C.Rectangle(lx, ly + CS_Dp(3), lx + CS_Dp(12), ly + CS_Dp(15));
          { TextOut paints its box with the current brush, so the swatch colour
            has to be cleared first or every name gets a coloured band. }
          C.Brush.Style := bsClear;
          C.Font.Color := $00303030;
          C.TextOut(lx + CS_Dp(17), ly, S.Name);
          C.Brush.Style := bsSolid;
        end;
    end;
end;

{ ------------------------------------------------------------------ export }

procedure TFormLeakBoard.btnExportClick(Sender: TObject);
begin
  Dump_Files(True);
  Bench_State(lblState, nil, 'Snapshot saved', $0060B000);
end;

procedure TFormLeakBoard.Dump_Files(const AWithLog: Boolean);
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);

  if not AWithLog then
    Exit;
  try
    { Two files, both named after the .exe: the run itself is already being
      written as _run.log by TBenchLog, and the verdict block alone goes to
      _verdict.txt because that is the part a reader takes away. }
    if FVerdict.Count > 0 then
      FVerdict.SaveToFile(CS_Own_File('_verdict.txt'));
  except
    on E: Exception do
      { An export failure must not turn the close into a dialog. }
      if FLog <> nil then
        FLog.Line('verdict export failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TFormLeakBoard.tmrRefreshTimer(Sender: TObject);
begin
  if FClosing then
    Exit;
  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

end.
