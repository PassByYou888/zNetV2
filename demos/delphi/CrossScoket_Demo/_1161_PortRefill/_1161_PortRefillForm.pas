unit _1161_PortRefillForm;

{ Demo 1161 - port readback: Listen(host, 0), take the port the system picked,
  then dial that port back.

  Why this exists: on macOS the getnameinfo flags were copied from Linux
  (NUMERICSERV 2 instead of 8), so the service came back by name - something
  like 'tungsten-http' - and turning LocalPort into an integer raised
  EConvertError. The fix makes this bench pass on every backend: one round
  listens on port 0, reads LocalPort, reconnects to it, then closes.

  Each transaction
    listen   - new engine, Listen(bind host, 0)
    connect  - client dials the port that was read back, waits for one link
    close    - both sides down, next round
  A transaction counts as failed when LocalPort never arrives, comes back out
  of range, or the port cannot be dialled.

  Click path
    1. Fill [Transactions] [Bind host] -> 2. press [Start]
    -> 3. watch [Port span seen] fill up and [Failed] stay at 0
    -> 4. read the one-line verdict in the log; [Stop] aborts.

  Files next to the .exe, named after it:
    _1161_PortRefill_run.log
    _1161_PortRefill_screen.png

  Command line: -txns:N -host:ADDR -auto -run:<seconds>
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.DateUtils, System.Math, System.StrUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  Z.FP.Net.CrossSocket, Z.FP.Net.CrossSocket.Base,
  _115x_BenchKit, _115x_EngineKit;

type
  TTxnPhase = (txIdle, txListen, txConnect, txClose);

  TFormPortRefill = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblTxns: TLabel;
    lblHost: TLabel;
    lblState: TLabel;
    edTxns: TEdit;
    edHost: TEdit;
    btnStart: TButton;
    btnStop: TButton;
    btnClear: TButton;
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

    FEngine: ICrossSocket;
    FClient: TMiniClient;
    FListen: ICrossListen;
    FPhase: TTxnPhase;
    FTxns, FDone, FOk, FFail, FPort: Integer;
    FHost: string;
    FMinPort, FMaxPort: Integer;
    FSumMs, FMaxMs: Int64;
    FTxnAt: TDateTime;
    FBaseHandles: Cardinal;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Begin_Txn;
    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure Push_Stats;
    function Handles_Now: Cardinal;
    procedure Dump_Files;
  public
  end;

var
  FormPortRefill: TFormPortRefill;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

procedure TFormPortRefill.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($000080C0, 'txn round trip ms');
  FSeries.Reset(0);

  FTxns := 20;
  FHost := '127.0.0.1';

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if StartsText('-txns:', P) then
        FTxns := StrToIntDef(Copy(P, 7, MaxInt), FTxns)
      else if StartsText('-host:', P) then
        FHost := Copy(P, 7, MaxInt)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edTxns.Text := IntToStr(FTxns);
  edHost.Text := FHost;

  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log('ready: listen on port 0, read the port back, dial it again');
end;

procedure TFormPortRefill.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormPortRefill.FormShow(Sender: TObject);
begin
  if FAuto and (FPhase = txIdle) then
    Start_Run;
end;

procedure TFormPortRefill.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormPortRefill.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

function TFormPortRefill.Handles_Now: Cardinal;
begin
  if not GetProcessHandleCount(GetCurrentProcess, Result) then
    Result := 0;
end;

procedure TFormPortRefill.Dump_Files;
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

procedure TFormPortRefill.Start_Run;
begin
  if FPhase <> txIdle then
    Exit;

  FTxns := StrToIntDef(Trim(edTxns.Text), 20);
  FHost := Trim(edHost.Text);
  if FTxns < 1 then
    FTxns := 1;
  if FTxns > 500 then
    FTxns := 500;
  if FHost = '' then
    FHost := '127.0.0.1';

  FDone := 0;
  FOk := 0;
  FFail := 0;
  FMinPort := 0;
  FMaxPort := 0;
  FSumMs := 0;
  FMaxMs := 0;
  FBaseHandles := Handles_Now;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Log(Format('baseline: %d handles, bind %s on port 0 (system picks)', [FBaseHandles, FHost]));
  Log(Format('start: %d transactions of listen -> read port -> dial back -> close', [FTxns]));

  Begin_Txn;
end;

procedure TFormPortRefill.Stop_Run;
begin
  FPhase := txIdle;
  if FClient <> nil then
    begin
      FClient.Stop;
      FreeAndNil(FClient);
    end;
  FListen := nil;
  if FEngine <> nil then
    begin
      FEngine.CloseAll;
      FEngine.Shutdown;
      FEngine := nil;
    end;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, nil, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormPortRefill.Begin_Txn;
begin
  Inc(FDone);
  FPort := 0;
  FPhase := txListen;
  FTxnAt := Now;

  FEngine := TCrossSocket.Create(2);
  FEngine.Listen(FHost, 0, On_Listened);
end;

procedure TFormPortRefill.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  { Runs on an engine thread: only hand the port over, the timer does the rest. }
  if not ASuccess then
    Exit;
  FListen := AListen;
  if AListen <> nil then
    FPort := Integer(AListen.LocalPort);
end;

procedure TFormPortRefill.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormPortRefill.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormPortRefill.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormPortRefill.tmrRefreshTimer(Sender: TObject);
var
  L: ICrossSocket;
  LMs: Int64;
begin
  if FClosing then
    Exit;

  if FClient <> nil then
    FClient.Tick;

  case FPhase of
    txListen:
      begin
        if FPort > 0 then
          begin
            if (FMinPort = 0) or (FPort < FMinPort) then
              FMinPort := FPort;
            if FPort > FMaxPort then
              FMaxPort := FPort;
            if (FPort < 1024) or (FPort > 65535) then
              begin
                Inc(FFail);
                Log(Format('txn %d: port %d read back out of range, failed', [FDone, FPort]));
                FPhase := txClose;
              end
            else
              begin
                FClient := TMiniClient.Create(1);
                FClient.Reset_Stat;
                FClient.Start(FHost, Word(FPort), 1, 8, 8);
                FPhase := txConnect;
                Bench_State(lblState, nil, Format('Txn %d: dialling %d', [FDone, FPort]), $00C06000);
              end;
          end
        else if MilliSecondsBetween(Now, FTxnAt) > 5000 then
          begin
            Inc(FFail);
            Log(Format('txn %d: no LocalPort callback within 5 s, the readback is broken',
              [FDone]));
            FPhase := txClose;
          end;
      end;

    txConnect:
      begin
        if (FClient <> nil) and (FClient.Alive >= 1) then
          begin
            LMs := MilliSecondsBetween(Now, FTxnAt);
            Inc(FOk);
            Inc(FSumMs, LMs);
            if LMs > FMaxMs then
              FMaxMs := LMs;
            Log(Format('txn %d: port %d dialled back in %d ms', [FDone, FPort, LMs]));
            FSeries.Push(Integer(LMs));
            pbChart.Invalidate;
            FPhase := txClose;
          end
        else if MilliSecondsBetween(Now, FTxnAt) > 6000 then
          begin
            Inc(FFail);
            Log(Format('txn %d: port %d read back but cannot be dialled (timeout)',
              [FDone, FPort]));
            FPhase := txClose;
          end;
      end;

    txClose:
      begin
        if FClient <> nil then
          begin
            FClient.Stop;
            FreeAndNil(FClient);
          end;
        FListen := nil;
        if FEngine <> nil then
          begin
            L := FEngine;
            FEngine := nil;
            L.CloseAll;
            L.Shutdown;
          end;

        if FDone >= FTxns then
          begin
            FPhase := txIdle;
            btnStart.Enabled := True;
            btnStop.Enabled := False;
            Bench_State(lblState, nil, 'Done', $0060B000);
            Log(Format('done: %d transactions, %d ok, %d failed, ports %d..%d, average %d ms (max %d), handles %d',
              [FDone, FOk, FFail, FMinPort, FMaxPort, FSumMs div Max(1, FOk), FMaxMs,
               Handles_Now]));
            if FFail = 0 then
              Log('verdict: every round read a legal port back and dialled it - LocalPort is an integer on this platform')
            else
              Log('verdict: failed rounds - check the getnameinfo numeric flag and port reuse');
          end
        else
          begin
            FPhase := txIdle;
            Begin_Txn;
          end;
      end;
  end;

  Push_Stats;

  { After the verdict the run is finished: a heartbeat on top of it only makes the
    log harder to read. }
  if (FPhase <> txIdle) and (MilliSecondsBetween(Now, FNextLog) >= 5000) then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: txn %d / %d, port %d, ok %d, failed %d, handles %d',
        [FDone, FTxns, FPort, FOk, FFail, Handles_Now]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormPortRefill.Push_Stats;
begin
  FStatVal[0].Caption := Format('%d / %d', [FDone, FTxns]);
  FStatVal[1].Caption := FormatFloat('#,##0', FOk);
  FStatVal[2].Caption := FormatFloat('#,##0', FFail);
  if (FMinPort > 0) and (FMaxPort > 0) then
    FStatVal[3].Caption := Format('%d..%d', [FMinPort, FMaxPort])
  else
    FStatVal[3].Caption := '--';
  if FOk > 0 then
    FStatVal[4].Caption := Format('%d ms', [FSumMs div FOk])
  else
    FStatVal[4].Caption := '--';
  FStatVal[5].Caption := FormatFloat('#,##0', Handles_Now);
end;

procedure TFormPortRefill.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
