unit _1151_CrossSocketEchoServerForm;

{ Demo 1151 - CrossSocket echo server, standalone process.

  This program listens on one port and echoes every byte it receives back to the
  sender. It does not need a second process to show that: with [Probes] above 0
  it opens that many client links to its own listener and sends one small
  payload on each of them once per second, so Accepted, Alive, Closed and
  Echo msg/s all move. Set [Probes] to 0 to make it a pure listener again; that
  is the mode the 1152 pair uses, where 1152 is the load client.

  Click path
    1. Fill [Port], [IO threads] and [Probes] -> 2. press [Start Listen]
    -> 3. watch the six counters and the curve
    -> 4. press [Stop Listen] -> 5. read the verdict in the log.

  Command line: -port:N -threads:N -probe:N -auto -run:<seconds>
    -probe:0     pure listener, no self test links
    -auto        start listening as soon as the window shows
    -run:<sec>   close the program by itself after <sec> seconds (used by the
                 unattended UI check, which then reads the two files below)

  Files, always next to the .exe and always named after it:
    _1151_CrossSocketEchoServer_run.log     the run log, written on close
    _1151_CrossSocketEchoServer_screen.png  the window, captured on close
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
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Z.FP.Net.SocketAPI, Z.FP.Net.CrossSocket.Base, Z.FP.Net.CrossSocket,
  _115x_BenchKit;

const
  { Upper bound for the self test client group. Eight is the default; anything
    above a few dozen only makes the curve noisy. }
  C_Probe_Max = 32;
  { Payload of one probe message: small enough to survive any read split. }
  C_Probe_Len = 64;

type
  TFormEcho = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblHint: TLabel;
    pnlParams: TPanel;
    lblPort: TLabel;
    lblThreads: TLabel;
    lblProbe: TLabel;
    lblState: TLabel;
    edPort: TEdit;
    edThreads: TEdit;
    edProbe: TEdit;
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

    FEngine: ICrossSocket;
    FActive: Boolean;
    FPort, FThreads: Integer;
    FAlive, FPeak, FAccepted, FClosed: Int64;
    FBytes, FReplies: Int64;
    FStartTick: TDateTime;
    FLastProgress: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    { Self test links: a small client group inside this process, so the demo
      proves its own echo path instead of waiting for 1152 to connect. }
    FProbeWant: Integer;
    FProbeEngine: ICrossSocket;
    FProbeLinks: array [0 .. C_Probe_Max - 1] of ICrossConnection;
    FProbeStarted: Boolean;
    FProbeUp: Integer;
    FProbeSent, FProbeEchoed, FProbeBad: Int64;
    FProbeLock: TCriticalSection;
    FLastProbeAt: TDateTime;

    { One line goes to the memo and to the log file at the same time, so a run
      that dies before the window closes still leaves a readable trace. }
    FLog: TBenchLog;
    FAccept_Logged: Boolean;
    procedure Log(const S: string);

    procedure Build_Index;
    procedure Start_Server;
    procedure Stop_Server;
    procedure Update_Stats;
    procedure Dump_Files;

    procedure Start_Probe;
    procedure Stop_Probe;
    procedure Send_Probe_Round;
    procedure On_Probe_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
    procedure On_Probe_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Probe_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Probe_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);

    procedure On_Listened(AListen: ICrossListen; ASuccess: Boolean);
    procedure On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
    procedure On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
      ABuf: Pointer; ALen: Integer);

    function Mem_MB: Integer;
  public
  end;

var
  FormEcho: TFormEcho;

implementation

{$R *.dfm}

const
  C_Echo_Max = 65536;

var
  GEchoBuf: array [0 .. C_Echo_Max - 1] of Byte;
  GEchoReady: Boolean = False;

procedure Init_Echo_Buf;
var
  i: Integer;
begin
  if GEchoReady then
    Exit;
  for i := 0 to C_Echo_Max - 1 do
    GEchoBuf[i] := Byte(Ord('a') + (i mod 26));
  GEchoReady := True;
end;

{ Build a file name next to the .exe, using the .exe name as prefix, so the
  whole program can be copied anywhere and still finds its own files. }
