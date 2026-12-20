unit _1436_PresenceServerForm;

{ 1436 - server side of the presence pair.

  The roster is only worth something if it is right: a client that stops beating
  is removed by the server's own timeout, not by a socket event that may never
  arrive. Every change - join, bye, timeout - pushes the whole roster at every
  connected client, so the window here and the window on the other side are the
  same list. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.Math, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4,
  Z.UnicodeMixedLib,
  _1400_Kit, _1440_Page, _1440_Ops;

type
  TFormPresenceServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FHeader: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FScroll: TScrollBox;
    FCard1: TPanel;
    FCard1Accent: TShape;
    FCard1Title: TLabel;
    FCard1Body: TPanel;
    FCard1Ctl1: TLabel;
    FCard1Ctl3: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FListBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FStatGrid: TGridPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FPhySrv: TC40_PhysicsService;
    FSvc: TC40_Presence_Service;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;

    procedure TimerTick(Sender: TObject);
    procedure SvcLog(const S: string);
    procedure RefreshBoard;
    function PickService: TC40_Presence_Service;
  end;

var
  FormPresenceServer: TFormPresenceServer;

implementation

{$R *.dfm}

const
  CDefaultPort = 10150;

procedure TFormPresenceServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '当前没有客户端登记：等 1437 点「登记」', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormPresenceServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FSvc <> nil then
    FSvc.OnLog := nil;
  FSvc := nil;
  if FPhySrv <> nil then
    begin
      // Stop listening so the port is free the moment the window goes away, but
      // deliberately do not DisposeObject here: measured with this engine, the
      // window closes and FormDestroy returns, then the process stays in teardown
      // with the main thread in Wait/Executive until it is killed. A console
      // program disposing the same object exits in ~200 ms, so it is a teardown
      // defect under a VCL host, not this form. One object is reclaimed by the OS
      // at exit; a window that will not close is the worse trade for a demo.
      FPhySrv.StopService;
      FPhySrv := nil;
    end;
end;


function TFormPresenceServer.PickService: TC40_Presence_Service;
var
  i: Integer;
begin
  Result := nil;
  if (FPhySrv = nil) or (FPhySrv.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
    if FPhySrv.DependNetworkServicePool[i] is TC40_Presence_Service then
      Exit(TC40_Presence_Service(FPhySrv.DependNetworkServicePool[i]));
end;

procedure TFormPresenceServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of listening on 10150 silently.
  if not TryStrToInt(Trim(FEdPort.Text), port) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口要填 1~65535 的数字');
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口超出 1~65535');
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if host = '' then
    begin
      PaintLamp(FLamp, FState, clBad, '主机不能为空，本机演示填 127.0.0.1');
      FEdHost.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;

  if FPhySrv = nil then
    begin
      FPhySrv := TC40_PhysicsService.Create(host, Word(port), TPhysicsServer.Create);
      FPhySrv.AutoFreePhysicsTunnel := True;
    end;
  try
    FPhySrv.StartService;
  except
    on e: Exception do
      begin
        PaintLamp(FLamp, FState, clBad, '启动失败：' + e.Message);
        FLog.Post('启动失败：' + e.Message);
        Exit;
      end;
  end;

  if not FPhySrv.BuildDependNetwork('OpsPresence') then
    FLog.Post('警告：OpsPresence 依赖构建返回失败');

  FSvc := PickService;
  if FSvc <> nil then
    FSvc.OnLog := SvcLog
  else
    FLog.Post('警告：物理服务起来了，但目录里找不到 OpsPresence 实例');

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 OpsPresence', [host, port]));
  FBadge.Caption := '在线 0 人';
  FLog.Post(Format('C4 物理服务已启动 %s:%d，OpsPresence 已实例化', [host, port]));
end;

procedure TFormPresenceServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  // Tear the C4 service down completely: BuildDependNetwork makes a fresh
  // OpsPresence instance per call and the port is latched at construction, so a
  // reused object would pile up duplicates and ignore a new port.
  if FSvc <> nil then
    FSvc.OnLog := nil;
  FSvc := nil;
  if FPhySrv <> nil then
    begin
      FPhySrv.StopService;
      DisposeObject(FPhySrv);
      FPhySrv := nil;
    end;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormPresenceServer.SvcLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post('[svc] ' + S);
end;

procedure TFormPresenceServer.RefreshBoard;
var
  peers: TArray<TOpsPeer>;
  rows: TArray<TRowItem>;
  i: Integer;
  r: TRowItem;
  nowTick: Cardinal;
  sil: Cardinal;
begin
  if FSvc = nil then
    begin
      FList.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      Exit;
    end;

  nowTick := GetTickCount;
  peers := FSvc.Roster;
  SetLength(rows, Length(peers));
  for i := 0 to High(peers) do
    begin
      sil := nowTick - peers[i].LastTick;
      r.Text := Format('%-14s %-12s 在线 %s   最近心跳 %s前', [
        peers[i].Name, peers[i].Role, OpsSpan(nowTick - peers[i].JoinTick), OpsSpan(sil)]);
      // The roster is also a liveness picture: a peer that has gone quiet for a
      // while is drawn in the warn colour before the timeout removes it.
      if sil > 4000 then
        r.Color := clWarn
      else
        r.Color := clInk;
      r.Bold := False;
      rows[i] := r;
    end;
  FList.SetRows(rows);

  FStatVal1.Caption := IntToStr(FSvc.Online);
  FStatVal2.Caption := IntToStr(FSvc.Joins);
  FStatVal3.Caption := IntToStr(FSvc.Timeouts);
  FStatVal4.Caption := IntToStr(FSvc.PeerCount);
  FBadge.Caption := Format('在线 %d 人', [FSvc.Online]);
  FStatusLeft.Caption := '登记由客户端发起，移除由服务端判定：心跳停 7 秒即出列';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormPresenceServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FPhySrv <> nil then
    FPhySrv.Progress;
  FLog.Drain;
  nowTick := GetTickCount;
  if FSvc <> nil then
    FSvc.Tick(nowTick);
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

end.
