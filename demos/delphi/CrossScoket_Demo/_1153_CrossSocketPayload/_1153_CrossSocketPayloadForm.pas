unit _1153_CrossSocketPayloadForm;

{ Demo 1153 - payload throughput bench, self driven in one process.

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
    FConns, FKb, FPort: Integer;
    FStartTick, FLastMark, FNextLog: TDateTime;
    FLastIn, FLastOut: Int64;
    FMbOut: Double;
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
  FormPayload: TFormPayload;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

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
      else if StartsText('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if StartsText('-kb:', P) then
        FKb := StrToIntDef(Copy(P, 5, MaxInt), FKb)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edKb.Text := IntToStr(FKb);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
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

procedure TFormPayload.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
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

function TFormPayload.Mem_MB: Integer;
var
  pmc: TProcessMemoryCounters;
begin
  Result := 0;
  pmc.cb := SizeOf(pmc);
  if GetProcessMemoryInfo(GetCurrentProcess, @pmc, pmc.cb) then
    Result := pmc.WorkingSetSize div (1024 * 1024);
end;

procedure TFormPayload.Dump_Files;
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
  FServer.Start('0.0.0.0', FPort);

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', FPort, FConns, FKb * 1024, FConns);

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

  { Throughput is a delta over the last window. The previous version fed the
    cumulative byte counters straight into the rate, so the number climbed
    forever instead of reporting what the link is doing now. }
  LNowIn := FClient.BytesIn;
  LNowOut := FClient.BytesOut;
  LDeltaIn := LNowIn - FLastIn;
  LDeltaOut := LNowOut - FLastOut;
  FLastIn := LNowIn;
  FLastOut := LNowOut;
  FLastMark := Now;

  FMbOut := ((LDeltaIn + LDeltaOut) / (1024 * 1024)) * (1000 / LMS);

  FStatVal[0].Caption := FormatFloat('#,##0', FClient.Alive);
  FStatVal[1].Caption := Format('%.1f', [FMbOut]);
  FStatVal[2].Caption := Format('%.0f', [(LNowIn + LNowOut) / (1024 * 1024)]);
  FStatVal[3].Caption := FormatFloat('#,##0', FClient.Replies);
  FStatVal[4].Caption := FormatFloat('#,##0', FClient.Failed);
  FStatVal[5].Caption := Format('%d MB', [Mem_MB]);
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
            [FClient.Alive, FMbOut, FClient.Replies, FClient.Failed, Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormPayload.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
