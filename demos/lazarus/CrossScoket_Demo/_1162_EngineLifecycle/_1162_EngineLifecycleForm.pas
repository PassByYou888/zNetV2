unit _1162_EngineLifecycleForm;

{ Demo 1162 - engine lifecycle: does "Engine := nil" really destroy the engine?
  (Lazarus / FPC port)

  Before the fix TAbstractCrossSocket descended from TCore_InterfacedObject with
  _AddRef pinned to 1 and an empty _Release, so "Engine := nil" only dropped the
  reference: nothing was destroyed, and the connection dictionary leaked with it
  (about 50 KB per round at 1000 links). With TInterfacedObject the reference
  count works again, and this bench proves it by cycling three release styles:

    A  CloseAll + Shutdown + nil      the explicit path
    B  nil only                       relies on BeforeDestruction to shut down
    C  CloseAll twice, then nil       the idempotent path

  Six cells
    Cycle             round / total
    Release style     which of A / B / C this round uses
    Live after build  connection objects while the batch is up (about 2N)
    Live after free   the same number after release - must be 0
    Handle delta      handles now minus the handle count before the run
    Private bytes MB  private bytes of the process

  Click path
    1. Fill [Conns] [Cycles] [Hold sec] [Port] -> 2. press [Start]
    -> 3. check [Live after free] stays at 0 and the line returns to the floor
    -> 4. read the verdict in the log; [Stop] aborts.

  Files next to the .exe, named after it:
    _1162_EngineLifecycle_run.log
    _1162_EngineLifecycle_screen.png

  Command line: -conns:N -cycles:N -hold:N -port:N -auto -run:<seconds>

  What changed for FPC, and why
    - TInterlocked.Increment -> Atomic_Inc (System has no TInterlocked class).
    - GetProcessHandleCount is missing from the FPC Windows unit and pulls in a
      unit that would shadow TBitmap, so handles go through CS_Handles_Now and
      private bytes through CS_Private_MB.
    - An interface property cannot take a plain procedure: the two engine events
      are methods here and are assigned with @.
    - TGridPanel does not exist -> pnlStats + six alLeft panels split in
      FormResize, which is also what keeps the row usable when the window is
      resized. MinWidth is pinned to the design width (1280).
    - TBenchSeries, TBenchLog, CS_Save_Shot replace the Delphi-only helpers so
      the chart and the log behave the same way as in the older demos. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _CS_Kit, _CS_EngineKit;

type
  TLifePhase = (lpIdle, lpRamp, lpRelease, lpSettle, lpDone);

  TFormEngineLifecycle = class(TForm)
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

    FServer: ICrossSocket;
    FClient: TMiniClient;
    FPhase: TLifePhase;
    FConns, FCycles, FHold, FPort, FCycle, FStyle: Integer;
    FAccepted, FLiveAfterBuild, FLiveAfterFree, FLeakRounds: Integer;
    FBaseHandles, FPrevHandles, FLastHandles: Cardinal;
    { Largest per round move of the handle count, either direction. The total
      delta also contains whatever the process takes on its first socket use, so
      only this number says whether a round leaks. }
    FWorstDrift: Int64;
    { Same, but from round two on: this is the number that must be 0. }
    FWorstDriftAfter: Int64;
    FPhaseAt: TDateTime;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Layout_Stats;
    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Begin_Cycle;
    procedure End_Cycle;
    procedure Release_Server;
    procedure Push_Stats;
    function Style_Name: string;
    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure On_Srv_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure Dump_Files;
  public
  end;

var
  FormEngineLifecycle: TFormEngineLifecycle;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormEngineLifecycle.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($008040C0, 'live connection objects');
  FSeries.Reset(0);

  FConns := 200;
  FCycles := 6;
  FHold := 1;
  FPort := 9970;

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

  Layout_Stats;
  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log('ready: three release styles take turns, live objects must return to zero');
end;

procedure TFormEngineLifecycle.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormEngineLifecycle.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = lpIdle) then
    Start_Run;
end;

procedure TFormEngineLifecycle.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormEngineLifecycle.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormEngineLifecycle.Layout_Stats;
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

procedure TFormEngineLifecycle.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormEngineLifecycle.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

function TFormEngineLifecycle.Style_Name: string;
begin
  case FStyle of
    0: Result := 'A close + shutdown';
    1: Result := 'B nil only';
  else
    Result := 'C close twice';
  end;
end;

{ ------------------------------------------------------------------ run }

