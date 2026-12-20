{$mode delphi}{$H+}
unit _1422_C4ServerForm;

{ 1422 - C4 service host, SERVER side.

  C4 is not a protocol tweak, it is a service layer: a physics service listens,
  publishes a catalogue of named services, and a client asks for the ones it
  depends on. This demo publishes one service, "DemoEcho", with three commands,
  and shows the call counters climbing as the partner client works through them.

  The service itself sits on the NoAuth double tunnel: a receive channel and a
  send channel inside one session.

  Port notes (Lazarus/FPC):
  - The physics endpoint is built from TPhysicsServer, which this build already
    maps to the Synapse server (the CrossSocket backend cannot handshake here).
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size.
  - GetTickCount is wrapped in Int64 explicitly, FPC keeps it a Cardinal. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  { The published service. Three stream commands, nothing else. }
  TDemoEchoService = class(TC40_Base_NoAuth_Service)
  protected
    procedure cmdPing(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmdAdd(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmdTime(Sender: TPeerIO; InData, OutData: TDFE);
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
  end;

  TFormC4Server = class(TForm)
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
    FCardSvcBox: TPanel;
    FCardSvcAccent: TShape;
    FCardSvcTitle: TLabel;
    FCardSvcBody: TPanel;
    FCapName: TLabel;
    FCapTyp: TLabel;
    FBtnRepublish: TButton;
    FCapCh1: TLabel;
    FValCh1: TLabel;
    FCapCh2: TLabel;
    FValCh2: TLabel;
    FCapCh3: TLabel;
    FValCh3: TLabel;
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
    procedure BtnRepublishClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FPhySrv: TC40_PhysicsService;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormC4Server: TFormC4Server;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CSvcH = 200;
  CStatusH = 32;
  CDefaultPort = 10060;

var
  { Call counters live at unit level so the form can read them without walking
    the C4 service pool. }
  GCalls: array[0..2] of Integer;
  GLock: TCriticalSection;
  GLog: TLogPump;

{ FPC has no implicit string-to-U_String conversion (those operators are Delphi
  only), so names handed to the C4 API are built through the Text property. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

function TickToStr: string;
begin
  Result := FormatDateTime('hh:nn:ss.zzz', Now);
end;

{ TDemoEchoService }

constructor TDemoEchoService.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStream('demo/ping').OnExecute := cmdPing;
  DTNoAuthService.RecvTunnel.RegisterStream('demo/add').OnExecute := cmdAdd;
  DTNoAuthService.RecvTunnel.RegisterStream('demo/time').OnExecute := cmdTime;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
end;

procedure TDemoEchoService.cmdPing(Sender: TPeerIO; InData, OutData: TDFE);
begin
  GLock.Enter;
  try
    Inc(GCalls[0]);
  finally
    GLock.Leave;
  end;
  OutData.WriteString('pong');
  OutData.WriteInt64(Int64(GetTickCount));
  if GLog <> nil then
    GLog.Post(Format('PING 来自 %s', [Sender.GetPeerIP]));
end;

procedure TDemoEchoService.cmdAdd(Sender: TPeerIO; InData, OutData: TDFE);
var
  a, b: Int64;
begin
  GLock.Enter;
  try
    Inc(GCalls[1]);
  finally
    GLock.Leave;
  end;
  a := InData.R.ReadInt64;
  b := InData.R.ReadInt64;
  OutData.WriteInt64(a + b);
  if GLog <> nil then
    GLog.Post(Format('ADD %d + %d = %d', [a, b, a + b]));
end;

procedure TDemoEchoService.cmdTime(Sender: TPeerIO; InData, OutData: TDFE);
begin
  GLock.Enter;
  try
    Inc(GCalls[2]);
  finally
    GLock.Leave;
  end;
  OutData.WriteString(TickToStr);
  if GLog <> nil then
    GLog.Post('TIME 已返回服务端时间 ' + TickToStr);
end;

{ TFormC4Server }

procedure TFormC4Server.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet C4 服务台 · 服务端（1422）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 700;

  GLock := TCriticalSection.Create;
  GCalls[0] := 0;
  GCalls[1] := 0;
  GCalls[2] := 0;

  // Publishing the service type makes it visible in the catalogue the client
  // will query; without this the dependency build finds nothing.
  RegisterC40(Us('DemoEcho'), TDemoEchoService, nil);

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('服务端已就绪：DemoEcho 已注册到 C4 目录，等待启动。');
end;

procedure TFormC4Server.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FPhySrv <> nil then
    begin
      if FRunning then
        FPhySrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FPhySrv := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormC4Server.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormC4Server.DoLayout;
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

  FCardSvcBox.SetBounds(CMargin, y, cw, CSvcH);
  FitCardPanel(FCardSvcBox, FCardSvcBody);
  FBtnRepublish.Left := FCardSvcBody.ClientWidth - 160;
  FCapNote.Width := FCardSvcBody.ClientWidth;
  Inc(y, CSvcH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormC4Server.RefreshStat;
var
  c: array[0..2] of Integer;
begin
  GLock.Enter;
  try
    c[0] := GCalls[0];
    c[1] := GCalls[1];
    c[2] := GCalls[2];
  finally
    GLock.Leave;
  end;
  FValCh1.Caption := IntToStr(c[0]);
  FValCh2.Caption := IntToStr(c[1]);
  FValCh3.Caption := IntToStr(c[2]);

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormC4Server.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FPhySrv <> nil then
    FPhySrv.Progress;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormC4Server.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  if FPhySrv = nil then
    begin
      FPhySrv := TC40_PhysicsService.Create(Us(host), Word(port), TPhysicsServer.Create);
      FPhySrv.AutoFreePhysicsTunnel := True;
    end;
  try
    FPhySrv.StartService;
  except
    on e: Exception do
      begin
        FDot.Brush.Color := clBad;
        FDot.Pen.Color := clBad;
        FState.Caption := '启动失败：' + e.Message;
        FState.Font.Color := clBad;
        FLog.Post('启动失败：' + e.Message);
        Exit;
      end;
  end;

  // Instantiate the published service on this physics endpoint.
  if not FPhySrv.BuildDependNetwork(Us('DemoEcho')) then
    FLog.Post('警告：DemoEcho 依赖构建返回失败，请检查服务是否已注册');

  FRunning := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('运行中 %s:%d · 已发布 DemoEcho', [host, port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('C4 物理服务已启动 %s:%d，DemoEcho 已实例化', [host, port]));
end;

procedure TFormC4Server.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FPhySrv.StopService;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormC4Server.BtnRepublishClick(Sender: TObject);
var
  i: Integer;
  ok: Boolean;
begin
  if FPhySrv = nil then
    begin
      FLog.Post('服务还没启动，先点“启动服务”');
      Exit;
    end;
  ok := FPhySrv.BuildDependNetwork(Us('DemoEcho'));
  if ok then
    begin
      FLog.Post('已重新发布 DemoEcho 到本地目录');
      Exit;
    end;
  // Already instantiated is not an error: report what is actually there.
  if FPhySrv.DependNetworkServicePool <> nil then
    begin
      for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
        if FPhySrv.DependNetworkServicePool[i] is TDemoEchoService then
          begin
            FLog.Post('DemoEcho 已在运行，重复发布被忽略');
            Exit;
          end;
    end;
  FLog.Post('发布失败：目录里找不到 DemoEcho');
end;

end.

