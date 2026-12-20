unit _1409_CodecClientForm;

{ 1409 - structured field codec bench, CLIENT side.

  Three payload shapes, one button each. Every field is written with its own
  type, so the server can rebuild the values without parsing anything and the
  answer comes back as a receipt naming what it actually received.

  The row text shows the round trip in milliseconds plus the server receipt, so
  a presenter can point at one row and see both the cost and the decoded shape. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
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
    FCli: TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FLinked: Boolean;
    // Guards against a second click while the first handshake is in flight.
    FConnecting: Boolean;
    FClosing: Boolean;
    FSent: Integer;



    FCapName: array[0..2] of TLabel;
    FCapFields: array[0..2] of TLabel;
    FBtnSend: array[0..2] of TButton;
    FResText: array[0..2] of TLabel;

    FLog: TLogPump;


    procedure DoLayout;
    procedure SetRow(const AIndex: Integer; const AText: string; const AColor: TColor);
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure SendClick(Sender: TObject);

    procedure SendOrder;
    procedure SendSensor;
    procedure SendNote;
  public
  end;

var
  FormCodecClient: TFormCodecClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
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
  CButtons: array[0..2] of string =
    ('发送 订单报文', '发送 传感器报文', '发送 记事报文');
var
  i, y: Integer;
begin
  Caption := 'ZNet 结构化字段编解码台 · 客户端（1409）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 760;
  Constraints.MinWidth := 920;
  Constraints.MinHeight := 660;




  y := 6;
  for i := 0 to 2 do
    begin
      FCapName[i] := NewLabel(Self, FCardMsgBody, CNames[i], 12, clInk, True);
      FCapName[i].AutoSize := False;
      FCapName[i].SetBounds(0, y + 2, 110, 22);

      FCapFields[i] := NewLabel(Self, FCardMsgBody, CFields[i], 11, clInkFaint);
      FCapFields[i].AutoSize := False;
      FCapFields[i].SetBounds(0, y + 24, 420, 20);

      FBtnSend[i] := NewButton(Self, FCardMsgBody, CButtons[i], SendClick, False);
      FBtnSend[i].Tag := i;
      FBtnSend[i].SetBounds(438, y + 4, 140, 34);
      FBtnSend[i].Enabled := False;

      FResText[i] := NewLabel(Self, FCardMsgBody, '待连接', 11, clIdle);
      FResText[i].AutoSize := False;
      FResText[i].SetBounds(592, y + 12, 460, 20);
      Inc(y, CRowH);
    end;



  FCli := TZNet_Client_CrossSocket.Create;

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
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      DisposeObject(FCli);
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
  if (AIndex < 0) or (AIndex > 2) or (FResText[AIndex] = nil) then
    Exit;
  // Callers are button clicks and P-callbacks that already run on the main
  // thread, so the caption is written directly.
  FResText[AIndex].Caption := AText;
  FResText[AIndex].Font.Color := AColor;
end;

procedure TFormCodecClient.RefreshState;
var
  i: Integer;
begin
  for i := 0 to 2 do
    FBtnSend[i].Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := (not FLinked) and (not FConnecting);
  // Freeze the address fields while they are in use.
  FEdHost.Enabled := (not FLinked) and (not FConnecting);
  FEdPort.Enabled := (not FLinked) and (not FConnecting);
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormCodecClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked or FConnecting then
    Exit;
  // Report a bad port instead of falling back to 9960 behind the user's back.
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
      // The answer arrives on the socket worker; apply it on the UI thread.
      TThread.Queue(nil,
        procedure
        begin
          if FClosing then
            Exit;
          FConnecting := False;
          FLinked := cState;
          if cState then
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
              FLog.Post('连接失败：请先启动 1408 并点击开始监听');
            end;
          RefreshState;
        end);
    end);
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

procedure TFormCodecClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      CheckThread;
  CheckSynchronize;
    end;
  FLog.Drain;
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

