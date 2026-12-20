unit _1154_CrossSocketReconnectForm;

{ Demo 1154 - reconnect bench: server + client + forced drops in one process.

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
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.PsAPI,
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils, System.Math,
  System.SyncObjs,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  _115x_BenchKit, _115x_EngineKit;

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
    tmrRefresh: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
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
    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Refresh_Stats;
    function Mem_MB: Integer;
    procedure Dump_Files;
  public
  end;

var
  FormReconnect: TFormReconnect;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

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
      else if StartsText('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if StartsText('-kickat:', P) then
        FKickAt := StrToIntDef(Copy(P, 9, MaxInt), FKickAt)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edKick.Text := IntToStr(FKickAt);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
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

procedure TFormReconnect.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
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

function TFormReconnect.Mem_MB: Integer;
var
  pmc: TProcessMemoryCounters;
begin
  Result := 0;
  pmc.cb := SizeOf(pmc);
  if GetProcessMemoryInfo(GetCurrentProcess, @pmc, pmc.cb) then
    Result := pmc.WorkingSetSize div (1024 * 1024);
end;

procedure TFormReconnect.Dump_Files;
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
  FServer.Start('0.0.0.0', FPort);

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Auto_Reconnect := True;
  FClient.Kick_Every := FKickAt;
  { One byte payloads: this demo is about the drop/reconnect loop, not bytes. }
  FClient.Start('127.0.0.1', FPort, FConns, 1, FConns);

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

  FStatVal[0].Caption := FormatFloat('#,##0', FClient.Alive);
  FStatVal[1].Caption := FormatFloat('#,##0', FClient.Peak);
  FStatVal[2].Caption := FormatFloat('#,##0', FClient.Created);
  FStatVal[3].Caption := FormatFloat('#,##0', FClient.Reconnects);
  if FServer <> nil then
    FStatVal[4].Caption := FormatFloat('#,##0', FServer.Kicked)
  else
    FStatVal[4].Caption := '0';
  FStatVal[5].Caption := Format('%d MB', [Mem_MB]);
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
  FSeries.Paint(pbChart);
end;

end.
