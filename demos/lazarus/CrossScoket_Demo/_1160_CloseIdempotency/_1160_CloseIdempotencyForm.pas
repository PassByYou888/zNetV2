unit _1160_CloseIdempotencyForm;

{ Demo 1160 - close idempotency: the same idle batch closed twice.
  (Lazarus / FPC port)

  The kqueue backends once treated the return value of _SetConnectStatus as
  "was this the first close", so CloseAll silently became a no-op and Shutdown
  waited forever. This bench separates the two calls:

    first close  - CloseAll + Shutdown with every link idle and still online;
                   this is the call that has to be bounded (a few hundred ms).
    second close - the very same object stopped again; it must return at once,
                   must not raise, and must not touch the already dead engine.

  What the six cells mean
    Cycle              which round is running, out of how many
    Peak alive         highest client count reached in the run
    First close ms     time of the first Stop (runs on a worker, so a hang
                       shows up as a stuck line instead of a frozen window)
    Second close ms    time of the repeated Stop on the same object
    Live conn objects  Cross_Live_Connections seen by the engine itself
    Handle delta       handles now minus the handles taken before the run

  Click path
    1. Fill [Conns] [Cycles] [Hold sec] [Port] -> 2. press [Start]
    -> 3. read first and second close ms as they land
    -> 4. the verdict at the bottom names the failing path; [Stop] aborts.

  Files next to the .exe, named after it:
    _1160_CloseIdempotency_run.log
    _1160_CloseIdempotency_screen.png

  Command line: -conns:N -cycles:N -hold:N -port:N -auto -run:<seconds>

  What changed for FPC, and why
    - TStopwatch does not exist: CS_Tick_Us around the call, difference divided
      by 1000. The worker times itself, so the 50 ms UI tick cannot pollute the
      number (same reasoning as the Delphi original).
    - TInterlocked.Exchange / CompareExchange -> Atomic_Exchange / Atomic_Cas.
    - GetProcessHandleCount lives in the Windows unit (which would shadow
      TBitmap here) -> CS_Handles_Now.
    - TCompute.RunC takes a plain procedure type; FPC wants @Job_Close.
    - TGridPanel does not exist -> pnlStats + six alLeft panels, split in
      FormResize. MinWidth is pinned to the design width (1280). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  Z.FP.Net.CrossSocket.Base,
  _CS_Kit, _CS_EngineKit;

type
  TPhase = (phIdle, phRamp, phHold, phFirstClose, phSecondClose, phSettle, phDone);

  TFormCloseIdem = class(TForm)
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
    FPeak: Int64;
    FFirstMs, FSecondMs: Integer;
    FSumFirst, FMaxFirst, FMinFirst, FMaxSecond, FDone: Integer;
    FBlocked: Boolean;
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
    procedure Push_Stats;
    procedure Dump_Files;
  public
  end;

var
  FormCloseIdem: TFormCloseIdem;

implementation

{$R *.lfm}

const
  CStuck_Ms = 5000;

var
  { The first close runs off the UI thread; a blocked kqueue shutdown has to
    become a log line, not a frozen window. One close in flight at a time.
    The worker times itself, so the 50 ms UI tick does not pollute the number. }
  GCloseServer: TMiniServer = nil;
  GCloseDone: Integer = 0;
  GCloseMs: Int64 = 0;
  GCloseError: string = '';

procedure Job_Close(ThSender: TCompute);
var
  LT0: UInt64;
begin
  try
    if GCloseServer <> nil then
      begin
        LT0 := CS_Tick_Us;
        GCloseServer.Stop;
        GCloseMs := (CS_Tick_Us - LT0) div 1000;
      end;
    GCloseError := '';
  except
    on E: Exception do
      GCloseError := E.ClassName + ': ' + E.Message;
  end;
  Atomic_Exchange(GCloseDone, 1);
end;

{ ------------------------------------------------------------------ lifetime }

procedure TFormCloseIdem.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($003070D0, 'live connection objects');
  FSeries.Reset(0);

  FConns := 200;
  FCycles := 3;
  FHold := 2;
  FPort := 9960;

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
  Log(Format('ready: %d idle connections x %d cycles, hold %d seconds, port %d',
    [FConns, FCycles, FHold, FPort]));
end;

procedure TFormCloseIdem.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormCloseIdem.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = phIdle) then
    Start_Run;
end;

procedure TFormCloseIdem.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormCloseIdem.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormCloseIdem.Layout_Stats;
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

