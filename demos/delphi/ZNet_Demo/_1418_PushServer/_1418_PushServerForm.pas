unit _1418_PushServerForm;

{ 1418 - server-initiated push with receipts, SERVER side.

  Some messages are not answers to anything: a notice, a config change, a
  reminder. The server pushes on its own timer and the client confirms receipt
  separately, so the operator can see the difference between "sent" and
  "confirmed" - the gap is the real interest of this demo. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormPushServer = class(TForm)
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
    FCardPushBox: TPanel;
    FCardPushAccent: TShape;
    FCardPushTitle: TLabel;
    FCardPushBody: TPanel;
    FCapGap: TLabel;
    FEdGap: TEdit;
    FBtnPush: TButton;
    FBtnHold: TButton;
    FDotPush: TShape;
    FPushState: TLabel;
    FCapText: TLabel;
    FEdText: TEdit;
    FCardStatBox: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FCapS1: TLabel;
    FValS1: TLabel;
    FCapS2: TLabel;
    FValS2: TLabel;
    FCapS3: TLabel;
    FValS3: TLabel;
    FCapS4: TLabel;
    FValS4: TLabel;
    FCapLastSent: TLabel;
    FCapLastAck: TLabel;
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
    procedure BtnPushClick(Sender: TObject);
    procedure BtnHoldClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FPushTimer: TTimer;
    FRunning: Boolean;
    FPushing: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FSeq: Integer;
    FPushed: Integer;
    FAcked: Integer;
    FLastSent: string;
    FLastAck: string;
    FLock: TCriticalSection;





    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);
    procedure PushTick(Sender: TObject);

    procedure SrvAck(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormPushServer: TFormPushServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CPushH = 168;
  CStatH = 190;
  CStatusH = 32;
  CDefaultPort = 10040;

procedure TFormPushServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 服务端推送台 · 服务端（1418）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 860;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 760;









  FLock := TCriticalSection.Create;
  FLastSent := '－';
  FLastAck := '－';

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterConsoleNotify('demo/ack').OnExecute := SrvAck;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FPushTimer := TTimer.Create(Self);
  FPushTimer.Interval := 1000;
  FPushTimer.OnTimer := PushTick;
  FPushTimer.Enabled := False;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪：回执通道 demo/ack 已注册，等待客户端连上来。');
end;

procedure TFormPushServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FPushTimer <> nil then
    FPushTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      // The probe in D:\Temp\probe disposed a physics server in ~200 ms, so the
      // old "hangs on exit" note was simply wrong and leaked the whole server.
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormPushServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormPushServer.DoLayout;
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

  FCardListenBox.SetBounds(CMargin, y, cw, CListenH);
  FitCardPanel(FCardListenBox, FCardListenBody);
  FHint.Width := FCardListenBody.ClientWidth - FHint.Left - 4;
  Inc(y, CListenH + CGap);

  FCardPushBox.SetBounds(CMargin, y, cw, CPushH);
  FitCardPanel(FCardPushBox, FCardPushBody);
  FEdText.Width := FCardPushBody.ClientWidth - 72;
  Inc(y, CPushH + CGap);

  FCardStatBox.SetBounds(CMargin, y, cw, CStatH);
  FitCardPanel(FCardStatBox, FCardStatBody);
  FCapLastSent.Width := FCardStatBody.ClientWidth;
  FCapLastAck.Width := FCardStatBody.ClientWidth;
  Inc(y, CStatH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormPushServer.RefreshStat;
var
  p, a, s: Integer;
  ls, la: string;
begin
  p := FAcked;                 // written on the IO thread, guarded below
  FLock.Enter;
  try
    p := FPushed;
    a := FAcked;
    s := FSeq;
    ls := FLastSent;
    la := FLastAck;
  finally
    FLock.Leave;
  end;

  FValS1.Caption := IntToStr(p);
  FValS2.Caption := IntToStr(a);
  if p - a > 0 then
    FValS3.Caption := IntToStr(p - a)
  else
    FValS3.Caption := '0';
  FValS4.Caption := IntToStr(s);
  FCapLastSent.Caption := '最近推送：' + ls;
  FCapLastAck.Caption := '最近回执：' + la;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormPushServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThread;
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormPushServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Refuse a typo instead of listening on 10040 silently.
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
  // 停止监听 shipped disabled and nothing enabled it.
  FEdHost.Text := Trim(FEdHost.Text);
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  // 开始推送 also shipped disabled; a listening server could not push at all.
  FBtnPush.Enabled := True;
  FBtnHold.Enabled := False;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d', [Trim(FEdHost.Text), port]));
end;

procedure TFormPushServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FPushTimer.Enabled := False;
  FPushing := False;
  FSrv.StopService;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FBtnPush.Enabled := False;
  FBtnHold.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
end;

procedure TFormPushServer.BtnPushClick(Sender: TObject);
var
  gap: Integer;
begin
  if (not FRunning) or FPushing then
    Exit;
  if FSrv.Count = 0 then
    begin
      FLog.Post('还没有客户端连上来，广播出去也没有人收');
    end;
  gap := StrToIntDef(Trim(FEdGap.Text), 1000);
  if gap < 100 then
    gap := 100;
  if gap > 10000 then
    gap := 10000;
  FEdGap.Text := IntToStr(gap);
  FPushTimer.Interval := gap;
  FPushTimer.Enabled := True;
  FPushing := True;
  FBtnPush.Enabled := False;
  FBtnHold.Enabled := True;
  FDotPush.Brush.Color := clOk;
  FDotPush.Pen.Color := clOk;
  FPushState.Caption := Format('每 %d ms 推送一条', [gap]);
  FPushState.Font.Color := clOk;
  FLog.Post(Format('开始推送，间隔 %d ms', [gap]));
end;

procedure TFormPushServer.BtnHoldClick(Sender: TObject);
begin
  if not FPushing then
    Exit;
  FPushTimer.Enabled := False;
  FPushing := False;
  FBtnPush.Enabled := FRunning;
  FBtnHold.Enabled := False;
  FDotPush.Brush.Color := clIdle;
  FDotPush.Pen.Color := clIdle;
  FPushState.Caption := '已停止推送';
  FPushState.Font.Color := clInkSoft;
  FLog.Post('已停止推送');
end;

procedure TFormPushServer.PushTick(Sender: TObject);
var
  text: string;
  seq: Integer;
  line: string;
begin
  text := Trim(FEdText.Text);
  if text = '' then
    text := '（空通知）';
  FLock.Enter;
  try
    Inc(FSeq);
    seq := FSeq;
    Inc(FPushed);
    line := Format('%s 第 %d 条：%s', [FmtClock, seq, text]);
    FLastSent := line;
  finally
    FLock.Leave;
  end;

  // One broadcast, no answer expected here: confirmation comes back later on
  // its own command.
  FSrv.BroadcastConsoleNotifyCmd('demo/notice', Format('%d|%s', [seq, text]));
  FLog.Post(Format('推送第 %d 条', [seq]));
end;

procedure TFormPushServer.SrvAck(Sender: TPeerIO; InData: string);
var
  seq: Integer;
  seg: TArray<string>;
  note: string;
begin
  seg := InData.Split(['|']);
  seq := StrToIntDef(seg[0], 0);
  note := '';
  if Length(seg) > 1 then
    note := seg[1];
  FLock.Enter;
  try
    Inc(FAcked);
    FLastAck := Format('%s 客户端确认第 %d 条%s', [FmtClock, seq, note]);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('收到回执：第 %d 条已确认', [seq]));
end;

end.
