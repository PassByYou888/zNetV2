unit _1163_CrossSocketRebuildForm;

{ Demo 1163 - rebuild cost: how long does "all down, all up again" take?

  The question this answers shows up whenever a server restarts or a whole batch
  of links drops at once: how long until the connection count is back at the
  target? The server runs in sink mode, so the number is pure dial cost with no
  business round trip in it.

  One round
    1) dial  - fresh client engine, ramp straight to N; the stopwatch starts the
               moment the client is created and stops on the tick where the count
               first reaches N;
    2) hold  - sit for the configured seconds;
    3) drop  - the whole client engine is thrown away and a new one dials again,
               that is the next round.

  Six cells
    Online now        connections alive in the moment
    Last rebuild ms   the last full rebuild, wall clock, stopwatch measured
    P50 / P99 ms      across all finished rounds
    Rounds            finished / configured
    Handles           process handle count

  Click path
    1. Fill [Conns] [Hold sec] [Cycles] [Port] -> 2. press [Start]
    -> 3. watch the sawtooth and the rebuild ms per round
    -> 4. the last line gives P50 / P99; [Stop] aborts.

  Files next to the .exe, named after it:
    _1163_CrossSocketRebuild_run.log
    _1163_CrossSocketRebuild_screen.png

  Command line: -conns:N -hold:N -cycles:N -port:N -auto -run:<seconds>
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils, System.Math,
  System.SyncObjs, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  _115x_BenchKit, _115x_EngineKit;

type
  TRunPhase = (rpIdle, rpDial, rpHold, rpDone);

  TFormRebuild = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblConns: TLabel;
    lblHold: TLabel;
    lblCycles: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edConns: TEdit;
    edHold: TEdit;
    edCycles: TEdit;
    edPort: TEdit;
    btnStart: TButton;
    btnStop: TButton;
    btnClear: TButton;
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
    procedure btnStartClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure tmrRefreshTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
  private
    FStatVal: array [0 .. 5] of TLabel;
    FSeries: TBenchSeries;
    FLog: TBenchLog;

    FServer: TMiniServer;
    FClient: TMiniClient;
    FPhase: TRunPhase;
    FConns, FHold, FCycles, FPort, FRound: Integer;
    FBuild: TStopwatch;
    FHoldUntil: TDateTime;
    FSamples: TArray<Integer>;
    FLastMs, FP50, FP99: Integer;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Dial_Again;
    procedure Add_Sample(AMs: Integer);
    procedure Recalc_Percentiles;
    procedure Push_Stats;
    function Handles_Now: Cardinal;
    procedure Dump_Files;
  public
  end;

var
  FormRebuild: TFormRebuild;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

procedure TFormRebuild.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($007030A0, 'online connections');
  FSeries.Reset(0);

  FConns := 1000;
  FHold := 2;
  FCycles := 10;
  FPort := 9600;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if StartsText('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if StartsText('-hold:', P) then
        FHold := StrToIntDef(Copy(P, 7, MaxInt), FHold)
      else if StartsText('-cycles:', P) then
        FCycles := StrToIntDef(Copy(P, 9, MaxInt), FCycles)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edHold.Text := IntToStr(FHold);
  edCycles.Text := IntToStr(FCycles);
  edPort.Text := IntToStr(FPort);

  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log(Format('ready: %d connections, hold %d s, %d rounds, port %d',
    [FConns, FHold, FCycles, FPort]));
end;

procedure TFormRebuild.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormRebuild.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = rpIdle) then
    Start_Run;
end;

procedure TFormRebuild.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormRebuild.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

function TFormRebuild.Handles_Now: Cardinal;
begin
  if not GetProcessHandleCount(GetCurrentProcess, Result) then
    Result := 0;
end;

procedure TFormRebuild.Dump_Files;
var
  Bmp: TBitmap;
  Png: TPngImage;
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
      Log('screen capture failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TFormRebuild.Dial_Again;
begin
  { A brand new client engine every round: the old one is dropped whole, so the
    dial cost is measured from scratch and nothing is reused. }
  if FClient <> nil then
    begin
      FClient.Stop;
      FreeAndNil(FClient);
    end;

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FBuild := TStopwatch.StartNew;
  FClient.Start('127.0.0.1', FPort, FConns, 64, FConns);
  FPhase := rpDial;
  Bench_State(lblState, nil, Format('Round %d: dialling', [FRound + 1]), $007030A0);
end;

procedure TFormRebuild.Start_Run;
begin
  if FPhase <> rpIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 1000);
  FHold := StrToIntDef(Trim(edHold.Text), 2);
  FCycles := StrToIntDef(Trim(edCycles.Text), 10);
  FPort := StrToIntDef(Trim(edPort.Text), 9600);
  if FConns < 1 then
    FConns := 1;
  if FConns > 20000 then
    FConns := 20000;
  if FHold < 1 then
    FHold := 1;
  if FCycles < 1 then
    FCycles := 1;

  FServer := TMiniServer.Create(4, smSink);
  FServer.Start('0.0.0.0', FPort);

  FRound := 0;
  FSamples := nil;
  FP50 := 0;
  FP99 := 0;
  FLastMs := 0;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(FConns);
  FStatVal[4].Caption := Format('0 / %d', [FCycles]);
  Log(Format('start: %d connections x %d rounds, hold %d s, port %d, server is sink only',
    [FConns, FCycles, FHold, FPort]));

  Dial_Again;
