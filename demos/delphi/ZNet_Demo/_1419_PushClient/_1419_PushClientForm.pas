unit _1419_PushClientForm;

{ 1419 - server-initiated push with receipts, CLIENT side.

  Nothing is sent until the server decides to push. Each notice is displayed and
  then, unless the operator unticks the box, confirmed on a separate command -
  which is what turns "the packet left the server" into "the reader got it". }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormPushClient = class(TForm)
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
    FHint: TLabel;
    FCardRecvBox: TPanel;
    FCardRecvAccent: TShape;
    FCardRecvTitle: TLabel;
    FCardRecvBody: TPanel;
    FCapS1: TLabel;
    FValS1: TLabel;
    FCapS2: TLabel;
    FValS2: TLabel;
    FChkAck: TCheckBox;
    FCapLast: TLabel;
    FCapTime: TLabel;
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
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FRecv: Integer;
    FAckSent: Integer;
    FLastText: string;
    FLastTime: string;
    FLock: TCriticalSection;




    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);

    procedure OnNotice(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormPushClient: TFormPushClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CRecvH = 200;
  CStatusH = 32;
  CDefaultPort = 10040;

procedure TFormPushClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 服务端推送台 · 客户端（1419）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 760;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 680;







  FLock := TCriticalSection.Create;
  FLastText := '－';
  FLastTime := '';

  FCli := TZNet_Client_CrossSocket.Create;
  FCli.RegisterConsoleNotify('demo/notice').OnExecute := OnNotice;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1418 服务端。');
end;

procedure TFormPushClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FCli <> nil then
    begin
      FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormPushClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormPushClient.DoLayout;
var
  W, H, y, cw: Integer;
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
  FHint.Width := FCardConnBody.ClientWidth - FHint.Left - 4;
  Inc(y, CConnH + CGap);

  FCardRecvBox.SetBounds(CMargin, y, cw, CRecvH);
  FitCardPanel(FCardRecvBox, FCardRecvBody);
  FCapLast.Width := FCardRecvBody.ClientWidth;
  FCapTime.Width := FCardRecvBody.ClientWidth;
  Inc(y, CRecvH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormPushClient.RefreshStat;
var
  r, a: Integer;
  lt, tm: string;
begin
  FLock.Enter;
  try
    r := FRecv;
    a := FAckSent;
    lt := FLastText;
    tm := FLastTime;
  finally
    FLock.Leave;
  end;
  FValS1.Caption := IntToStr(r);
  FValS2.Caption := IntToStr(a);
  FCapLast.Caption := '最近一条：' + lt;
  FCapTime.Caption := tm;

  FBtnConn.Enabled := not FLinked;
  FBtnDisc.Enabled := FLinked;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormPushClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      CheckThread;
  CheckSynchronize;
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormPushClient.BtnConnClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FLinked then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  FCli.AsyncConnectP(host, Word(port),
    procedure(const cState: Boolean)
    begin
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
          FState.Caption := '连接失败，请确认 1418 已开始监听';
          FState.Font.Color := clBad;
          FLog.Post('连接失败');
        end;
      RefreshStat;
    end);
end;

procedure TFormPushClient.BtnDiscClick(Sender: TObject);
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
  RefreshStat;
end;

procedure TFormPushClient.OnNotice(Sender: TPeerIO; InData: string);
var
  seg: TArray<string>;
  seq: Integer;
  text: string;
begin
  seg := InData.Split(['|']);
  seq := StrToIntDef(seg[0], 0);
  text := '';
  if Length(seg) > 1 then
    text := InData.Substring(Length(seg[0]) + 1);

  FLock.Enter;
  try
    Inc(FRecv);
    FLastText := Format('第 %d 条：%s', [seq, text]);
    FLastTime := Format('%s 收到', [FmtClock]);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('收到第 %d 条通知：%s', [seq, text]));

  if FChkAck.Checked then
    begin
      FCli.SendConsoleNotifyCmd('demo/ack', Format('%d|来自 1419', [seq]));
      FLock.Enter;
      try
        Inc(FAckSent);
      finally
        FLock.Leave;
      end;
    end
  else
    FLog.Post(Format('第 %d 条已收到，但按当前设置没有回执', [seq]));
end;

end.
