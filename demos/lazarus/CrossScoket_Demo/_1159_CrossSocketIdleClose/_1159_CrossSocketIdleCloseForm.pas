unit _1159_CrossSocketIdleCloseForm;

{ Demo 1159 - idle close bench: how long does CloseAll -> Shutdown take to
  reach zero when every connection is completely idle? (Lazarus / FPC port)

  Background: in the cross platform leak runs, the kqueue backends (FreeBSD and
  macOS) sometimes never dropped the alive count after CloseAll and Shutdown
  blocked forever, while IOCP and epoll came down in milliseconds. This demo
  turns that report into a clickable instrument: connect N links, keep them
  idle for S seconds, then start the clock around the close and watch the count.

  Each round
    1) ramp   - connect up to N links (no payload at all this time);
    2) hold   - sit still for S seconds with zero traffic;
    3) close  - the close runs on a worker thread (TCompute), the UI keeps
                sampling every 50 ms, so a hang cannot freeze the picture;
    4) settle - wait 600 ms for the OS to reclaim, then next round.

  Click path
    1. Fill [Conns] [Cycles] [Hold sec] [Port] -> 2. press [Start]
    -> 3. the curve must fall vertically to zero when a round closes
    -> 4. read [Close ms] and the verdict at the bottom; [Stop] aborts.

  Files next to the .exe, named after it:
    _1159_CrossSocketIdleClose_run.log
    _1159_CrossSocketIdleClose_screen.png

  Command line: -conns:N -cycles:N -hold:N -port:N -auto -run:<seconds>

  What changed for FPC, and why
    - TInterlocked.Exchange / CompareExchange do not exist: the two flat
      InterLocked* wrappers Atomic_Exchange / Atomic_Cas live in _CS_Kit.
    - GetProcessHandleCount and PsAPI are in the Windows unit, which shadows
      TBitmap in a form unit: handle count and *private bytes* come from
      CS_Handles_Now / CS_Private_MB. Private bytes is not the same number as
      the working set the other demos report, and this bench needs the commit.
    - TCompute.RunC takes a plain procedure type (TRun_Thread_C), and FPC wants
      the address explicitly: RunC(nil, nil, @Job_Close).
    - TGridPanel does not exist: pnlStats + six alLeft panels, split in
      FormResize. MinWidth is pinned to the design width (1280).
    - StartsText -> CS_Starts, PaintTo/TPngImage -> CS_Save_Shot. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  _CS_Kit, _CS_EngineKit;

type
  TPhase = (phIdle, phRamp, phHold, phClosing, phSettle, phDone);

  TFormIdleClose = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblConns: TLabel;
    lblCycles: TLabel;
    lblHold: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edConns: TEdit;
    edCycles: TEdit;
    edHold: TEdit;
    edPort: TEdit;
    btnStart: TButton;
    btnStop: TButton;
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
    tmrRefresh: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormResize(Sender: TObject);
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
    FPhase: TPhase;
    FConns, FCycles, FHold, FPort, FCycle: Integer;
    FPhaseAt, FCloseAt: TDateTime;
    FBaseHandles: Cardinal;
    FBasePrivate: Int64;
    FCloseMs: Integer;
    FMinMs, FMaxMs, FSumMs, FDone: Integer;
    FBlocked: Boolean;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Build_Index;
    procedure Layout_Stats;
    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Begin_Cycle;
    procedure End_Cycle;
    procedure Push_Stats;
    procedure Dump_Files;
  public
  end;

var
  FormIdleClose: TFormIdleClose;

implementation

{$R *.lfm}

const
  CStuck_Ms = 5000;

var
  { The close runs on a pool thread, so the client pointer and the "finished"
    flag have to be reachable from a plain procedure. Only one close is in
    flight at a time, guarded by the phase machine. }
  GCloseClient: TMiniClient = nil;
  GCloseDone: Integer = 0;
  GCloseError: string = '';

{ Runs on a TCompute worker: this is the call that used to hang forever on
  kqueue, and the reason the clock is outside it. }
procedure Job_Close(ThSender: TCompute);
begin
  try
    if GCloseClient <> nil then
      GCloseClient.Stop;
    GCloseError := '';
  except
    on E: Exception do
      { A failure inside the close path belongs in the log, not in a lost
        thread. Record it and still mark the job as finished. }
      GCloseError := E.ClassName + ': ' + E.Message;
  end;
  Atomic_Exchange(GCloseDone, 1);
end;

{ ------------------------------------------------------------------ lifetime }

procedure TFormIdleClose.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($003070D0, 'client alive');
  FSeries.Reset(0);

  FConns := 100;
  FCycles := 3;
  FHold := 2;
  FPort := 9840;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if CS_Starts('-cycles:', P) then
        FCycles := StrToIntDef(Copy(P, 9, MaxInt), FCycles)
      else if CS_Starts('-hold:', P) then
        FHold := StrToIntDef(Copy(P, 7, MaxInt), FHold)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edCycles.Text := IntToStr(FCycles);
  edHold.Text := IntToStr(FHold);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d idle connections x %d cycles, hold %d seconds, port %d',
    [FConns, FCycles, FHold, FPort]));