procedure TFormCloseIdem.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormCloseIdem.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormCloseIdem.Start_Run;
begin
  if FPhase <> phIdle then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 200);
  FCycles := StrToIntDef(Trim(edCycles.Text), 3);
  FHold := StrToIntDef(Trim(edHold.Text), 2);
  FPort := StrToIntDef(Trim(edPort.Text), 9960);
  if FConns < 1 then
    FConns := 1;
  if FConns > 5000 then
    FConns := 5000;
  if FCycles < 1 then
    FCycles := 1;
  if FCycles > 20 then
    FCycles := 20;
  if FHold < 1 then
    FHold := 1;

  FBaseHandles := CS_Handles_Now;
  FCycle := 0;
  FPeak := 0;
  FDone := 0;
  FSumFirst := 0;
  FMinFirst := MaxInt;
  FMaxFirst := 0;
  FMaxSecond := 0;
  FFirstMs := 0;
  FSecondMs := 0;
  FBlocked := False;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  { Client and server live in the same process, so the engine counts both
    sides: 2 x connections is the ceiling for a full round. }
  FSeries.Reset(FConns * 2);
  FStatVal[2].Caption := '-';
  FStatVal[3].Caption := '-';
  Log(Format('baseline: %d handles, %d live connection objects',
    [FBaseHandles, Cross_Live_Connections]));
  Log(Format('start: %d idle connections x %d cycles, hold %d seconds, two closes each round',
    [FConns, FCycles, FHold]));

  Begin_Cycle;
end;

procedure TFormCloseIdem.Stop_Run;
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
      GCloseServer := nil;
      FServer.Stop;
      FreeAndNil(FServer);
    end;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, nil, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormCloseIdem.Begin_Cycle;
var
  P: Integer;
begin
  Inc(FCycle);
  P := FPort + FCycle - 1;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(P));
  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', Word(P), FConns, 1, Max(64, FConns));

  FPhase := phRamp;
  FPhaseAt := Now;
  Bench_State(lblState, nil, Format('Cycle %d: ramping', [FCycle]), $00C06000);
  FStatVal[0].Caption := Format('%d / %d', [FCycle, FCycles]);
  Log(Format('cycle %d: port %d, target %d', [FCycle, P, FConns]));
end;

procedure TFormCloseIdem.End_Cycle;
var
  H: Cardinal;
  L: Integer;
begin
  H := CS_Handles_Now;
  L := Cross_Live_Connections;

  if not FBlocked then
    begin
      Inc(FSumFirst, FFirstMs);
      Inc(FDone);
      if FFirstMs < FMinFirst then
        FMinFirst := FFirstMs;
      if FFirstMs > FMaxFirst then
        FMaxFirst := FFirstMs;
      if FSecondMs > FMaxSecond then
        FMaxSecond := FSecondMs;
    end;

  { The handle number is against the count taken before the first socket
    existed, so name the reference: the first round takes the process socket and
    font handles once and keeps them. }
  Log(Format('cycle %d: first %d ms, second %d ms, live objects %d, handles %d (%s vs start)',
    [FCycle, FFirstMs, FSecondMs, L, H, Bench_Signed(Int64(H) - Int64(FBaseHandles))]));
  Push_Stats;

  if FCycle >= FCycles then
    begin
      FPhase := phDone;
      btnStart.Enabled := True;
      btnStop.Enabled := False;
      Bench_State(lblState, nil, 'Done', $0060B000);
      if FBlocked then
        Log('verdict: the first close never returned - idle CloseAll is not bounded on this platform')
      else
        begin
          Log(Format('verdict: %d rounds, first close average %d ms (min %d / max %d), second close at most %d ms, live objects %d',
            [FDone, FSumFirst div Max(1, FDone), FMinFirst, FMaxFirst, FMaxSecond, L]));
          if L = 0 then
            Log('verdict: closing twice is safe here - the batch goes to zero and the repeat call returns at once')
          else
            Log(Format('warn: %d connection objects still alive after the repeat close, the reclaim path leaks',
              [L]));
        end;
      Exit;
    end;

  Begin_Cycle;
end;

procedure TFormCloseIdem.Push_Stats;
begin
  FStatVal[1].Caption := CS_Int(FPeak);
  FStatVal[4].Caption := CS_Int(Cross_Live_Connections);
  FStatVal[5].Caption := Bench_Signed(Int64(CS_Handles_Now) - Int64(FBaseHandles));
end;

procedure TFormCloseIdem.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormCloseIdem.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormCloseIdem.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormCloseIdem.tmrRefreshTimer(Sender: TObject);
var
  LAlive: Int64;
  LElapsed: Integer;
  LDone: Boolean;
  LT0: UInt64;
