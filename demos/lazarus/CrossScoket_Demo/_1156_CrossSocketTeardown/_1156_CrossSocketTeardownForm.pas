unit _1156_CrossSocketTeardownForm;

{ Demo 1156 - teardown speed bench: ramp up, hold, one CloseAll, measure the
  drain (Lazarus / FPC port).

  The first benches answer "how many, how fast, can it come back"; this one
  answers "how does it end". With the load up, one CloseAll is issued and we
  watch how long the server needs to reach zero alive links. That number is
  what a rolling restart or a release switch actually waits for.

  Three phases run automatically:
    1) ramp   - connect up to the target (rate = target / 2 per second) until
                alive reaches 98% of it;
    2) hold   - keep the level for N seconds (default 6), heartbeats only;
    3) drop   - client closes everything at once, the clock starts, and every
                250 ms we sample the server side; zero alive stops the clock in
                milliseconds, still non-zero after 15 s counts as residue.

  Click path
    1. Fill [Conns] [Hold sec] [Port] -> 2. press [Start]
    -> 3. watch the ramp, the plateau and the vertical drop
    -> 4. [Teardown ms] appearing means the round finished; press [Start] again
    for another round.

  Files next to the .exe, named after it:
    _1156_CrossSocketTeardown_run.log
    _1156_CrossSocketTeardown_screen.png

  Command line: -conns:N -hold:N -port:N -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - Mem_MB comes from _CS_Kit.CS_Mem_MB so PsAPI stays out of the form unit.
    - StartsText -> CS_Starts, PaintTo/TPngImage -> CS_Save_Shot, and the six
      cells are alLeft panels because the LCL has no TGridPanel.
    - MinWidth is pinned to the design width so the fixed parameter row can
      never fold onto itself. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  _CS_Kit, _CS_EngineKit;

type
  TPhase = (phIdle, phRamp, phHold, phTeardown, phDone);

  TFormTeardown = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblConns: TLabel;
    lblHold: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edConns: TEdit;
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
    FConns, FHold, FPort: Integer;
    FHoldAt, FCloseAt: TDateTime;
    FPeak: Int64;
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
    procedure Dump_Files;
  public
  end;

var
  FormTeardown: TFormTeardown;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormTeardown.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($00C06000, 'alive');
  FSeries.Reset(0);

  FConns := 5000;
  FHold := 6;
  FPort := 9800;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if CS_Starts('-hold:', P) then
        FHold := StrToIntDef(Copy(P, 7, MaxInt), FHold)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edHold.Text := IntToStr(FHold);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d connections, hold %d seconds, port %d', [FConns, FHold, FPort]));
end;

procedure TFormTeardown.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormTeardown.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = phIdle) then
    Start_Run;
end;

procedure TFormTeardown.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the round that just ended. }
  Dump_Files;
end;

procedure TFormTeardown.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormTeardown.Layout_Stats;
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

procedure TFormTeardown.Build_Index;
begin
  lblCap1.Caption := 'Client alive';
  lblCap2.Caption := 'Peak';
  lblCap3.Caption := 'Teardown ms';
  lblCap4.Caption := 'Server alive';
  lblCap5.Caption := 'Residue';
  lblCap6.Caption := 'Working set MB';
end;

procedure TFormTeardown.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormTeardown.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormTeardown.Start_Run;
begin
  if FPhase <> phIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 5000);
  FHold := StrToIntDef(Trim(edHold.Text), 6);
  FPort := StrToIntDef(Trim(edPort.Text), 9800);
  if FConns < 1 then
    FConns := 1;
  if FConns > 20000 then
    FConns := 20000;
  if FHold < 1 then
    FHold := 1;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(FPort));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  { Half the target per second, so a 5000 link ramp takes about two seconds. }
  FClient.Start('127.0.0.1', Word(FPort), FConns, 1, Max(64, FConns div 2));

  FPhase := phRamp;
  FPeak := 0;
  FNextLog := Now;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Bench_State(lblState, shpState, 'Ramp', $00C06000);
  FStatVal[2].Caption := '-';
  FStatVal[4].Caption := '-';
  Log(Format('start: target %d connections, hold %d seconds, port %d',
    [FConns, FHold, FPort]));
