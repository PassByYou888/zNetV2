{$mode delphi}{$H+}
unit _1417_StreamClientForm;

{ 1417 - telemetry subscription bench, CLIENT side.

  One frame every 50 ms, built from three sinusoids so the readouts on the other
  side visibly move. SendStreamNotifyCmd has no reply and no back pressure: the
  send call returns at once, which is exactly the property this demo is about.

  Port notes (Lazarus/FPC):
  - TPhysicsClient instead of the CrossSocket class (FPC CrossSocket
    backend cannot handshake on this build), AsyncConnectP becomes AsyncConnectM
    with the named method ConnState.
  - CheckThread plus CheckSynchronize become CheckThreadSynchronize.
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormStreamClient = class(TForm)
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
    FCardPushBox: TPanel;
    FCardPushAccent: TShape;
    FCardPushTitle: TLabel;
    FCardPushBody: TPanel;
    FBtnPush: TButton;
    FBtnHold: TButton;
    FDotPush: TShape;
    FPushState: TLabel;
    FCapS1: TLabel;
    FValS1: TLabel;
    FCapS2: TLabel;
    FValS2: TLabel;
    FCapLast: TLabel;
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
    procedure BtnPushClick(Sender: TObject);
    procedure BtnHoldClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FPushing: Boolean;
    FSeq: Int64;
    FSentBytes: Int64;
    FLastFrame: string;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure ConnState(const State: Boolean);
    procedure PushOneFrame;
  public
  end;

var
  FormStreamClient: TFormStreamClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CPushH = 214;
  CStatusH = 32;
  CDefaultPort = 10030;
  CPushInterval = 50;

procedure TFormStreamClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 遥测订阅台 · 客户端（1417）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 700;

  FCli := TPhysicsClient.Create;

  // The push interval doubles as the UI pump interval: a 50 ms frame rate needs
  // no finer tick than 50 ms, and one timer is easier to reason about.
  FTimer := TTimer.Create(Self);
  FTimer.Interval := CPushInterval;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1416 服务端。');
end;

procedure TFormStreamClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  FPushing := False;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      { not disposed on purpose: DisposeObject on the client hangs the process on exit }
      FCli := nil;
    end;
end;

procedure TFormStreamClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormStreamClient.DoLayout;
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

  FCardPushBox.SetBounds(CMargin, y, cw, CPushH);
  FitCardPanel(FCardPushBox, FCardPushBody);
  FCapLast.Width := FCardPushBody.ClientWidth;
  Inc(y, CPushH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormStreamClient.RefreshState;
begin
  FBtnConn.Enabled := not FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnPush.Enabled := FLinked and (not FPushing);
  FBtnHold.Enabled := FLinked and FPushing;

  FValS1.Caption := IntToStr(FSeq);
  FValS2.Caption := FmtBytes(FSentBytes);
  FCapLast.Caption := '最近一帧：' + FLastFrame;

  if FPushing then
    begin
      FDotPush.Brush.Color := clOk;
      FDotPush.Pen.Color := clOk;
      FPushState.Caption := Format('推送中 · 每 %d ms 一帧', [CPushInterval]);
      FPushState.Font.Color := clOk;
    end
  else
    begin
      FDotPush.Brush.Color := clIdle;
      FDotPush.Pen.Color := clIdle;
      FPushState.Caption := '未推送';
      FPushState.Font.Color := clInkSoft;
    end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormStreamClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      { Both queues: the connect answer and the protocol steps use synchronize. }
      CheckThreadSynchronize(10);
    end;
  if FPushing and FLinked then
    PushOneFrame;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshState;
    end;
end;

procedure TFormStreamClient.ConnState(const State: Boolean);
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
      FState.Caption := '连接失败，请确认 1416 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormStreamClient.PushOneFrame;
var
  de: TDFE;
  temp, press, flow, t: Double;
begin
  Inc(FSeq);
  t := FSeq / 20.0;
  // Sinusoids with different periods: the three readouts move visibly on screen
  // instead of sitting at a constant value.
  temp := 24.0 + 6.0 * Sin(t);
  press := 101.3 + 3.5 * Sin(t * 0.6 + 1.2);
  flow := 48.0 + 12.0 * Cos(t * 0.35);

  de := TDFE.Create;
  de.WriteString('telemetry');
  de.WriteInt64(FSeq);
  de.WriteDouble(temp);
  de.WriteDouble(press);
  de.WriteDouble(flow);
  de.WriteInt64(Int64(GetTickCount));

  Inc(FSentBytes, de.ComputeEncodeSize);
  FLastFrame := Format('第 %d 帧 · 温度 %.2f℃ 压力 %.2f kPa 流量 %.2f L/min',
    [FSeq, temp, press, flow]);

  FCli.SendStreamNotifyCmd('demo/telemetry', de);
end;

procedure TFormStreamClient.BtnConnClick(Sender: TObject);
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
  FCli.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormStreamClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FPushing := False;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开连接');
  RefreshState;
end;

procedure TFormStreamClient.BtnPushClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FPushing := True;
  FLog.Post(Format('开始推送，每 %d ms 一帧', [CPushInterval]));
  RefreshState;
end;

procedure TFormStreamClient.BtnHoldClick(Sender: TObject);
begin
  if not FPushing then
    Exit;
  FPushing := False;
  FLog.Post(Format('已暂停推送，共推送 %d 帧', [FSeq]));
  RefreshState;
end;

end.

