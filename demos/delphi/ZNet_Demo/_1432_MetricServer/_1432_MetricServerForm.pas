unit _1432_MetricServerForm;

{ 1432 - server side of the metrics pair.

  Everything network-shaped lives in _1440_Ops, the C4 library written for this
  round. This form starts the physics service, builds the OpsMetric dependency,
  then paints what the service holds. The window on screen is the service's own
  state: the timer asks for a snapshot and hands it to the chart, so a client
  that stops reporting simply stops extending the line instead of lying. }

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
  TFormMetricServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FBtnReset: TButton;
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
    FChartBox: TPaintBox;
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
    FCard4Ctl2: TLabel;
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
    procedure BtnResetClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FPhySrv: TC40_PhysicsService;
    FSvc: TC40_Metric_Service;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastReports: Integer;
    FLastRateTick: Cardinal;
    FRate: Double;

    FChart: TBandChart;
    FView: TArray<TOpsSample>;

    procedure TimerTick(Sender: TObject);
    procedure SvcLog(const S: string);
    procedure RefreshStat;
    procedure CacheView;
    function PickService: TC40_Metric_Service;
  public
    property Service: TC40_Metric_Service read FSvc;
  end;

var
  FormMetricServer: TFormMetricServer;

implementation

{$R *.dfm}

const
  CDefaultPort = 10130;

procedure TFormMetricServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FChart := TBandChart.CreateOn(FChartBox, '还没有样本：启动服务，然后到客户端点「连接」和「自动上报」');
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FChart.AddBand('CPU 占用 %', clAccent, $00EDF3FB);
  FChart.AddBand('内存占用 MB', clOk, $00EEF7EF);
  FChart.AddBand('往返延迟 ms', clWarn, $00FDF3E7);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  FLastRateTick := GetTickCount;
  RefreshStat;
end;

procedure TFormMetricServer.FormDestroy(Sender: TObject);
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


function TFormMetricServer.PickService: TC40_Metric_Service;
var
  i: Integer;
begin
  Result := nil;
  if (FPhySrv = nil) or (FPhySrv.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
    if FPhySrv.DependNetworkServicePool[i] is TC40_Metric_Service then
      Exit(TC40_Metric_Service(FPhySrv.DependNetworkServicePool[i]));
end;

procedure TFormMetricServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of listening on 10130 silently.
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

  if not FPhySrv.BuildDependNetwork('OpsMetric') then
    FLog.Post('警告：OpsMetric 依赖构建返回失败');

  FSvc := PickService;
  if FSvc <> nil then
    FSvc.OnLog := SvcLog
  else
    FLog.Post('警告：物理服务起来了，但目录里找不到 OpsMetric 实例');

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 OpsMetric', [host, port]));
  FBadge.Caption := '在线 0 个客户端';
  FLog.Post(Format('C4 物理服务已启动 %s:%d，OpsMetric 已实例化', [host, port]));
end;

procedure TFormMetricServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  // Tear the C4 service down completely instead of only stopping the socket:
  // BuildDependNetwork creates a fresh OpsMetric instance on every call, and the
  // port is latched at construction, so a reused object would both pile up
  // duplicates and ignore a new port typed after 停止.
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

procedure TFormMetricServer.BtnResetClick(Sender: TObject);
begin
  if FSvc = nil then
    begin
      FLog.Post('服务还没启动，先点「启动服务」');
      Exit;
    end;
  FSvc.ClearWindow;
  CacheView;
  RefreshStat;
end;

procedure TFormMetricServer.SvcLog(const S: string);
begin
  // Called on an IO thread: the pump is the only thread-safe thing here.
  if (not FClosing) and (FLog <> nil) then
    FLog.Post('[svc] ' + S);
end;

procedure TFormMetricServer.CacheView;
var
  i: Integer;
  cpu, mem, lat: TArray<Double>;
begin
  if FSvc = nil then
    begin
      FView := nil;
      FChart.Clear;
      Exit;
    end;

  FView := FSvc.Snapshot;
  SetLength(cpu, Length(FView));
  SetLength(mem, Length(FView));
  SetLength(lat, Length(FView));
  for i := 0 to High(FView) do
    begin
      cpu[i] := FView[i].Cpu;
      mem[i] := FView[i].Mem;
      lat[i] := FView[i].Lat;
    end;
  FChart.SetBand(0, cpu);
  FChart.SetBand(1, mem);
  FChart.SetBand(2, lat);
  FChart.Repaint;
end;

procedure TFormMetricServer.RefreshStat;
var
  nowTick: Cardinal;
  reports: Integer;
begin
  nowTick := GetTickCount;
  if FSvc <> nil then
    begin
      FStatVals[0].Caption := IntToStr(FSvc.Count);
      FStatVals[1].Caption := IntToStr(FSvc.Reports);
      FStatVals[2].Caption := IntToStr(FSvc.PeerCount);
      reports := FSvc.Reports;
      if nowTick - FLastRateTick >= 1000 then
        begin
          FRate := (reports - FLastReports) * 1000 / Max(1, nowTick - FLastRateTick);
          FLastReports := reports;
          FLastRateTick := nowTick;
        end;
      FStatVals[3].Caption := FormatFloat('0.0', FRate);
      if FRunning then
        FBadge.Caption := Format('在线 %d 个客户端', [FSvc.PeerCount]);
    end
  else
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
    end;
  FStatusLeft.Caption := '服务端是窗口的所有者：客户端只上报，不解释';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormMetricServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FPhySrv <> nil then
    FPhySrv.Progress;
  FLog.Drain;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 200 then
    begin
      FLastUi := nowTick;
      CacheView;
      RefreshStat;
    end;
  // The service pushes its own summary once a second; the form only drives the
  // clock, never the wire.
  if FSvc <> nil then
    FSvc.Tick(nowTick);
end;

end.