procedure TFormCodecClient.SendOrder;
var
  de: TDFE;
  t0: Cardinal;
  no: string;
begin
  Inc(FSent);
  // Delphi's Format has no C-style zero flag; precision is what pads with zeros.
  no := Format('A-%.4d', [FSent]);
  t0 := GetTickCount;
  de := TDFE.Create;
  de.WriteString('order');
  de.WriteString(no);
  de.WriteInt64(FSent * 3);
  de.WriteDouble(1299.5 + FSent);
  de.WriteBool(FSent mod 2 = 1);
  SetRow(0, '等待回执 ...', clWarn);
  // SendStreamCmdP consumes the frame even when the peer never answers.
  FCli.SendStreamCmdP('demo/dfe', de,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      s1, s3: string;
      n: Int64;
    begin
      s1 := '';
      s3 := '';
      n := 0;
      if Result_.Count > 0 then s1 := Result_.Reader.ReadString;
      if Result_.Count > 0 then n := Result_.Reader.ReadInt64;
      if Result_.Count > 0 then s3 := Result_.Reader.ReadString;
      SetRow(0, Format('往返 %d ms · %s · %d 个字段 · %s',
        [GetTickCount - t0, s1, n, s3]), clOk);
      FLog.Post(Format('订单报文 %s 回执：%s', [no, s1]));
    end);
  FLog.Post(Format('订单报文已发送：%s', [no]));
end;

procedure TFormCodecClient.SendSensor;
var
  de: TDFE;
  t0: Cardinal;
  name: string;
  temp: Double;
begin
  Inc(FSent);
  name := Format('温度探头%d', [FSent mod 9 + 1]);
  temp := 21.5 + Random(800) / 100;
  t0 := GetTickCount;
  de := TDFE.Create;
  de.WriteString('sensor');
  de.WriteString(name);
  de.WriteDouble(temp);
  de.WriteInt64(Int64(GetTickCount));
  SetRow(1, '等待回执 ...', clWarn);
  FCli.SendStreamCmdP('demo/dfe', de,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      s1, s3: string;
      n: Int64;
    begin
      s1 := '';
      s3 := '';
      n := 0;
      if Result_.Count > 0 then s1 := Result_.Reader.ReadString;
      if Result_.Count > 0 then n := Result_.Reader.ReadInt64;
      if Result_.Count > 0 then s3 := Result_.Reader.ReadString;
      SetRow(1, Format('往返 %d ms · %s · %d 个字段 · %s',
        [GetTickCount - t0, s1, n, s3]), clOk);
      FLog.Post(Format('传感器报文 %s 回执：%s', [name, s1]));
    end);
  FLog.Post(Format('传感器报文已发送：%s %.2f 度', [name, temp]));
end;

procedure TFormCodecClient.SendNote;
var
  de: TDFE;
  t0: Cardinal;
  body: string;
begin
  Inc(FSent);
  body := Format('第 %d 次巡检：链路正常，分片计数与回调次数一致。', [FSent]);
  t0 := GetTickCount;
  de := TDFE.Create;
  de.WriteString('note');
  de.WriteString(Format('巡检记录 %d', [FSent]));
  de.WriteString(body);
  de.WriteInt64(Length(body));
  SetRow(2, '等待回执 ...', clWarn);
  FCli.SendStreamCmdP('demo/dfe', de,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      s1, s3: string;
      n: Int64;
    begin
      s1 := '';
      s3 := '';
      n := 0;
      if Result_.Count > 0 then s1 := Result_.Reader.ReadString;
      if Result_.Count > 0 then n := Result_.Reader.ReadInt64;
      if Result_.Count > 0 then s3 := Result_.Reader.ReadString;
      SetRow(2, Format('往返 %d ms · %s · %d 个字段 · %s',
        [GetTickCount - t0, s1, n, s3]), clOk);
      FLog.Post(Format('记事报文 %d 回执：%s', [FSent, s1]));
    end);
  FLog.Post(Format('记事报文已发送：正文 %d 字', [Length(body)]));
end;

end.
