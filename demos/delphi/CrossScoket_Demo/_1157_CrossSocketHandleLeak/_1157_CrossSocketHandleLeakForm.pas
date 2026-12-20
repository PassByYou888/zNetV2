unit _1157_CrossSocketHandleLeakForm;

{ Demo 1157 - handle and memory regression: build up, drop, repeat, and check
  whether the handle curve returns to the same baseline every cycle.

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
    FPhase: TPhase;
    FConns, FCycles, FHold, FPort, FCycle: Integer;
    FHoldAt, FSettleAt: TDateTime;
    FBaseHandles, FPeakHandles, FLastHandles: Cardinal;
    FBaseMem, FPeakMem: Integer;
    FPeakAlive: Int64;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Build_Index;
    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Begin_Cycle;
    procedure End_Cycle;
    function Handles_Now: Cardinal;
    function Mem_MB: Integer;
    procedure Refresh_Stats(Alive: Int64);
    procedure Dump_Files;
  public
  end;

var
  FormHandleLeak: TFormHandleLeak;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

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
      else if StartsText('-conns:', P) then
        FConns := StrToIntDef(Copy(P, 8, MaxInt), FConns)
      else if StartsText('-cycles:', P) then
        FCycles := StrToIntDef(Copy(P, 9, MaxInt), FCycles)
      else if StartsText('-hold:', P) then
        FHold := StrToIntDef(Copy(P, 7, MaxInt), FHold)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edConns.Text := IntToStr(FConns);
  edCycles.Text := IntToStr(FCycles);
  edHold.Text := IntToStr(FHold);
  edPort.Text := IntToStr(FPort);

  Build_Index;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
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

procedure TFormHandleLeak.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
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

function TFormHandleLeak.Handles_Now: Cardinal;
var
  H: Cardinal;
begin
  H := 0;
  if not GetProcessHandleCount(GetCurrentProcess, H) then
    H := 0;
  Result := H;
end;

function TFormHandleLeak.Mem_MB: Integer;
var
  pmc: TProcessMemoryCounters;
begin
  Result := 0;
  pmc.cb := SizeOf(pmc);
  if GetProcessMemoryInfo(GetCurrentProcess, @pmc, pmc.cb) then
    Result := pmc.WorkingSetSize div (1024 * 1024);
end;

procedure TFormHandleLeak.Dump_Files;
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

  FBaseHandles := Handles_Now;
  FBaseMem := Mem_MB;
  FPeakHandles := FBaseHandles;
  FPeakMem := FBaseMem;
  FPeakAlive := 0;
  FLastHandles := FBaseHandles;
  FCycle := 0;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(Integer(FBaseHandles));
  FStatVal[1].Caption := FormatFloat('#,##0', FBaseHandles);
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
  FServer.Start('0.0.0.0', P);

  FClient := TMiniClient.Create(2);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', P, FConns, 1, Max(64, FConns div 2));

  FPhase := phRamp;
  Bench_State(lblState, shpState, Format('Cycle %d ramp', [FCycle]), $00C06000);
  Log(Format('cycle %d start: port %d, target %d', [FCycle, P, FConns]));
end;

procedure TFormHandleLeak.End_Cycle;
var
  H: Cardinal;
  M: Integer;
  LDelta: Int64;
begin
  H := Handles_Now;
  M := Mem_MB;
  FLastHandles := H;
  if H > FPeakHandles then
    FPeakHandles := H;
  if M > FPeakMem then
    FPeakMem := M;

  if FCycle = 1 then
    begin
      { Cycle one is warm-up: Delphi allocates thread and GDI resources lazily,
        so its bottom is the only fair baseline. }
      FBaseHandles := H;
      FBaseMem := M;
      FStatVal[1].Caption := FormatFloat('#,##0', FBaseHandles);
      Log(Format('cycle 1 is the warm-up: baseline reset to %d handles, %d MB', [H, M]));
    end;

  LDelta := Int64(H) - Int64(FBaseHandles);
  Log(Format('cycle %d done: %d handles (baseline %d, delta %s), %d MB (baseline %d)',
    [FCycle, H, FBaseHandles, Bench_Signed(LDelta), M, FBaseMem]));
  FStatVal[0].Caption := FormatFloat('#,##0', H);
  FStatVal[2].Caption := Bench_Signed(LDelta);
  FStatVal[3].Caption := Format('%d / %d', [FCycle, FCycles]);
  FStatVal[5].Caption := Format('%d MB', [M]);

  if FCycle >= FCycles then
    begin
      FPhase := phDone;
      Bench_State(lblState, shpState, 'Done', $0060B000);
      btnStart.Enabled := True;
      btnStop.Enabled := False;
      Log(Format('regression done: %d cycles, handles %d -> %d (net %s), peak %d; memory %d -> %d MB',
        [FCycles, FBaseHandles, FLastHandles, Bench_Signed(Int64(FLastHandles) - Int64(FBaseHandles)),
         FPeakHandles, FBaseMem, Mem_MB]));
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
  H := Handles_Now;
  if H > FPeakHandles then
    FPeakHandles := H;
  if Alive > FPeakAlive then
    FPeakAlive := Alive;
  FSeries.Push(Integer(H));
  pbChart.Invalidate;

  FStatVal[0].Caption := FormatFloat('#,##0', H);
  FStatVal[1].Caption := FormatFloat('#,##0', FBaseHandles);
  FStatVal[2].Caption := Bench_Signed(Int64(H) - Int64(FBaseHandles));
  FStatVal[3].Caption := Format('%d / %d', [FCycle, FCycles]);
  FStatVal[4].Caption := FormatFloat('#,##0', FPeakAlive);
  FStatVal[5].Caption := Format('%d MB', [Mem_MB]);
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
            if (LServerAlive = 0) and (LMs >= 1200) then
              begin
                if FServer <> nil then
                  begin
                    FServer.Stop;
                    FreeAndNil(FServer);
                  end;
                End_Cycle;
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
                End_Cycle;
              end;
          end;
      end;

      if MilliSecondsBetween(Now, FNextLog) >= 3000 then
        begin
          FNextLog := Now;
          Log(Format('heartbeat: cycle %d, client %d, server %d, handles %d, %d MB',
            [FCycle, LAlive, LServerAlive, Handles_Now, Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormHandleLeak.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
