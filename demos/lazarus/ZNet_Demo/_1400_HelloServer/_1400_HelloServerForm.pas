{$mode delphi}{$H+}
unit _1400_HelloServerForm;

{ 1400 - ZNet command bench, SERVER side.

  This is the first pair of the 1400 family: one standalone server executable
  and one standalone client executable, numbered 1400 and 1401. The pair exists
  to show the six command types a ZNet service can register, because everything
  higher in the stack - file service, net disk, user database - is built from
  exactly these six shapes:

    console          request / reply, text only
    console notify   one way, no answer expected
    stream           structured fields in, structured fields out
    stream notify    structured fields in, no answer
    big stream       fragmented payload, handler fires per fragment
    complete buffer  one atomic block, handler fires once

  Layout policy: the window is described in the .dfm, not built in code. Every
  panel, label, edit, button, shape and even the timer exists as a declared
  object; this unit only wires behaviour. Sizes live in the .dfm so the form
  can be opened in the IDE and read as a description of the screen; putting
  SetBounds calls back in here would hide the design from anyone editing it.

  Counter policy: the handlers run on IO threads, so every counter is touched
  through TInterlocked and every log line is marshalled to the main thread with
  TThread.Queue. UI updates read the counters on a timer instead of pushing from
  the handlers. }

interface

uses
  // LCL, not VCL. The unit set is the smallest one that still gives the form the
  // same classes it was designed with; Z.* is unchanged.
  SysUtils, Classes, SyncObjs, Types,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib, Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormHelloServer = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    lblBadge: TLabel;
    pnlListen: TPanel;
    pnlListenAccent: TPanel;
    lblListenTitle: TLabel;
    lblHostCap: TLabel;
    edHost: TEdit;
    lblPortCap: TLabel;
    edPort: TEdit;
    btnStart: TButton;
    btnStop: TButton;
    shpDot: TShape;
    lblState: TLabel;
    lblHint: TLabel;
    pnlCount: TPanel;
    pnlCountAccent: TPanel;
    lblCountTitle: TLabel;
    pnlCell1: TPanel;
    lblCapOnl: TLabel;
    lblValOnl: TLabel;
    pnlCell2: TPanel;
    lblCapCmd: TLabel;
    lblValCmd: TLabel;
    pnlCell3: TPanel;
    lblCapIn: TLabel;
    lblValIn: TLabel;
    pnlCell4: TPanel;
    lblCapOut: TLabel;
    lblValOut: TLabel;
    pnlLog: TPanel;
    pnlLogAccent: TPanel;
    lblLogTitle: TLabel;
    mmoLog: TMemo;
    pnlStatus: TPanel;
    lblStatusLeft: TLabel;
    lblStatusRight: TLabel;
    tmrUi: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure btnStartClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure tmrUiTimer(Sender: TObject);
  private
    FSrv: TPhysicsServer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;
    // Staging for lines produced on IO threads; drained by the UI timer.
    FLogPump: TLogPump;

    // counters, written from IO threads
    FCmdIn: Integer;
    FBytesIn: Int64;
    FBytesOut: Int64;
    // Real fragment count per big stream: reporting a constant here would be a
    // lie, since the transport decides how many fragments one payload becomes.
    FBigFrags: Integer;

    procedure FitCounterCells;
    procedure AddLog(const S: string);
    procedure PostLog(const S: string);
    procedure RefreshCounters;

    // six command handlers
    procedure SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvNotify(Sender: TPeerIO; InData: string);
    procedure SrvStream(Sender: TPeerIO; InData, OutData: TDFE);
    procedure SrvStreamNotify(Sender: TPeerIO; InData: TDFE);
    procedure SrvBigStream(Sender: TPeerIO; InData: TCore_Stream;
      BigStreamTotal, BigStreamCompleteSize: Int64);
    procedure SrvCompleteBuffer(Sender: TPeerIO; InData: PByte; DataSize: NativeInt);
  public
  end;

var
  FormHelloServer: TFormHelloServer;

implementation

{$R *.lfm}

const
  CListenPort = 9820;

{ ---------------------------------------------------------------- lifecycle }

procedure TFormHelloServer.FormCreate(Sender: TObject);
begin
  FLogPump := TLogPump.Create(mmoLog, 4096);
  FSrv := TPhysicsServer.Create;
  FSrv.RegisterConsole('demo/echo').OnExecute := SrvEcho;
  FSrv.RegisterConsoleNotify('demo/notify').OnExecute := SrvNotify;
  FSrv.RegisterStream('demo/stream').OnExecute := SrvStream;
  FSrv.RegisterStreamNotify('demo/snap').OnExecute := SrvStreamNotify;
  FSrv.RegisterBigStream('demo/big').OnExecute := SrvBigStream;
  FSrv.RegisterCompleteBuffer('demo/block').OnExecute := SrvCompleteBuffer;

  FitCounterCells;
  AddLog('服务端已就绪，等待启动监听。');