end;

procedure TFormRebuild.Stop_Run;
begin
  if FPhase = rpIdle then
    Exit;
  FPhase := rpIdle;
  if FClient <> nil then
    begin
      FClient.Stop;
      FreeAndNil(FClient);
    end;
  if FServer <> nil then
    begin
      FServer.Stop;
      FreeAndNil(FServer);
    end;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, nil, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormRebuild.Add_Sample(AMs: Integer);
var
  n: Integer;
begin
  n := Length(FSamples);
  SetLength(FSamples, n + 1);
  FSamples[n] := AMs;
end;

procedure TFormRebuild.Recalc_Percentiles;
var
  L: TArray<Integer>;
  i, j, n, T: Integer;
begin
  n := Length(FSamples);
  if n = 0 then
    begin
      FP50 := 0;
      FP99 := 0;
      Exit;
    end;

  L := Copy(FSamples, 0, n);
  { A few dozen samples at most, insertion sort keeps the unit list short. }
  for i := 1 to n - 1 do
    begin
      T := L[i];
      j := i - 1;
      while (j >= 0) and (L[j] > T) do
        begin
          L[j + 1] := L[j];
          Dec(j);
        end;
      L[j + 1] := T;
    end;

  FP50 := L[(n - 1) * 50 div 100];
  FP99 := L[Min(n - 1, Max(0, Ceil(n * 0.99) - 1))];
end;

procedure TFormRebuild.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormRebuild.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormRebuild.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormRebuild.Push_Stats;
begin
  if FClient <> nil then
    FStatVal[0].Caption := FormatFloat('#,##0', FClient.Alive)
  else
    FStatVal[0].Caption := '0';
  FStatVal[1].Caption := FormatFloat('#,##0', FLastMs);
  FStatVal[2].Caption := FormatFloat('#,##0', FP50);
  FStatVal[3].Caption := FormatFloat('#,##0', FP99);
  FStatVal[4].Caption := Format('%d / %d', [FRound, FCycles]);
  FStatVal[5].Caption := FormatFloat('#,##0', Handles_Now);
end;

procedure TFormRebuild.tmrRefreshTimer(Sender: TObject);
var
  LAlive: Integer;
begin
  if FClosing then
    Exit;

  if FClient <> nil then
    LAlive := Integer(FClient.Alive)
  else
    LAlive := 0;

  if FPhase in [rpDial, rpHold] then
    begin
      if FClient <> nil then
        FClient.Tick;

      FSeries.Push(LAlive);
      pbChart.Invalidate;

      if FPhase = rpDial then
        begin
          if (FClient <> nil) and (LAlive >= FConns) then
            begin
              FBuild.Stop;
              FLastMs := Integer(FBuild.ElapsedMilliseconds);
              Add_Sample(FLastMs);
              Recalc_Percentiles;
              Inc(FRound);
              Log(Format('round %d: %d links up in %d ms (P50 %d / P99 %d, handles %d)',
                [FRound, FConns, FLastMs, FP50, FP99, Handles_Now]));

              if FRound >= FCycles then
                begin
                  FPhase := rpDone;
                  btnStart.Enabled := True;
                  btnStop.Enabled := False;
                  Bench_State(lblState, nil, 'Done', $0060B000);
                  if FClient <> nil then
                    begin
                      FClient.Stop;
                      FreeAndNil(FClient);
                    end;
                  if FServer <> nil then
                    begin
                      FServer.Stop;
                      FreeAndNil(FServer);
                    end;
                  FSeries.Push(0);
                  pbChart.Invalidate;
                  Log(Format('done: %d rounds, P50 %d ms, P99 %d ms, handles %d',
                    [FRound, FP50, FP99, Handles_Now]));
                  if FP99 <= (FP50 * 3) then
                    Log('verdict: rebuild cost is steady - P99 stays within three times the median')
                  else
                    Log('verdict: rebuild cost is bursty - a few rounds spike far above the median');
                end
              else
                begin
                  FPhase := rpHold;
                  FHoldUntil := IncSecond(Now, FHold);
                  Bench_State(lblState, nil, Format('Round %d: holding', [FRound]), $00C06000);
                end;
            end
          else if FBuild.ElapsedMilliseconds > 60000 then
            begin
              Log(Format('round %d: only %d of %d links within 60 s, giving up',
                [FRound + 1, LAlive, FConns]));
              Stop_Run;
            end;
        end
      else
        begin
          { The whole batch has been alive long enough: throw it away and start
            the clock for the next round immediately. }
          if Now >= FHoldUntil then
            Dial_Again;
        end;

      Push_Stats;
    end;

  { After the last round the verdict stands; a heartbeat would only repeat a
    phase that no longer advances. }
  if (FPhase <> rpDone) and (MilliSecondsBetween(Now, FNextLog) >= 5000) then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: round %d / %d, phase %d, online %d, handles %d',
        [FRound, FCycles, Ord(FPhase), LAlive, Handles_Now]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormRebuild.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
