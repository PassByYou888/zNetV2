unit _1153_CrossSocketPayloadForm;

{ Demo 1153 - payload throughput bench, self driven in one process
  (Lazarus / FPC port).

  A different observation axis than 1150: not "how many connections fit" but
  "how fast can one connection go". Default is 8 connections, 256 KB per
  payload, the in-process server answers every read as is, and the panel reports
  MB/s plus a running curve.

  Click path
    1. Fill [Conns] [Payload KB] [Port] -> 2. press [Start]
    -> 3. watch MB/s and the curve -> 4. press [Stop and close].

  Files next to the .exe, named after it:
    _1153_CrossSocketPayload_run.log
    _1153_CrossSocketPayload_screen.png

  Command line: -conns:N -kb:N -port:N -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - Mem_MB now comes from _CS_Kit.CS_Mem_MB, which keeps PsAPI out of the form
      unit (FPC ships it only as the JEDI unit jwapsapi).
    - StartsText -> CS_Starts, PaintTo/TPngImage -> CS_Save_Shot, and the six
      cells are alLeft panels because the LCL has no TGridPanel. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Z.Core,
  _CS_Kit, _CS_EngineKit;

type
  TFormPayload = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblConns: TLabel;
    lblKb: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edConns: TEdit;
    edKb: TEdit;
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
    FConns, FKb, FPort: Integer;
    FStartTick, FLastMark, FNextLog: TDateTime;
    FLastIn, FLastOut: Int64;
    FMbOut: Double;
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
    procedure Dump_Files;
  public
  end;

var
  FormPayload: TFormPayload;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormPayload.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($00C06000, 'MB/s');
  FSeries.Reset(0);

  FConns := 8;
  FKb := 256;
  FPort := 9500;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if CS_Starts('-kb:', P) then
        FKb := StrToIntDef(Copy(P, 5, MaxInt), FKb)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edKb.Text := IntToStr(FKb);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d connections, %d KB per payload, port %d', [FConns, FKb, FPort]));
end;

procedure TFormPayload.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormPayload.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Run;
end;

procedure TFormPayload.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the run that just ended. }
  Dump_Files;
end;

procedure TFormPayload.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormPayload.Layout_Stats;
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

procedure TFormPayload.Build_Index;
begin
  lblCap1.Caption := 'Alive';
  lblCap2.Caption := 'Throughput MB/s';
  lblCap3.Caption := 'Moved MB';
  lblCap4.Caption := 'Replies';
  lblCap5.Caption := 'Failed';
  lblCap6.Caption := 'Working set MB';
end;

procedure TFormPayload.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormPayload.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormPayload.Start_Run;
begin
  if FActive then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 8);
  FKb := StrToIntDef(Trim(edKb.Text), 256);
  FPort := StrToIntDef(Trim(edPort.Text), 9500);
  if FConns < 1 then
    FConns := 1;
  if FConns > 2000 then
    FConns := 2000;
  if FKb < 1 then
    FKb := 1;
  if FKb > 4096 then
    FKb := 4096;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Start('0.0.0.0', Word(FPort));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', Word(FPort), FConns, FKb * 1024, FConns);

  FActive := True;
  FStartTick := Now;
  FNextLog := Now;
  FLastMark := Now;
  FLastIn := 0;
  FLastOut := 0;
  FMbOut := 0;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Bench_State(lblState, shpState, 'Running', $00C06000);
  Log(Format('start: %d connections x %d KB, port %d', [FConns, FKb, FPort]));
end;

procedure TFormPayload.Stop_Run;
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

procedure TFormPayload.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormPayload.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormPayload.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormPayload.Refresh_Stats;
var
  LMS: Double;
  LNowIn, LNowOut, LDeltaIn, LDeltaOut: Int64;
begin
  FClient.Tick;

  LMS := MilliSecondsBetween(Now, FLastMark);
  if LMS < 50 then
    LMS := 50;

  { Throughput is a delta over the last window. Feeding the cumulative byte
    counters straight into the rate would climb forever instead of reporting
    what the link is doing now. }
  LNowIn := FClient.BytesIn;
  LNowOut := FClient.BytesOut;
  LDeltaIn := LNowIn - FLastIn;
  LDeltaOut := LNowOut - FLastOut;
  FLastIn := LNowIn;
  FLastOut := LNowOut;
  FLastMark := Now;

  FMbOut := ((LDeltaIn + LDeltaOut) / (1024 * 1024)) * (1000 / LMS);

  FStatVal[0].Caption := CS_Int(FClient.Alive);
  FStatVal[1].Caption := Format('%.1f', [FMbOut]);
  FStatVal[2].Caption := Format('%.0f', [(LNowIn + LNowOut) / (1024 * 1024)]);
  FStatVal[3].Caption := CS_Int(FClient.Replies);
  FStatVal[4].Caption := CS_Int(FClient.Failed);
  FStatVal[5].Caption := IntToStr(CS_Mem_MB);
  FSeries.Caption := Format('%.1f MB/s', [FMbOut]);
end;

procedure TFormPayload.tmrRefreshTimer(Sender: TObject);
begin
  if FClosing then
    Exit;

  if FActive and (FClient <> nil) then
    begin
      Refresh_Stats;
      FSeries.Push(Integer(Round(FMbOut)));
      pbChart.Invalidate;
      if MilliSecondsBetween(Now, FNextLog) >= 1000 then
        begin
          FNextLog := Now;
          Log(Format('alive %d, %.1f MB/s, replies %d, failed %d, rss %d MB',
            [FClient.Alive, FMbOut, FClient.Replies, FClient.Failed, CS_Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormPayload.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
