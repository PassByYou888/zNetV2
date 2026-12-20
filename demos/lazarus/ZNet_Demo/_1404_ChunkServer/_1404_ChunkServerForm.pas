{$mode delphi}{$H+}
unit _1404_ChunkServerForm;

{ 1404 - big-stream receiving bench, SERVER side.

  The first pair proves that a big stream arrives. This pair shows *how* it
  arrives: the handler fires once per fragment, so the progress bar, the
  fragment counter and the throughput are all driven by real callbacks, not by
  a timer pretending to know where the transfer is.

  Threading: every fragment callback runs on an IO thread. Counters go through
  TInterlocked and the UI only reads them from the timer, so nothing here
  touches an LCL control from a foreign thread.

  Port notes (Lazarus/FPC):
  - TPhysicsServer instead of the TPhysicsServer alias, same reason as
    1400/1402: the FPC CrossSocket backend cannot complete a ZNet handshake on
    this build (see _PORT_STATUS.md, "transport backend").
  - The progress meter is a TPaintBox that lives in the .lfm, not a control
    built in code: the form must be editable in the designer.
  - The timer pumps CheckThreadSynchronize, not only CheckThread, because the
    transport hands received bytes back through the shared synchronize queue. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormChunkServer = class(TForm)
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
    FCardLiveBox: TPanel;
    FCardLiveAccent: TShape;
    FCardLiveTitle: TLabel;
    FCardLiveBody: TPanel;
    FCapLive: TLabel;
    FLiveRight: TLabel;
    FCapDone: TLabel;
    FCapRate: TLabel;
    FCapFrag: TLabel;
    FMeter: TPaintBox;
    FCardSumBox: TPanel;
    FCardSumAccent: TShape;
    FCardSumTitle: TLabel;
    FCardSumBody: TPanel;
    FCapSum1: TLabel;
    FCapSum2: TLabel;
    FCapSum3: TLabel;
    FValSum1: TLabel;
    FValSum2: TLabel;
    FValSum3: TLabel;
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
    procedure MeterPaint(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    // live transfer state, written from IO threads
    FTotal: Int64;
    FDone: Int64;
    FFrags: Integer;
    FLastFrag: Int64;
    FStreamTick: Cardinal;

    // totals over the whole session
    FStreams: Integer;
    FBytesAll: Int64;
    FFragsAll: Integer;
    // Fragment count of the transfer that just finished. FFrags is reset to 0
    // on completion, and without keeping the last value the card would read
    // "100% received / 0 fragments", which contradicts itself.
    FLastFragsDone: Integer;

    // throughput sampling on the UI thread
    FLastDone: Int64;
    FLastSampleTick: Cardinal;
    FRate: Double;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshLive;

    procedure TimerTick(Sender: TObject);

    procedure SrvBigStream(Sender: TPeerIO; InData: TCore_Stream;
      BigStreamTotal, BigStreamCompleteSize: Int64);
  public
  end;

var
  FormChunkServer: TFormChunkServer;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  // 152, not 138: the hint line sits at y=82 and needs room to breathe at the
  // bottom of the body strip, otherwise the last line of text is clipped.
  CListenH = 152;
  CLiveH = 196;
  CSumH = 112;
  CStatusH = 32;
  CListenPort = 9940;

procedure TFormChunkServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 大流分片监视台 · 服务端（1404）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  // No ClientWidth/ClientHeight here on purpose. The .lfm already carries the
  // design size, and assigning the client size inside OnCreate made LCL open
  // this window at 1920x1189 instead of 1120x780 (measured, see _PORT_STATUS.md
  // trap 9). The designer owns the size; the form only lays out its children.
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 660;

  // The meter is painted, not a progress bar control: a themed progress bar
  // brings its own gradient and ignores the palette of this product line.
  // TPaintBox, not TPanel: TPanel has no OnPaint and its Canvas is protected.
  // It is a designer child of FCardLiveBody, so it only needs its handler here.

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterBigStream('demo/chunk').OnExecute := SrvBigStream;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪，等待启动监听。');
end;

procedure TFormChunkServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FSrv := nil;
    end;
end;

procedure TFormChunkServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormChunkServer.DoLayout;
var
  W, H, y, cw, colW, i: Integer;
  caps, vals: array[0..2] of TLabel;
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

  FCardLiveBox.SetBounds(CMargin, y, cw, CLiveH);
  FitCardPanel(FCardLiveBox, FCardLiveBody);
  // The meter spans the live card instead of a fixed 600 px, so widening the
  // window widens the bar rather than stranding it on the left.
  FMeter.SetBounds(0, 36, FCardLiveBody.ClientWidth, 22);
  FLiveRight.SetBounds(FCardLiveBody.ClientWidth - 300, 8, 300, 20);
  Inc(y, CLiveH + CGap);

  FCardSumBox.SetBounds(CMargin, y, cw, CSumH);
  FitCardPanel(FCardSumBox, FCardSumBody);
  Inc(y, CSumH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;

  caps[0] := FCapSum1; caps[1] := FCapSum2; caps[2] := FCapSum3;
  vals[0] := FValSum1; vals[1] := FValSum2; vals[2] := FValSum3;
  colW := (cw - 40) div 3;
  for i := 0 to 2 do
    begin
      caps[i].SetBounds(i * colW, 6, colW - 8, 18);
      vals[i].SetBounds(i * colW, 26, colW - 8, 32);
    end;
end;

procedure TFormChunkServer.MeterPaint(Sender: TObject);
var
  ratio: Double;
  total: Int64;
begin
  total := TInterlocked.CompareExchange(FTotal, 0, 0);
  if total > 0 then
    ratio := TInterlocked.CompareExchange(FDone, 0, 0) / total
  else
    ratio := 0;
  DrawMeter(FMeter.Canvas, Rect(0, 0, FMeter.ClientWidth, FMeter.ClientHeight),
    ratio, clOk, clPanelTint, 10);
end;

procedure TFormChunkServer.RefreshLive;
var
  total, done_: Int64;
  frags: Integer;
  nowTick, elapsed: Cardinal;
begin
  total := TInterlocked.CompareExchange(FTotal, 0, 0);
  done_ := TInterlocked.CompareExchange(FDone, 0, 0);
  frags := TInterlocked.CompareExchange(FFrags, 0, 0);

  if total > 0 then
    begin
      if done_ >= total then
        FCapLive.Caption := Format('已接收完 %s', [FmtBytes(total)])
      else
        FCapLive.Caption := Format('正在接收 %s', [FmtBytes(total)]);
    end
  else
    FCapLive.Caption := '等待数据流';
  // Once a transfer completes FFrags drops back to 0; show the finishing count
  // instead so the header never reads "100% received / 0 fragments".
  if (frags = 0) and (done_ > 0) and (done_ >= total) then
    frags := TInterlocked.CompareExchange(FLastFragsDone, 0, 0);
  FLiveRight.Caption := Format('分片 %d 次', [frags]);
  FCapDone.Caption := Format('已接收 %s / 共 %s', [FmtBytes(done_), FmtBytes(total)]);
  FCapFrag.Caption := Format('最近分片 %s　·　分片计数即回调次数，不是估算值',
    [FmtBytes(TInterlocked.CompareExchange(FLastFrag, 0, 0))]);

  // Throughput is sampled on the UI thread from the counter delta; sampling in
  // the handler would divide by a moving window and read far too high.
  nowTick := GetTickCount;
  elapsed := nowTick - FLastSampleTick;
  if elapsed >= 300 then
    begin
      if done_ >= FLastDone then
        FRate := (done_ - FLastDone) * 1000 / elapsed
      else
        FRate := 0;
      FLastDone := done_;
      FLastSampleTick := nowTick;
    end;
  FCapRate.Caption := '吞吐 ' + FmtRate(FRate) + '（近 0.3 秒采样，传输结束后归零）';

  FValSum1.Caption := IntToStr(TInterlocked.CompareExchange(FStreams, 0, 0));
  FValSum2.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesAll, 0, 0));
  FValSum3.Caption := IntToStr(TInterlocked.CompareExchange(FFragsAll, 0, 0));

  FMeter.Invalidate;
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormChunkServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  { Progress drives the protocol; CheckThreadSynchronize drains both the Z queue
    and the RTL synchronize queue. With only CheckThread the fragments the
    transport posted back never surface in the UI (same trap as 1400). }
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 100 then
    begin
      FLastUiTick := nowTick;
      RefreshLive;
    end;
end;

procedure TFormChunkServer.BtnStartClick(Sender: TObject);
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
  FBtnStop.Enabled := True;
  FLog.Post(Format('已开始监听 %s:%d，等待大流', [Trim(FEdHost.Text), port]));
end;

procedure TFormChunkServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FBtnStop.Enabled := False;
  FLog.Post('监听已停止');
end;

procedure TFormChunkServer.SrvBigStream(Sender: TPeerIO; InData: TCore_Stream;
  BigStreamTotal, BigStreamCompleteSize: Int64);
var
  frags: Integer;
begin
  // First fragment of a new transfer: reset the live view. Derived from the
  // counter instead of a flag because only the counter is atomic already.
  if TInterlocked.Increment(FFrags) = 1 then
    begin
      TInterlocked.Exchange(FDone, 0);
      FStreamTick := GetTickCount;
      FLog.Post(Format('新的大流开始：共 %s', [FmtBytes(BigStreamTotal)]));
    end;

  TInterlocked.Exchange(FTotal, BigStreamTotal);
  TInterlocked.Exchange(FDone, BigStreamCompleteSize);
  if InData <> nil then
    TInterlocked.Exchange(FLastFrag, InData.Size);
  TInterlocked.Increment(FFragsAll);

  if BigStreamCompleteSize >= BigStreamTotal then
    begin
      frags := TInterlocked.Exchange(FFrags, 0);
      TInterlocked.Exchange(FLastFragsDone, frags);
      TInterlocked.Increment(FStreams);
      TInterlocked.Add(FBytesAll, BigStreamTotal);
      FLog.Post(Format('大流收完，共 %s（分片 %d 次回调，耗时 %d ms）',
        [FmtBytes(BigStreamTotal), frags, GetTickCount - FStreamTick]));
    end;
end;

end.
