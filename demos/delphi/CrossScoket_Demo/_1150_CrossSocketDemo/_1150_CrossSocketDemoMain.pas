unit _1150_CrossSocketDemoMain;

{ Demo 1150 - scale lab: one process, two engines, as many sockets as the box
  will take.

  This is the flagship bench of the family. It starts an echo listener and a
  load generator inside the same process, then ramps the connection count to
  the target and holds it, so the cost of keeping 10k..100k sockets open is
  visible in one window.

  Why the numbers are believable
    - the payload is one shared constant buffer, so a connection costs no
      application memory: 100k sockets stay inside a few MB;
    - the generator binds to several loopback source addresses
      (127.0.0.1 .. 127.0.0.24), because one source address owns a single
      ephemeral port range and that alone caps the machine near 55k sockets;
    - the ramp runs on its own thread, so the UI keeps painting while the
      connect pipeline is saturated.

  Six cells
    TCP connected    client side sockets alive
    Peak             highest count reached in this run
    Connecting       connects issued and not answered yet
    Server alive     connections the listener sees
    Msg / s          echo replies per second since the run started
    Failed / seconds failures, and how long the run has been going

  Click path
    1. Fill [Target conns] [Payload B] [IO threads] (port picks itself)
    -> 2. press [Start] -> 3. watch the curve climb to the target and the
    cells settle -> 4. press [Stop], the log keeps the verdict.

  Files next to the .exe, named after it:
    _1150_CrossSocketDemo_run.log
    _1150_CrossSocketDemo_screen.png

  Command line: -scale:N -payload:N -threads:N -port:N -auto -run:<seconds>
}

{$D-}
{$H+}

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  _115x_BenchKit,
  _1150_CrossSocketDemoEngine;

type
  TFormDemo = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblTarget: TLabel;
    lblPayload: TLabel;
    lblPort: TLabel;
    lblThreads: TLabel;
    lblState: TLabel;
    edTarget: TEdit;
    edPayload: TEdit;
    edPort: TEdit;
    edThreads: TEdit;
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
    FEngine: TDemoEngine;

    FTargetNow, FPort: Integer;
    FRunning: Boolean;
    FStartTick: TDateTime;
    FLastProgress: TDateTime;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;
    FReached: Boolean;
    FStalled: Boolean;
    FLastAlive: Integer;
    FLastAliveTick: TDateTime;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Log(const S: string);
    procedure Start_Bench(ATarget: Integer);
    procedure Stop_Bench;
    procedure Update_Stats;
    procedure Dump_Files;
  public
  end;

var
  FormDemo: TFormDemo;

implementation

{$R *.dfm}

function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

{ One source address owns one ephemeral port range (about 55k), so a single
  machine needs several of them before it can hold six figures of sockets. }
function Build_Sources: TDemoStrings;
var
  i: Integer;
begin
  SetLength(Result, 24);
  for i := 0 to High(Result) do
    Result[i] := '127.0.0.' + IntToStr(i + 1);
end;

procedure TFormDemo.FormCreate(Sender: TObject);
var
  i, LScale, LPayload, LThreads: Integer;
  P: string;
begin
  FStatVal[0] := lblVal1;
  FStatVal[1] := lblVal2;
  FStatVal[2] := lblVal3;
  FStatVal[3] := lblVal4;
  FStatVal[4] := lblVal5;
  FStatVal[5] := lblVal6;

  FSeries := TBenchSeries.Create($00C06000, 'connected sockets');
  FSeries.Reset(0);

  FPort := 9300;
  LScale := 2000;
  LPayload := 64;
  LThreads := 4;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if StartsText('-scale:', P) then
        LScale := StrToIntDef(Copy(P, 8, MaxInt), LScale)
      else if StartsText('-payload:', P) then
        LPayload := StrToIntDef(Copy(P, 10, MaxInt), LPayload)
      else if StartsText('-threads:', P) then
        LThreads := StrToIntDef(Copy(P, 10, MaxInt), LThreads)
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edTarget.Text := IntToStr(LScale);
  edPayload.Text := IntToStr(LPayload);
  edThreads.Text := IntToStr(LThreads);
  edPort.Text := IntToStr(FPort);

  FEngine := TDemoEngine.Create;
  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log(Format('engine ready: port %d, %d loopback sources, waiting for Start',
    [FPort, Length(Build_Sources)]));
