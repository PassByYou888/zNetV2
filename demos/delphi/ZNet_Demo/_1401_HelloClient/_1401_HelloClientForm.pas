unit _1401_HelloClientForm;

{ 1401 - ZNet command bench, CLIENT side.

  The counterpart of the 1400 server. One row per command type, one button per
  row, so a presenter can fire each shape and watch the answer land without
  touching a console.

  Payload sizes are chosen on purpose: the big stream stays at 1.5 MB and the
  atomic block at 1 MB, the largest values proven to complete on this build.
  Pushing past that range wedges the transport, so the demo does not pretend
  it can. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormHelloClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardConnBox: TPanel;
    FCardConnAccent: TShape;
    FCardConnTitle: TLabel;
    FCardConnBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnConn: TButton;
    FBtnDisc: TButton;
    FDot: TShape;
    FState: TLabel;
    FCardCmdBox: TPanel;
    FCardCmdAccent: TShape;
    FCardCmdTitle: TLabel;
    FCardCmdBody: TPanel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    // Delphi CrossSocket client, not the Z.Net.PhysicsIO alias: on this compiler
  // the alias is the FPC backend, which on Win32 reaches "TCP established" and
  // then never finishes the ZNet handshake (see README, section 7, item 10).
  FCli: TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FLinked: Boolean;
    // True between the click and the answer. Without it a second click starts a
    // second handshake on the same client, and the two answers race.
    FConnecting: Boolean;
    FClosing: Boolean;
    FSentCount: Integer;



    FCapName: array[0..5] of TLabel;
    FCapDesc: array[0..5] of TLabel;
    FBtnCmd: array[0..5] of TButton;
    FResText: array[0..5] of TLabel;



    procedure DoLayout;
    procedure AddLog(const S: string);
    procedure PostLog(const S: string);
    procedure SetRowResult(const AIndex: Integer; const AText: string;
      const AColor: TColor);
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure RowClick(Sender: TObject);
    /// Applies a connect result on the UI thread. The socket answers on its own
    /// worker thread, so this is never called from inside AsyncConnectP.
    procedure ApplyConnState(const AOk: Boolean; const AHost: string;
      const APort: Integer);
    procedure ResetRowResults;

    procedure SendEcho;
    procedure SendNotice;
    procedure SendStream;
    procedure SendSnap;
    procedure SendBigStream;
    procedure SendBlock;
  public
  end;

var
  FormHelloClient: TFormHelloClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
  CRowH = 44;
  CCmdRows = 6;
  // 42 for the title strip, 16 for the body bottom inset the Kit card adds:
  // any less and the last button row touches the card border.
  CCmdH = 42 + CRowH * CCmdRows + 16;
  CStatusH = 32;
  CDefaultPort = 9820;
  CBigSize = 1536 * 1024;
  CBlockSize = 1024 * 1024;

procedure TFormHelloClient.FormCreate(Sender: TObject);
const
  CNames: array[0..5] of string = (
    '普通应答', '单向通知', '数据流', '快照流', '大流', '原子块');
  CDescs: array[0..5] of string = (
    'console：发一句，等一句回复',
    'console notify：只发不等',
    'stream：结构化字段往返',
    'stream notify：结构化字段单向',
    'big stream：1.5 MB 分片上传',
    'complete buffer：1 MB 整块上传');
  // Distinct captions on purpose: six identical "send" buttons are
  // indistinguishable to assistive tools and to a reader glancing at the card.
  CBtnText: array[0..5] of string = (
    '发送应答', '发送通知', '发送数据流', '发送快照', '发送大流', '发送原子块');
var
  i, y: Integer;
begin
  Caption := 'ZNet 命令实验台 · 客户端（1401）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 780;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 660;


  // ---- connection card


  // ---- command card, one row per command type
  y := 4;
  for i := 0 to CCmdRows - 1 do
    begin
      FCapName[i] := NewLabel(Self, FCardCmdBody, CNames[i], 12, clInk, True);
      FCapName[i].AutoSize := False;
      FCapName[i].SetBounds(0, y + 8, 110, 22);

      FCapDesc[i] := NewLabel(Self, FCardCmdBody, CDescs[i], 11, clInkFaint);
      FCapDesc[i].AutoSize := False;
      FCapDesc[i].SetBounds(118, y + 9, 360, 20);

      FBtnCmd[i] := NewButton(Self, FCardCmdBody, CBtnText[i], RowClick, False);
      FBtnCmd[i].Tag := i;
      FBtnCmd[i].SetBounds(486, y + 3, 108, 32);
      FBtnCmd[i].Enabled := False;

      FResText[i] := NewLabel(Self, FCardCmdBody, '待连接', 11, clIdle);
      FResText[i].AutoSize := False;
      FResText[i].SetBounds(604, y + 9, 440, 20);

      Inc(y, CRowH);
    end;

  // ---- log card


  FCli := TZNet_Client_CrossSocket.Create;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  AddLog('客户端已就绪，请先启动 1400 服务端。');
end;

procedure TFormHelloClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
end;

procedure TFormHelloClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormHelloClient.DoLayout;
var
  W, H, y, cw, i: Integer;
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

  FCardConnBox.SetBounds(CMargin, y, cw, CConnH);
  FitCardPanel(FCardConnBox, FCardConnBody);
  Inc(y, CConnH + CGap);
  FCardCmdBox.SetBounds(CMargin, y, cw, CCmdH);
  FitCardPanel(FCardCmdBox, FCardCmdBody);
  // The result column takes whatever width is left of the button column, so a
  // wider window does not clip a long answer.
  for i := 0 to CCmdRows - 1 do
    if FResText[i] <> nil then
      FResText[i].Width := FCardCmdBody.ClientWidth - 604;
  Inc(y, CCmdH + CGap);
  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormHelloClient.AddLog(const S: string);
begin
  if FClosing or (FMemo = nil) then
    Exit;
  LogLine(FMemo, FmtClock + '  ' + S);
end;

procedure TFormHelloClient.PostLog(const S: string);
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

procedure TFormHelloClient.SetRowResult(const AIndex: Integer; const AText: string;
  const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex >= CCmdRows) or (FResText[AIndex] = nil) then
    Exit;
  if GetCurrentThreadId <> MainThreadID then
    begin
      TThread.Queue(nil,
        procedure
        begin
          SetRowResult(AIndex, AText, AColor);
        end);
      Exit;
    end;
  FResText[AIndex].Caption := AText;
  FResText[AIndex].Font.Color := AColor;
end;

procedure TFormHelloClient.RefreshState;
var
  i: Integer;
begin
  for i := 0 to CCmdRows - 1 do
    FBtnCmd[i].Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := (not FLinked) and (not FConnecting);
  FEdHost.Enabled := (not FLinked) and (not FConnecting);
  FEdPort.Enabled := (not FLinked) and (not FConnecting);
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

/// Put every answer column back to its idle sentence. Leaving old answers in
/// place after a disconnect reads as if the six commands had just been answered.
procedure TFormHelloClient.ResetRowResults;
var
  i: Integer;
begin
  for i := 0 to CCmdRows - 1 do
    SetRowResult(i, '待连接', clIdle);
end;

procedure TFormHelloClient.ApplyConnState(const AOk: Boolean;
  const AHost: string; const APort: Integer);
begin
  if FClosing then
    Exit;
  FConnecting := False;
  FLinked := AOk;
  if AOk then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已连接 %s:%d', [AHost, APort]);
      FState.Font.Color := clOk;
      PostLog(Format('连接成功 %s:%d', [AHost, APort]));
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1400 已开始监听';
      FState.Font.Color := clBad;
      PostLog(Format('连接失败 %s:%d（服务端没在听，或端口填错了）', [AHost, APort]));
      ResetRowResults;
    end;
  RefreshState;
end;

procedure TFormHelloClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked or FConnecting then
    Exit;
  // StrToIntDef here used to hide a typo: "982O" connected to 9820 and the box
  // kept the wrong text. Refuse instead, and leave the caret where the fix is.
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
  host := Trim(FEdHost.Text);
  if host = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);

  FConnecting := True;
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  RefreshState;
  FCli.AsyncConnectP(host, Word(port),
    procedure(const cState: Boolean)
    begin
      // Runs on the socket worker: hand the result to the UI thread.
      TThread.Queue(nil,
        procedure
        begin
          ApplyConnState(cState, host, port);
        end);
    end);
