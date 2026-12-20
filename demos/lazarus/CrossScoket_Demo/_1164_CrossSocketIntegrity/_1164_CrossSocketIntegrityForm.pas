unit _1164_CrossSocketIntegrityForm;

{ Demo 1164 - integrity: fixed pattern out, echoed back, every byte compared.
  (Lazarus / FPC port)

  The other benches ask "does it connect" and "how fast". This one asks "is it
  still the same data". Each connection keeps exactly one packet in flight: the
  reply carries the same bytes, so length and content can be compared with no
  framing at all - and any slip shows up as a bad length or a bad data count.

  Six cells
    Online            connections alive in the moment
    Verified packets  packets whose echo matched byte for byte
    Bad length        echoes that came back with the wrong size
    Bad data          right size, wrong bytes (the interesting one)
    Packets / s       verified packets per second over the last tick
    Private bytes MB  process private bytes

  Click path
    1. Fill [Conns] [Packet KB] [Port] -> 2. press [Start]
    -> 3. [Verified packets] must climb while both bad counters stay at 0
    -> 4. the last log line gives the verdict; [Stop] tears the batch down.

  Files next to the .exe, named after it:
    _1164_CrossSocketIntegrity_run.log
    _1164_CrossSocketIntegrity_screen.png

  Command line: -conns:N -kb:N -port:N -auto -run:<seconds>

  What changed for FPC, and why
    - GetProcessMemoryInfo pulls in a Windows unit that would shadow TBitmap, so
      private bytes come from CS_Private_MB.
    - TGridPanel does not exist -> pnlStats + six alLeft panels split in
      FormResize; MinWidth is pinned to the design width (1280).
    - The engine pair lives in _1164_IntegrityKit, ported with the same rules as
      the unit it replaces. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DateUtils, Math,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  _CS_Kit, _1164_IntegrityKit;

type
  TFormIntegrity = class(TForm)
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

    FServer: TIntegServer;
    FClient: TIntegClient;
    FConns, FKb, FPort: Integer;
    FLastOk: Int64;
    FLastMark: TDateTime;
    FTxPerSec: Double;
    FNextLog: TDateTime;
    FClosing: Boolean;
    FLogDumped: Boolean;

    FAuto: Boolean;
    FStopAt: TDateTime;

    procedure Layout_Stats;
    procedure Log(const S: string);
    procedure Start_Run;
    procedure Stop_Run;
    procedure Push_Stats;
    procedure Dump_Files;
  public
  end;

var
  FormIntegrity: TFormIntegrity;

implementation

{$R *.lfm}

{ ------------------------------------------------------------------ lifetime }

procedure TFormIntegrity.FormCreate(Sender: TObject);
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

  FSeries := TBenchSeries.Create($005230A0, 'verified packets per second');
  FSeries.Reset(0);

  FConns := 16;
  FKb := 4;
  FPort := 9620;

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

  Layout_Stats;
  Bench_State(lblState, nil, 'Idle', $00606060);

  FLog := TBenchLog.Create(mmoLog, CS_Own_File('_run.log'));
  Log(Format('ready: %d connections, %d KB per packet, port %d', [FConns, FKb, FPort]));
end;

procedure TFormIntegrity.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  tmrRefresh.Enabled := False;
  Stop_Run;
  FreeAndNil(FSeries);
  FreeAndNil(FLog);
end;

procedure TFormIntegrity.FormShow(Sender: TObject);
begin
  if FAuto and (FClient = nil) then
    Start_Run;
end;

procedure TFormIntegrity.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  Dump_Files;
end;

procedure TFormIntegrity.FormResize(Sender: TObject);
begin
  Layout_Stats;
end;

procedure TFormIntegrity.Layout_Stats;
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

procedure TFormIntegrity.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Line(S);
end;

procedure TFormIntegrity.Dump_Files;
begin
  if FLogDumped then
    Exit;
  FLogDumped := True;
  CS_Save_Shot(Self, CS_Own_File('_screen.png'), FLog);
end;

{ ------------------------------------------------------------------ run }

procedure TFormIntegrity.Start_Run;
begin
  if FClient <> nil then
    Exit;

  FConns := StrToIntDef(Trim(edConns.Text), 16);
  FKb := StrToIntDef(Trim(edKb.Text), 4);
  FPort := StrToIntDef(Trim(edPort.Text), 9620);
  if FConns < 1 then
    FConns := 1;
  if FConns > 2000 then
    FConns := 2000;
  if FKb < 1 then
    FKb := 1;
  if FKb > 256 then
    FKb := 256;

  FServer := TIntegServer.Create(4, FKb * 1024);
  FServer.Start('0.0.0.0', Word(FPort));

  FClient := TIntegClient.Create(2, FKb * 1024);
  FClient.Reset_Stat;
  FClient.Start('127.0.0.1', Word(FPort), FConns);

  FLastOk := 0;
  FLastMark := Now;
  FTxPerSec := 0;
  FNextLog := Now;

  btnStart.Enabled := False;
  btnStop.Enabled := True;
  FSeries.Reset(0);
  Bench_State(lblState, nil, 'Verifying', $005230A0);
  Log(Format('start: %d connections x %d KB pattern, echo must match byte for byte',
    [FConns, FKb]));
end;

procedure TFormIntegrity.Stop_Run;
begin
  if FClient = nil then
    Exit;
  { The client goes first: its engine stops the traffic, so the server sees no
    new packets while it is being torn down. }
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
  Bench_State(lblState, nil, 'Idle', $00606060);
  Log('stopped');
end;

procedure TFormIntegrity.Push_Stats;
begin
  FStatVal[0].Caption := CS_Int(FClient.Alive);
  FStatVal[1].Caption := CS_Int(FClient.Ok);
  FStatVal[2].Caption := CS_Int(FClient.Bad_Len);
  FStatVal[3].Caption := CS_Int(FClient.Bad_Data);
  FStatVal[4].Caption := Format('%.0f', [FTxPerSec]);
  FStatVal[5].Caption := Format('%d MB', [CS_Private_MB]);
end;

procedure TFormIntegrity.btnStartClick(Sender: TObject);
begin
  Start_Run;
end;

procedure TFormIntegrity.btnStopClick(Sender: TObject);
begin
  Stop_Run;
end;

procedure TFormIntegrity.btnClearClick(Sender: TObject);
begin
  if FLog <> nil then
    FLog.Clear;
end;

procedure TFormIntegrity.tmrRefreshTimer(Sender: TObject);
var
  LMS, LDelta: Int64;
  LOk, LBadLen, LBadData: Int64;
begin
  if FClosing then
    Exit;

  if FClient <> nil then
    begin
      FClient.Tick;

      { Rate over the real gap between two ticks, floored at 50 ms so a very
        short interval cannot inflate the number. }
      LMS := MilliSecondsBetween(Now, FLastMark);
      if LMS < 50 then
        LMS := 50;
      LOk := FClient.Ok;
      LDelta := LOk - FLastOk;
      if LDelta < 0 then
        LDelta := 0;
      FTxPerSec := LDelta * 1000 / LMS;
      FLastOk := LOk;
      FLastMark := Now;

      LBadLen := FClient.Bad_Len;
      LBadData := FClient.Bad_Data;

      FSeries.Push(Integer(Round(FTxPerSec)));
      pbChart.Invalidate;
      Push_Stats;

      if MilliSecondsBetween(Now, FNextLog) >= 2000 then
        begin
          FNextLog := Now;
          Log(Format('progress: %s verified, %d bad length, %d bad data, %.0f packets/s, private %d MB',
            [CS_Int(LOk), LBadLen, LBadData, FTxPerSec, CS_Private_MB]));
        end;

      if (FStopAt > 0) and (Now >= FStopAt) then
        begin
          Log(Format('verdict: %s packets checked byte for byte, %d bad length, %d bad data',
            [CS_Int(LOk), LBadLen, LBadData]));
          if (LBadLen = 0) and (LBadData = 0) and (LOk > 0) then
            Log('verdict: the payload survives the round trip untouched on this platform')
          else if LOk = 0 then
            Log('verdict: nothing completed yet - check the echo path before judging the data')
          else
            Log('warn: mismatches seen - a partial send or a shared buffer is corrupting the stream');
          Stop_Run;
          Close;
        end;
    end;
end;

procedure TFormIntegrity.pbChartPaint(Sender: TObject);
begin
  if FSeries <> nil then
    FSeries.Paint(pbChart);
end;

end.
