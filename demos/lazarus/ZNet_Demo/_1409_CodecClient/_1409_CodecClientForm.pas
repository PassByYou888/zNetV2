{$mode delphi}{$H+}
unit _1409_CodecClientForm;

{ 1409 - structured field codec bench, CLIENT side.

  Three buttons push three different TDFE shapes to the same stream command:
    order   string 订单号 + int64 数量 + double 金额 + bool 已付款
    sensor  string 设备名 + double 温度 + int64 采样时间戳
    note    string 标题 + string 正文 + int64 字数
  The receipt is a three field frame (text, field count, byte size) and the
  round trip time is measured from the moment the button was pressed.

  Port notes (Lazarus/FPC):
  - The Delphi original built the twelve row controls with NewLabel/NewButton in
    FormCreate. Here they are declared in the .lfm (FCapN0..2 / FCapF0..2 /
    FBtnS0..2 / FResR0..2) and only indexed from code, which is the whole point
    of the port: the designer owns the layout, the code owns the behaviour.
  - SendStreamCmdP with an anonymous method becomes SendStreamCmdM with a named
    method; the row index rides in Param1 instead of being captured.
  - TPhysicsClient instead of the CrossSocket class (the FPC CrossSocket
    backend cannot complete a ZNet handshake on this build).
  - AsyncConnectP becomes AsyncConnectM with the named method ConnState.
  - The receipt rows are staged under a lock and painted by the timer. The -M
    callback is documented to arrive synchronized, but staging costs nothing
    and removes the guess. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormCodecClient = class(TForm)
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
    FCardMsgBox: TPanel;
    FCardMsgAccent: TShape;
    FCardMsgTitle: TLabel;
    FCardMsgBody: TPanel;
    FCapN0: TLabel;
    FCapF0: TLabel;
    FBtnS0: TButton;
    FResR0: TLabel;
    FCapN1: TLabel;
    FCapF1: TLabel;
    FBtnS1: TButton;
    FResR1: TLabel;
    FCapN2: TLabel;
    FCapF2: TLabel;
    FBtnS2: TButton;
    FResR2: TLabel;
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
    procedure SendClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FSent: Integer;

    /// Handles onto the three rows the .lfm declares.
    FCapName: array[0..2] of TLabel;
    FCapFields: array[0..2] of TLabel;
    FBtnSend: array[0..2] of TButton;
    FResText: array[0..2] of TLabel;

    FLog: TLogPump;

    FLock: TCriticalSection;
    FRowText: array[0..2] of string;
    FRowColor: array[0..2] of TColor;
    FSentTick: array[0..2] of Cardinal;

    procedure DoLayout;
    procedure SetRow(const AIndex: Integer; const AText: string;
      const AColor: TColor);
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure ConnState(const State: Boolean);
    procedure StreamResult(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);

    procedure SendOrder;
    procedure SendSensor;
    procedure SendNote;
  public
  end;

var
  FormCodecClient: TFormCodecClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CRowH = 52;
  CMsgH = 42 + CRowH * 3 + 12;
  CStatusH = 32;
  CDefaultPort = 9960;

procedure TFormCodecClient.FormCreate(Sender: TObject);
const
  CNames: array[0..2] of string = ('订单报文', '传感器报文', '记事报文');
  CFields: array[0..2] of string =
    ('string 订单号 + int64 数量 + double 金额 + bool 已付款',
     'string 设备名 + double 温度 + int64 采样时间戳',
     'string 标题 + string 正文 + int64 字数');
  CCaptions: array[0..2] of string =
    ('发送 订单报文', '发送 传感器报文', '发送 记事报文');
var
  i: Integer;
begin
  Caption := 'ZNet 结构化字段编解码台 · 客户端（1409）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 920;
  Constraints.MinHeight := 660;

  FCapName[0] := FCapN0; FCapName[1] := FCapN1; FCapName[2] := FCapN2;
  FCapFields[0] := FCapF0; FCapFields[1] := FCapF1; FCapFields[2] := FCapF2;
  FBtnSend[0] := FBtnS0; FBtnSend[1] := FBtnS1; FBtnSend[2] := FBtnS2;
  FResText[0] := FResR0; FResText[1] := FResR1; FResText[2] := FResR2;

  FLock := TCriticalSection.Create;
  for i := 0 to 2 do
    begin
      // The designer sets the static text; asserting it here keeps the .lfm and
      // the arrays in agreement even if someone edits the form later.
      FCapName[i].Caption := CNames[i];
      FCapFields[i].Caption := CFields[i];
      FBtnSend[i].Caption := CCaptions[i];
      FBtnSend[i].Enabled := False;
      FRowText[i] := '待连接';
      FRowColor[i] := clIdle;
    end;

  FCli := TPhysicsClient.Create;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1408 服务端。');
end;

procedure TFormCodecClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  FreeAndNil(FLock);
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      { not disposed on purpose: DisposeObject on the client hangs the process on exit }
      FCli := nil;
    end;
end;

procedure TFormCodecClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormCodecClient.DoLayout;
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

  FCardMsgBox.SetBounds(CMargin, y, cw, CMsgH);
  FitCardPanel(FCardMsgBox, FCardMsgBody);
  // Only the receipt width stretches; the three rows keep the designer pitch so
  // the button column never wanders away from the label column.
  for i := 0 to 2 do
    FResText[i].Width := FCardMsgBody.ClientWidth - 592;
  Inc(y, CMsgH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormCodecClient.SetRow(const AIndex: Integer; const AText: string;
  const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex > 2) then
    Exit;
  FLock.Enter;
  try
    FRowText[AIndex] := AText;
    FRowColor[AIndex] := AColor;
  finally
    FLock.Leave;
  end;
end;

procedure TFormCodecClient.RefreshState;
var
  i: Integer;
  txt: array[0..2] of string;
  col: array[0..2] of TColor;
begin
  for i := 0 to 2 do
    FBtnSend[i].Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := not FLinked;

  FLock.Enter;
  try
    for i := 0 to 2 do
      begin
        txt[i] := FRowText[i];
        col[i] := FRowColor[i];
      end;
  finally
    FLock.Leave;
  end;
  for i := 0 to 2 do
    begin
      if FResText[i].Caption <> txt[i] then
        FResText[i].Caption := txt[i];
      if FResText[i].Font.Color <> col[i] then
        FResText[i].Font.Color := col[i];
    end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormCodecClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      { Both queues: the receipt travels back through the synchronize list. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  RefreshState;
end;

procedure TFormCodecClient.ConnState(const State: Boolean);
var
  host: string;
  port: Integer;
begin
  FLinked := State;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if State then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已连接 %s:%d', [host, port]);
      FState.Font.Color := clOk;
      FLog.Post(Format('连接成功 %s:%d', [host, port]));
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1408 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormCodecClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  host := Trim(FEdHost.Text);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  { 1408 listens on a single socket, so the three argument overload is the one
    for a plain client. }
  FCli.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormCodecClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开连接');
  RefreshState;
end;

procedure TFormCodecClient.SendClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  case TButton(Sender).Tag of
    0: SendOrder;
    1: SendSensor;
    2: SendNote;
  end;
end;

procedure TFormCodecClient.StreamResult(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData, Result_: TDFE);
var
  row: Integer;
  s1, s3: string;
  n: Int64;
  elapse: Cardinal;
begin
  // Param1 carries the row index the anonymous method used to capture, and the
  // send timestamp was parked next to it before the frame left.
  row := PtrInt(Param1);
  if (row < 0) or (row > 2) then
    Exit;
  elapse := GetTickCount - FSentTick[row];
  s1 := '';
  s3 := '';
  n := 0;
  if Result_.Count > 0 then
    s1 := Result_.Reader.ReadString;
  if Result_.Count > 0 then
    n := Result_.Reader.ReadInt64;
  if Result_.Count > 0 then
    s3 := Result_.Reader.ReadString;
  SetRow(row, Format('往返 %d ms · %s · %d 个字段 · %s', [elapse, s1, n, s3]), clOk);
  FLog.Post(Format('回执行 %d：%s（%d ms）', [row + 1, s1, elapse]));
end;

procedure TFormCodecClient.SendOrder;
var
  de: TDFE;
  no: string;
begin
  Inc(FSent);
  // Delphi's Format has no C-style zero flag; precision is what pads with zeros.
  no := Format('A-%.4d', [FSent]);
  FSentTick[0] := GetTickCount;
  de := TDFE.Create;
  de.WriteString('order');
  de.WriteString(no);
  de.WriteInt64(FSent * 3);
  de.WriteDouble(1299.5 + FSent);
  de.WriteBool(FSent mod 2 = 1);
  SetRow(0, '等待回执 ...', clWarn);
  { SendStreamCmdM consumes the frame even when the peer never answers, exactly
    like the SendStreamCmdP it replaces. }
  FCli.SendStreamCmdM('demo/dfe', de, Pointer(PtrInt(0)), nil, StreamResult);
  FLog.Post(Format('订单报文已发送：%s', [no]));
end;

procedure TFormCodecClient.SendSensor;
var
  de: TDFE;
  name: string;
  temp: Double;
begin
  Inc(FSent);
  name := Format('温度探头%d', [FSent mod 9 + 1]);
  temp := 21.5 + Random(800) / 100;
  FSentTick[1] := GetTickCount;
  de := TDFE.Create;
  de.WriteString('sensor');
  de.WriteString(name);
  de.WriteDouble(temp);
  de.WriteInt64(Int64(GetTickCount));
  SetRow(1, '等待回执 ...', clWarn);
  FCli.SendStreamCmdM('demo/dfe', de, Pointer(PtrInt(1)), nil, StreamResult);
  FLog.Post(Format('传感器报文已发送：%s %.2f 度', [name, temp]));
end;

procedure TFormCodecClient.SendNote;
var
  de: TDFE;
  body: string;
begin
  Inc(FSent);
  body := Format('第 %d 次巡检：链路正常，分片计数与回调次数一致。', [FSent]);
  FSentTick[2] := GetTickCount;
  de := TDFE.Create;
  de.WriteString('note');
  de.WriteString(Format('巡检记录 %d', [FSent]));
  de.WriteString(body);
  de.WriteInt64(Length(body));
  SetRow(2, '等待回执 ...', clWarn);
  FCli.SendStreamCmdM('demo/dfe', de, Pointer(PtrInt(2)), nil, StreamResult);
  FLog.Post(Format('记事报文已发送：正文 %d 字', [Length(body)]));
end;

end.