end;

procedure TFormHelloServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if tmrUi <> nil then
    tmrUi.Enabled := False;
  FreeAndNil(FLogPump);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FSrv := nil;
    end;
end;

procedure TFormHelloServer.FormResize(Sender: TObject);
begin
  FitCounterCells;
end;

/// The four counter cells are equal columns that follow the card width. This is
/// the only geometry decided at run time: percent widths cannot be written into
/// a .dfm because every object there carries absolute bounds.
///
/// The labels inside the cells are resized here too. They are AutoSize = False
/// with a fixed design width, so a narrower cell used to leave them sticking out
/// of the panel: at Constraints.MinWidth (900) the cell is 212 px while the
/// value label still claimed 220 - measured as right=28 in the resize audit.
procedure TFormHelloServer.FitCounterCells;
var
  w: Integer;
  text_w: Integer;
begin
  if (pnlCount = nil) or (pnlCell1 = nil) then
    Exit;
  w := (pnlCount.ClientWidth - pnlCountAccent.Width) div 4;
  if w < 120 then
    Exit;
  pnlCell1.Width := w;
  pnlCell2.Width := w;
  pnlCell3.Width := w;
  pnlCell4.Width := w;
  { Same padding on both sides, applied to caption and value rows alike. }
  text_w := w - lblCapOnl.Left - 12;
  if text_w < 40 then
      text_w := 40;
  lblCapOnl.Width := text_w;
  lblCapCmd.Width := text_w;
  lblCapIn.Width := text_w;
  lblCapOut.Width := text_w;
  lblValOnl.Width := text_w;
  lblValCmd.Width := text_w;
  lblValIn.Width := text_w;
  lblValOut.Width := text_w;
end;

{ ---------------------------------------------------------------- logging }

procedure TFormHelloServer.AddLog(const S: string);
begin
  if FClosing or (mmoLog = nil) then
    Exit;
  LogLine(mmoLog, FmtClock + '  ' + S);
end;

/// Handlers run on IO threads; the memo belongs to the main thread.
///
/// The line is staged, not pushed with TThread.Queue: FPC has no anonymous
/// methods, and even a method-pointer Queue would park the IO thread until the
/// main loop collects the request. TLogPump only takes a short lock, and the UI
/// timer moves the staged lines into the memo 33 times a second - faster than an
/// eye can follow and never a stall on the transport.
procedure TFormHelloServer.PostLog(const S: string);
begin
  if FClosing or (FLogPump = nil) then
    Exit;
  FLogPump.Post(S);
end;

{ ---------------------------------------------------------------- counters }

procedure TFormHelloServer.RefreshCounters;
begin
  lblValOnl.Caption := IntToStr(FSrv.Count);
  lblValCmd.Caption := IntToStr(TInterlocked.CompareExchange(FCmdIn, 0, 0));
  lblValIn.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesIn, 0, 0));
  lblValOut.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesOut, 0, 0));
  lblStatusRight.Caption := FmtClock;
end;

procedure TFormHelloServer.tmrUiTimer(Sender: TObject);
var
  nowTick: Cardinal;
begin
  // Progress drives the protocol. CheckThreadSynchronize (Z queue plus the RTL
  // synchronize queue) is what the transport needs: Synapse hands accepted
  // sockets and received bytes back through the shared queues, so pumping only
  // one of them leaves a connected client invisible to this side.
  //
  // Backend note: this port uses TPhysicsServer, not the TPhysicsServer
  // alias, because the FPC CrossSocket backend selected by Z.Define.inc cannot
  // finish a ZNet handshake on this build (proven with a synchronous probe:
  // TCP reaches ESTABLISHED, Connect returns False, server.Count stays 0).
  // See _PORT_STATUS.md, section "transport backend".
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThreadSynchronize(10);
    end;
  // Move whatever the IO threads staged into the memo. Doing it here, on the UI
  // tick, keeps every memo write on the main thread by construction.
  if FLogPump <> nil then
    FLogPump.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 200 then
    begin
      FLastUiTick := nowTick;
      RefreshCounters;
    end;
end;

{ ---------------------------------------------------------------- actions }