procedure TFormEngineLifecycle.Start_Run;
begin
  if FPhase <> lpIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 200);
  FCycles := StrToIntDef(Trim(edCycles.Text), 6);
  FHold := StrToIntDef(Trim(edHold.Text), 1);
  FPort := StrToIntDef(Trim(edPort.Text), 9970);
  if FConns < 1 then
    FConns := 1;
  if FConns > 5000 then
    FConns := 5000;
  if FCycles < 1 then
    FCycles := 1;
  if FCycles > 30 then
    FCycles := 30;
  if FHold < 0 then
    FHold := 0;

  FBaseHandles := CS_Handles_Now;
  FPrevHandles := FBaseHandles;
  FLastHandles := FBaseHandles;
  FWorstDrift := 0;
  FWorstDriftAfter := 0;
  FCycle := 0;
  FLeakRounds := 0;
  FLiveAfterBuild := 0;
  FLiveAfterFree := 0;
  FAccepted := 0;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  { Client and server live in the same process, so a full round holds about
    2 x connections connection objects. }
  FSeries.Reset(FConns * 2);
  FStatVal[3].Caption := '0';
  Log(Format('baseline: %d handles, %d MB private, %d live objects',
    [FBaseHandles, CS_Private_MB, Cross_Live_Connections]));
  Log(Format('start: %d connections x %d rounds, styles A / B / C rotate',
    [FConns, FCycles]));

  Begin_Cycle;
end;

procedure TFormEngineLifecycle.Stop_Run;
begin
  if FPhase = lpIdle then
    Exit;
  FPhase := lpIdle;
  if FClient <> nil then
    begin
      FClient.Stop;
      FreeAndNil(FClient);
    end;
  if FServer <> nil then
    begin
      FServer.CloseAll;
      FServer.Shutdown;
      FServer := nil;
    end;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, nil, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormEngineLifecycle.Begin_Cycle;
var
  P: Integer;
begin
  Inc(FCycle);
  FStyle := (FCycle - 1) mod 3;
  P := FPort + FCycle - 1;
  FAccepted := 0;

  FServer := TCrossSocket.Create(4);
  FServer.OnConnected := @On_Srv_Connected;
  FServer.Listen('0.0.0.0', Word(P), @On_Listened);

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', Word(P), FConns, 1, Max(64, FConns));

  FPhase := lpRamp;
  FPhaseAt := Now;
  Bench_State(lblState, nil, Format('Cycle %d: ramping (%s)', [FCycle, Style_Name]), $00C06000);
  FStatVal[0].Caption := Format('%d / %d', [FCycle, FCycles]);
  FStatVal[1].Caption := Style_Name;
  Log(Format('cycle %d: port %d, style %s', [FCycle, P, Style_Name]));
end;

procedure TFormEngineLifecycle.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  { Nothing to do here: the accept counter lives in On_Srv_Connected. }
end;

procedure TFormEngineLifecycle.On_Srv_Connected(Sender: TCore_Object;
  AConnection: ICrossConnection);
begin
  { Runs on an engine I/O thread, so the counter is bumped atomically and only
    read for the log - the phase machine stays on the UI thread. }
  Atomic_Inc(FAccepted);
end;

procedure TFormEngineLifecycle.Release_Server;
begin
  case FStyle of
    0:
      begin
        if FServer <> nil then
          begin
            FServer.CloseAll;
            FServer.Shutdown;
            FServer := nil;
          end;
      end;
    1:
      begin
        { Only drop the reference: BeforeDestruction has to shut down. }
        FServer := nil;
      end;
  else
    begin
      if FServer <> nil then
        begin
          FServer.CloseAll;
          FServer.CloseAll; { second call must be a no-op }
          FServer := nil;
        end;
    end;
  end;
end;

procedure TFormEngineLifecycle.End_Cycle;
var
  LDrift: Int64;
begin
  FPrevHandles := FLastHandles;
  FLastHandles := CS_Handles_Now;
  LDrift := Int64(FLastHandles) - Int64(FPrevHandles);
  if Abs(LDrift) > Abs(FWorstDrift) then
    FWorstDrift := LDrift;
  if (FCycle > 1) and (Abs(LDrift) > Abs(FWorstDriftAfter)) then
    FWorstDriftAfter := LDrift;

  Log(Format('cycle %d (%s): live after build %d, live after free %d, handles %d (drift %s), private %d MB',
    [FCycle, Style_Name, FLiveAfterBuild, FLiveAfterFree, FLastHandles,
     Bench_Signed(LDrift), CS_Private_MB]));

  if FLiveAfterFree <> 0 then
    begin
      Inc(FLeakRounds);
      Log(Format('warn: %d connection objects survived the release - the engine was not destroyed',
        [FLiveAfterFree]));
    end;

  { Same rule as 1157: the first round pays for the process socket and font
    handles once, so the baseline is taken after it and every later round is
    compared with a warm process. }
  if FCycle = 1 then
    begin
      FBaseHandles := FLastHandles;
      FWorstDrift := 0;
      Log(Format('cycle 1 is the warm-up: baseline reset to %d handles', [FBaseHandles]));
    end;

  if FCycle >= FCycles then
    begin
      FPhase := lpDone;
      btnStart.Enabled := True;
      btnStop.Enabled := False;
      Bench_State(lblState, nil, 'Done', $0060B000);
      Log(Format('done: %d rounds, handles %d -> %d (%s), private %d MB, live objects %d',
        [FCycles, FBaseHandles, FLastHandles,
         Bench_Signed(Int64(FLastHandles) - Int64(FBaseHandles)), CS_Private_MB,
         Cross_Live_Connections]));
      if (FLeakRounds = 0) and (Cross_Live_Connections = 0) then
        begin
          if FWorstDrift = 0 then
            Log('verdict: nil really destroys the engine - live objects hit zero in all three styles and no round moved the handle count')
          else if FWorstDriftAfter = 0 then
            { First round pays for the process socket and font handles once; if
              nothing moves after that, the release path is clean. }
            Log(Format('verdict: nil really destroys the engine - live objects hit zero in all three styles; ' +
              'the first round took %s handles for the process socket and font setup, and no round after it moved the count',
              [Bench_Signed(Int64(FLastHandles) - Int64(FBaseHandles))]))
          else
            Log(Format('verdict: live objects hit zero, but the handle count still moves %s per round after the first - ' +
              'something is not being released', [Bench_Signed(FWorstDriftAfter)]));
        end
      else
        Log('verdict: the release path still leaves objects behind - recheck _AddRef/_Release and CloseAll reclaim');
      Exit;
    end;

  Begin_Cycle;
