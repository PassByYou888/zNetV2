unit _1157_CrossSocketHandleLeakForm;

{ Demo 1157 - handle and memory regression: build up, drop, repeat, and check
  whether the handle curve returns to the same baseline every cycle
  (Lazarus / FPC port).

  The load benches answer "how much can it take"; this one answers "does it
  give everything back". Each cycle does:
    1) start server + client on port + (cycle - 1) and ramp to the target;
    2) hold for S seconds with normal traffic;
    3) CloseAll on the client, wait for the server side to reach zero, then
       wait 1.2 s for the OS to reclaim;
    4) record handles and working set, then start the next cycle.

  How to read it: the handle curve is a saw tooth. Every bottom should land on
  the same baseline. Bottoms creeping up cycle after cycle mean a leak.

  Click path
    1. Fill [Conns] [Cycles] [Hold sec] [Port] -> 2. press [Start regression]
    -> 3. watch the six numbers and the curve -> 4. one log line per cycle,
    the last lines state the conclusion (delta / leak or not).

  Files next to the .exe, named after it:
    _1157_CrossSocketHandleLeak_run.log
    _1157_CrossSocketHandleLeak_screen.png

  Command line: -conns:N -cycles:N -hold:N -port:N -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - GetProcessHandleCount and PsAPI both live in the Windows unit, which
      shadows TBitmap/Rect in a form unit. They now come from _CS_Kit as
      CS_Handles_Now / CS_Mem_MB, so this unit never sees that namespace.
    - StartsText -> CS_Starts, PaintTo/TPngImage -> CS_Save_Shot, six cells are
      alLeft panels because the LCL has no TGridPanel, and MinWidth is pinned
      to the design width so the fixed parameter row cannot fold up. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  _CS_Kit, _CS_EngineKit;

type
  TPhase = (phIdle, phRamp, phHold, phSettle, phDone);

  TFormHandleLeak = class(TForm)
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
    shpState: TShape;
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
    FHoldAt, FSettleAt: TDateTime;
    { True once the server engine of this cycle has been released; the sample
      that ends the cycle is taken a moment later, when the runtime and the
      kernel have handed the last handles back. }
    FFreed: Boolean;
    FBaseHandles, FPeakHandles, FLastHandles: Cardinal;
    FBaseMem, FPeakMem: Integer;
    FPeakAlive: Int64;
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
    procedure Refresh_Stats(Alive: Int64);
    procedure Dump_Files;
  public
  end;

var
  FormHandleLeak: TFormHandleLeak;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormHandleLeak.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($00C06000, 'handles');
  FSeries.Reset(0);

  FConns := 2000;
  FCycles := 6;
  FHold := 3;
  FPort := 9820;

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
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d connections x %d cycles, hold %d seconds, ports from %d',
    [FConns, FCycles, FHold, FPort]));
end;

procedure TFormHandleLeak.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormHandleLeak.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = phIdle) then
    Start_Run;
end;

procedure TFormHandleLeak.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the last cycle that finished. }
  Dump_Files;
end;

procedure TFormHandleLeak.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormHandleLeak.Layout_Stats;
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

procedure TFormHandleLeak.Build_Index;
begin
  lblCap1.Caption := 'Handles now';
  lblCap2.Caption := 'Baseline';
  lblCap3.Caption := 'Delta';
  lblCap4.Caption := 'Cycle';
  lblCap5.Caption := 'Peak alive';
  lblCap6.Caption := 'Working set MB';
end;

procedure TFormHandleLeak.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormHandleLeak.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormHandleLeak.Start_Run;
begin
  if FPhase <> phIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 2000);
  FCycles := StrToIntDef(Trim(edCycles.Text), 6);
  FHold := StrToIntDef(Trim(edHold.Text), 3);
  FPort := StrToIntDef(Trim(edPort.Text), 9820);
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
  FBaseMem := CS_Mem_MB;
  FPeakHandles := FBaseHandles;
  FPeakMem := FBaseMem;
  FPeakAlive := 0;
  FLastHandles := FBaseHandles;
  FCycle := 0;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(Integer(FBaseHandles));
  FStatVal[1].Caption := CS_Int(FBaseHandles);
  Log(Format('baseline: %d handles, %d MB', [FBaseHandles, FBaseMem]));
  Log(Format('regression start: %d connections x %d cycles, hold %d seconds',
    [FConns, FCycles, FHold]));

  Begin_Cycle;
end;

procedure TFormHandleLeak.Begin_Cycle;
var
  P: Integer;
begin
  Inc(FCycle);
  { One fresh port per cycle: TIME_WAIT sockets from the previous cycle cannot
    then be mistaken for a leak of the listening side. }
  P := FPort + FCycle - 1;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(P));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', Word(P), FConns, 1, Max(64, FConns div 2));

  FPhase := phRamp;
  FFreed := False;
  Bench_State(lblState, shpState, Format('Cycle %d ramp', [FCycle]), $00C06000);
  Log(Format('cycle %d start: port %d, target %d', [FCycle, P, FConns]));
end;

procedure TFormHandleLeak.End_Cycle;
var
  H: Cardinal;
  M: Integer;
  LDelta: Int64;