end;

procedure TFormTeardown.Stop_Run;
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

procedure TFormTeardown.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormTeardown.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormTeardown.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormTeardown.tmrRefreshTimer(Sender: TObject);
var
  LAlive, LServerAlive: Int64;
  LFailed: Integer;
  LMs: Integer;
begin
  if FClosing then
    Exit;

  if FPhase in [phRamp, phHold, phTeardown] then
    begin
      LAlive := 0;
      LServerAlive := 0;
      LFailed := 0;
      if FClient <> nil then
        begin
          FClient.Tick;
          LAlive := FClient.Alive;
          LFailed := FClient.Failed;
        end;
      if FServer <> nil then
        LServerAlive := FServer.Alive;

      if LAlive > FPeak then
        FPeak := LAlive;
      FSeries.Push(Integer(LAlive));
      pbChart.Invalidate;

      case FPhase of
        phRamp:
          if LAlive >= (FConns * 98) div 100 then
            begin
              FPhase := phHold;
              FHoldAt := Now;
              Bench_State(lblState, shpState, 'Hold', $00C06000);
              Log(Format('ramp done: alive %d, holding for %d seconds', [LAlive, FHold]));
            end;
        phHold:
          if MilliSecondsBetween(Now, FHoldAt) >= FHold * 1000 then
            begin
              { The client object is stopped here on purpose: Stop issues
                CloseAll, which is exactly the moment we want to time. }
              FPhase := phTeardown;
              FCloseAt := Now;
              Bench_State(lblState, shpState, 'Teardown', $00C06000);
              Log(Format('teardown started: CloseAll on %d links', [LAlive]));
              if FClient <> nil then
                begin
                  FClient.Stop;
                  FreeAndNil(FClient);
                end;
              { The client side is gone now; report it as zero from this tick on
                so the log never shows a stale client count after CloseAll. }
              LAlive := 0;
            end;
        phTeardown:
          begin
            LMs := MilliSecondsBetween(Now, FCloseAt);
            if LServerAlive = 0 then
              begin
                FPhase := phDone;
                { Close the curve on zero so the drop is visible. }
                FSeries.Push(0);
                pbChart.Invalidate;
                Bench_State(lblState, shpState, 'Done', $0060B000);
                FStatVal[2].Caption := CS_Int(LMs);
                FStatVal[4].Caption := '0 links';
                Log(Format('teardown done: server reached zero in %d ms', [LMs]));
                if FServer <> nil then
                  begin
                    FServer.Stop;
                    FreeAndNil(FServer);
                  end;
                btnStart.Enabled := True;
                btnStop.Enabled := False;
              end
            else if LMs > 15000 then
              begin
                FPhase := phDone;
                Bench_State(lblState, shpState, 'Residue', $000000C0);
                FStatVal[2].Caption := '>15000';
                FStatVal[4].Caption := Format('%d links', [LServerAlive]);
                Log(Format('teardown timeout: %d links still alive after 15 s',
                  [LServerAlive]));
                btnStart.Enabled := True;
                btnStop.Enabled := False;
              end;
          end;
      end;

      FStatVal[0].Caption := CS_Int(LAlive);
      FStatVal[1].Caption := CS_Int(FPeak);
      FStatVal[3].Caption := CS_Int(LServerAlive);
      FStatVal[5].Caption := IntToStr(CS_Mem_MB);

      if MilliSecondsBetween(Now, FNextLog) >= 1000 then
        begin
          FNextLog := Now;
          Log(Format('client alive %d, server alive %d, failed %d, %d MB',
            [LAlive, LServerAlive, LFailed, CS_Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormTeardown.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
