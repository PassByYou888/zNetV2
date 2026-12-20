{$mode delphi}{$H+}
unit _1427_NatClientForm;

{ 1427 - XNAT mapped side (the machine behind the NAT), CLIENT side.

  Two things live in this process: a small ZNet service on loopback, and an
  XNAT client that publishes that service under a name. Nobody outside can reach
  127.0.0.1:10200 directly; they reach it by connecting to the rendezvous port on
  1426, and every byte from there is carried back here over the tunnel. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO,
  Z.Net.XNAT.Client, Z.Net.XNAT.Physics,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormNatClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardCfgBox: TPanel;
    FCardCfgAccent: TShape;
    FCardCfgTitle: TLabel;
    FCardCfgBody: TPanel;
    FCapInner: TLabel;
    FEdInner: TEdit;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FCapName: TLabel;
    FEdName: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardStatBox: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FCapInnerState: TLabel;
    FValInnerState: TLabel;
    FCapTunnelState: TLabel;
    FValTunnelState: TLabel;
    FCapHits: TLabel;
    FValHits: TLabel;
    FCapWho: TLabel;
    FValWho: TLabel;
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FInner: TPhysicsServer;
    FNat: TXNATClient;
    FTimer: TTimer;
    FRunning: Boolean;
    FLastUiTick: Cardinal;
    FLastDiag: Cardinal;
    FPrevConnected: Boolean;




    FLog: TLogPump;

    FMapName: string;

    procedure DoLayout;
    procedure RefreshStat;
    procedure SrvHello(Sender: TPeerIO; InData: string; var OutData: string);
    procedure NatDone(Sender: TXNATClient; State: Boolean);

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormNatClient: TFormNatClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CCfgH = 200;
  CStatH = 150;
  CStatusH = 32;
  CDefInnerPort = 10200;
  CDefNatPort = 10100;

{ FPC has no implicit TPascalString conversion, so every U_String parameter of
  the library has to be built explicitly. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

var
  GLog: TLogPump;
  GLock: TCriticalSection;
  GHits: Integer;
  GLastPeer: string;
  GDone: Boolean;
  GDoneState: Boolean;

{ TFormNatClient }

procedure TFormNatClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 内网穿透 · 内网侧（1427）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  // 1060, not 920: the configuration row is six fixed width fields followed by
  // two buttons and needs 1046 px of client width before the last button would
  // touch the mapping name field. Declaring the real minimum is honest; letting
  // the button slide out of the card is not.
  Constraints.MinWidth := 1060;
  Constraints.MinHeight := 660;








  GLock := TCriticalSection.Create;
  GHits := 0;
  GDone := False;
  GDoneState := False;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('内网侧就绪：先起本机服务，再把映射挂到公网端点。');
end;

procedure TFormNatClient.FormDestroy(Sender: TObject);
begin
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FNat <> nil then
    begin
      DisposeObject(FNat);
      FNat := nil;
    end;
  if FInner <> nil then
    begin
      FInner.StopService;
      DisposeObject(FInner);
      FInner := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormNatClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormNatClient.DoLayout;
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

  FCardCfgBox.SetBounds(CMargin, y, cw, CCfgH);
  FitCardPanel(FCardCfgBox, FCardCfgBody);
  // The configuration row is six fixed width fields followed by two buttons. At
  // the design width the last button just fit; at 1040 it was drawn 28 px
  // outside the card, on the page background. Keep the fields where they are and
  // pin the button pair to the card's right inner edge instead, so the pair
  // walks left as the window narrows. 36 = body inset (20 left + 16 right).
  FBtnStop.Left := CardRightX2(FCardCfgBox, FBtnStop.Width);
  FBtnStart.Left := FBtnStop.Left - 10 - FBtnStart.Width;
  FHint.Width := CardRightX2(FCardCfgBox, 0) - FHint.Left;
  Inc(y, CCfgH + CGap);

  FCardStatBox.SetBounds(CMargin, y, cw, CStatH);
  FitCardPanel(FCardStatBox, FCardStatBody);
  Inc(y, CStatH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormNatClient.SrvHello(Sender: TPeerIO; InData: string; var OutData: string);
var
  peer: string;
begin
  peer := Sender.GetPeerIP;
  GLock.Enter;
  try
    Inc(GHits);
    GLastPeer := peer;
  finally
    GLock.Leave;
  end;
  OutData := Format('内网 1427 收到「%s」，来自 %s，服务器时间 %s',
    [InData, peer, FormatDateTime('hh:nn:ss.zzz', Now)]);
  if GLog <> nil then
    GLog.Post('内网命令命中：来自 ' + peer);
end;

procedure TFormNatClient.NatDone(Sender: TXNATClient; State: Boolean);
begin
  GLock.Enter;
  try
    GDoneState := State;
    GDone := True;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    if State then
      GLog.Post('隧道已建立，映射 ' + FMapName + ' 生效')
    else
      GLog.Post('隧道建立失败');
end;

procedure TFormNatClient.RefreshStat;
var
  n: Integer;
  p: string;
  innerUp: Boolean;
begin
  innerUp := FRunning and (FInner <> nil) and (FInner.Count >= 0);
  if innerUp then
    begin
      FValInnerState.Caption := '在听 127.0.0.1:' + Trim(FEdInner.Text);
      FValInnerState.Font.Color := clOk;
    end
  else
    begin
      FValInnerState.Caption := '未启动';
      FValInnerState.Font.Color := clInkSoft;
    end;

  GLock.Enter;
  try
    n := GHits;
    p := GLastPeer;
  finally
    GLock.Leave;
  end;
  FValHits.Caption := IntToStr(n);
  if p <> '' then
    FValWho.Caption := p
  else
    FValWho.Caption := '—';

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormNatClient.TimerTick(Sender: TObject);
var
  t: Cardinal;
  done, state, connected: Boolean;
begin
  if FNat <> nil then
    FNat.Progress;
  if FInner <> nil then
    FInner.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  GLock.Enter;
  try
    done := GDone;
    state := GDoneState;
    if done then
      GDone := False;
  finally
    GLock.Leave;
  end;
  if done then
    begin
      if state then
        begin
          FValTunnelState.Caption := '已挂上公网端点';
          FValTunnelState.Font.Color := clOk;
          FState.Caption := '隧道已建立，公网访客可以直接进来';
          FState.Font.Color := clOk;
          FDot.Brush.Color := clOk;
          FDot.Pen.Color := clOk;
        end
      else
        begin
          FValTunnelState.Caption := '连接失败';
          FValTunnelState.Font.Color := clBad;
          FState.Caption := '隧道没建起来：确认 1426 已启动且映射名一致';
          FState.Font.Color := clBad;
          FDot.Brush.Color := clBad;
          FDot.Pen.Color := clBad;
        end;
    end;

  // Headless acceptance needs to tell "still dialling" from "silently dead":
  // once every two seconds the transport state is written to the evidence log.
  if FRunning and (FNat <> nil) then
    begin
      t := GetTickCount;
      if t - FLastDiag >= 2000 then
        begin
          FLastDiag := t;
          connected := (FNat.PhysicsEngine is TZNet_Client) and
            TZNet_Client(FNat.PhysicsEngine).Connected;
          if connected <> FPrevConnected then
            begin
              FPrevConnected := connected;
              FLog.Post(Format('隧道底层连接 = %s', [BoolToStr(connected, True)]));
            end;
        end;
    end;
  t := GetTickCount;
  if t - FLastUiTick >= 150 then
    begin
      FLastUiTick := t;
      RefreshStat;
    end;
end;

procedure TFormNatClient.BtnStartClick(Sender: TObject);
var
  innerPort, natPort: Integer;
  host, name: string;
begin
  if FRunning then
    Exit;
  innerPort := StrToIntDef(Trim(FEdInner.Text), CDefInnerPort);
  natPort := StrToIntDef(Trim(FEdPort.Text), CDefNatPort);
  host := Trim(FEdHost.Text);
  name := Trim(FEdName.Text);
  if (innerPort <= 0) or (innerPort > 65535) or (natPort <= 0) or (natPort > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;
  if name = '' then
    begin
      FState.Caption := '映射名不能为空';
      FState.Font.Color := clBad;
      Exit;
    end;

  // 1) the service that only exists on loopback
  FInner := TPhysicsServer.Create;
  FInner.QuietMode := True;
  FInner.RegisterConsole('nat/hello').OnExecute := SrvHello;
  if not FInner.StartService('127.0.0.1', Word(innerPort)) then
    begin
      FState.Caption := Format('内网端口 %d 起不来', [innerPort]);
      FState.Font.Color := clBad;
      DisposeObject(FInner);
      FInner := nil;
      Exit;
    end;
  FLog.Post(Format('本机服务已在 127.0.0.1:%d 监听（外网不可达）', [innerPort]));

  // 2) publish it through the rendezvous endpoint
  GLock.Enter;
  try
    GDone := False;
    GDoneState := False;
    GHits := 0;
    GLastPeer := '';
  finally
    GLock.Leave;
  end;
  // XNAT builds its dial-out engine from this global; the machine default
  // never finishes the handshake, so the Delphi CrossSocket client is pinned.
  XNAT_PhysicsServerClass := TPhysicsServer;
  XNAT_PhysicsClientClass := TPhysicsClient;
  FNat := TXNATClient.Create;
  FNat.Host := Us(host);
  FNat.Port := Us(IntToStr(natPort));
  FNat.AuthToken := Us('ZServer');
  FNat.Quiet := True;
  FNat.AddMapping(Us('127.0.0.1'), Us(IntToStr(innerPort)), Us(name), 100);
  FMapName := name;
  FNat.On_Open_Tunnel_Done := NatDone;
  FNat.OpenTunnel;

  FRunning := True;
  FLastDiag := GetTickCount;
  FPrevConnected := False;
  FDot.Brush.Color := clWarn;
  FDot.Pen.Color := clWarn;
  FState.Caption := Format('正在挂到 %s:%d …', [host, natPort]);
  FState.Font.Color := clWarn;
  FValTunnelState.Caption := '正在连接…';
  FValTunnelState.Font.Color := clWarn;
  FLog.Post(Format('向 %s:%d 申请映射 %s', [host, natPort, name]));
end;

procedure TFormNatClient.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  if FNat <> nil then
    begin
      DisposeObject(FNat);
      FNat := nil;
    end;
  if FInner <> nil then
    begin
      FInner.StopService;
      DisposeObject(FInner);
      FInner := nil;
    end;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FValTunnelState.Caption := '未连接';
  FValTunnelState.Font.Color := clInkSoft;
  FLog.Post('隧道与本机服务都已停止');
  RefreshStat;
end;

end.
