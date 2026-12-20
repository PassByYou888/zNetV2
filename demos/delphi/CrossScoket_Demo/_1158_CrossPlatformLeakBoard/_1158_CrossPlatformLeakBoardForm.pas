unit _1158_CrossPlatformLeakBoardForm;

{ Demo 1158 - cross platform leak board.

  This one connects nothing; it reads the leaklab logs produced on Windows,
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

  Command line: -run:<seconds>
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.Math, System.DateUtils,
  System.StrUtils, System.IOUtils, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  _115x_BenchKit;

type
  TRow = record
    Cyc: Integer;
    DeltaFd, DeltaHeap, DeltaRss: Int64;
    Fd, Heap, Rss: Int64;
  end;

  TSeries = record
    Name: string;
    Platform: string;
    Color: TColor;
    Conns: Integer;
    PeakFd: Int64;
    Blocked: Boolean;
    BlockNote: string;
    Rows: TArray<TRow>;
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
    grdStats: TGridPanel;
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
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure btnReloadClick(Sender: TObject);
    procedure btnMetricClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure tmrRefreshTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
  private
    FStatVal: array [0 .. 5] of TLabel;
    FMetric: Integer;
    FSeries: TArray<TSeries>;
    FLoaded: Boolean;
    FClosing: Boolean;
    FLogDumped: Boolean;
    FStopAt: TDateTime;

    procedure Build_Index;
    procedure Log_Line(const S: string);
    procedure Load_All;
    procedure Load_File(const AFile: string; AIndex: Integer);
    procedure Refresh_Stats;
    procedure Say_Case(const S: TSeries);
    function Count_Rows: Integer;
    function Metric_Value(const R: TRow): Int64;
    function Metric_Caption: string;
    procedure Dump_Files(const AWithLog: Boolean);
  public
  end;

var
  FormLeakBoard: TFormLeakBoard;

implementation

{$R *.dfm}

const
  CMetricFd = 0;
  CMetricHeap = 1;
  CMetricRss = 2;

function Slope_Of(const S: TSeries): Double; forward;

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

{ Read "key=value" out of a log line. The key has to start after a space, so
  'fd=' never matches the tail of 'delta_fd='. }
function TokInt(const S, AKey: string; ADef: Int64): Int64;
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
  while (i <= Length(S)) and not CharInSet(S[i], [' ', #9]) do
    begin
      v := v + S[i];
      Inc(i);
    end;
  if not TryStrToInt64(v, Result) then
    Result := ADef;
end;

function Slope_Of(const S: TSeries): Double;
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

  FMetric := CMetricHeap;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  Build_Index;
  btnFd.Tag := CMetricFd;
  btnHeap.Tag := CMetricHeap;
  btnRss.Tag := CMetricRss;
  { Show the mask, not the resolved folder: the demo must work wherever the
    .exe is copied to, so there is no folder worth pinning in the UI. Keep the
    line inside its 420 px label - the [Reload] button sits right after it. }
  lblSrc.Caption := 'Files: ' + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_*.log';
  lblState.Caption := 'Nothing loaded yet';
  mmoLog.Lines.Clear;
end;

procedure TFormLeakBoard.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
end;

procedure TFormLeakBoard.FormShow(Sender: TObject);
begin
  Load_All;
end;

procedure TFormLeakBoard.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files(True);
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
  mmoLog.Lines.Add(S);
  while mmoLog.Lines.Count > 500 do
    mmoLog.Lines.Delete(0);
end;

{ ------------------------------------------------------------------ load }

procedure TFormLeakBoard.btnReloadClick(Sender: TObject);
begin
  Load_All;
end;

procedure TFormLeakBoard.Load_All;
var
  LDir, LMask: string;
  Files: TStringDynArray;
  i, n: Integer;
begin
  mmoLog.Lines.Clear;
  SetLength(FSeries, 0);
  FLoaded := False;

  LDir := ExtractFileDir(ParamStr(0));
  LMask := ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_*.log';
  Files := TDirectory.GetFiles(LDir, LMask);
  TArray.Sort<string>(Files);

  for i := 0 to High(Files) do
    begin
      { The demo writes its own run log next to itself, and that name matches
        the input mask. It is not a leak lab recording, so skip it. }
      if SameText(ExtractFileName(Files[i]), ExtractFileName(Own_File('_run.log'))) then
        Continue;

      n := Length(FSeries);
      SetLength(FSeries, n + 1);
      FSeries[n].Name := ChangeFileExt(ExtractFileName(Files[i]), '');
      { Strip the shared prefix so the legend shows the platform, not the exe
        name repeated five times. }
      if StartsText(ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_',
        FSeries[n].Name) then
        FSeries[n].Name := Copy(FSeries[n].Name,
          Length(ChangeFileExt(ExtractFileName(ParamStr(0)), '')) + 2, MaxInt);
      FSeries[n].Platform := '';
      FSeries[n].Blocked := False;
      FSeries[n].BlockNote := '';
      FSeries[n].Conns := 0;
      FSeries[n].PeakFd := 0;
      SetLength(FSeries[n].Rows, 0);
      case n mod 5 of
        0:
          FSeries[n].Color := $003070D0;
        1:
          FSeries[n].Color := $00209A50;
        2:
          FSeries[n].Color := $00C05010;
        3:
          FSeries[n].Color := $00803090;
      else
        FSeries[n].Color := $00606060;
      end;
      Load_File(Files[i], n);
    end;

  Refresh_Stats;
  pbChart.Invalidate;

  if Length(FSeries) = 0 then
    begin
      lblState.Caption := 'No log files found';
      Log_Line('No input found. Copy the leaklab logs next to this .exe and');
      Log_Line('name them like the example below, then press [Reload].');
      Log_Line('  ' + LMask);
      Exit;
    end;

  FLoaded := True;
  lblState.Caption := Format('Loaded %d files / %d cycles',
    [Length(FSeries), Count_Rows]);
  Log_Line('--- verdict ---');
  for i := 0 to High(FSeries) do
    Say_Case(FSeries[i]);
end;

procedure TFormLeakBoard.Load_File(const AFile: string; AIndex: Integer);
var
  Lines: TArray<string>;
  i, k: Integer;
  S: string;
  R: TRow;
  P: Integer;
begin
  Lines := TFile.ReadAllLines(AFile, TEncoding.UTF8);
  for i := 0 to High(Lines) do
    begin
      S := Lines[i];
      P := Pos('platform=', S);
      if P > 0 then
        FSeries[AIndex].Platform := Trim(Copy(S, P + 9, 24));
      if Pos(' conns=', S) > 0 then
        FSeries[AIndex].Conns := TokInt(S, 'conns', 0);

      if Pos('still holds', S) > 0 then
        begin
          FSeries[AIndex].Blocked := True;
          FSeries[AIndex].BlockNote := Trim(S);
        end;

      if (Pos('cycle ', S) = 1) and (Pos(' done ', S) > 0) then
        begin
          R.Cyc := TokInt(S, 'cycle', 0);
          R.Fd := TokInt(S, 'fd', 0);
          R.DeltaFd := TokInt(S, 'delta_fd', 0);
          R.Heap := TokInt(S, 'heap', 0);
          R.DeltaHeap := TokInt(S, 'delta_heap', 0);
          R.Rss := TokInt(S, 'rss', 0);
          R.DeltaRss := TokInt(S, 'delta_rss', 0);
          k := Length(FSeries[AIndex].Rows);
          SetLength(FSeries[AIndex].Rows, k + 1);
          FSeries[AIndex].Rows[k] := R;
        end;

      if Pos('peak_fd=', S) > 0 then
        begin
          k := TokInt(S, 'peak_fd', 0);
          if k > FSeries[AIndex].PeakFd then
            FSeries[AIndex].PeakFd := k;
        end;
    end;
end;

{ ------------------------------------------------------------------ verdict }

procedure TFormLeakBoard.Say_Case(const S: TSeries);
var
  sl: Double;
  maxFd: Int64;
  i: Integer;
begin
  maxFd := 0;
  for i := 0 to High(S.Rows) do
    if S.Rows[i].DeltaFd > maxFd then
      maxFd := S.Rows[i].DeltaFd;

  if S.Blocked or (Length(S.Rows) = 0) then
    begin
      Log_Line(Format('[BLOCKED] %-28s %s', [S.Name, S.BlockNote]));
      Exit;
    end;

  sl := Slope_Of(S);
  if sl > 5.0 then
    Log_Line(Format('[SUSPECT] %-28s %d conns x %d cycles, heap %s KB/cycle, max fd delta %d',
      [S.Name, S.Conns, Length(S.Rows), Bench_SignedF(sl, 0), maxFd]))
  else
    Log_Line(Format('[OK]      %-28s %d conns x %d cycles, heap slope %s KB/cycle, max fd delta %d',
      [S.Name, S.Conns, Length(S.Rows), Bench_SignedF(sl, 1), maxFd]));
end;

procedure TFormLeakBoard.Refresh_Stats;
var
  i, j, total, blocked: Integer;
  maxFd, maxHeap, maxRss: Int64;
begin
  total := 0;
  blocked := 0;
  maxFd := 0;
  maxHeap := 0;
  maxRss := 0;
  for i := 0 to High(FSeries) do
    begin
      Inc(total, Length(FSeries[i].Rows));
      if FSeries[i].Blocked or (Length(FSeries[i].Rows) = 0) then
        Inc(blocked);
      for j := 0 to High(FSeries[i].Rows) do
        begin
          if FSeries[i].Rows[j].DeltaFd > maxFd then
            maxFd := FSeries[i].Rows[j].DeltaFd;
          if FSeries[i].Rows[j].DeltaHeap > maxHeap then
            maxHeap := FSeries[i].Rows[j].DeltaHeap;
          if FSeries[i].Rows[j].DeltaRss > maxRss then
            maxRss := FSeries[i].Rows[j].DeltaRss;
        end;
    end;

  FStatVal[0].Caption := IntToStr(Length(FSeries));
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

function TFormLeakBoard.Metric_Caption: string;
begin
  case FMetric of
    CMetricFd:
      Result := 'handle delta';
    CMetricHeap:
      Result := 'heap delta KB';
  else
    Result := 'RSS delta KB';
  end;
end;

function TFormLeakBoard.Count_Rows: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(FSeries) do
    Inc(Result, Length(FSeries[i].Rows));
end;

{ ------------------------------------------------------------------ chart }

procedure TFormLeakBoard.pbChartPaint(Sender: TObject);
var
  C: TCanvas;
  W, H, i, j, n, x, y, cnt, PL, PT, PR, PB, PW, PH, gy, lx, ly, LColW: Integer;
  v, vmin, vmax: Int64;
  Lbl: string;
begin
  C := pbChart.Canvas;
  W := pbChart.Width;
  H := pbChart.Height;
  C.Brush.Color := clWhite;
  C.FillRect(Rect(0, 0, W, H));
  if (W < Dp(160)) or (H < Dp(110)) then
    Exit;

  { Left gutter for the scale, top strip for the summary line and legend. }
  PL := Dp(70);
  PT := Dp(44);
  PR := W - Dp(14);
  PB := H - Dp(22);
  if (PR - PL < Dp(80)) or (PB - PT < Dp(50)) then
    Exit;

  vmin := 0;
  vmax := 10;
  cnt := 0;
  for i := 0 to High(FSeries) do
    for j := 0 to High(FSeries[i].Rows) do
      begin
        v := Metric_Value(FSeries[i].Rows[j]);
        if v < vmin then
          vmin := v;
        if v > vmax then
          vmax := v;
        Inc(cnt);
      end;

  C.Font.Name := 'Microsoft YaHei UI';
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
  C.Brush.Style := bsSolid;
  for i := 0 to 4 do
    begin
      gy := PB - PH * i div 4;
      C.Pen.Color := $00EAEAEA;
      C.MoveTo(PL, gy);
      C.LineTo(PR, gy);
      Lbl := IntToStr(Round(vmin + (vmax - vmin) * i / 4));
      C.Font.Color := $00909090;
      C.TextOut(Max(Dp(2), PL - Dp(8) - C.TextWidth(Lbl)), Max(0, gy - Dp(16)), Lbl);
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

  for i := 0 to High(FSeries) do
    begin
      n := Length(FSeries[i].Rows);
      if n < 1 then
        Continue;
      C.Pen.Color := FSeries[i].Color;
      C.Pen.Width := 2;
      for j := 0 to n - 1 do
        begin
          x := PL + Round(PW * j / Max(1, n - 1));
          v := Metric_Value(FSeries[i].Rows[j]);
          y := PB - Round(PH * (v - vmin) / (vmax - vmin));
          if j = 0 then
            C.MoveTo(x, y)
          else
            C.LineTo(x, y);
          C.Ellipse(x - 3, y - 3, x + 3, y + 3);
        end;
      C.Pen.Width := 1;
    end;

  { Legend: fixed columns instead of measured text. Canvas.TextWidth and the
    actually rendered glyphs disagree by a few pixels for this font, which put
    the next swatch on top of the previous name; fixed columns cannot drift. }
  C.Font.Size := 10;
  if Length(FSeries) > 0 then
    begin
      { 4 per row, 2 rows of 17 px fit inside the 44 px top strip. }
      LColW := (PR - PL) div 4;
      for i := 0 to High(FSeries) do
        begin
          lx := PL + (i mod 4) * LColW;
          ly := Dp(2) + (i div 4) * Dp(17);
          C.Brush.Color := FSeries[i].Color;
          C.Brush.Style := bsSolid;
          C.Pen.Color := FSeries[i].Color;
          C.Rectangle(lx, ly + Dp(3), lx + Dp(12), ly + Dp(15));
          { TextOut paints its box with the current brush, so the swatch colour
            has to be cleared first or every name gets a coloured band. }
          C.Brush.Style := bsClear;
          C.Font.Color := $00303030;
          C.TextOut(lx + Dp(17), ly, FSeries[i].Name);
          C.Brush.Style := bsSolid;
        end;
    end;

  { The metric name lives in the panel caption above; drawing it here as well
    used to collide with the second legend row. }
end;

{ ------------------------------------------------------------------ export }

procedure TFormLeakBoard.btnExportClick(Sender: TObject);
begin
  Dump_Files(True);
  lblState.Caption := 'Snapshot saved';
end;

procedure TFormLeakBoard.Dump_Files(const AWithLog: Boolean);
var
  Bmp: TBitmap;
  Png: TPngImage;
  LText: TStringList;
  LFrom, I: Integer;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  try
    Bmp := TBitmap.Create;
    try
      Bmp.PixelFormat := pf24bit;
      Bmp.Width := ClientWidth;
      Bmp.Height := ClientHeight;
      PaintTo(Bmp.Canvas, 0, 0);
      Png := TPngImage.Create;
      try
        Png.Assign(Bmp);
        Png.SaveToFile(Own_File('_screen.png'));
      finally
        Png.Free;
      end;
    finally
      Bmp.Free;
    end;
  except
    on E: Exception do
      Log_Line('screen capture failed: ' + E.ClassName + ': ' + E.Message);
  end;

  if AWithLog then
    try
      { Two files, both named after the .exe: the whole run as _run.log like the
        rest of the family, and the verdict block alone as _verdict.txt because
        that is the part a reader takes away. }
      mmoLog.Lines.SaveToFile(Own_File('_run.log'));

      LFrom := -1;
      for I := 0 to mmoLog.Lines.Count - 1 do
        if SameText(Trim(mmoLog.Lines[I]), '--- verdict ---') then
          begin
            LFrom := I;
            Break;
          end;
      if LFrom >= 0 then
        begin
          LText := TStringList.Create;
          try
            for I := LFrom to mmoLog.Lines.Count - 1 do
              LText.Add(mmoLog.Lines[I]);
            LText.SaveToFile(Own_File('_verdict.txt'));
          finally
            LText.Free;
          end;
        end
      else
        mmoLog.Lines.SaveToFile(Own_File('_verdict.txt'));
    except
      on E: Exception do
        ;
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
