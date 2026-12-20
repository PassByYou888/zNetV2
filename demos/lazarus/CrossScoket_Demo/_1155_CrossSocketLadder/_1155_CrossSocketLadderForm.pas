unit _1155_CrossSocketLadderForm;

{ Demo 1155 - ladder bench: server + client in one process, target raised step
  by step (Lazarus / FPC port).

  1151/1152 jump straight to the ceiling; this one builds the load as stairs:
  hold a step for N seconds, then raise the target one more step up to the top.
  The curve turns into stairs, which shows how long alive needs to catch up
  after every raise, and how the working set grows with the step level.

  Parameters
    Max conns      top step of the ladder (default 8000)
    Steps          number of steps (default 5, first step is max / 2^(steps-1))
    Hold sec/step  how long each step is kept before the next raise (default 6)
    Port           listening port of the in-process server (default 9700)

  Click path
    1. Fill the four parameters -> 2. press [Start ladder]
    -> 3. watch the stairs and the six numbers climb -> 4. at the top it keeps
    running, press [Stop and close] to finish.

  Files next to the .exe, named after it:
    _1155_CrossSocketLadder_run.log
    _1155_CrossSocketLadder_screen.png

  Command line: -max:N -steps:K -hold:N -port:N -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - Mem_MB comes from _CS_Kit.CS_Mem_MB so PsAPI stays out of the form unit.
    - StartsText -> CS_Starts, PaintTo/TPngImage -> CS_Save_Shot, and the six
      cells are alLeft panels because the LCL has no TGridPanel.
    - MinWidth is pinned to the design width: the parameter row is a single
      fixed line of controls, and at 1100 the state label would sit on top of
      [Clear log]. Growing still reflows through the anchors. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  _CS_Kit, _CS_EngineKit;

type
  TFormLadder = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblMax: TLabel;
    lblSteps: TLabel;
    lblHold: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edMax: TEdit;
    edSteps: TEdit;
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
    FActive: Boolean;
    FMax, FSteps, FHold, FPort: Integer;
    FStepIndex: Integer;
    FStepAt: TDateTime;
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
    procedure Refresh_Stats;
    function Step_Target(AIndex: Integer): Integer;
    procedure Dump_Files;
  public
  end;

var
  FormLadder: TFormLadder;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormLadder.FormCreate(Sender: TObject);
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

  FMax := 8000;
  FSteps := 5;
  FHold := 6;
  FPort := 9700;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-max:', P) then
        FMax := StrToIntDef(Copy(P, 6, MaxInt), FMax)
      else if CS_Starts('-steps:', P) then
        FSteps := StrToIntDef(Copy(P, 8, MaxInt), FSteps)
      else if CS_Starts('-hold:', P) then
        FHold := StrToIntDef(Copy(P, 7, MaxInt), FHold)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edMax.Text := IntToStr(FMax);
  edSteps.Text := IntToStr(FSteps);
  edHold.Text := IntToStr(FHold);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: max %d connections, %d steps, %d seconds per step, port %d',
    [FMax, FSteps, FHold, FPort]));
end;

procedure TFormLadder.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormLadder.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Run;
end;

procedure TFormLadder.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the run that just ended. }
  Dump_Files;
end;

procedure TFormLadder.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormLadder.Layout_Stats;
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

procedure TFormLadder.Build_Index;
begin
  lblCap1.Caption := 'Target';
  lblCap2.Caption := 'Alive';
  lblCap3.Caption := 'Peak';
  lblCap4.Caption := 'Created';
  lblCap5.Caption := 'Failed';
  lblCap6.Caption := 'Working set MB';
end;

procedure TFormLadder.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

{ Step AIndex (0 based) targets max divided by 2^(steps-1-AIndex):
  8000 over 5 steps gives 500 1000 2000 4000 8000. }
function TFormLadder.Step_Target(AIndex: Integer): Integer;
var
  LDrop: Integer;
begin
  LDrop := FSteps - 1 - AIndex;
  if LDrop < 0 then
    LDrop := 0;
  Result := FMax shr LDrop;
  if Result < 1 then
    Result := 1;
end;

procedure TFormLadder.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormLadder.Start_Run;
var
  LFirst: Integer;
begin
  if FActive then
    Exit;

  FMax := StrToIntDef(Trim(edMax.Text), 8000);
  FSteps := StrToIntDef(Trim(edSteps.Text), 5);
  FHold := StrToIntDef(Trim(edHold.Text), 6);
  FPort := StrToIntDef(Trim(edPort.Text), 9700);
  if FMax < 1 then
    FMax := 1;
  if FMax > 20000 then
    FMax := 20000;
  if FSteps < 1 then
    FSteps := 1;
  if FSteps > 8 then
    FSteps := 8;
  if FHold < 1 then
    FHold := 1;

  LFirst := Step_Target(0);

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(FPort));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  { Ramp rate is derived from the top step so even the last step fills up
    inside its own hold window. }
  FClient.Start('127.0.0.1', Word(FPort), LFirst, 1, Max(64, FMax div Max(1, FHold)));

  FActive := True;
  FStepIndex := 0;
  FStepAt := Now;
  FNextLog := Now;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Bench_State(lblState, shpState, 'Step 1', $00C06000);
  Log(Format('start: step 1 target %d, %d steps up to %d, %d seconds each',
    [LFirst, FSteps, FMax, FHold]));
end;

procedure TFormLadder.Stop_Run;
begin
  if not FActive then
    Exit;
  FActive := False;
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

procedure TFormLadder.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormLadder.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormLadder.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormLadder.Refresh_Stats;
begin
  FStatVal[0].Caption := CS_Int(FClient.Target);
  FStatVal[1].Caption := CS_Int(FClient.Alive);
  FStatVal[2].Caption := CS_Int(FClient.Peak);
  FStatVal[3].Caption := CS_Int(FClient.Created);
  FStatVal[4].Caption := CS_Int(FClient.Failed);
  FStatVal[5].Caption := IntToStr(CS_Mem_MB);
end;

procedure TFormLadder.tmrRefreshTimer(Sender: TObject);
var
  LNext: Integer;
begin
  if FClosing then
    Exit;

  if FActive and (FClient <> nil) then
    begin
      { Time to raise the ladder one more step. }
      if (FStepIndex < FSteps - 1) and
         (MilliSecondsBetween(Now, FStepAt) >= FHold * 1000) then
        begin
          Inc(FStepIndex);
          LNext := Step_Target(FStepIndex);
          FClient.Aim(LNext);
          FStepAt := Now;
          Bench_State(lblState, shpState, Format('Step %d', [FStepIndex + 1]), $00C06000);
          Log(Format('step %d of %d, target %d', [FStepIndex + 1, FSteps, LNext]));
        end;

      FClient.Tick;
      FSeries.Push(Integer(FClient.Alive));
      pbChart.Invalidate;
      Refresh_Stats;

      if MilliSecondsBetween(Now, FNextLog) >= 1000 then
        begin
          FNextLog := Now;
          Log(Format('step %d/%d, target %d, alive %d, peak %d, failed %d, %d MB',
            [FStepIndex + 1, FSteps, FClient.Target, FClient.Alive, FClient.Peak,
             FClient.Failed, CS_Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormLadder.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
