unit _1156_MobileProbeForm;

{ Demo 1156b - mobile target probe, windowed (Lazarus / FPC port).

  What this answers
    Can the CrossSocket engine build and connect on the mobile targets? The
    FPC build here is the gate we can run on this machine; the same unit set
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
    Last us          round trip of the last try
    Average us       mean round trip over the successful tries

  Click path
    1. type [Host] [Port] [Wait ms] [Tries]
    -> 2. press [Probe] -> 3. watch the curve grow one dot per answered try
    -> 4. read the verdict line in the log.

  Files next to the .exe, named after it:
    _1156_MobileProbe_run.log
    _1156_MobileProbe_screen.png

  Command line: -host:H -port:N -wait:<ms> -tries:<n> -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - Delphi's System.Diagnostics.TStopwatch has no FPC twin, so the clock is
      _CS_Kit.CS_Tick_Us (QueryPerformanceCounter behind it).
    - The connect callback is a method passed with @, which FPC requires.
    - PaintTo/TPngImage -> CS_Save_Shot, six cells are alLeft panels because
      the LCL has no TGridPanel, and MinWidth is pinned to the design width so
      the fixed parameter row stays readable. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core, Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _CS_Kit;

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
    tmrProbe: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormResize(Sender: TObject);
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
    FTryStart: Int64;
    FLastUs: Int64;
    FTotalUs: Int64;
    FBetween: Boolean;
    FNextAt: TDateTime;

    FAuto: Boolean;
    FStopAt: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    procedure Build_Index;
    procedure Layout_Stats;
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

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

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
      else if CS_Starts('-host:', P) then
        FHost := Copy(P, 7, MaxInt)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-wait:', P) then
        FWait := StrToIntDef(Copy(P, 7, MaxInt), FWait)
      else if CS_Starts('-tries:', P) then
        FTries := StrToIntDef(Copy(P, 8, MaxInt), FTries)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edHost.Text := FHost;
  edPort.Text := IntToStr(FPort);
  edWait.Text := IntToStr(FWait);
  edTries.Text := IntToStr(FTries);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, nil, 'Idle', $00606060);
  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log('ready: probe host, port and wait window, then press Probe');
end;

procedure TFormMobileProbe.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrProbe.Enabled := False;
  Release_Engine;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormMobileProbe.FormShow(Sender: TObject);
begin
  ActiveControl := btnProbe;
  if FAuto and (not FRunning) then
    Start_Probe;
end;

procedure TFormMobileProbe.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the verdict of the last run. }
  Dump_Files;
end;

procedure TFormMobileProbe.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormMobileProbe.Layout_Stats;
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

procedure TFormMobileProbe.Build_Index;
begin
  lblCap1.Caption := 'Last result';
  lblCap2.Caption := 'Attempts';
  lblCap3.Caption := 'Succeeded';
  lblCap4.Caption := 'Failed';
  lblCap5.Caption := 'Last us';
  lblCap6.Caption := 'Average us';
end;

procedure TFormMobileProbe.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormMobileProbe.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ probe }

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
    FEngine := TCrossSocket.Create(2);

  Inc(FTryNo);
  FFired := False;
  FLastOK := False;
  FLastUs := 0;
  FTryStart := CS_Tick_Us;
  FEngine.Connect(FHost, Word(FPort), @On_Conn);
end;

{ Each try gets a clean engine. A connect that never answers stays pending
  inside the engine, and issuing the next one on top of it is what wedged the
  first build of this window, so the probe tears the engine down between tries
  instead of stacking attempts on one. }
procedure TFormMobileProbe.Release_Engine;
var
  L: ICrossSocket;
begin
  if FEngine = nil then
    Exit;
  L := FEngine;
  FEngine := nil;
  L.CloseAll;
  L.Shutdown;
end;

procedure TFormMobileProbe.On_Conn(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  { The callback can land before the connect call returns, and it can also land
    while a try is being torn down; only the first report of a live try counts. }
  if FClosing then
    Exit;
  if FFired then
    Exit;
  FFired := True;
  FLastOK := ASuccess;
  FLastUs := CS_Tick_Us - FTryStart;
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
  LWaitedUs: Int64;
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

  LWaitedUs := CS_Tick_Us - FTryStart;
  if (not FFired) and (LWaitedUs < Int64(FWait) * 1000) then
    Exit;

  if FFired and FLastOK then
    begin
      Inc(FSucceeded);
      Inc(FTotalUs, FLastUs);
      FSeries.Push(Integer(FLastUs));
      FStatVal[0].Caption := 'OK';
      Log(Format('try %d / %d: connected in %d us', [FTryNo, FTries, FLastUs]));
    end
  else
    begin
      Inc(FFailed);
      FStatVal[0].Caption := 'no reply';
      if FFired then
        Log(Format('try %d / %d: the engine reported a failed connect after %d ms',
          [FTryNo, FTries, LWaitedUs div 1000]))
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

  { The division has to happen behind its own guard - it is the reason a
    zero-success run used to die here. }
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

  { An unattended run has to end by itself: with -auto and no -run the window
    would stay open for ever and never write its screenshot. The short delay
    lets the chart repaint before the close path captures the window. }
  if FAuto and (FStopAt = 0) then
    FStopAt := Now + 1.2 / SecsPerDay;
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
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