end;

procedure TFormEngineLifecycle.Push_Stats;
begin
  FStatVal[2].Caption := CS_Int(FLiveAfterBuild);
  FStatVal[3].Caption := CS_Int(FLiveAfterFree);
  FStatVal[4].Caption := Bench_Signed(Int64(CS_Handles_Now) - Int64(FBaseHandles));
  FStatVal[5].Caption := Format('%d MB', [CS_Private_MB]);
end;

procedure TFormEngineLifecycle.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormEngineLifecycle.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormEngineLifecycle.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormEngineLifecycle.tmrRefreshTimer(Sender: TObject);
var
  LAlive: Int64;
begin
  if FClosing then
    Exit;

  if FPhase = lpIdle then
    Exit;

  if FClient <> nil then
    LAlive := FClient.Alive
  else
    LAlive := 0;

  if FPhase in [lpRamp, lpRelease, lpSettle] then
    begin
      FSeries.Push(Cross_Live_Connections);
      pbChart.Invalidate;
    end;

  case FPhase of
    lpRamp:
      begin
        if FClient <> nil then
          FClient.Tick;
        if (FClient <> nil) and (FClient.Alive >= (FConns * 98) div 100) then
          begin
            FLiveAfterBuild := Cross_Live_Connections;
            FPhase := lpRelease;
            FPhaseAt := Now;
            Bench_State(lblState, nil, Format('Cycle %d: hold then release', [FCycle]), $000080C0);
            Log(Format('cycle %d: %d links up, %d accepted, live objects %d',
              [FCycle, FClient.Alive, FAccepted, FLiveAfterBuild]));
          end
        else if MilliSecondsBetween(Now, FPhaseAt) > 30000 then
          begin
            FLiveAfterBuild := Cross_Live_Connections;
            FPhase := lpRelease;
            FPhaseAt := Now;
            Log(Format('cycle %d: only %d of %d links came up in 30 s, releasing anyway',
              [FCycle, LAlive, FConns]));
          end;
      end;

    lpRelease:
      begin
        if FClient <> nil then
          FClient.Tick;
        if MilliSecondsBetween(Now, FPhaseAt) >= FHold * 1000 then
          begin
            FLiveAfterBuild := Cross_Live_Connections;
            Release_Server;
            Log(Format('cycle %d: released the server engine with style %s, live objects %d',
              [FCycle, Style_Name, Cross_Live_Connections]));
            if FClient <> nil then
              begin
                FClient.Stop;
                FreeAndNil(FClient);
              end;
            FPhase := lpSettle;
            FPhaseAt := Now;
          end;
      end;

    lpSettle:
      begin
        if MilliSecondsBetween(Now, FPhaseAt) >= 700 then
          begin
            { Both numbers have to come from the same moment: the client wrapper
              is already gone here, so only the engine's own counter is left. }
            FLiveAfterFree := Cross_Live_Connections;
            FSeries.Push(FLiveAfterFree);
            pbChart.Invalidate;
            End_Cycle;
          end;
      end;
  end;

  Push_Stats;

  { Once the last round is in, the verdict is the last word: a heartbeat that
    keeps repeating the final cycle would contradict it. }
  if (FPhase <> lpDone) and (MilliSecondsBetween(Now, FNextLog) >= 4000) then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: cycle %d (%s), client %d, accepted %d, live objects %d, handles %d',
        [FCycle, Style_Name, LAlive, FAccepted, Cross_Live_Connections, CS_Handles_Now]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormEngineLifecycle.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
