unit _1429_C4NatClientForm;

{ 1429 - private-network command gateway (private side), CLIENT side.

  Nothing here is reachable from outside. A physics server listens on
  127.0.0.1:10210 only, answers three console commands, and the XNAT client hangs
  that port on the public endpoint under a name. Every call made at 1428's
  visitor port is executed in this process and answered from here. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.Net.XNAT.Client,
  Z.Net.XNAT.Physics, Z.Net.Client.CrossSocket,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormC4NatClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardSvcBox: TPanel;
    FCardSvcAccent: TShape;
    FCardSvcTitle: TLabel;
    FCardSvcBody: TPanel;
    FCapPeer: TLabel;
    FEdPeer: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FCapName: TLabel;
    FEdName: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardMapBox: TPanel;
    FCardMapAccent: TShape;
    FCardMapTitle: TLabel;
    FCardMapBody: TPanel;
    FCapTunnel: TLabel;
    FValTunnel: TLabel;
    FCapTarget: TLabel;
    FValTarget: TLabel;
    FCapSess: TLabel;
    FValSess: TLabel;
    FCardCallsBox: TPanel;
    FCardCallsAccent: TShape;
    FCardCallsTitle: TLabel;
    FCardCallsBody: TPanel;
    FCapEcho: TLabel;
    FValEcho: TLabel;
    FCapStat: TLabel;
    FValStat: TLabel;
    FCapTime: TLabel;
    FValTime: TLabel;
    FCapNote: TLabel;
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
    FClosing: Boolean;
    FLastUiTick: Cardinal;





    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;
    procedure NatDone(Sender: TXNATClient; State: Boolean);

    procedure SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvStat(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvTime(Sender: TPeerIO; InData: string; var OutData: string);

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormC4NatClient: TFormC4NatClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CSvcH = 176;
  CMapH = 158;
  CCallsH = 132;
  CStatusH = 32;
  CDefInnerPort = 10210;
  CDefPeerPort = 10110;

var
  GHits: array[0..2] of Integer;
  GPeers: TStringList;
  GMapReady: Boolean;
  GLock: TCriticalSection;
  GLog: TLogPump;

function TickToStr: string;
begin
  Result := FormatDateTime('hh:nn:ss.zzz', Now);
end;

{ TFormC4NatClient }

procedure TFormC4NatClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 内网命令网关 · 内网侧（1429）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 840;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;








  GLock := TCriticalSection.Create;
  GPeers := TStringList.Create;
  GPeers.Sorted := True;
  GPeers.Duplicates := dupIgnore;
  GMapReady := False;
  GHits[0] := 0;
  GHits[1] := 0;
  GHits[2] := 0;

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

procedure TFormC4NatClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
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
  FreeAndNil(GPeers);
  FreeAndNil(GLock);
end;

procedure TFormC4NatClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormC4NatClient.DoLayout;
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

  FCardSvcBox.SetBounds(CMargin, y, cw, CSvcH);
  FitCardPanel(FCardSvcBox, FCardSvcBody);
  FHint.Width := FCardSvcBody.ClientWidth - FHint.Left - 4;
  Inc(y, CSvcH + CGap);

  FCardMapBox.SetBounds(CMargin, y, cw, CMapH);
  FitCardPanel(FCardMapBox, FCardMapBody);
  FValTarget.Width := FCardMapBody.ClientWidth - 340;
  FValSess.Width := FCardMapBody.ClientWidth - 130;
  Inc(y, CMapH + CGap);

  FCardCallsBox.SetBounds(CMargin, y, cw, CCallsH);
  FitCardPanel(FCardCallsBox, FCardCallsBody);
  FCapNote.Width := FCardCallsBody.ClientWidth;
  Inc(y, CCallsH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormC4NatClient.RefreshStat;
var
  c: array[0..2] of Integer;
  ready: Boolean;
  peers: string;
begin
  GLock.Enter;
  try
    c[0] := GHits[0];
    c[1] := GHits[1];
    c[2] := GHits[2];
    ready := GMapReady;
    peers := GPeers.CommaText;
  finally
    GLock.Leave;
  end;
  FValEcho.Caption := IntToStr(c[0]);
  FValStat.Caption := IntToStr(c[1]);
  FValTime.Caption := IntToStr(c[2]);

  if FNat = nil then
    begin
      FValTunnel.Caption := '未接通';
      FValTunnel.Font.Color := clInkSoft;
      FValTarget.Caption := '—';
    end
  else
    begin
      if ready then
        begin
          FValTunnel.Caption := '已接通';
          FValTunnel.Font.Color := clOk;
        end
      else
        begin
          FValTunnel.Caption := '正在等公网端点';
          FValTunnel.Font.Color := clWarn;
        end;
      if FNat.MappingList.Count > 0 then
        FValTarget.Caption := string(FNat.MappingList[0].Addr) + ':' +
          string(FNat.MappingList[0].Port) + ' ← ' + string(FNat.MappingList[0].Mapping);
    end;

  if peers = '' then
    FValSess.Caption := '还没有外网来访'
  else
    FValSess.Caption := peers;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormC4NatClient.NatDone(Sender: TXNATClient; State: Boolean);
begin
  GLock.Enter;
  try
    GMapReady := State;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    if State then
      GLog.Post('隧道已建立，映射生效')
    else
      GLog.Post('隧道建立失败：公网端点没应答');
end;

procedure TFormC4NatClient.SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
var
  peer: string;
begin
  peer := Sender.GetPeerIP;
  GLock.Enter;
  try
    Inc(GHits[0]);
    GPeers.Add(peer);
  finally
    GLock.Leave;
  end;
  OutData := Format('内网 1429 回声「%s」，来自 %s，内网时间 %s',
    [InData, peer, TickToStr]);
  if GLog <> nil then
    GLog.Post('gw/echo 命中：来自 ' + peer);
end;

procedure TFormC4NatClient.SrvStat(Sender: TPeerIO; InData: string; var OutData: string);
var
  peer: string;
  c: array[0..2] of Integer;
begin
  peer := Sender.GetPeerIP;
  GLock.Enter;
  try
    Inc(GHits[1]);
    GPeers.Add(peer);
    c[0] := GHits[0];
    c[1] := GHits[1];
    c[2] := GHits[2];
  finally
    GLock.Leave;
  end;
  OutData := Format('内网 1429 运行中：echo %d 次，stat %d 次，time %d 次，监听 127.0.0.1:%s',
    [c[0], c[1], c[2], Trim(FEdPort.Text)]);
  if GLog <> nil then
    GLog.Post('gw/stat 命中：来自 ' + peer);
end;

procedure TFormC4NatClient.SrvTime(Sender: TPeerIO; InData: string; var OutData: string);
var
  peer: string;
begin
  peer := Sender.GetPeerIP;
  GLock.Enter;
  try
    Inc(GHits[2]);
    GPeers.Add(peer);
  finally
    GLock.Leave;
  end;
  OutData := '内网时钟 ' + TickToStr;
  if GLog <> nil then
    GLog.Post('gw/time 命中：来自 ' + peer);
end;

procedure TFormC4NatClient.BtnStartClick(Sender: TObject);
var
  innerPort, peerPort: Integer;
  name: string;
begin
  if FRunning then
    Exit;
  // Report which field is unreadable instead of falling back to 10210/10110.
  if not TryStrToInt(Trim(FEdPort.Text), innerPort) then
    begin
      FState.Caption := '内网口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if not TryStrToInt(Trim(FEdPeer.Text), peerPort) then
    begin
      FState.Caption := '对端口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPeer.SetFocus;
      FEdPeer.SelectAll;
      Exit;
    end;
  name := Trim(FEdName.Text);
  if (innerPort <= 0) or (innerPort > 65535) or (peerPort <= 0) or (peerPort > 65535) then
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

  FInner := TPhysicsServer.Create;
  FInner.QuietMode := True;
  FInner.RegisterConsole('gw/echo').OnExecute := SrvEcho;
  FInner.RegisterConsole('gw/stat').OnExecute := SrvStat;
  FInner.RegisterConsole('gw/time').OnExecute := SrvTime;
  if not FInner.StartService('127.0.0.1', Word(innerPort)) then
    begin
      FState.Caption := '内网服务启动失败，端口可能被占用';
      FState.Font.Color := clBad;
      FLog.Post('内网服务启动失败：端口 ' + IntToStr(innerPort));
      DisposeObject(FInner);
      FInner := nil;
      Exit;
    end;
  FLog.Post(Format('内网服务已在 127.0.0.1:%d 监听（外网不可达），三个命令已注册', [innerPort]));

  // XNAT builds its dial-out engine from this global; the machine default
  // never finishes the handshake, so the Delphi CrossSocket client is pinned.
  XNAT_PhysicsClientClass := TZNet_Client_CrossSocket;
  FNat := TXNATClient.Create;
  FNat.Host := '127.0.0.1';
  FNat.Port := IntToStr(peerPort);
  FNat.AuthToken := 'ZServer';
  FNat.Quiet := True;
  FNat.AddMapping('127.0.0.1', IntToStr(innerPort), name, 100);
  FNat.On_Open_Tunnel_Done := NatDone;
  FLog.Post(Format('向 127.0.0.1:%d 申请映射 %s', [peerPort, name]));
  FNat.OpenTunnel;

  FRunning := True;
  // 断开 shipped disabled with nothing to enable it; a published mapping could
  // only be withdrawn by closing the window.
  FEdPort.Enabled := False;
  FEdPeer.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('已挂出：127.0.0.1:%d 作为 %s', [innerPort, name]);
  FState.Font.Color := clOk;
end;

procedure TFormC4NatClient.BtnStopClick(Sender: TObject);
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
  GLock.Enter;
  try
    GMapReady := False;
  finally
    GLock.Leave;
  end;
  FRunning := False;
  FEdPort.Enabled := True;
  FEdPeer.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('映射已撤下，内网服务已停止');
end;

procedure TFormC4NatClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FInner <> nil then
    FInner.Progress;
  if FNat <> nil then
    FNat.Progress;
  FLog.Drain;

  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

end.
