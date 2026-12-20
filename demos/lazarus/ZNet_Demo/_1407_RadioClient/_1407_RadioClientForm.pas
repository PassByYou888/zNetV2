{$mode delphi}{$H+}
unit _1407_RadioClientForm;

{ 1407 - broadcast bench, CLIENT side.

  Connects, announces itself, then waits. Every broadcast the server pushes runs
  through the notify registration, which is the direction that is easy to forget:
  the client registers a handler for a command the server sends, not the other
  way round.

  Run several copies of this window at once - that is the point of the pair.

  Port notes (Lazarus/FPC):
  - TPhysicsClient instead of TZNet_Client_CrossSocket: the FPC
    CrossSocket backend cannot complete a ZNet handshake on this build (see
    _PORT_STATUS.md, "transport backend").
  - AsyncConnectP takes an anonymous method and cannot compile here, so the
    answer comes back through the named method ConnState via AsyncConnectM.
  - No ClientWidth/ClientHeight assignment in FormCreate: the .lfm owns the
    size (see _PORT_STATUS.md trap 9). }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormRadioClient = class(TForm)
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
    FCardHelloBox: TPanel;
    FCardHelloAccent: TShape;
    FCardHelloTitle: TLabel;
    FCardHelloBody: TPanel;
    FCapName: TLabel;
    FEdName: TEdit;
    FBtnHello: TButton;
    FHelloHint: TLabel;
    FCardRecvBox: TPanel;
    FCardRecvAccent: TShape;
    FCardRecvTitle: TLabel;
    FCardRecvBody: TPanel;
    FCapRecv: TLabel;
    FCapLast: TLabel;
    FMemoRecv: TMemo;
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
    procedure BtnHelloClick(Sender: TObject);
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

    FRecvCount: Integer;
    FLastRecv: string;
    FRecvList: TStringList;
    FLock: TCriticalSection;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);

    procedure CliBroadcast(Sender: TPeerIO; InData: string);

    { Connect answer: arrives on the synchronize queue that TimerTick pumps, so
      it may only touch state the next RefreshState will paint. }
    procedure ConnState(const State: Boolean);
  public
  end;

var
  FormRadioClient: TFormRadioClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
  CHelloH = 138;
  CRecvH = 232;
  CStatusH = 32;
  CDefaultPort = 9950;

procedure TFormRadioClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 广播台 · 客户端（1407）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;

  // The receive list is mono: one broadcast per line, prefixed by its clock, so
  // several clients side by side can be compared line by line.
  FMemoRecv.Font.Assign(UiFont(11, False, CFaceMono));

  FLock := TCriticalSection.Create;
  FRecvList := TStringList.Create;
  FLastRecv := '－';

  FCli := TPhysicsClient.Create;
  FCli.RegisterConsoleNotify('demo/broadcast').OnExecute := CliBroadcast;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1406 服务端。');
end;

procedure TFormRadioClient.FormDestroy(Sender: TObject);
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
  FreeAndNil(FRecvList);
  FreeAndNil(FLock);
end;

procedure TFormRadioClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormRadioClient.DoLayout;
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
  Inc(y, CConnH + CGap);

  FCardHelloBox.SetBounds(CMargin, y, cw, CHelloH);
  FitCardPanel(FCardHelloBox, FCardHelloBody);
  FHelloHint.Width := FCardHelloBody.ClientWidth;
  Inc(y, CHelloH + CGap);

  FCardRecvBox.SetBounds(CMargin, y, cw, CRecvH);
  FitCardPanel(FCardRecvBox, FCardRecvBody);
  FCapRecv.Width := FCardRecvBody.ClientWidth;
  FCapLast.Width := FCardRecvBody.ClientWidth;
  FMemoRecv.SetBounds(0, 52, FCardRecvBody.ClientWidth, FCardRecvBody.ClientHeight - 52);
  Inc(y, CRecvH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormRadioClient.RefreshState;
var
  list: TStringList;
  last: string;
  cnt: Integer;
begin
  FBtnHello.Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := not FLinked;

  list := TStringList.Create;
  try
    FLock.Enter;
    try
      list.Assign(FRecvList);
      last := FLastRecv;
      cnt := FRecvCount;
    finally
      FLock.Leave;
    end;
    if cnt = 0 then
      FCapRecv.Caption := '还没有收到广播。'
    else
      FCapRecv.Caption := Format('已收到 %d 条广播', [cnt]);
    FCapLast.Caption := '最后一条：' + last;
    FMemoRecv.Lines.BeginUpdate;
    try
      FMemoRecv.Lines.Assign(list);
    finally
      FMemoRecv.Lines.EndUpdate;
    end;
  finally
    list.Free;
  end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormRadioClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      { Both queues: the connect answer and every broadcast arrive through the
        RTL synchronize queue, and CheckThread alone drains only the Z queue. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshState;
    end;
end;

procedure TFormRadioClient.BtnHelloClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FCli.SendConsoleNotifyCmd('demo/hello', Trim(FEdName.Text));
  FLog.Post('已发送上线通报：' + Trim(FEdName.Text));
end;

procedure TFormRadioClient.ConnState(const State: Boolean);
var
  name: string;
begin
  FLinked := State;
  if State then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已连接 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]);
      FState.Font.Color := clOk;
      FLog.Post(Format('连接成功 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]));
      // Announce straight away: the roster is only useful if a client shows up
      // in it without the presenter having to press a second key.
      name := Trim(FEdName.Text);
      FCli.SendConsoleNotifyCmd('demo/hello', name);
      FLog.Post('已自动发送上线通报：' + name);
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1406 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormRadioClient.BtnConnClick(Sender: TObject);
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
  { 1406 listens on a single socket, so the three argument overload is the one
    for a plain client; the five argument overload takes the tunnel ports of a
    double-tunnel peer. }
  FCli.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormRadioClient.BtnDiscClick(Sender: TObject);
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

procedure TFormRadioClient.CliBroadcast(Sender: TPeerIO; InData: string);
begin
  // Runs on the protocol thread that drains the receive queue, so it stages the
  // line and lets the timer put it on screen.
  FLock.Enter;
  try
    Inc(FRecvCount);
    FLastRecv := InData;
    if FRecvList.Count >= 200 then
      FRecvList.Delete(0);
    FRecvList.Add(Format('%s  %s', [FmtClock, InData]));
  finally
    FLock.Leave;
  end;
  // Also into the exit log, outside the lock: the receive list is only on
  // screen, and a broadcast that arrived is the proof this demo exists to show.
  if FLog <> nil then
    FLog.Post('收到广播：' + InData);
end;

end.