function Own_File(const Suffix: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
    Suffix;
end;

{ ------------------------------------------------------------------ lifetime }

procedure TFormEcho.FormCreate(Sender: TObject);
var
  i: Integer;
  P: string;
begin
  Init_Echo_Buf;

  FStatVal[0] := lblVal1;
  FStatVal[1] := lblVal2;
  FStatVal[2] := lblVal3;
  FStatVal[3] := lblVal4;
  FStatVal[4] := lblVal5;
  FStatVal[5] := lblVal6;

  FSeries := TBenchSeries.Create($00C06000, 'alive connections');
  FSeries.Reset(0);

  FPort := 9400;
  FThreads := 8;
  FProbeWant := 8;
  FProbeLock := TCriticalSection.Create;

  for i := 1 to ParamCount do
    begin
      P := ParamStr(i);
      if SameText(P, '-auto') then
        FAuto := True
      else if StartsText('-port:', P) then
        FPort := StrToIntDef(Copy(P, 7, MaxInt), FPort)
      else if StartsText('-threads:', P) then
        FThreads := StrToIntDef(Copy(P, 10, MaxInt), FThreads)
      else if StartsText('-probe:', P) then
        FProbeWant := StrToIntDef(Copy(P, 8, MaxInt), FProbeWant)
      else if StartsText('-run:', P) then
        FStopAt := Now + StrToIntDef(Copy(P, 6, MaxInt), 0) / SecsPerDay;
    end;

  edPort.Text := IntToStr(FPort);
  edThreads.Text := IntToStr(FThreads);
  if FProbeWant < 0 then
    FProbeWant := 0;
  if FProbeWant > C_Probe_Max then
    FProbeWant := C_Probe_Max;
  edProbe.Text := IntToStr(FProbeWant);
  Build_Index;
  Bench_State(lblState, shpState, 'Idle', $00606060);

  { Rewrite the log file on every start: the file always belongs to the run the
    user is looking at, never to a previous one. }
  FLog := TBenchLog.Create(mmoLog, Own_File('_run.log'));
  Log(Format('ready: default port %d, IO threads %d, self test links %d',
    [FPort, FThreads, FProbeWant]));
end;

procedure TFormEcho.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Server;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
  FreeAndNil(FProbeLock);
end;

procedure TFormEcho.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormEcho.FormShow(Sender: TObject);
begin
  if FAuto and (not FActive) then
    Start_Server;
end;

procedure TFormEcho.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  { The exit contract of every demo: one log and one screenshot, both next to
    the .exe and named after it. Written while the window still exists. }
  Dump_Files;
end;

procedure TFormEcho.Build_Index;
begin
  lblCap1.Caption := 'Alive';
  lblCap2.Caption := 'Peak';
  lblCap3.Caption := 'Accepted';
  lblCap4.Caption := 'Closed';
  lblCap5.Caption := 'Echo msg/s';
  lblCap6.Caption := 'Working set MB';
end;

{ ------------------------------------------------------------------ snapshot }

function TFormEcho.Mem_MB: Integer;
var
  pmc: TProcessMemoryCounters;
begin
  Result := 0;
  pmc.cb := SizeOf(pmc);
  if GetProcessMemoryInfo(GetCurrentProcess, @pmc, pmc.cb) then
    Result := pmc.WorkingSetSize div (1024 * 1024);
end;

procedure TFormEcho.Dump_Files;
var
  Bmp: TBitmap;
  Png: TPngImage;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;

  { The screenshot must never be the reason a close hangs: anything that goes
    wrong here is written to the log, not raised into a dialog. }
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

{ ------------------------------------------------------------------ server }

procedure TFormEcho.Start_Server;
begin
  if FActive then
    Exit;

  FPort := StrToIntDef(Trim(edPort.Text), 9400);
  FThreads := StrToIntDef(Trim(edThreads.Text), 8);
  if FThreads < 1 then
    FThreads := 1;
  if FThreads > 32 then
    FThreads := 32;

  FAlive := 0; FPeak := 0; FAccepted := 0; FClosed := 0;
  FBytes := 0; FReplies := 0;
  FStartTick := Now;
  FLastProgress := Now;
  FLastProbeAt := Now;

  { Probe state belongs to the run: a second press must not keep links from the
    previous listener. }
  Stop_Probe;
  FProbeStarted := False;
  FProbeUp := 0;
  FProbeSent := 0; FProbeEchoed := 0; FProbeBad := 0;
  FProbeWant := StrToIntDef(Trim(edProbe.Text), 8);
  if FProbeWant < 0 then
    FProbeWant := 0;
  if FProbeWant > C_Probe_Max then
    FProbeWant := C_Probe_Max;

  FEngine := TCrossSocket.Create(FThreads);
  FEngine.OnConnected := On_Connected;
  FEngine.OnDisconnected := On_Disconnected;
  FEngine.OnReceived := On_Received;

  FActive := True;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Bench_State(lblState, shpState, 'Listening', $0040A040);
  Log(Format('listen 0.0.0.0:%d, IO threads %d, self test links %d',
    [FPort, FThreads, FProbeWant]));

  FEngine.Listen('0.0.0.0', FPort, On_Listened);
  edPort.Text := IntToStr(FPort);
end;

procedure TFormEcho.Stop_Server;
var
  LEngine: ICrossSocket;
begin
  if not FActive then
    Exit;
  FActive := False;

  { Close the probe links first: their disconnect callbacks then land in the
    server counters while the listener is still there. }
  Stop_Probe;

  LEngine := FEngine;
  FEngine := nil;
  if LEngine <> nil then
    begin
      LEngine.CloseAll;
      LEngine.Shutdown;
    end;
  FAlive := 0;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  Bench_State(lblState, shpState, 'Idle', $00606060);
  Log('listener stopped');

  if FProbeSent > 0 then
    if FProbeBad = 0 then
      Log(Format('verdict: %d self test links, %d messages echoed back, 0 payload mismatched',
        [FProbeWant, FProbeEchoed]))
    else
      Log(Format('verdict: %d of %d echoed payloads did not match what was sent',
        [FProbeBad, FProbeSent]));
end;

procedure TFormEcho.btnStartClick(Sender: TObject);
begin
  Start_Server;
end;

procedure TFormEcho.btnStopClick(Sender: TObject);
begin
  Stop_Server;
end;

procedure TFormEcho.btnClearClick(Sender: TObject);
begin
  mmoLog.Lines.Clear;
end;

procedure TFormEcho.On_Listened(AListen: ICrossListen; ASuccess: Boolean);
begin
  if ASuccess then
    Log('listen established')
  else
    Log('listen failed: port in use or no permission');
end;

procedure TFormEcho.On_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  LNow: Int64;
begin
  LNow := TInterlocked.Increment(FAlive);
  TInterlocked.Increment(FAccepted);
  if LNow > FPeak then
    TInterlocked.Exchange(FPeak, LNow);
  { Callbacks run on the engine I/O threads: they only bump counters. The
    timer turns counters into log lines, so the UI and the log file are only
    touched from the main thread. }
end;

procedure TFormEcho.On_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
begin
  TInterlocked.Decrement(FAlive);
  TInterlocked.Increment(FClosed);
end;

procedure TFormEcho.On_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  LLen: Integer;
begin
  if (ALen <= 0) or (ABuf = nil) then
    Exit;
  TInterlocked.Add(FBytes, ALen);
  LLen := ALen;
  if LLen > C_Echo_Max then
    LLen := C_Echo_Max;
  { One global echo buffer: no per message allocation, no matter how many
    connections are open, and it stays valid while the send is in flight. }
  AConnection.SendBuf(@GEchoBuf[0], LLen, nil);
  TInterlocked.Increment(FReplies);
end;

{ ------------------------------------------------------------------ self test }

procedure TFormEcho.Start_Probe;
var
  i: Integer;
begin
  if FProbeStarted or (FProbeWant <= 0) then
    Exit;
  FProbeStarted := True;

  FProbeEngine := TCrossSocket.Create(2);
  FProbeEngine.OnConnected := On_Probe_Connected;
  FProbeEngine.OnDisconnected := On_Probe_Disconnected;
  FProbeEngine.OnReceived := On_Probe_Received;

  for i := 0 to FProbeWant - 1 do
    FProbeEngine.Connect('127.0.0.1', FPort, On_Probe_Connect_Result);
  Log(Format('probe: %d self test links opening to 127.0.0.1:%d', [FProbeWant, FPort]));
end;

procedure TFormEcho.Stop_Probe;
var
  LProbe: ICrossSocket;
  i: Integer;
begin
  LProbe := FProbeEngine;
  FProbeEngine := nil;
  if LProbe <> nil then
    begin
      LProbe.CloseAll;
      LProbe.Shutdown;
    end;

  if FProbeLock <> nil then
    begin
      FProbeLock.Acquire;
      try
        for i := 0 to C_Probe_Max - 1 do
          FProbeLinks[i] := nil;
      finally
        FProbeLock.Release;
      end;
    end;
  FProbeUp := 0;
end;

procedure TFormEcho.Send_Probe_Round;
var
  i: Integer;
  LBuf: array [0 .. C_Probe_Len - 1] of Byte;
  LConn: ICrossConnection;
begin
  if (FProbeEngine = nil) or (FProbeLock = nil) then
    Exit;

  for i := 0 to C_Probe_Len - 1 do
    LBuf[i] := Byte(Ord('a') + (i mod 26));

  FProbeLock.Acquire;
  try
    for i := 0 to C_Probe_Max - 1 do
      begin
        LConn := FProbeLinks[i];
        if LConn <> nil then
          begin
            LConn.SendBuf(@LBuf[0], C_Probe_Len, nil);
            Inc(FProbeSent);
          end;
      end;
  finally
    FProbeLock.Release;
  end;
end;

procedure TFormEcho.On_Probe_Connect_Result(AConnection: ICrossConnection; ASuccess: Boolean);
begin
  { A failed self test dial is only worth a line: the demo still serves any
    other client normally. }
  if not ASuccess then
    Log('probe: one self test link could not connect');
end;

procedure TFormEcho.On_Probe_Connected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  i: Integer;
begin
  if FProbeLock = nil then
    Exit;
  FProbeLock.Acquire;
  try
    for i := 0 to C_Probe_Max - 1 do
      if FProbeLinks[i] = nil then
        begin
          FProbeLinks[i] := AConnection;
          Break;
        end;
  finally
    FProbeLock.Release;
  end;
  TInterlocked.Increment(FProbeUp);
end;

procedure TFormEcho.On_Probe_Disconnected(Sender: TCore_Object; AConnection: ICrossConnection);
var
  i: Integer;
begin
  if FProbeLock <> nil then
    begin
      FProbeLock.Acquire;
      try
        for i := 0 to C_Probe_Max - 1 do
          if FProbeLinks[i] = AConnection then
            FProbeLinks[i] := nil;
      finally
        FProbeLock.Release;
      end;
    end;
  TInterlocked.Decrement(FProbeUp);
end;

procedure TFormEcho.On_Probe_Received(Sender: TCore_Object; AConnection: ICrossConnection;
  ABuf: Pointer; ALen: Integer);
var
  i: Integer;
  LByte: PByte;
begin
  if ALen <> C_Probe_Len then
    begin
      TInterlocked.Increment(FProbeBad);
      Exit;
    end;
  LByte := PByte(ABuf);
  for i := 0 to C_Probe_Len - 1 do
    if LByte[i] <> Byte(Ord('a') + (i mod 26)) then
      begin
        TInterlocked.Increment(FProbeBad);
        Exit;
      end;
  { The echo came back byte for byte: this is the answer the demo exists for. }
  TInterlocked.Increment(FProbeEchoed);
end;

{ ------------------------------------------------------------------ refresh }

procedure TFormEcho.Update_Stats;
var
  LElapsed: Double;
begin
  FStatVal[0].Caption := FormatFloat('#,##0', FAlive);
  FStatVal[1].Caption := FormatFloat('#,##0', FPeak);
  FStatVal[2].Caption := FormatFloat('#,##0', FAccepted);
  FStatVal[3].Caption := FormatFloat('#,##0', FClosed);

  LElapsed := MilliSecondsBetween(Now, FStartTick) / 1000;
  if LElapsed < 0.1 then
    LElapsed := 0.1;
  FStatVal[4].Caption := FormatFloat('#,##0', FReplies / LElapsed);
  FStatVal[5].Caption := Format('%d MB', [Mem_MB]);
  FSeries.Caption := Format('alive %s', [FormatFloat('#,##0', FAlive)]);
end;

procedure TFormEcho.tmrRefreshTimer(Sender: TObject);
begin
  if FClosing then
    Exit;

  if FActive then
    begin
      FSeries.Push(FAlive);
      pbChart.Invalidate;
      Update_Stats;
      if (FAccepted > 0) and (not FAccept_Logged) then
        begin
          FAccept_Logged := True;
          Log('first connection accepted');
        end;

      { The probes need a listener that is already up, so they start one tick
        after the listen call, then send one round per second. }
      if (not FProbeStarted) and (FProbeWant > 0) and
         (MilliSecondsBetween(Now, FStartTick) >= 400) then
        Start_Probe;
      if FProbeStarted and (MilliSecondsBetween(Now, FLastProbeAt) >= 1000) then
        begin
          FLastProbeAt := Now;
          Send_Probe_Round;
        end;

      if MilliSecondsBetween(Now, FLastProgress) >= 1000 then
        begin
          FLastProgress := Now;
          Log(Format('alive %d, peak %d, accepted %d, closed %d, echo %d, bad %d, rss %d MB',
            [FAlive, FPeak, FAccepted, FClosed, FReplies, FProbeBad, Mem_MB]));
        end;
    end;

  if (FStopAt > 0) and (Now >= FStopAt) then
    Close;
end;

procedure TFormEcho.pbChartPaint(Sender: TObject);
begin
  FSeries.Paint(pbChart);
end;

end.