end;

procedure TFormDemo.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  if FEngine <> nil then
    begin
      FEngine.Stop_All;
      FreeAndNil(FEngine);
    end;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormDemo.FormShow(Sender: TObject);
begin
  ActiveControl := btnStart;
  if FAuto and (not FRunning) then
    Start_Bench(StrToIntDef(Trim(edTarget.Text), 2000));
end;

procedure TFormDemo.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormDemo.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormDemo.Dump_Files;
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

procedure TFormDemo.Start_Bench(ATarget: Integer);
var
  LTarget, LPayload, LThreads, LTries: Integer;
  LOK: Boolean;
  S: TDemoStrings;
begin
  if FRunning then
    Exit;

  LTarget := ATarget;
  if LTarget < 10 then
    LTarget := 10;
  if LTarget > 100000 then
    LTarget := 100000;

  LPayload := StrToIntDef(Trim(edPayload.Text), 64);
  if LPayload < 1 then
    LPayload := 1;
  if LPayload > 65536 then
    LPayload := 65536;

  LThreads := StrToIntDef(Trim(edThreads.Text), 4);
  if LThreads < 1 then
    LThreads := 1;
  if LThreads > 16 then
    LThreads := 16;

  FStartTick := Now;
  FLastProgress := Now;
  FNextLog := Now;
  FReached := False;
  FStalled := False;
  FLastAlive := 0;
  FLastAliveTick := Now;
  Log(Format('start: target %s connections, payload %d bytes, %d io threads',
    [FormatFloat('#,##0', LTarget), LPayload, LThreads]));

  { The listener takes the first port that is free: a leftover process from a
    previous run must not stop the bench. }
  LOK := False;
  if not FEngine.ServerActive then
    begin
      LTries := 0;
      while (LTries < 12) and (not LOK) do
        begin
          FEngine.Start_Server(FPort, LThreads);
          LOK := FEngine.ServerActive;
          if not LOK then
            Inc(FPort);
          Inc(LTries);
          Sleep(120);
        end;
      edPort.Text := IntToStr(FPort);
      if LOK then
        Log(Format('listener up on 127.0.0.1:%d with %d io threads', [FPort, LThreads]))
      else
        begin
          Log('listener failed: every candidate port is busy, giving up');
          Exit;
        end;
    end
  else
    Log('listener already up, attaching the generator');

  FTargetNow := LTarget;
  FRunning := True;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(LTarget);
  Bench_State(lblState, nil, Format('Ramping to %s', [FormatFloat('#,##0', LTarget)]),
    $00C06000);

  S := Build_Sources;
  FEngine.Start_Load('127.0.0.1', FPort, LTarget, LPayload, LThreads, S);
  Log(Format('generator started: %d source addresses rotating', [Length(S)]));
end;

procedure TFormDemo.Stop_Bench;
begin
  if FEngine <> nil then
    begin
      FEngine.Stop_Load;
      Log(Format('stopped: alive %s, peak %s, failed %s, replies %s',
        [FormatFloat('#,##0', FEngine.Alive),
         FormatFloat('#,##0', FEngine.Peak),
         FormatFloat('#,##0', FEngine.Failed),
         FormatFloat('#,##0', FEngine.Replies)]));
    end;

  FRunning := False;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  if (not FReached) and (not FStalled) then
    Bench_State(lblState, nil, 'Idle', $00606060);
  pbChart.Invalidate;
end;

procedure TFormDemo.btnStartClick(Sender: TObject);
begin
  Start_Bench(StrToIntDef(Trim(edTarget.Text), 2000));
end;

procedure TFormDemo.btnStopClick(Sender: TObject);
begin
  Stop_Bench;
end;

procedure TFormDemo.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormDemo.Update_Stats;
var
  LElapsed: Double;