end;

procedure TFormHelloClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  PostLog('已断开连接');
  ResetRowResults;
  RefreshState;
end;

procedure TFormHelloClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      CheckThread;
      // CrossSocket delivers received bytes through the RTL synchronize queue,
      // which is not the Z.Core queue CheckThread drains.
      CheckSynchronize;
    end;
  RefreshState;
end;

procedure TFormHelloClient.RowClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  case TButton(Sender).Tag of
    0: SendEcho;
    1: SendNotice;
    2: SendStream;
    3: SendSnap;
    4: SendBigStream;
    5: SendBlock;
  end;
end;

{ ------------------------------------------------------------- the six }

procedure TFormHelloClient.SendEcho;
var
  payload: string;
  t0: Cardinal;
begin
  Inc(FSentCount);
  payload := Format('第 %d 次问候', [FSentCount]);
  t0 := GetTickCount;
  SetRowResult(0, '等待服务端回复 ...', clWarn);
  FCli.SendConsoleCmdP('demo/echo', payload,
    procedure(Sender: TPeerIO; Result_: string)
    begin
      SetRowResult(0, Format('%d ms · 回复：%s', [GetTickCount - t0, Result_]), clOk);
      PostLog('普通应答回复：' + Result_);
    end);
  PostLog('普通应答已发送：' + payload);