end;

procedure TFormIdleClose.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormIdleClose.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = phIdle) then
    Start_Run;
end;

procedure TFormIdleClose.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the last round that finished. }
  Dump_Files;
end;

procedure TFormIdleClose.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormIdleClose.Layout_Stats;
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

procedure TFormIdleClose.Build_Index;
begin
  lblCap1.Caption := 'Client alive';
  lblCap2.Caption := 'Server alive';
  lblCap3.Caption := 'Close ms';
  lblCap4.Caption := 'Cycle';
  lblCap5.Caption := 'Handle delta';
  lblCap6.Caption := 'Private bytes MB';
end;

procedure TFormIdleClose.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormIdleClose.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormIdleClose.Start_Run;
begin
  if FPhase <> phIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 100);
  FCycles := StrToIntDef(Trim(edCycles.Text), 3);
  FHold := StrToIntDef(Trim(edHold.Text), 2);
  FPort := StrToIntDef(Trim(edPort.Text), 9840);
  if FConns < 1 then
    FConns := 1;
  if FConns > 20000 then
    FConns := 20000;
  if FCycles < 1 then
    FCycles := 1;
  if FCycles > 50 then
    FCycles := 50;
  if FHold < 1 then
    FHold := 1;

  FBaseHandles := CS_Handles_Now;
  FBasePrivate := CS_Private_MB;
  FCycle := 0;
  FDone := 0;
  FSumMs := 0;
  FMinMs := MaxInt;
  FMaxMs := 0;
  FBlocked := False;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(FConns);
  FStatVal[2].Caption := '-';
  FStatVal[4].Caption := '0';
  FStatVal[5].Caption := Format('%d MB', [FBasePrivate]);
  Log(Format('baseline: %d handles, %d MB private', [FBaseHandles, FBasePrivate]));
  Log(Format('start: %d idle connections x %d cycles, hold %d seconds, no traffic',
    [FConns, FCycles, FHold]));

  Begin_Cycle;
end;

procedure TFormIdleClose.Begin_Cycle;
var
  P: Integer;
begin
  Inc(FCycle);
  { Fresh port per cycle so TIME_WAIT from the previous close cannot be blamed
    on the listening side. }
  P := FPort + FCycle - 1;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(P));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  { Ramp rate = target per tick: the links have to come up fast, the point of
    this bench is the close, not the dial speed. }
  FClient.Start('127.0.0.1', Word(P), FConns, 1, Max(64, FConns));

  FPhase := phRamp;
  FPhaseAt := Now;
  Bench_State(lblState, nil, Format('Cycle %d: ramping', [FCycle]), $00C06000);
  FStatVal[3].Caption := Format('%d / %d', [FCycle, FCycles]);
  Log(Format('cycle %d: port %d, target %d', [FCycle, P, FConns]));
end;

procedure TFormIdleClose.End_Cycle;
var
  H: Cardinal;
  PM: Int64;
begin
  H := CS_Handles_Now;
  PM := CS_Private_MB;

  if not FBlocked then
    begin
      Inc(FSumMs, FCloseMs);
      Inc(FDone);
      if FCloseMs < FMinMs then
        FMinMs := FCloseMs;
      if FCloseMs > FMaxMs then
        FMaxMs := FCloseMs;
    end;

  { Both numbers are against the count taken before the first socket existed,
    so say that: the first round picks up the process socket and font handles
    once, and a reader must not take that for a per round leak. }
  Log(Format('cycle %d: closed in %d ms, handles %d (%s vs start), private %d MB (%s MB vs start)',
    [FCycle, FCloseMs, H, Bench_Signed(Int64(H) - Int64(FBaseHandles)), PM,
     Bench_Signed(PM - FBasePrivate)]));

  if FCycle >= FCycles then
    begin
      FPhase := phDone;
      btnStart.Enabled := True;
      btnStop.Enabled := False;
      Bench_State(lblState, nil, 'Done', $0060B000);
      if FBlocked then
        Log('verdict: at least one round did not reach zero - this platform cannot shut down gracefully')
      else if FDone > 0 then
        Log(Format('verdict: %d rounds all reached zero, average %d ms (min %d / max %d), no stall in the close path',
          [FDone, FSumMs div Max(1, FDone), FMinMs, FMaxMs]));
      Exit;
    end;

  FPhase := phSettle;
  FPhaseAt := IncMilliSecond(Now, 600);
end;

procedure TFormIdleClose.Push_Stats;
var
  LH: Cardinal;