begin
  H := CS_Handles_Now;
  M := CS_Mem_MB;
  FLastHandles := H;
  if H > FPeakHandles then
    FPeakHandles := H;
  if M > FPeakMem then
    FPeakMem := M;

  if FCycle = 1 then
    begin
      { Cycle one is warm-up: the runtime allocates thread and GDI resources
        lazily, so its bottom is the only fair baseline. }
      FBaseHandles := H;
      FBaseMem := M;
      FStatVal[1].Caption := CS_Int(FBaseHandles);
      { The dotted line was drawn from the pre-warm-up baseline; move it with
        the cell, otherwise the chart says 213 while the cell says 251. The
        samples already drawn stay where they are. }
      FSeries.Retarget(Integer(FBaseHandles));
      Log(Format('cycle 1 is the warm-up: baseline reset to %d handles, %d MB', [H, M]));
    end;

  LDelta := Int64(H) - Int64(FBaseHandles);
  Log(Format('cycle %d done: %d handles (baseline %d, delta %s), %d MB (baseline %d)',
    [FCycle, H, FBaseHandles, Bench_Signed(LDelta), M, FBaseMem]));
  FStatVal[0].Caption := CS_Int(H);
  FStatVal[2].Caption := Bench_Signed(LDelta);
  FStatVal[3].Caption := Format('%d / %d', [FCycle, FCycles]);
  FStatVal[5].Caption := IntToStr(M);

  if FCycle >= FCycles then
    begin
      FPhase := phDone;
      Bench_State(lblState, shpState, 'Done', $0060B000);
      btnStart.Enabled := True;
      btnStop.Enabled := False;
      Log(Format('regression done: %d cycles, handles %d -> %d (net %s), peak %d; memory %d -> %d MB',
        [FCycles, FBaseHandles, FLastHandles, Bench_Signed(Int64(FLastHandles) - Int64(FBaseHandles)),
         FPeakHandles, FBaseMem, CS_Mem_MB]));
      if Int64(FLastHandles) - Int64(FBaseHandles) <= 16 then
        Log(Format('verdict: handles returned to baseline (net %s, process cache), no leak found',
          [Bench_Signed(Int64(FLastHandles) - Int64(FBaseHandles))]))
      else
        Log(Format('verdict: handles grew by %d, leak suspected - check whether the bottoms climb',
          [Int64(FLastHandles) - Int64(FBaseHandles)]));
    end
  else
    Begin_Cycle;
end;

procedure TFormHandleLeak.Stop_Run;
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
  Bench_State(lblState, shpState, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormHandleLeak.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormHandleLeak.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormHandleLeak.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormHandleLeak.Refresh_Stats(Alive: Int64);
var
  H: Cardinal;
begin
  H := CS_Handles_Now;
  if H > FPeakHandles then
    FPeakHandles := H;
  if Alive > FPeakAlive then
    FPeakAlive := Alive;
  FSeries.Push(Integer(H));
  pbChart.Invalidate;

  FStatVal[0].Caption := CS_Int(H);
  FStatVal[1].Caption := CS_Int(FBaseHandles);
  FStatVal[2].Caption := Bench_Signed(Int64(H) - Int64(FBaseHandles));
  FStatVal[3].Caption := Format('%d / %d', [FCycle, FCycles]);
  FStatVal[4].Caption := CS_Int(FPeakAlive);
  FStatVal[5].Caption := IntToStr(CS_Mem_MB);
end;

procedure TFormHandleLeak.tmrRefreshTimer(Sender: TObject);
var
  LAlive, LServerAlive: Int64;
  LMs: Integer;
begin
  if FClosing then
    Exit;

  if FPhase in [phRamp, phHold, phSettle] then
    begin
      LAlive := 0;
      LServerAlive := 0;
      if FClient <> nil then
        begin
          FClient.Tick;
          LAlive := FClient.Alive;
        end;
      if FServer <> nil then
        LServerAlive := FServer.Alive;

      Refresh_Stats(LAlive);

      case FPhase of
        phRamp:
          if LAlive >= (FConns * 98) div 100 then
            begin
              FPhase := phHold;
              FHoldAt := Now;
              Bench_State(lblState, shpState, Format('Cycle %d hold', [FCycle]), $00C06000);
              Log(Format('cycle %d ramp done: alive %d, holding %d seconds',
                [FCycle, LAlive, FHold]));
            end;
        phHold:
          if MilliSecondsBetween(Now, FHoldAt) >= FHold * 1000 then
            begin
              FPhase := phSettle;
              FSettleAt := Now;
              Bench_State(lblState, shpState, Format('Cycle %d drop', [FCycle]), $00C06000);
              if FClient <> nil then
                begin
                  FClient.Stop;
                  FreeAndNil(FClient);
                end;
              LAlive := 0;
              Log(Format('cycle %d drop: closed the batch, waiting for reclaim', [FCycle]));
            end;
        phSettle:
          begin
            LMs := MilliSecondsBetween(Now, FSettleAt);
            if not FFreed then
              begin
                if (LServerAlive = 0) and (LMs >= 1200) then
                  begin
                    if FServer <> nil then
                      begin
                        FServer.Stop;
                        FreeAndNil(FServer);
                      end;
                    { Restart the clock: the bottom is only honest once the
                      just released engine has actually given its handles back,
                      and that happens a few hundred ms after the free. }
                    FFreed := True;
                    FSettleAt := Now;
                  end
                else if LMs > 20000 then
                  begin
                    Log(Format('cycle %d reclaim timeout: %d links still alive, forcing the cycle',
                      [FCycle, LServerAlive]));
                    if FServer <> nil then
                      begin
                        FServer.Stop;
                        FreeAndNil(FServer);
                      end;
                    FFreed := True;
                    FSettleAt := Now;
                  end;
              end
            else if LMs >= 400 then
              End_Cycle;
          end;
      end;

      if MilliSecondsBetween(Now, FNextLog) >= 3000 then
        begin
          FNextLog := Now;
          Log(Format('heartbeat: cycle %d, client %d, server %d, handles %d, %d MB',
            [FCycle, LAlive, LServerAlive, CS_Handles_Now, CS_Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormHandleLeak.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
