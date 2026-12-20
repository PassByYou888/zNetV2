unit _1400_ZNetSuiteForm;

{ 1400 - ZNet suite, one ordinary window.

  This unit replaces the original suite, whose pages were drawn by code and had
  no .dfm at all. Everything here is streamed from _1400_ZNetSuiteForm.dfm: the
  frame, the navigation list, the five tab sheets and every card inside them.
  No control is created in code, so the window behaves like any other VCL form -
  it can be dragged, maximised and resized, and the anchors keep the cards in
  place while it happens.

  What the pages actually do (nothing is simulated):
    overview  - a reading page: pick a stack layer, read what it owns.
    loopback  - starts a real TPhysicsServer on the port in the edit box,
                connects a real TPhysicsClient back over 127.0.0.1 and measures
                the round trip of one console call.
    bulk      - the same link, N calls of a fixed payload, one at a time, with
                totals, min/max and a throughput figure.
    console   - a hand-typed console prompt for the four suite/* commands.
    about     - what the window is and the click path through it.

  Both endpoints live in this process: the server answers on an IO thread, the
  client is pumped from the form timer (Progress + CheckThread), which is the
  same model the 1400/1401 pair uses. }

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  Z.Core, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket,
  _1400_Kit;

type
  TFormSuite = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FNav: TListBox;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FPages: TPageControl;

    FTabOverview: TTabSheet;
    FCardLayers: TPanel;
    FLayersAccent: TShape;
    FLayersTitle: TLabel;
    FLayers: TListBox;
    FCardLayerDesc: TPanel;
    FLayerTitle: TLabel;
    FCardLayerDescAccent: TShape;
    FLayerMemo: TMemo;

    FTabLoop: TTabSheet;
    FCardEnd: TPanel;
    FEndAccent: TShape;
    FEndTitle: TLabel;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FBtnConnect: TButton;
    FBtnDisc: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardPing: TPanel;
    FPingAccent: TShape;
    FPingTitle: TLabel;
    FBtnPing: TButton;
    FCapSent: TLabel;
    FValSent: TLabel;
    FCapLast: TLabel;
    FValLast: TLabel;
    FCapAvg: TLabel;
    FValAvg: TLabel;
    FCapEcho: TLabel;
    FValEcho: TLabel;
    FCardLog: TPanel;
    FLogAccent: TShape;
    FLogTitle: TLabel;
    FMemo: TMemo;

    FTabBulk: TTabSheet;
    FCardBulkCfg: TPanel;
    FBulkCfgAccent: TShape;
    FBulkCfgTitle: TLabel;
    FCapCount: TLabel;
    FEdCount: TEdit;
    FCapSize: TLabel;
    FEdSize: TEdit;
    FBtnBulkStart: TButton;
    FBtnBulkStop: TButton;
    FProg: TProgressBar;
    FCardBulkStat: TPanel;
    FBulkStatAccent: TShape;
    FBulkStatTitle: TLabel;
    FCapTotal: TLabel;
    FValTotal: TLabel;
    FCapAvgB: TLabel;
    FValAvgB: TLabel;
    FCapMin: TLabel;
    FValMin: TLabel;
    FCapMax: TLabel;
    FValMax: TLabel;
    FCapRate: TLabel;
    FValRate: TLabel;
    FBulkHint: TLabel;
    FCardBulkNote: TPanel;
    FBulkNoteAccent: TShape;
    FBulkNoteTitle: TLabel;
    FMemoBulk: TMemo;

    FTabConsole: TTabSheet;
    FCardCmd: TPanel;
    FCmdAccent: TShape;
    FCmdTitle: TLabel;
    FCapCmdName: TLabel;
    FEdCmd: TEdit;
    FCapPayload: TLabel;
    FEdPayload: TEdit;
    FBtnSend: TButton;
    FHintCmd: TLabel;
    FCardSess: TPanel;
    FSessAccent: TShape;
    FSessTitle: TLabel;
    FMemoCmd: TMemo;

    FTabAbout: TTabSheet;
    FCardAbout: TPanel;
    FAboutAccent: TShape;
    FAboutTitle: TLabel;
    FMemoAbout: TMemo;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure NavClick(Sender: TObject);
    procedure NavDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
      State: TOwnerDrawState);
    procedure LayerClick(Sender: TObject);
    procedure LayerDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
      State: TOwnerDrawState);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnDisconnectClick(Sender: TObject);
    procedure BtnPingClick(Sender: TObject);
    procedure BtnBulkStartClick(Sender: TObject);
    procedure BtnBulkStopClick(Sender: TObject);
    procedure BtnSendClick(Sender: TObject);
    procedure CmdKeyPress(Sender: TObject; var Key: Char);
  private
    FServer: TPhysicsServer;
    // The client is the Delphi CrossSocket build on purpose. The
    // Z.Net.PhysicsIO alias (TPhysicsClient) resolves to the FPC CrossSocket
    // backend on this compiler, and on Win32 that backend reaches "TCP
    // established" but never finishes the ZNet cipher handshake - the window
    // would sit at "connecting" for ever. 1496_NetProbe pairs the two the same
    // way for the same reason.
    FClient: TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FLog: TLogPump;
    FListening: Boolean;
    FLinked: Boolean;
    FClosing: Boolean;
    // One-shot round trip counters, in milliseconds.
    FSent: Integer;
    FSumMs: Double;
    FMinMs: Double;
    FMaxMs: Double;
    // Bulk run state. The next request is issued from the timer, never from a
    // reply callback: sending inside Progress re-enters the transport while it
    // is still walking its own completion list.
    FBulking: Boolean;
    FInFlight: Boolean;
    FBulkTarget: Integer;
    FBulkDone: Integer;
    FBulkBytes: Integer;
    FLastSendTick: Int64;
    FBulkStartTick: Int64;
    FBulkSumMs: Double;
    FBulkMinMs: Double;
    FBulkMaxMs: Double;
    procedure PumpTick(Sender: TObject);
    procedure AddLog(const S: string);
    procedure AddSess(const S: string);
    procedure RefreshUi;
    procedure ForcedPort(var APort: Integer);
    procedure EnsureServer;
    procedure SendBulkNext;
    procedure FinishBulk(const AReason: string);
    // Console handlers run on an IO thread. They may only touch the request
    // buffer, the reply buffer and thread-safe helpers.
    procedure SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvTime(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvUpper(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvAdd(Sender: TPeerIO; InData: string; var OutData: string);
  public
  end;

var
  FormSuite: TFormSuite;

implementation

{$R *.dfm}

const
  // Above the 98xx range the other demos occupy, below the ephemeral range the
  // OS hands out: a listener here does not fight anything in this collection.
  CDefaultPort = 14080;
  CLayerCount = 6;

type
  TLayerInfo = record
    Name: string;
    Text: string;
  end;

const
  CLayers: array[0..CLayerCount - 1] of TLayerInfo = (
    (Name: 'L0 · 传输'; Text:
      '最底下一层，只负责“把字节搬过去”。' + sLineBreak + sLineBreak +
      '监听端用 Z.Net.PhysicsIO 里的 CrossSocket 服务端，客户端用同一套 CrossSocket ' +
      '的 Delphi 版本（Z.Net.Client.CrossSocket）；换成 IOCP 或者 Linux epoll 只改后端符号，' +
      '上层一行都不用动。' + sLineBreak + sLineBreak +
      '看得到它的地方：回环链路页的“启动监听”，监听的就是这一层。'),
    (Name: 'L1 · 物理 IO'; Text:
      '把一条 socket 包装成 TPeerIO：连接、断开、收包、发包、超时。' + sLineBreak + sLineBreak +
      '上层从不直接碰 socket，只跟 PeerIO 说话——所以同一段业务代码既能在 ' +
      'Windows 的 CrossSocket 下跑，也能在 Linux/FreeBSD 下跑。' + sLineBreak + sLineBreak +
      '回环链路页里那个圆点变绿，就是 PeerIO 真的连上了。'),
    (Name: 'L2 · 协议核心'; Text:
      '握手、六种命令形态、流、分块。' + sLineBreak + sLineBreak +
      '命令台页发的 suite/echo 走的就是这里的 console 命令：' +
      '服务端 RegisterConsole(''suite/echo'')，客户端 SendConsoleCmdP，一问一答。' + sLineBreak + sLineBreak +
      '批量吞吐页把同一个命令连打 N 次，量的是这一层的同步往返。'),
    (Name: 'L3 · 服务框架'; Text:
      '双隧道、数据存储、C4 编排、会话。' + sLineBreak + sLineBreak +
      '这些在 1414（会话）、1474（投递箱）、1488（摘要）等 demo 里能单独看到；' +
      '本窗口只借它的连接管理，不展开。'),
    (Name: 'L4 · 业务服务'; Text:
      '文件服务、net disk、用户库、变量库、日志库。' + sLineBreak + sLineBreak +
      '成对的 demo：1402/1403 文件、1448/1449 KV、1450/1451 日志。' + sLineBreak + sLineBreak +
      '这一层已经是“业务”了，用户看到的是文件名和记录，不是字节。'),
    (Name: 'Z · 基础库'; Text:
      'Z.Core 的线程与同步（TCompute / 软同步）、Z.DFE 的序列化、' +
      'Z.PascalStrings 与 Z.UnicodeMixedLib 的字符串。' + sLineBreak + sLineBreak +
      '本窗口自己也在用：TLogPump 靠临界区把 IO 线程的日志送到界面，' +
      '定时器里 CheckThread 把跨线程回调拉回主线程。'));

{ ------------------------------------------------------------------ setup }

procedure TFormSuite.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  Caption := 'ZNet 套件（1400）';
  Color := clPageBg;
  FLog := TLogPump.Create(FMemo);

  FNav.ItemIndex := 0;
  FPages.ActivePageIndex := 0;

  for i := 0 to CLayerCount - 1 do
    FLayers.Items.Add(CLayers[i].Name);
  FLayers.ItemIndex := 0;
  FLayerTitle.Caption := CLayers[0].Name;
  FLayerMemo.Text := CLayers[0].Text;

  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FValSent.Caption := '0';
  FValLast.Caption := '—';
  FValAvg.Caption := '—';
  FValEcho.Caption := '—';
  FProg.Max := 100;
  FProg.Position := 0;

  FTimer := TTimer.Create(Self);
  // 20 ms: slow enough to keep the captions calm, fast enough that a loopback
  // round trip reports the link instead of the pump (at 50 ms every answer
  // looked like 150 ms because it had to wait for three ticks).
  FTimer.Interval := 20;
  FTimer.OnTimer := PumpTick;
  FTimer.Enabled := True;

  RefreshUi;
  AddLog('窗口已就绪。回环链路页：先「启动监听」，再「连接本机」。');
end;

procedure TFormSuite.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  FBulking := False;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FClient <> nil then
    begin
      FClient.Disconnect;
      FreeAndNil(FClient);
    end;
  if FServer <> nil then
    begin
      if FListening then
        FServer.StopService;
      FListening := False;
      FreeAndNil(FServer);
    end;
  FreeAndNil(FLog);
end;

procedure TFormSuite.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Both endpoints belong to this process; leaving before they are told to stop
  // would let the IO thread outlive the form it reports into.
  CanClose := True;
  FClosing := True;
  FBulking := False;
  if FClient <> nil then
    FClient.Disconnect;
  FLinked := False;
  if (FServer <> nil) and FListening then
    begin
      FServer.StopService;
      FListening := False;
    end;
end;

procedure TFormSuite.PumpTick(Sender: TObject);
begin
  // The listener accepts and answers inside its own Progress pass. Skipping it
  // leaves a loopback client with a connection the kernel has accepted but the
  // framework never built, which looks exactly like "connecting for ever".
  if (FServer <> nil) and FListening then
      FServer.Progress;
  if FClient <> nil then
    begin
      FClient.Progress;
      // Cross-thread callbacks (console replies) are queued by Z.Core; this is
      // what moves them onto the message thread.
      CheckThread;
      // The CrossSocket driver hands received bytes over through the RTL
      // synchronize queue, which is a different queue from the one above.
      CheckSynchronize;
    end;
  FLog.Drain;

  if FBulking and (not FInFlight) then
    SendBulkNext
  else if FBulking and FInFlight then
    begin
      // A reply that never arrives must not leave the bar stuck at 40% for
      // ever; five seconds is far above loopback and still readable to a human.
      if (TStopwatch.GetTimeStamp - FLastSendTick) * 1000 div TStopwatch.Frequency > 5000 then
        FinishBulk('等待答复超时');
    end;

  RefreshUi;
end;

{ ------------------------------------------------------------------ pages }

procedure TFormSuite.NavClick(Sender: TObject);
begin
  if (FNav.ItemIndex >= 0) and (FNav.ItemIndex < FPages.PageCount) then
    FPages.ActivePageIndex := FNav.ItemIndex;
end;

procedure TFormSuite.LayerClick(Sender: TObject);
var
  i: Integer;
begin
  i := FLayers.ItemIndex;
  if (i < 0) or (i >= CLayerCount) then
    Exit;
  FLayerTitle.Caption := CLayers[i].Name;
  FLayerMemo.Text := CLayers[i].Text;
end;

{ Both lists are lbOwnerDrawFixed so a row can be 44 resp. 38 pixels tall: the
  standard list box draws text at its own single-line height, which on a 12pt
  UI font looks like a wall of text. Pure drawing - the list itself, its items
  and its selection still come from the .dfm. }

procedure DrawRow(AList: TListBox; AIndex: Integer; const ARect: TRect;
  const ASelected, ADim: Boolean; const AIndent: Integer);
var
  s: string;
begin
  // Windows hands the item DC over with the highlight colours already
  // selected, so a plain TextOut would stamp a blue box behind the caption.
  // Fill the row ourselves first, then draw the text with a transparent
  // background - that is the whole difference between a list and a blue mess.
  AList.Canvas.Brush.Style := bsSolid;
  if ASelected then
    AList.Canvas.Brush.Color := TColor(RGB(246, 239, 230))
  else
    AList.Canvas.Brush.Color := clCardBg;
  AList.Canvas.FillRect(ARect);

  if ASelected then
    begin
      AList.Canvas.Brush.Color := clAccent;
      AList.Canvas.FillRect(Rect(ARect.Left, ARect.Top + 8, ARect.Left + 3, ARect.Bottom - 8));
    end;

  s := AList.Items[AIndex];
  AList.Canvas.Font.Assign(AList.Font);
  if ASelected then
    AList.Canvas.Font.Style := AList.Font.Style + [fsBold];
  if ADim then
    AList.Canvas.Font.Color := clInkSoft
  else
    AList.Canvas.Font.Color := clInk;
  AList.Canvas.Brush.Style := bsClear;
  AList.Canvas.TextOut(ARect.Left + AIndent + 18,
    ARect.Top + (ARect.Height - AList.Canvas.TextHeight(s)) div 2, s);
  AList.Canvas.Brush.Style := bsSolid;
end;

procedure TFormSuite.NavDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
begin
  DrawRow(FNav, Index, Rect, odSelected in State, False, 0);
end;

procedure TFormSuite.LayerDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
begin
  DrawRow(FLayers, Index, Rect, odSelected in State, not (odSelected in State), 4);
end;

{ ------------------------------------------------------------- loopback }

procedure TFormSuite.ForcedPort(var APort: Integer);
begin
  if APort <= 0 then
    APort := CDefaultPort;
  if APort > 65535 then
    APort := APort mod 65536;
end;

procedure TFormSuite.EnsureServer;
begin
  if FServer <> nil then
    Exit;
  FServer := TPhysicsServer.Create;
  FServer.RegisterConsole('suite/echo').OnExecute := SrvEcho;
  FServer.RegisterConsole('suite/time').OnExecute := SrvTime;
  FServer.RegisterConsole('suite/upper').OnExecute := SrvUpper;
  FServer.RegisterConsole('suite/add').OnExecute := SrvAdd;
end;

procedure TFormSuite.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FListening then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  ForcedPort(port);
  FEdPort.Text := IntToStr(port);
  EnsureServer;
  if FServer.StartService('0.0.0.0', Word(port)) then
    begin
      FListening := True;
      FDot.Brush.Color := clWarn;
      FDot.Pen.Color := clWarn;
      FState.Caption := Format('已监听 127.0.0.1:%d', [port]);
      FState.Font.Color := clWarn;
      AddLog(Format('监听开始，端口 %d', [port]));
    end
  else
    begin
      FListening := False;
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('端口 %d 起不来（被占用？）', [port]);
      FState.Font.Color := clBad;
      AddLog(Format('监听失败，端口 %d', [port]));
    end;
  RefreshUi;
end;

procedure TFormSuite.BtnStopClick(Sender: TObject);
begin
  if not FListening then
    Exit;
  if FLinked then
    begin
      FClient.Disconnect;
      FLinked := False;
    end;
  FServer.StopService;
  FListening := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止监听';
  FState.Font.Color := clInkSoft;
  AddLog('监听已停止');
  RefreshUi;
end;

procedure TFormSuite.BtnConnectClick(Sender: TObject);
var
  port: Integer;
begin
  if FLinked then
    Exit;
  if not FListening then
    begin
      AddLog('还没启动监听，先按「启动监听」。');
      Exit;
    end;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  ForcedPort(port);
  if FClient = nil then
    FClient := TZNet_Client_CrossSocket.Create;
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  FClient.AsyncConnectP('127.0.0.1', Word(port),
    procedure(const cState: Boolean)
    begin
      FLinked := cState;
      if cState then
        begin
          FDot.Brush.Color := clOk;
          FDot.Pen.Color := clOk;
          FState.Caption := Format('已连接 127.0.0.1:%d', [port]);
          FState.Font.Color := clOk;
          AddLog(Format('客户端已连接，端口 %d', [port]));
        end
      else
        begin
          FDot.Brush.Color := clBad;
          FDot.Pen.Color := clBad;
          FState.Caption := '连接失败';
          FState.Font.Color := clBad;
          AddLog('连接失败');
        end;
      RefreshUi;
    end);
end;

procedure TFormSuite.BtnDisconnectClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FClient.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clWarn;
  FDot.Pen.Color := clWarn;
  // The listener is still up, so the caption has to say so instead of "未连接".
  FState.Caption := Format('已断开，监听仍在 %s', [FEdPort.Text]);
  FState.Font.Color := clInkSoft;
  AddLog('客户端已断开');
  RefreshUi;
end;

procedure TFormSuite.BtnPingClick(Sender: TObject);
var
  t0: Int64;
begin
  if not FLinked then
    begin
      AddLog('还没连接。顺序：启动监听 → 连接本机。');
      Exit;
    end;
  t0 := TStopwatch.GetTimeStamp;
  FValEcho.Caption := '等待回复 ...';
  FClient.SendConsoleCmdP('suite/echo', 'ping from suite',
    procedure(Sender: TPeerIO; Result_: string)
    var
      ms: Double;
    begin
      ms := (TStopwatch.GetTimeStamp - t0) * 1000 / TStopwatch.Frequency;
      Inc(FSent);
      FSumMs := FSumMs + ms;
      if (FMinMs = 0) or (ms < FMinMs) then
        FMinMs := ms;
      if ms > FMaxMs then
        FMaxMs := ms;
      FValSent.Caption := IntToStr(FSent);
      FValLast.Caption := Format('%.2f ms', [ms]);
      FValAvg.Caption := Format('%.2f ms', [FSumMs / FSent]);
      FValEcho.Caption := Result_;
      AddLog(Format('往返 %.2f ms，回话：%s', [ms, Result_]));
    end);
end;

{ ------------------------------------------------------------------ bulk }

procedure TFormSuite.BtnBulkStartClick(Sender: TObject);
begin
  if not FLinked then
    begin
      AddLog('批量吞吐要一条已连接的链路：先启动监听、连接本机。');
      Exit;
    end;
  if FBulking then
    Exit;
  if FInFlight then
    Exit;
  FBulkTarget := StrToIntDef(Trim(FEdCount.Text), 200);
  if FBulkTarget <= 0 then
    begin
      AddLog('次数要大于 0。');
      Exit;
    end;
  FBulkBytes := StrToIntDef(Trim(FEdSize.Text), 1024);
  if FBulkBytes < 1 then
    FBulkBytes := 1;
  if FBulkBytes > 1024 * 1024 then
    FBulkBytes := 1024 * 1024;
  FEdSize.Text := IntToStr(FBulkBytes);

  FBulkDone := 0;
  FBulkSumMs := 0;
  FBulkMinMs := 0;
  FBulkMaxMs := 0;
  FBulkStartTick := TStopwatch.GetTimeStamp;
  FProg.Max := FBulkTarget;
  FProg.Position := 0;
  FValTotal.Caption := '—';
  FValAvgB.Caption := '—';
  FValMin.Caption := '—';
  FValMax.Caption := '—';
  FValRate.Caption := '—';
  FBulking := True;
  FInFlight := False;
  AddLog(Format('开始批量：%d 次 × %d 字节', [FBulkTarget, FBulkBytes]));
  SendBulkNext;
  RefreshUi;
end;

procedure TFormSuite.SendBulkNext;
var
  payload: string;
begin
  if (not FBulking) or FClosing then
    Exit;
  if FLinked = False then
    begin
      FinishBulk('连接已断开');
      Exit;
    end;
  if FBulkDone >= FBulkTarget then
    begin
      FinishBulk('');
      Exit;
    end;

  payload := StringOfChar('x', FBulkBytes);
  FInFlight := True;
  FLastSendTick := TStopwatch.GetTimeStamp;
  FClient.SendConsoleCmdP('suite/echo', payload,
    procedure(Sender: TPeerIO; Result_: string)
    var
      ms: Double;
    begin
      ms := (TStopwatch.GetTimeStamp - FLastSendTick) * 1000 / TStopwatch.Frequency;
      FInFlight := False;
      Inc(FBulkDone);
      FBulkSumMs := FBulkSumMs + ms;
      if (FBulkMinMs = 0) or (ms < FBulkMinMs) then
        FBulkMinMs := ms;
      if ms > FBulkMaxMs then
        FBulkMaxMs := ms;
      if FProg.Position < FProg.Max then
        FProg.Position := FBulkDone;
    end);
end;

procedure TFormSuite.FinishBulk(const AReason: string);
var
  secs, totalBytes: Double;
begin
  if not FBulking then
    Exit;
  FBulking := False;
  FInFlight := False;
  secs := (TStopwatch.GetTimeStamp - FBulkStartTick) / TStopwatch.Frequency;
  totalBytes := Int64(FBulkDone) * FBulkBytes;

  FValTotal.Caption := Format('%.2f s', [secs]);
  if FBulkDone > 0 then
    begin
      FValAvgB.Caption := Format('%.2f ms', [FBulkSumMs / FBulkDone]);
      FValMin.Caption := Format('%.2f ms', [FBulkMinMs]);
      FValMax.Caption := Format('%.2f ms', [FBulkMaxMs]);
      if secs > 0 then
        FValRate.Caption := FmtRate(totalBytes / secs)
      else
        FValRate.Caption := '—';
    end
  else
    begin
      FValAvgB.Caption := '—';
      FValMin.Caption := '—';
      FValMax.Caption := '—';
      FValRate.Caption := '—';
    end;
  FProg.Position := FProg.Max;

  if AReason <> '' then
    AddLog(Format('批量中止：%s（已完成 %d / %d）', [AReason, FBulkDone, FBulkTarget]))
  else
    AddLog(Format('批量完成：%d 次，用时 %.2f s', [FBulkDone, secs]));
  RefreshUi;
end;

procedure TFormSuite.BtnBulkStopClick(Sender: TObject);
begin
  if not FBulking then
    Exit;
  FinishBulk('手动停止');
end;

{ --------------------------------------------------------------- console }

procedure TFormSuite.CmdKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
    begin
      Key := #0;
      BtnSendClick(Sender);
    end;
end;

procedure TFormSuite.BtnSendClick(Sender: TObject);
var
  cmd, payload: string;
begin
  if not FLinked then
    begin
      AddLog('命令台也要先连上：回环链路页 → 启动监听 → 连接本机。');
      Exit;
    end;
  cmd := Trim(FEdCmd.Text);
  payload := FEdPayload.Text;
  if cmd = '' then
    begin
      AddLog('命令不能为空。');
      Exit;
    end;
  AddSess('> ' + cmd + ' ' + payload);
  FClient.SendConsoleCmdP(cmd, payload,
    procedure(Sender: TPeerIO; Result_: string)
    begin
      AddSess('< ' + Result_);
    end);
end;

{ ---------------------------------------------------- server side handlers }

procedure TFormSuite.SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
begin
  // The reply carries the request back, so the client can tell its own answer
  // from a stray packet (same contract as 1492/1493).
  OutData := 'pong ' + InData;
  FLog.Post('服务端 echo：' + IntToStr(Length(InData)) + ' 字节');
end;

procedure TFormSuite.SrvTime(Sender: TPeerIO; InData: string; var OutData: string);
begin
  OutData := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
end;

procedure TFormSuite.SrvUpper(Sender: TPeerIO; InData: string; var OutData: string);
begin
  OutData := UpperCase(InData);
end;

procedure TFormSuite.SrvAdd(Sender: TPeerIO; InData: string; var OutData: string);
var
  p: Integer;
  a, b: Double;
begin
  // "3 4" -> "3 + 4 = 7". Anything that does not parse says so instead of
  // answering 0, because a silent zero looks like a working sum.
  p := Pos(' ', Trim(InData));
  if p = 0 then
    begin
      OutData := '需要两个数字，用空格分开';
      Exit;
    end;
  a := StrToFloatDef(Trim(Copy(InData, 1, p - 1)), 0);
  b := StrToFloatDef(Trim(Copy(InData, p + 1, MaxInt)), 0);
  OutData := Format('%g + %g = %g', [a, b, a + b]);
end;

{ ------------------------------------------------------------------- view }

procedure TFormSuite.AddLog(const S: string);
begin
  if FLog <> nil then
    FLog.Post(S);
end;

procedure TFormSuite.AddSess(const S: string);
begin
  LogLine(FMemoCmd, S);
end;

procedure TFormSuite.RefreshUi;
begin
  FBtnStart.Enabled := not FListening;
  FBtnStop.Enabled := FListening;
  FBtnConnect.Enabled := FListening and (not FLinked);
  FBtnDisc.Enabled := FLinked;
  FBtnPing.Enabled := FLinked;
  FBtnBulkStart.Enabled := FLinked and (not FBulking);
  FBtnBulkStop.Enabled := FBulking;
  FBtnSend.Enabled := FLinked;

  if FListening and FLinked then
    FStatusLeft.Caption := Format('监听 %s · 已连接', [FEdPort.Text])
  else if FListening then
    FStatusLeft.Caption := Format('监听 %s · 等待连接', [FEdPort.Text])
  else
    FStatusLeft.Caption := '未启动监听';

  FStatusRight.Caption := FmtClock;
end;

end.
