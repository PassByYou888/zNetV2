unit _1156_MobileProbeForm;

{ Demo 1156b - mobile target probe, windowed.

  What this answers
    Can the CrossSocket engine build and connect on the mobile targets? The
    Win64 build here is the gate we can run on this machine; the same unit set
    compiles for Android64 / iOS64 / macOS64.

  How it works
    One engine, one connect per try. Each try is issued immediately and given a
    wait window: a callback inside the window is a success with a measured
    round trip, no callback is a real answer too (nothing was listening, or the
    route never completed) and is counted as a failure.

  Six cells
    Last result      OK / no reply / -
    Attempts         tries issued in this run
    Succeeded        callbacks that arrived inside the window
    Failed           tries that never reported back
    Last ms          round trip of the last successful try
    Average ms       mean round trip over the successful tries

  Click path
    1. type [Host] [Port] [Wait ms] [Tries]
    -> 2. press [Probe] -> 3. watch the curve grow one dot per answered try
    -> 4. read the verdict line in the log.

  Files next to the .exe, named after it:
    _1156_MobileProbe_run.log
    _1156_MobileProbe_screen.png

  Command line: -host:H -port:N -wait:<ms> -tries:<n> -auto -run:<seconds>
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils, System.Math,
  System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _115x_BenchKit;

type
  TFormMobileProbe = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblHost: TLabel;
    lblPort: TLabel;
    lblWait: TLabel;
    lblTries: TLabel;
    lblState: TLabel;
    edHost: TEdit;
    edPort: TEdit;
    edWait: TEdit;
    edTries: TEdit;
    btnProbe: TButton;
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
    tmrProbe: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure btnProbeClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure tmrProbeTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
  private
    FStatVal: array [0 .. 5] of TLabel;
    FSeries: TBenchSeries;
    FLog: TBenchLog;

    FHost: string;
    FPort, FWait, FTries: Integer;

    FEngine: ICrossSocket;
    FRunning: Boolean;
    FTryNo: Integer;
    FSucceeded, FFailed: Integer;
    FFired: Boolean;
    FLastOK: Boolean;
    FWatch: TStopwatch;
    FLastUs: Int64;
    FTotalUs: Int64;
    FBetween: Boolean;
    FNextAt: TDateTime;

    FAuto: Boolean;
    FStopAt: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    procedure Log(const S: string);
    procedure Release_Engine;
    procedure Timer_Tick;
    procedure Start_Probe;
    procedure Next_Try;
    procedure Finish_Probe;
    procedure Update_Stats;
    procedure Dump_Files;
    procedure On_Conn(AConnection: ICrossConnection; ASuccess: Boolean);
  public
  end;

var
  FormMobileProbe: TFormMobileProbe;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

procedure TFormMobileProbe.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($00B06000, 'connect us');
  FSeries.Reset(0);

  FHost := '127.0.0.1';
  FPort := 9300;
  FWait := 300;
  FTries := 5;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if StartsText('-host:', P) then
        FHost := Copy(P, 7, MaxInt)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-wait:', P) then
        FWait := StrToIntDef(Copy(P, 7, MaxInt), FWait)
      else if StartsText('-tries:', P) then
        FTries := StrToIntDef(Copy(P, 8, MaxInt), FTries)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edHost.Text := FHost;
  edPort.Text := IntToStr(FPort);
  edWait.Text := IntToStr(FWait);
  edTries.Text := IntToStr(FTries);

  Bench_State(lblState, nil, 'Idle', $00606060);
  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log('ready: probe host, port and wait window, then press Probe');
end;

procedure TFormMobileProbe.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrProbe.Enabled := False;
  if FEngine <> nil then
    begin
      FEngine.CloseAll;
      FEngine.Shutdown;
      FEngine := nil;
    end;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormMobileProbe.FormShow(Sender: TObject);
begin
  ActiveControl := btnProbe;
  if FAuto and (not FRunning) then
    Start_Probe;
end;

procedure TFormMobileProbe.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormMobileProbe.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormMobileProbe.Dump_Files;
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

procedure TFormMobileProbe.Start_Probe;
begin
  if FRunning then
    Exit;

  FHost := Trim(edHost.Text);
  if FHost = '' then
    FHost := '127.0.0.1';
  FPort := StrToIntDef(Trim(edPort.Text), 9300);
  FWait := StrToIntDef(Trim(edWait.Text), 300);
  FTries := StrToIntDef(Trim(edTries.Text), 5);
  if FWait < 20 then
    FWait := 20;
  if FWait > 10000 then
    FWait := 10000;
  if FTries < 1 then
    FTries := 1;
  if FTries > 50 then
    FTries := 50;

  FSeries.Reset(0);
  FBetween := False;
  FTryNo := 0;
  FSucceeded := 0;
  FFailed := 0;
  FLastUs := 0;
  FTotalUs := 0;

  FStatVal[0].Caption := '-';
  FStatVal[1].Caption := '0';
  FStatVal[2].Caption := '0';
  FStatVal[3].Caption := '0';
  FStatVal[4].Caption := '0';
  FStatVal[5].Caption := '0';

  { A fresh engine per run: the probe is about reaching a target, not about
    keeping state, and a clean engine makes a failure unambiguous. }
  if FEngine = nil then
    begin
      FEngine := TCrossSocket.Create(2);
      Log('engine created with 2 io threads');
    end;

  FRunning := True;
  btnProbe.Enabled := False;
  Bench_State(lblState, nil, 'Probing', $00C06000);
  Log(Format('probe start: %s:%d, %d tries, %d ms wait window',
    [FHost, FPort, FTries, FWait]));
  Next_Try;
  tmrProbe.Enabled := True;
end;

procedure TFormMobileProbe.Next_Try;
begin
  if not FRunning then
    Exit;

  if FTryNo >= FTries then
    begin
      Finish_Probe;
      Exit;
    end;

  if FEngine = nil then
    begin
      FEngine := TCrossSocket.Create(2);
    end;

  Inc(FTryNo);
  FFired := False;
  FLastOK := False;
  FWatch := TStopwatch.StartNew;
  FEngine.Connect(FHost, FPort, On_Conn);
end;

{ Each try gets a clean engine. A connect that never answers stays pending
  inside the engine, and issuing the next one on top of it is what wedged the
  first build of this window, so the probe tears the engine down between tries
  instead of stacking attempts on one. }
procedure TFormMobileProbe.Release_Engine;
begin
  if FEngine = nil then
    Exit;
  FEngine.CloseAll;
  FEngine.Shutdown;
  FEngine := nil;
end;

procedure TFormMobileProbe.On_Conn(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  { The callback can land before the connect call returns, and it can also land
    while a try is being torn down; only the first report of a live try counts. }
  if FClosing or FFired then
    Exit;
  FFired := True;
  FLastOK := ASuccess;
  FLastUs := Round(FWatch.Elapsed.TotalMilliseconds * 1000);
end;

procedure TFormMobileProbe.tmrProbeTimer(Sender: TObject);
begin
  try
    Timer_Tick;
  except
    on E: Exception do
      begin
        FRunning := False;
        FBetween := False;
        tmrProbe.Enabled := False;
        btnProbe.Enabled := True;
        Bench_State(lblState, nil, 'Stopped on error', $00C00000);
        Log('error: ' + E.ClassName + ': ' + E.Message);
      end;
  end;
end;

procedure TFormMobileProbe.Timer_Tick;
var
  LWaitedMs: Int64;
begin
  if FClosing then
    Exit;

  if (FStopAt > 0) and (Now >= FStopAt) then
    begin
      if FRunning then
        Finish_Probe;
      Close;
      Exit;
    end;

  if not FRunning then
    Exit;

  { The gap between tries runs on the same timer: sleeping here would freeze
    the window and hide the counter from whoever is watching. }
  if FBetween then
    begin
      if Now >= FNextAt then
        begin
          FBetween := False;
          Next_Try;
        end;
      Exit;
    end;

  LWaitedMs := FWatch.ElapsedMilliseconds;
  if (not FFired) and (LWaitedMs < FWait) then
    Exit;

  if FFired and FLastOK then
    begin
      Inc(FSucceeded);
      Inc(FTotalUs, FLastUs);
      FSeries.Push(FLastUs);
      FStatVal[0].Caption := 'OK';
      Log(Format('try %d / %d: connected in %d us', [FTryNo, FTries, FLastUs]));
    end
  else
    begin
      Inc(FFailed);
      FStatVal[0].Caption := 'no reply';
      if FFired then
        Log(Format('try %d / %d: the engine reported a failed connect after %d ms',
          [FTryNo, FTries, LWaitedMs]))
      else
        Log(Format('try %d / %d: no callback within %d ms', [FTryNo, FTries, FWait]));
    end;

  Update_Stats;
  pbChart.Invalidate;

  { A pending connect is closed with its engine, never carried into the next
    try: that stack-up is what deadlocked the first version. }
  Release_Engine;

  if FTryNo >= FTries then
    Finish_Probe
  else
    begin
      FBetween := True;
      { IncMillisecond, not "x / SecsPerDay": that arithmetic yields seconds,
        and a 120 second gap swallows the whole run. }
      FNextAt := IncMillisecond(Now, 120);
    end;
end;

procedure TFormMobileProbe.Finish_Probe;
var
  LAvg: string;
begin
  FRunning := False;
  btnProbe.Enabled := True;
  Release_Engine;

  if FSucceeded > 0 then
    Bench_State(lblState, nil, Format('%d / %d answered', [FSucceeded, FTries]), $0040A040)
  else
    Bench_State(lblState, nil, 'Nothing answered', $00C08000);

  { IfThen evaluates both branches, so the division has to happen behind its
    own guard - it is the reason a zero-success run used to die here. }
  if FSucceeded > 0 then
    LAvg := Format('average %d us', [FTotalUs div FSucceeded])
  else
    LAvg := 'no round trip to report';

  Log(Format('done: %d tries, %d answered, %d silent, %s',
    [FTries, FSucceeded, FFailed, LAvg]));
  if FSucceeded > 0 then
    Log('verdict: the engine reached the target from this platform - connect and callback both work here')
  else
    Log('verdict: nothing answered inside the wait window - either nothing listened there or the route never completed');
  Update_Stats;
  pbChart.Invalidate;
end;

procedure TFormMobileProbe.Update_Stats;
begin
  FStatVal[1].Caption := IntToStr(FTryNo);
  FStatVal[2].Caption := IntToStr(FSucceeded);
  FStatVal[3].Caption := IntToStr(FFailed);
  FStatVal[4].Caption := IntToStr(FLastUs);
  if FSucceeded > 0 then
    FStatVal[5].Caption := IntToStr(FTotalUs div FSucceeded)
  else
    FStatVal[5].Caption := '0';
end;

procedure TFormMobileProbe.btnProbeClick(Sender: TObject);
begin
  Start_Probe;
end;

procedure TFormMobileProbe.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormMobileProbe.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
