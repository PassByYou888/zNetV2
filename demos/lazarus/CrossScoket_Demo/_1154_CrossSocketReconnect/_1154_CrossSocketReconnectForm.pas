unit _1154_CrossSocketReconnectForm;

{ Demo 1154 - reconnect bench: server + client + forced drops in one process
  (Lazarus / FPC port).

  1151/1152 show "stay connected"; this one shows the opposite: the server drops
  on purpose and the client has to come back. The loop has three parts:
    1) the server runs with Kick_On_K, so a payload starting with 'K' is
       answered and the connection is dropped right after;
    2) the client runs with Kick_Every = N, so every N whole replies it sends
       one 'K' on the connection that just answered;
    3) the client runs with Auto_Reconnect, so the drop puts the slot back in
       the queue and the next tick dials it again, bumping Reconnects.
  The gap between [Reconnects] and [Server kicks] is the batch not yet back.

  Click path
    1. Fill [Conns] [Kick every N replies] [Port] -> 2. press [Start]
    -> 3. watch alive wobble around the target while reconnects grow
    -> 4. press [Stop and close].

  Files next to the .exe, named after it:
    _1154_CrossSocketReconnect_run.log
    _1154_CrossSocketReconnect_screen.png

  Command line: -conns:N -kickat:N -port:N -auto -run:<seconds>

  Port notes (FPC 3.2.2 versus the Delphi original)
    - Mem_MB comes from _CS_Kit.CS_Mem_MB so PsAPI stays out of the form unit.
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
  TFormReconnect = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblConns: TLabel;
    lblKick: TLabel;
    lblPort: TLabel;
    lblState: TLabel;
    edConns: TEdit;
    edKick: TEdit;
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
    FConns, FKickAt, FPort: Integer;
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
    procedure Dump_Files;
  public
  end;

var
  FormReconnect: TFormReconnect;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormReconnect.FormCreate(Sender: TObject);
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

  FConns := 200;
  FKickAt := 20000;
  FPort := 9600;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if CS_Starts('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if CS_Starts('-kickat:', P) then
        FKickAt := StrToIntDef(Copy(P, 9, MaxInt), FKickAt)
      else if CS_Starts('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if CS_Starts('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edKick.Text := IntToStr(FKickAt);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Layout_Stats;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d connections, kick a batch every %d replies, port %d',
    [FConns, FKickAt, FPort]));
end;

procedure TFormReconnect.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormReconnect.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Run;
end;

procedure TFormReconnect.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  { Capture while the window still shows the run that just ended. }
  Dump_Files;
end;

procedure TFormReconnect.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormReconnect.Layout_Stats;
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

procedure TFormReconnect.Build_Index;
begin
  lblCap1.Caption := 'Alive';
  lblCap2.Caption := 'Peak';
  lblCap3.Caption := 'Created';
  lblCap4.Caption := 'Reconnects';
  lblCap5.Caption := 'Server kicks';
  lblCap6.Caption := 'Working set MB';
end;

procedure TFormReconnect.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormReconnect.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormReconnect.Start_Run;
begin
  if FActive then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 200);
  FKickAt := StrToIntDef(Trim(edKick.Text), 20000);
  FPort := StrToIntDef(Trim(edPort.Text), 9600);
  if FConns < 1 then
    FConns := 1;
  if FConns > 2000 then
    FConns := 2000;
  if FKickAt < 1 then
    FKickAt := 1;

  FServer := TMiniServer.Create(4, smEcho);
  FServer.Kick_On_K := True;
  FServer.Start('0.0.0.0', Word(FPort));

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Auto_Reconnect := True;
  FClient.Kick_Every := FKickAt;
  { One byte payloads: this demo is about the drop/reconnect loop, not bytes. }
  FClient.Start('127.0.0.1', Word(FPort), FConns, 1, FConns);

  FActive := True;
  FNextLog := Now;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(FConns);
  Bench_State(lblState, shpState, 'Reconnecting', $00C06000);
  Log(Format('start: %d connections, kick every %d replies, port %d',
    [FConns, FKickAt, FPort]));
end;

procedure TFormReconnect.Stop_Run;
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

procedure TFormReconnect.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormReconnect.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormReconnect.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormReconnect.Refresh_Stats;
begin
  FClient.Tick;

  FStatVal[0].Caption := CS_Int(FClient.Alive);
  FStatVal[1].Caption := CS_Int(FClient.Peak);
  FStatVal[2].Caption := CS_Int(FClient.Created);
  FStatVal[3].Caption := CS_Int(FClient.Reconnects);
  if FServer <> nil then
    FStatVal[4].Caption := CS_Int(FServer.Kicked)
  else
    FStatVal[4].Caption := '0';
  FStatVal[5].Caption := IntToStr(CS_Mem_MB);
end;

procedure TFormReconnect.tmrRefreshTimer(Sender: TObject);
begin
  if FClosing then
    Exit;

  if FActive and (FClient <> nil) then
    begin
      Refresh_Stats;
      FSeries.Push(Integer(FClient.Alive));
      pbChart.Invalidate;
      if MilliSecondsBetween(Now, FNextLog) >= 1000 then
        begin
          FNextLog := Now;
          Log(Format('alive %d/%d, created %d, reconnects %d, kicks %d, failed %d',
            [FClient.Alive, FClient.Target, FClient.Created, FClient.Reconnects,
             FServer.Kicked, FClient.Failed]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormReconnect.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
