unit _1438_WatchServerForm;

{ 1438 - server side of the water-mark pair.

  OpsWatch judges every sample against one threshold and only speaks when the
  verdict flips: crossing up is an alarm, falling back is a recovery. Sampling
  faster than that would produce a wall of "still over" lines that nobody reads.
  The threshold is server state, so changing it here changes what every client is
  measuring against. }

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
  TFormWatchServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdLimit: TEdit;
    FBtnApply: TButton;
    FCapLimit: TLabel;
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
    FCard2Ctl1: TLabel;
    FCard2Ctl5: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FListBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid: TGridPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnApplyClick(Sender: TObject);
  private
    FPhySrv: TC40_PhysicsService;
    FSvc: TC40_Watch_Service;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;

    procedure TimerTick(Sender: TObject);
    procedure SvcLog(const S: string);
    procedure RefreshBoard;
    function PickService: TC40_Watch_Service;
  end;

var
  FormWatchServer: TFormWatchServer;

implementation

{$R *.dfm}

const
  CDefaultPort = 10160;

procedure TFormWatchServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没有越线：等客户端的模拟水位向上走', 28);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormWatchServer.FormDestroy(Sender: TObject);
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
      // deliberately do not DisposeObject here. Measured with this build: the
      // window closes, FormDestroy returns, and the process then stays in engine
      // teardown with the main thread in Wait/Executive (4 threads left, 3 idle)
      // until it is killed - 4 of 4 runs. It is a teardown defect in the engine
      // under a VCL host, not in this form (a console program disposing the same
      // object exits in ~200 ms). One object is reclaimed by the OS at exit; a
      // window that will not close is the worse trade for a demo.
      FPhySrv.StopService;
      FPhySrv := nil;
    end;
end;


function TFormWatchServer.PickService: TC40_Watch_Service;
var
  i: Integer;
begin
  Result := nil;
  if (FPhySrv = nil) or (FPhySrv.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
    if FPhySrv.DependNetworkServicePool[i] is TC40_Watch_Service then
      Exit(TC40_Watch_Service(FPhySrv.DependNetworkServicePool[i]));
end;

procedure TFormWatchServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of listening on 10160 silently.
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

  if not FPhySrv.BuildDependNetwork('OpsWatch') then
    FLog.Post('警告：OpsWatch 依赖构建返回失败');

  FSvc := PickService;
  if FSvc <> nil then
    FSvc.OnLog := SvcLog
  else
    FLog.Post('警告：物理服务起来了，但目录里找不到 OpsWatch 实例');

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 OpsWatch', [host, port]));
  FBadge.Caption := '在线 0 个客户端';
  FLog.Post(Format('C4 物理服务已启动 %s:%d，OpsWatch 已实例化', [host, port]));
  if FSvc <> nil then
    FCapLimit.Caption := Format('当前生效：%.0f', [FSvc.Limit]);
end;

procedure TFormWatchServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  // Tear the C4 service down completely: BuildDependNetwork makes a fresh
  // OpsWatch instance per call and the port is latched at construction, so a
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

procedure TFormWatchServer.BtnApplyClick(Sender: TObject);
var
  v: Double;
begin
  if FSvc = nil then
    begin
      FLog.Post('服务还没启动，先点「启动服务」');
      Exit;
    end;
  v := StrToFloatDef(Trim(FEdLimit.Text), -1);
  if (v <= 0) or (v > 1000) then
    begin
      FLog.Post('阈值要是 0 到 1000 之间的数');
      Exit;
    end;
  FSvc.SetLimitValue(v);
  FCapLimit.Caption := Format('当前生效：%.0f', [FSvc.Limit]);
  RefreshBoard;
end;

procedure TFormWatchServer.SvcLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post('[svc] ' + S);
end;

procedure TFormWatchServer.RefreshBoard;
var
  items: TArray<TOpsAlarm>;
  rows: TArray<TRowItem>;
  i, acks: Integer;
  r: TRowItem;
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

  items := FSvc.History;
  acks := 0;
  SetLength(rows, Length(items));
  for i := 0 to High(items) do
    begin
      Inc(acks, items[i].Acks);
      if items[i].Recover then
        begin
          r.Text := Format('%s前   恢复   %s / %s   %.1f < %.0f',
            [OpsSpan(GetTickCount - items[i].Tick), items[i].Src, items[i].Kind,
             items[i].Value, items[i].Limit]);
          r.Color := clOk;
          r.Bold := False;
        end
      else
        begin
          r.Text := Format('%s前   越线   %s / %s   %.1f ≥ %.0f   确认 %d',
            [OpsSpan(GetTickCount - items[i].Tick), items[i].Src, items[i].Kind,
             items[i].Value, items[i].Limit, items[i].Acks]);
          r.Color := clBad;
          r.Bold := True;
        end;
      rows[i] := r;
    end;
  FList.SetRows(rows);

  FStatVal1.Caption := IntToStr(FSvc.Alarms);
  FStatVal2.Caption := IntToStr(FSvc.Recovers);
  FStatVal3.Caption := IntToStr(acks);
  FStatVal4.Caption := IntToStr(FSvc.PeerCount);
  FCapLimit.Caption := Format('当前生效：%.0f', [FSvc.Limit]);
  FBadge.Caption := Format('在线 %d 个客户端', [FSvc.PeerCount]);
  FStatusLeft.Caption := '判定翻转才推：越线一次推一次，回落一次推一次，中间不刷屏';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormWatchServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FPhySrv <> nil then
    FPhySrv.Progress;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

end.