begin
  if FClosing then
    Exit;

  { One chart sample per tick while a round is live: the engine's own view of
    how many connection objects exist right now. }
  if FPhase in [phRamp, phHold, phFirstClose, phSecondClose] then
    begin
      FSeries.Push(Cross_Live_Connections);
      pbChart.Invalidate;
    end;

  case FPhase of
    phRamp:
      begin
        if FClient <> nil then
          begin
            FClient.Tick;
            LAlive := FClient.Alive;
            if LAlive > FPeak then
              FPeak := LAlive;
            if LAlive >= (FConns * 98) div 100 then
              begin
                FPhase := phHold;
                FPhaseAt := IncSecond(Now, FHold);
                Bench_State(lblState, nil, Format('Cycle %d: idle hold', [FCycle]), $00C06000);
                Log(Format('cycle %d: %d links up, holding %d seconds with no traffic',
                  [FCycle, LAlive, FHold]));
              end
            else if MilliSecondsBetween(Now, FPhaseAt) > 20000 then
              begin
                FPhase := phHold;
                FPhaseAt := IncSecond(Now, FHold);
                Log(Format('cycle %d: only %d of %d links came up in 20 s, continuing with that',
                  [FCycle, LAlive, FConns]));
              end;
          end;
        Push_Stats;
      end;

    phHold:
      begin
        Push_Stats;
        if Now >= FPhaseAt then
          begin
            FPhase := phFirstClose;
            FCloseAt := Now;
            Atomic_Exchange(GCloseDone, 0);
            GCloseServer := FServer;
            GCloseError := '';
            { First close: worker thread, because this is exactly the call that
              used to block forever. }
            TCompute.RunC(nil, nil, @Job_Close);
            Bench_State(lblState, nil, Format('Cycle %d: first close', [FCycle]), $000080C0);
            Log(Format('cycle %d: client %d online, first CloseAll + Shutdown started',
              [FCycle, FClient.Alive]));
          end;
      end;

    phFirstClose:
      begin
        LElapsed := MilliSecondsBetween(Now, FCloseAt);
        LDone := Atomic_Cas(GCloseDone, 0, 0) <> 0;
        if LDone then
          begin
            FFirstMs := Integer(GCloseMs);
            if GCloseError <> '' then
              Log('first close raised: ' + GCloseError);
            GCloseServer := nil;
            FStatVal[2].Caption := IntToStr(FFirstMs);
            if FFirstMs > CStuck_Ms then
              begin
                FBlocked := True;
                Log(Format('warn: first close took %d ms, over the %d ms limit',
                  [FFirstMs, CStuck_Ms]));
              end;
            FPhase := phSecondClose;
            FCloseAt := Now;
            Bench_State(lblState, nil, Format('Cycle %d: second close', [FCycle]), $000080C0);
          end
        else if LElapsed > CStuck_Ms then
          begin
            { The worker is still inside Stop; the server object cannot be freed
              under it, so it is dropped here on purpose and the UI gives up. }
            FBlocked := True;
            FFirstMs := LElapsed;
            GCloseServer := nil;
            FServer := nil;
            FStatVal[2].Caption := Format('>%d', [CStuck_Ms]);
            Log(Format('warn: first close still blocked after %d ms, live objects %d (kqueue symptom)',
              [CStuck_Ms, Cross_Live_Connections]));
            if FClient <> nil then
              begin
                FClient.Stop;
                FreeAndNil(FClient);
              end;
            FPhase := phDone;
            btnStart.Enabled := True;
            btnStop.Enabled := False;
            Bench_State(lblState, nil, 'Stuck', $000000C0);
            Log('verdict: idle CloseAll is not bounded on this platform, no graceful shutdown');
            Push_Stats;
          end;
      end;

    phSecondClose:
      begin
        { Same object, second Stop. The wrapper already dropped its engine
          reference, so this has to cost nothing. }
        LT0 := CS_Tick_Us;
        if FServer <> nil then
          FServer.Stop;
        FSecondMs := (CS_Tick_Us - LT0) div 1000;
        FStatVal[3].Caption := IntToStr(FSecondMs);
        Log(Format('cycle %d: second Stop on the same object returned in %d ms, live objects %d',
          [FCycle, FSecondMs, Cross_Live_Connections]));
        if FClient <> nil then
          begin
            FClient.Stop;
            FreeAndNil(FClient);
          end;
        FreeAndNil(FServer);
        FPhase := phSettle;
        FPhaseAt := IncMilliSecond(Now, 600);
      end;

    phSettle:
      begin
        if Now >= FPhaseAt then
          End_Cycle;
      end;
  end;

  { Once the verdict is out the run is over: a heartbeat after it only makes the
    log harder to read. }
  if (FPhase <> phDone) and (MilliSecondsBetween(Now, FNextLog) >= 3000) then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: phase %d, cycle %d/%d, live objects %d, handles %d',
        [Ord(FPhase), FCycle, FCycles, Cross_Live_Connections, CS_Handles_Now]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormCloseIdem.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
