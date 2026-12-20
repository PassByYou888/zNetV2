unit _1404_ChunkServerForm;

{ 1404 - big-stream receiving bench, SERVER side.

  The first pair proves that a big stream arrives. This pair shows *how* it
  arrives: the handler fires once per fragment, so the progress bar, the
  fragment counter and the throughput are all driven by real callbacks, not by
  a timer pretending to know where the transfer is.

  Threading: every fragment callback runs on an IO thread. Counters go through
  TInterlocked and the UI only reads them from the timer, so nothing here
  touches a VCL control from a foreign thread. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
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
    // The transfer meter is a design-time control (see the .dfm): a control
    // created in code here would be invisible to the designer and could not be
    // dragged or inspected by whoever edits this window next.
    FMeter: TPaintBox;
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
    procedure MeterPaint(Sender: TObject);
    procedure RefreshLive;

    procedure TimerTick(Sender: TObject);

    procedure SrvBigStream(Sender: TPeerIO; InData: TCore_Stream;
      BigStreamTotal, BigStreamCompleteSize: Int64);
  public
  end;

var
  FormChunkServer: TFormChunkServer;

implementation

{$R *.dfm}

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
  ClientWidth := 1120;
  ClientHeight := 780;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 660;






  // ---- live card

  // The meter is painted, not a progress bar control: a themed progress bar
  // brings its own gradient and ignores the palette of this product line.
  // The box itself is declared in the .dfm; only its paint handler is wired
  // here, which keeps the geometry readable in the designer.
  FMeter.OnPaint := MeterPaint;


  // ---- session totals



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
  if FSrv <> nil then
    begin
      if FRunning then
        begin
          FSrv.StopService;
          FRunning := False;
        end;
      { Disposal is safe and measured: 200 ms with no peer, 218 ms with a peer
        still attached (D:\Temp\probe\DisposeProbe*.exe). The old comment that
        claimed it hangs was wrong, and leaking the service left its IO threads
        alive while the VCL was being torn down - the kind of thing that turns a
        clean close into an access violation on a slower machine. }
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(FLog);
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
  // The meter follows the body width through its akRight anchor; only the
  // right-aligned caption has to be placed, since it is pinned to that edge.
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
  // Progress drives the protocol, CheckThread drains the work the CrossSocket
  // IO threads post back; without the second call the fragments never surface.
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThread;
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
  // A port typed as text used to fall back to 9940 in silence: the box kept
  // saying "abc" while the server listened somewhere else. Say what is wrong
  // and put the caret back in the field instead.
  if not TryStrToInt(Trim(FEdPort.Text), port) then
    begin
      FState.Caption := '端口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口超出 1~65535';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if Trim(FEdHost.Text) = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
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
  // Lock the inputs and swap the buttons: a running listener must not look
  // editable, otherwise the next reader changes the port and sees nothing.
  FEdHost.Text := Trim(FEdHost.Text);
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d，等待大流', [Trim(FEdHost.Text), port]));
end;

procedure TFormChunkServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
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