procedure TFormHelloServer.btnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  port := StrToIntDef(Trim(edPort.Text), CListenPort);
  if (port <= 0) or (port > 65535) then
    begin
      lblState.Caption := '端口不合法';
      lblState.Font.Color := clBad;
      Exit;
    end;
  if not FSrv.StartService(Trim(edHost.Text), Word(port)) then
    begin
      shpDot.Brush.Color := clBad;
      shpDot.Pen.Color := clBad;
      lblState.Caption := Format('监听失败，端口 %d 可能被占用', [port]);
      lblState.Font.Color := clBad;
      PostLog(Format('监听失败：端口 %d 无法绑定', [port]));
      Exit;
    end;
  FRunning := True;
  btnStart.Enabled := False;
  btnStop.Enabled := True;
  shpDot.Brush.Color := clOk;
  shpDot.Pen.Color := clOk;
  lblState.Caption := Format('监听中 %s:%d', [Trim(edHost.Text), port]);
  lblState.Font.Color := clOk;
  PostLog(Format('已开始监听 %s:%d，六种命令均已注册', [Trim(edHost.Text), port]));
end;

procedure TFormHelloServer.btnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  btnStart.Enabled := True;
  btnStop.Enabled := False;
  shpDot.Brush.Color := clIdle;
  shpDot.Pen.Color := clIdle;
  lblState.Caption := '已停止';
  lblState.Font.Color := clInkSoft;
  PostLog('监听已停止');
end;

{ ---------------------------------------------------------------- handlers }

procedure TFormHelloServer.SrvEcho(Sender: TPeerIO; InData: string;
  var OutData: string);
begin
  TInterlocked.Increment(FCmdIn);
  TInterlocked.Add(FBytesIn, Length(InData));
  OutData := '服务端回声：' + InData;
  TInterlocked.Add(FBytesOut, Length(OutData));
  PostLog(Format('回声请求来自 %s：%s', [Sender.GetPeerIP, InData]));
end;

procedure TFormHelloServer.SrvNotify(Sender: TPeerIO; InData: string);
begin
  TInterlocked.Increment(FCmdIn);
  TInterlocked.Add(FBytesIn, Length(InData));
  PostLog(Format('通知（无需应答）来自 %s：%s', [Sender.GetPeerIP, InData]));
end;

procedure TFormHelloServer.SrvStream(Sender: TPeerIO; InData, OutData: TDFE);
var
  s: string;
  stamp: Int64;
begin
  TInterlocked.Increment(FCmdIn);
  s := '';
  stamp := 0;
  if InData.Count > 0 then
    s := InData.Reader.ReadString;
  if InData.Count > 0 then
    stamp := InData.Reader.ReadInt64;
  TInterlocked.Add(FBytesIn, Length(s) + 8);

  OutData.WriteString('服务端处理：' + s);
  OutData.WriteInt64(stamp);
  TInterlocked.Add(FBytesOut, Length(s) + 8 + 16);
  PostLog(Format('数据流命令来自 %s：%s', [Sender.GetPeerIP, s]));
end;

procedure TFormHelloServer.SrvStreamNotify(Sender: TPeerIO; InData: TDFE);
var
  s: string;
begin
  TInterlocked.Increment(FCmdIn);
  s := '';
  if InData.Count > 0 then
    s := InData.Reader.ReadString;
  TInterlocked.Add(FBytesIn, Length(s));
  PostLog(Format('快照流（无需应答）来自 %s：%s', [Sender.GetPeerIP, s]));
end;

procedure TFormHelloServer.SrvBigStream(Sender: TPeerIO; InData: TCore_Stream;
  BigStreamTotal, BigStreamCompleteSize: Int64);
var
  frags: Integer;
begin
  // Fires once per fragment; only the last call reports completion, so that is
  // the only honest place to count the payload.
  TInterlocked.Increment(FBigFrags);
  if BigStreamCompleteSize >= BigStreamTotal then
    begin
      TInterlocked.Increment(FCmdIn);
      TInterlocked.Add(FBytesIn, BigStreamTotal);
      frags := TInterlocked.Exchange(FBigFrags, 0);
      PostLog(Format('大流收完，共 %s（分片 %d 次回调）',
        [FmtBytes(BigStreamTotal), frags]));
    end;
end;

procedure TFormHelloServer.SrvCompleteBuffer(Sender: TPeerIO; InData: PByte;
  DataSize: NativeInt);
begin
  TInterlocked.Increment(FCmdIn);
  TInterlocked.Add(FBytesIn, DataSize);
  PostLog(Format('原子块收到，共 %s', [FmtBytes(DataSize)]));
end;

end.