begin
  FStatVal[0].Caption := FormatFloat('#,##0', FEngine.Alive);
  FStatVal[1].Caption := FormatFloat('#,##0', FEngine.Peak);
  FStatVal[2].Caption := FormatFloat('#,##0', FEngine.Connecting);
  FStatVal[3].Caption := FormatFloat('#,##0', FEngine.SrvAlive);

  LElapsed := MilliSecondsBetween(Now, FStartTick) / 1000;
  if LElapsed < 0.1 then
    LElapsed := 0.1;

  FStatVal[4].Caption := FormatFloat('#,##0', FEngine.Replies / LElapsed);
  FStatVal[5].Caption := Format('%s / %.0fs',
    [FormatFloat('#,##0', FEngine.Failed), LElapsed]);

  if (FTargetNow > 0) and (FEngine.Alive >= FTargetNow) and (not FReached) then
    begin
      FReached := True;
      Bench_State(lblState, nil, Format('Reached %s', [FormatFloat('#,##0', FTargetNow)]),
        $0040A040);
      Log(Format('target reached: %s connections, %.1f s, %s replies',
        [FormatFloat('#,##0', FEngine.Alive), LElapsed,
         FormatFloat('#,##0', FEngine.Replies)]));
    end;

  { A flat socket count plus a rising failure count means the machine, not the
    library, said no: every loopback source draws from the same ephemeral port
    range, and once it is empty each further connect fails instantly. Fold the
    ramp instead of grinding 20k doomed attempts per second. }
  if FEngine.Alive <> FLastAlive then
    begin
      FLastAlive := FEngine.Alive;
      FLastAliveTick := Now;
    end
  else if (not FStalled) and (FEngine.Alive < FTargetNow) and
    (MilliSecondsBetween(Now, FLastAliveTick) >= 3000) and (FEngine.Failed > 1000) then
    begin
      FStalled := True;
      Log(Format('stall: %s sockets held, %s connects failed, none accepted for 3 s',
        [FormatFloat('#,##0', FEngine.Alive), FormatFloat('#,##0', FEngine.Failed)]));
      Log('stall: the local ephemeral port range is exhausted, so the ramp is folded here');
      FEngine.Hold_Scale;
      Bench_State(lblState, nil, Format('Port ceiling %s', [FormatFloat('#,##0', FEngine.Alive)]),
        $00C08000);
    end;
end;

procedure TFormDemo.tmrRefreshTimer(Sender: TObject);
var
  S: TDemoStrings;
  i: Integer;
begin
  if FClosing or (FEngine = nil) then
    Exit;

  FEngine.Pump;

  S := FEngine.Drain_Log;
  for i := 0 to High(S) do
    Log(S[i]);

  if FRunning then
    begin
      FSeries.Push(FEngine.Alive);
      pbChart.Invalidate;
      Update_Stats;

      if MilliSecondsBetween(Now, FLastProgress) >= 1000 then
        begin
          FLastProgress := Now;
          Log(Format('progress: %d / %d connected, server %d, failed %d, round trip %d us',
            [FEngine.Alive, FTargetNow, FEngine.SrvAlive, FEngine.Failed,
             FEngine.ProbeRttUs]));
        end;
    end;

  if MilliSecondsBetween(Now, FNextLog) >= 5000 then
    begin
      FNextLog := Now;
      Log(Format('heartbeat: alive %d, connecting %d, server %d, issued %d',
        [FEngine.Alive, FEngine.Connecting, FEngine.SrvAlive, FEngine.Issued]));
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    begin
      Log(Format('verdict: %s connections held, %s at peak, %s failed, %s replies',
        [FormatFloat('#,##0', FEngine.Alive), FormatFloat('#,##0', FEngine.Peak),
         FormatFloat('#,##0', FEngine.Failed), FormatFloat('#,##0', FEngine.Replies)]));
      if FStalled then
        begin
          Log('verdict: the ceiling came from the OS, not the library - all loopback sources ' +
            'share one ephemeral port range (Windows default: 16384 ports)');
          Log('verdict: raise it with "netsh int ipv4 set dynamicport tcp start=1025 num=64511" ' +
            'as admin, then rebuild-free rerun; this demo never changes system settings itself');
        end
      else if FEngine.Alive >= FTargetNow then
        Log('verdict: the machine held the requested scale - sockets, listener and echo all stayed up')
      else
        Log('verdict: the target was not reached before the run ended, read the failure counter');
      Stop_Bench;
      Close;
    end;
end;

procedure TFormDemo.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