end;

procedure TFormHelloClient.SendNotice;
var
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('第 %d 次通知', [FSentCount]);
  FCli.SendConsoleNotifyCmd('demo/notify', payload);
  SetRowResult(1, '已发送，按设计不回复', clInkSoft);
  PostLog('单向通知已发送：' + payload);
end;

procedure TFormHelloClient.SendStream;
var
  de: TDFE;
  payload: string;
  t0: Cardinal;
begin
  Inc(FSentCount);
  payload := Format('流数据 %d', [FSentCount]);
  t0 := GetTickCount;
  de := TDFE.Create;
  de.WriteString(payload);
  de.WriteInt64(Int64(t0));
  SetRowResult(2, '等待数据流回复 ...', clWarn);
  // Ownership: SendStreamCmdP consumes the frame even if the peer never answers.
  FCli.SendStreamCmdP('demo/stream', de,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      s: string;
      stamp: Int64;
    begin
      s := '';
      stamp := 0;
      if Result_.Count > 0 then
        s := Result_.Reader.ReadString;
      if Result_.Count > 0 then
        stamp := Result_.Reader.ReadInt64;
      SetRowResult(2, Format('往返 %d ms · %s', [GetTickCount - t0, s]), clOk);
      PostLog(Format('数据流回复：%s（时间戳 %d）', [s, stamp]));
    end);
  PostLog('数据流已发送：' + payload);
end;

procedure TFormHelloClient.SendSnap;
var
  de: TDFE;
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('快照 %d', [FSentCount]);
  de := TDFE.Create;
  de.WriteString(payload);
  FCli.SendStreamNotifyCmd('demo/snap', de);
  SetRowResult(3, '已发送，按设计不回复', clInkSoft);
  PostLog('快照流已发送：' + payload);
end;

procedure TFormHelloClient.SendBigStream;
var
  ms: TMemoryStream;
  p: PInt64;
  i: Integer;
begin
  ms := TMemoryStream.Create;
  ms.SetSize(CBigSize);
  p := ms.Memory;
  for i := 1 to CBigSize div SizeOf(Int64) do
    begin
      p^ := Random(MaxInt);
      Inc(p);
    end;
  SetRowResult(4, Format('正在上传 %s ...', [FmtBytes(CBigSize)]), clWarn);
  PostLog(Format('大流上传开始：%s，md5=%s',
    [FmtBytes(CBigSize), umlMD5Char(ms.Memory, ms.Size).Text]));
  // DoneAutoFree = True: the transport owns the stream from here on.
  FCli.SendBigStream('demo/big', ms, True);
  SetRowResult(4, Format('%s 已交给传输层，服务端分片接收', [FmtBytes(CBigSize)]), clOk);
end;

procedure TFormHelloClient.SendBlock;
var
  buff: PByte;
  p: PInt64;
  i: Integer;
begin
  buff := GetMemory(CBlockSize);
  try
    p := PInt64(buff);
    for i := 1 to CBlockSize div SizeOf(Int64) do
      begin
        p^ := Random(MaxInt);
        Inc(p);
      end;
    SetRowResult(5, Format('正在上传 %s ...', [FmtBytes(CBlockSize)]), clWarn);
    PostLog(Format('原子块上传开始：%s，md5=%s',
      [FmtBytes(CBlockSize), umlMD5String(buff, CBlockSize).Text]));
    // FreeMemory becomes the transport's job after the send.
    FCli.SendCompleteBuffer('demo/block', buff, CBlockSize, True);
    buff := nil;
    SetRowResult(5, Format('%s 已整块提交', [FmtBytes(CBlockSize)]), clOk);
  finally
    if buff <> nil then
      FreeMemory(buff);
  end;
end;

end.