begin
  if FClient <> nil then
    FStatVal[0].Caption := CS_Int(FClient.Alive)
  else
    FStatVal[0].Caption := '0';
  if FServer <> nil then
    FStatVal[1].Caption := CS_Int(FServer.Alive)
  else
    FStatVal[1].Caption := '0';
  LH := CS_Handles_Now;
  FStatVal[4].Caption := Bench_Signed(Int64(LH) - Int64(FBaseHandles));
  FStatVal[5].Caption := Format('%d MB', [CS_Private_MB]);
end;

procedure TFormIdleClose.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormIdleClose.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormIdleClose.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormIdleClose.Stop_Run;
begin
  if FPhase = phIdle then
    Exit;
  FPhase := phIdle;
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

procedure TFormIdleClose.tmrRefreshTimer(Sender: TObject);
var
  LElapsed: Integer;
  LDone: Boolean;
begin
  if FClosing then
    Exit;

  case FPhase of
    phRamp:
      begin
        if FClient <> nil then
          begin
            FClient.Tick;
            FSeries.Push(Integer(FClient.Alive));
            pbChart.Invalidate;
            if FClient.Alive >= FConns then
              begin
                FPhase := phHold;
                FPhaseAt := IncSecond(Now, FHold);
                Bench_State(lblState, nil, Format('Cycle %d: idle hold', [FCycle]), $00C06000);
                Log(Format('cycle %d: %d links up, holding %d seconds without traffic',
                  [FCycle, FClient.Alive, FHold]));
              end
            else if MilliSecondsBetween(Now, FPhaseAt) > 20000 then
              begin
                { Do not hang the round forever on a slow dial; measure what we
                  have, and say so. }
                FPhase := phHold;
                FPhaseAt := IncSecond(Now, FHold);
                Log(Format('cycle %d: only %d of %d links came up in 20 s, continuing with that',
                  [FCycle, FClient.Alive, FConns]));
              end;
          end;
        Push_Stats;
      end;

    phHold:
      begin
        if FClient <> nil then
          begin
            FSeries.Push(Integer(FClient.Alive));
            pbChart.Invalidate;
          end;
        Push_Stats;
        if Now >= FPhaseAt then
          begin
            FPhase := phClosing;
            FCloseAt := Now;
            Atomic_Exchange(GCloseDone, 0);
            GCloseClient := FClient;
            GCloseError := '';
            { The close itself runs off the UI thread: on a kqueue backend it can
              block for good, and the window has to stay alive to show that. }
            TCompute.RunC(nil, nil, @Job_Close);
            Bench_State(lblState, nil, Format('Cycle %d: closing', [FCycle]), $00C06000);
            Log(Format('cycle %d: clock started, CloseAll + Shutdown on a worker', [FCycle]));
          end;
      end;

    phClosing:
      begin
        LElapsed := MilliSecondsBetween(Now, FCloseAt);
        LDone := Atomic_Cas(GCloseDone, 0, 0) <> 0;
        if LDone then
          begin
            FCloseMs := LElapsed;
            if GCloseError <> '' then
              Log('close raised: ' + GCloseError);
            if FClient <> nil then
              begin
                FreeAndNil(FClient);
                GCloseClient := nil;
              end;
            if FCloseMs > CStuck_Ms then
              begin
                FBlocked := True;
                Log(Format('warn: close took %d ms, over the %d ms limit', [FCloseMs, CStuck_Ms]));
              end;
            if FServer <> nil then
              begin
                FServer.Stop;
                FreeAndNil(FServer);
              end;
            FSeries.Push(0);
            pbChart.Invalidate;
            FStatVal[2].Caption := CS_Int(FCloseMs);
            Push_Stats;
            End_Cycle;
          end
        else if LElapsed > CStuck_Ms then
          begin
            { The worker is still inside Stop and cannot be reclaimed safely;
              stop waiting, free everything else and give the verdict. }
            FBlocked := True;
            FCloseMs := LElapsed;
            GCloseClient := nil;
            FClient := nil;
            FStatVal[2].Caption := Format('>%d', [CStuck_Ms]);
            Log(Format('warn: close still blocked after %d ms, alive count not dropping (kqueue symptom)',
              [CStuck_Ms]));
            if FServer <> nil then
              begin
                FServer.Stop;
                FreeAndNil(FServer);
              end;
            FPhase := phDone;
            btnStart.Enabled := True;
            btnStop.Enabled := False;
            Bench_State(lblState, nil, 'Stuck', $000000C0);
            Log('verdict: idle close is stuck on this platform, no graceful shutdown');
            Push_Stats;
          end;
      end;

    phSettle:
      if Now >= FPhaseAt then
        Begin_Cycle;
  end;

  { Once the verdict is out the run is over: a heartbeat after it only makes the
    log harder to read. }
  if (FPhase <> phDone) and (MilliSecondsBetween(Now, FNextLog) >= 3000) then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: phase %d, cycle %d/%d, handles %d, private %d MB',
        [Ord(FPhase), FCycle, FCycles, CS_Handles_Now, CS_Private_MB]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormIdleClose.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
