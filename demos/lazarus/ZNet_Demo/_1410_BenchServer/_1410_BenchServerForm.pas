{$mode delphi}{$H+}
unit _1410_BenchServerForm;

{ 1410 - latency bench, SERVER side.

  The plainest possible command: read the text, hand it straight back. Nothing
  sleeps, nothing allocates a payload, so whatever the client measures is the
  cost of the transport and of this round trip - not of a demo's own work.

  The rate in the counter card is sampled on the UI thread from the counter
  delta, which is the only honest way to show it: a rate computed inside the
  handler would divide by a window that is still moving.

  Port notes (Lazarus/FPC):
  - The Delphi original built the eight counter labels with NewLabel in
    FormCreate; here they live in the .lfm as FCapC0..3 / FValC0..3.
  - TPhysicsServer replaces the TPhysicsServer alias: the FPC CrossSocket
    backend cannot complete a ZNet handshake on this build (_PORT_STATUS.md).
  - CheckThread became CheckThreadSynchronize because the console answer travels
    back through the shared synchronize queue.
  - ClientWidth/ClientHeight assignments were dropped: on this widgetset the
    client area equals the form width, so assigning them re-sizes the window at
    every start. The design size belongs to the .lfm. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormBenchServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardListenBox: TPanel;
    FCardListenAccent: TShape;
    FCardListenTitle: TLabel;
    FCardListenBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardCountBox: TPanel;
    FCardCountAccent: TShape;
    FCardCountTitle: TLabel;
    FCardCountBody: TPanel;
    FCapC0: TLabel;
    FValC0: TLabel;
    FCapC1: TLabel;
    FValC1: TLabel;
    FCapC2: TLabel;
    FValC2: TLabel;
    FCapC3: TLabel;
    FValC3: TLabel;
    FCapLast: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FCmds: Integer;
    FBytesIn: Int64;
    FBytesOut: Int64;
    FLastSeen: string;
    FLock: TCriticalSection;

    // rate sampling
    FLastCmds: Integer;
    FLastSampleTick: Cardinal;
    FRate: Double;

    /// Handles onto the counter cells the .lfm declares.
    FCapC: array[0..3] of TLabel;
    FValC: array[0..3] of TLabel;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshCounters;

    procedure TimerTick(Sender: TObject);

    procedure SrvPing(Sender: TPeerIO; InData: string; var OutData: string);
  public
  end;

var
  FormBenchServer: TFormBenchServer;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  // 152, not 138: the hint line sits at y=82 and needs room to breathe at the
  // bottom of the body strip, otherwise the last line of text is clipped.
  CListenH = 152;
  CCountH = 170;
  CStatusH = 32;
  CListenPort = 9970;

procedure TFormBenchServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 延迟压测台 · 服务端（1410）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 620;

  FCapC[0] := FCapC0; FCapC[1] := FCapC1; FCapC[2] := FCapC2; FCapC[3] := FCapC3;
  FValC[0] := FValC0; FValC[1] := FValC1; FValC[2] := FValC2; FValC[3] := FValC3;

  FLock := TCriticalSection.Create;
  FLastSeen := '－';
  FSrv := TPhysicsServer.Create;
  FSrv.RegisterConsole('bench/ping').OnExecute := SrvPing;

  FTimer := TTimer.Create(Self);
  { This pair measures latency, so the pump has to run finer than the number it
  prints. At 30 ms the timer alone would add up to 30 ms to every sample and the
  report would describe the timer, not the transport. }
  FTimer.Interval := 5;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪，等待启动监听。');
end;

procedure TFormBenchServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  FreeAndNil(FLock);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FSrv := nil;
    end;
end;

procedure TFormBenchServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormBenchServer.DoLayout;
var
  W, H, y, cw, i, colW: Integer;
begin
  if not FUiReady then
    Exit;
  if (FHeader = nil) or (FCardLogBox = nil) then
    Exit;
  W := ClientWidth;
  H := ClientHeight;

  FHeader.SetBounds(0, 0, W, CHeaderH);
  FBadge.Left := W - 24 - FBadge.Width;

  y := CHeaderH + CGap;
  cw := W - 2 * CMargin;

  FCardListenBox.SetBounds(CMargin, y, cw, CListenH);
  FitCardPanel(FCardListenBox, FCardListenBody);
  Inc(y, CListenH + CGap);

  FCardCountBox.SetBounds(CMargin, y, cw, CCountH);
  FitCardPanel(FCardCountBox, FCardCountBody);
  colW := (cw - 40) div 4;
  for i := 0 to 3 do
    begin
      FCapC[i].SetBounds(i * colW, 6, colW - 8, 18);
      FValC[i].SetBounds(i * colW, 26, colW - 8, 32);
    end;
  FCapLast.SetBounds(0, 66, FCardCountBody.ClientWidth, 20);
  Inc(y, CCountH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormBenchServer.RefreshCounters;
var
  cmds: Integer;
  nowTick, elapsed: Cardinal;
  seen: string;
begin
  cmds := TInterlocked.CompareExchange(FCmds, 0, 0);
  FValC[0].Caption := IntToStr(cmds);
  FValC[2].Caption := FmtBytes(TInterlocked.CompareExchange(FBytesIn, 0, 0));
  FValC[3].Caption := FmtBytes(TInterlocked.CompareExchange(FBytesOut, 0, 0));

  nowTick := GetTickCount;
  elapsed := nowTick - FLastSampleTick;
  if elapsed >= 300 then
    begin
      if cmds >= FLastCmds then
        FRate := (cmds - FLastCmds) * 1000 / elapsed
      else
        FRate := 0;
      FLastCmds := cmds;
      FLastSampleTick := nowTick;
    end;
  FValC[1].Caption := Format('%.0f 条/秒', [FRate]);

  FLock.Enter;
  try
    seen := FLastSeen;
  finally
    FLock.Leave;
  end;
  FCapLast.Caption := '最近一条：' + seen;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormBenchServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      { Both queues: the console answer is handed back through synchronize. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 100 then
    begin
      FLastUiTick := nowTick;
      RefreshCounters;
    end;
end;

procedure TFormBenchServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CListenPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;
  if not FSrv.StartService(Trim(FEdHost.Text), Word(port)) then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('监听失败，端口 %d 可能被占用', [port]);
      FState.Font.Color := clBad;
      FLog.Post(Format('监听失败：端口 %d 无法绑定', [port]));
      Exit;
    end;
  FRunning := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d，回声命令已注册', [Trim(FEdHost.Text), port]));
end;

procedure TFormBenchServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
end;

procedure TFormBenchServer.SrvPing(Sender: TPeerIO; InData: string;
  var OutData: string);
var
  n: Integer;
begin
  n := TInterlocked.Increment(FCmds);
  TInterlocked.Add(FBytesIn, Length(InData));
  OutData := InData;
  TInterlocked.Add(FBytesOut, Length(OutData));

  FLock.Enter;
  try
    FLastSeen := InData;
  finally
    FLock.Leave;
  end;

  // Only every 50th line is written: 200 echoes would otherwise scroll the log
  // past the reader and hide the fact that anything happened at all.
  if n mod 50 = 0 then
    FLog.Post(Format('已回声 %d 条，最近一条：%s', [n, InData]));
end;

end.

