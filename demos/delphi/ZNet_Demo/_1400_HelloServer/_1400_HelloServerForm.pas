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
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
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

{$R *.dfm}

const
  CListenPort = 9820;

{ ---------------------------------------------------------------- lifecycle }

procedure TFormHelloServer.FormCreate(Sender: TObject);
begin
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
  if FSrv <> nil then
    begin
      if FRunning then
        begin
          FSrv.StopService;
          FRunning := False;
        end;
      { Measured, not assumed: D:\Temp\probe\DisposeProbe.exe disposes a
        listening server in ~200 ms and DisposeProbe2.exe does the same with a
        peer still attached (~218 ms). The old note claiming it hangs was wrong;
        leaking it left IO threads running past VCL teardown. }
      DisposeObject(FSrv);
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
procedure TFormHelloServer.PostLog(const S: string);
begin
  if FClosing then
    Exit;
  if GetCurrentThreadId = MainThreadID then
    AddLog(S)
  else
    TThread.Queue(nil,
      procedure
      begin
        AddLog(S);
      end);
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
  // Progress drives the protocol, CheckThread drains work posted back by the
  // CrossSocket IO threads; without the second call the big-stream fragments
  // complete silently and never reach the handler.
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThread;
    end;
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
  // A typo in the port box used to be replaced by 9820 without a word, while
  // the box kept the typo on screen. Refuse the click and point at the field.
  if not TryStrToInt(Trim(edPort.Text), port) then
    begin
      lblState.Caption := '端口要填 1~65535 的数字';
      lblState.Font.Color := clBad;
      edPort.SetFocus;
      edPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      lblState.Caption := '端口超出 1~65535';
      lblState.Font.Color := clBad;
      edPort.SetFocus;
      edPort.SelectAll;
      Exit;
    end;
  if Trim(edHost.Text) = '' then
    begin
      lblState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      lblState.Font.Color := clBad;
      edHost.SetFocus;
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
  // Lock the two inputs while the listener holds the port: an editable box next
  // to a running server says "you can change this now", and nothing happens.
  edHost.Text := Trim(edHost.Text);
  edPort.Text := IntToStr(port);
  edHost.Enabled := False;
  edPort.Enabled := False;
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
  edHost.Enabled := True;
  edPort.Enabled := True;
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
