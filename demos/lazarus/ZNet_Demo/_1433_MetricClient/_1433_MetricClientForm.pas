{$mode delphi}{$H+}
unit _1433_MetricClientForm;

{ 1433 - client side of the metrics pair.

  The client depends on the OpsMetric service by name. C4 builds the double
  tunnel and hands back an instance of the client class this library registered,
  so from here on it is two ordinary calls: Report to push a sample up, Snap to
  pull the window down. Snap's answer and the server's once-a-second push both
  arrive on an IO thread, so they write into a locked copy and the timer paints
  from that copy. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_Ops,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormMetricClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdName: TEdit;
    FBtnOnce: TButton;
    FBtnAuto: TButton;
    FCapDrift: TLabel;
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
    FCard2Ctl6: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FChartBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid: TPanel;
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
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnOnceClick(Sender: TObject);
    procedure BtnAutoClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FTunnel: TC40_PhysicsTunnel;
    FCli: TC40_Metric_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi, FLastPoll, FLastReport: Cardinal;
    FAuto: Boolean;
    FCpu, FMem, FLat: Double;
    FUp: Integer;
    FPushCount: Integer;
    FLastPushAvg: Double;
    FSnapCount: Integer;

    FLock: TCriticalSection;
    FView: TArray<TOpsSample>;
    GBuildDone: Boolean;
    GBuildState: Boolean;

    FChart: TBandChart;

    procedure BuildDone(const state: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure OnSnap(Sender: TPeerIO; Result_: TDFE);
    procedure OnPushed(const AReports, AClients: Integer; const AAvgCpu: Double);
    procedure DoReport;
    procedure Drift;
    procedure ApplyView;
    procedure RefreshStat;
    procedure SetConnectedUi(const AOn: Boolean);
    procedure ClearView;
  public
    property Client: TC40_Metric_Client read FCli;
  end;

var
  FormMetricClient: TFormMetricClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10130;
  CPollMs = 250;
  CReportMs = 500;

procedure TFormMetricClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FCpu := 35;
  FMem := 420;
  FLat := 18;
  FLog := TLogPump.Create(FLogMemo);
  FChart := TBandChart.CreateOn(FChartBox, '还没连上：连上之后这里会显示服务端自己那一份窗口');
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FChart.AddBand('CPU 占用 %', clAccent, $00EDF3FB);
  FChart.AddBand('内存占用 MB', clOk, $00EEF7EF);
  FChart.AddBand('往返延迟 ms', clWarn, $00FDF3E7);
  SetConnectedUi(False);
  RefreshStat;
  Drift;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormMetricClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    begin
      FCli.OnPushed := nil;
      FCli := nil;
    end;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FLock.Free;
end;


procedure TFormMetricClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnOnce.Enabled := AOn;
  FBtnAuto.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 OpsMetric 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormMetricClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FTunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);

  FLock.Enter;
  try
    GBuildDone := False;
    GBuildState := False;
  finally
    FLock.Leave;
  end;

  // C4 builds its tunnel engine from this global class; left at the default it
  // picks the backend whose handshake never finishes on this machine.
  C40_PhysicsClientClass := TPhysicsClient;
  FTunnel := TC40_PhysicsTunnel.Create(Us(host), Word(port));
  if not FTunnel.ResetDepend(Us('OpsMetric')) then
    FLog.Post('提示：OpsMetric 客户端类未注册，依赖不会成立');
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FLog.Post(Format('连接 %s:%d，声明依赖 OpsMetric', [host, port]));

  // FPC has no anonymous procedures: the callback is a real method below.
  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormMetricClient.BuildDone(const state: Boolean);
    begin
      FLock.Enter;
      try
        GBuildState := state;
        GBuildDone := True;
      finally
        FLock.Leave;
      end;
      if (not FClosing) then
        if state then
          FLog.Post('依赖网络已建成：OpsMetric 的双隧道通了')
        else
          FLog.Post('依赖网络建立失败：确认 1432 已「启动服务」');
end;

procedure TFormMetricClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  FAuto := False;
  FBtnAuto.Caption := '自动上报';
  if FCli <> nil then
    begin
      FCli.OnPushed := nil;
      FCli := nil;
    end;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  ClearView;
  FBadge.Caption := '未连接';
  FLog.Post('C4 隧道已断开');
end;

procedure TFormMetricClient.ClearView;
var
  empty: TArray<TOpsSample>;
begin
  FLock.Enter;
  try
    FView := empty;
  finally
    FLock.Leave;
  end;
  if FChart <> nil then
    FChart.Clear;
end;

procedure TFormMetricClient.Drift;
begin
  // A slow walk, not a fresh random number each time: a chart of white noise
  // says nothing, a walk with a direction can be read at a glance.
  FCpu := EnsureRange(FCpu + RandomRange(-6, 7), 8, 94);
  FMem := EnsureRange(FMem + RandomRange(-18, 19), 220, 940);
  FLat := EnsureRange(FLat + RandomRange(-4, 5), 4, 88);
  if FCapDrift <> nil then
    FCapDrift.Caption := Format('当前模拟值：CPU %.0f%% · 内存 %.0f MB · 延迟 %.0f ms',
      [FCpu, FMem, FLat]);
end;

procedure TFormMetricClient.DoReport;
begin
  if FCli = nil then
    Exit;
  Drift;
  FCli.Report(Trim(FEdName.Text), FCpu, FMem, FLat);
  Inc(FUp);
end;

procedure TFormMetricClient.BtnOnceClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  DoReport;
  FLog.Post(Format('上报一次：CPU %.0f%% · 内存 %.0f MB · 延迟 %.0f ms',
    [FCpu, FMem, FLat]));
  if FCli <> nil then
    FCli.Snap(OnSnap);
  RefreshStat;
end;

procedure TFormMetricClient.BtnAutoClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FAuto := not FAuto;
  if FAuto then
    begin
      FBtnAuto.Caption := '停止上报';
      FLog.Post('已开始自动上报：每 500 ms 一条');
    end
  else
    begin
      FBtnAuto.Caption := '自动上报';
      FLog.Post('已停止自动上报');
    end;
end;

procedure TFormMetricClient.OnSnap(Sender: TPeerIO; Result_: TDFE);
var
  n, i, prev: Integer;
  ver: Integer;
  v: TArray<TOpsSample>;
  s: TOpsSample;
begin
  // IO thread: parse into a private array, then swap it in under the lock.
  ver := Result_.R.ReadInteger;
  n := Result_.R.ReadInteger;
  SetLength(v, n);
  for i := 0 to n - 1 do
    begin
      s.Cpu := Result_.R.ReadDouble;
      s.Mem := Result_.R.ReadDouble;
      s.Lat := Result_.R.ReadDouble;
      s.Tick := 0;
      v[i] := s;
    end;

  FLock.Enter;
  try
    prev := FSnapCount;
    FView := v;
    FSnapCount := n;
  finally
    FLock.Leave;
  end;
  // The window length is the only server-side evidence a client can show, and
  // the poll runs four times a second, so only a change is worth a log line.
  if (n <> prev) and (FLog <> nil) then
    FLog.Post(Format('快照回执：服务端窗口 %d 条 · 版本 %d', [n, ver]));
end;

procedure TFormMetricClient.OnPushed(const AReports, AClients: Integer;
  const AAvgCpu: Double);
begin
  // Also an IO thread: counters and a pump line only.
  FLock.Enter;
  try
    Inc(FPushCount);
    FLastPushAvg := AAvgCpu;
  finally
    FLock.Leave;
  end;
end;

procedure TFormMetricClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  done, state: Boolean;
  i: Integer;
begin
  if FTunnel <> nil then
    FTunnel.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  FLock.Enter;
  try
    done := GBuildDone;
    state := GBuildState;
    if done then
      GBuildDone := False;
  finally
    FLock.Leave;
  end;

  if done and (FTunnel <> nil) then
    begin
      if state then
        begin
          FCli := nil;
          if FTunnel.DependNetworkClientPool <> nil then
            for i := 0 to FTunnel.DependNetworkClientPool.Count - 1 do
              if FTunnel.DependNetworkClientPool[i] is TC40_Metric_Client then
                begin
                  FCli := TC40_Metric_Client(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.OnPushed := OnPushed;
              SetConnectedUi(True);
              FBadge.Caption := '已连接 127.0.0.1';
              FCli.Snap(OnSnap);
            end
          else
            begin
              PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 OpsMetric 客户端');
              FLog.Post('依赖建成但没找到客户端实例，检查 1432 是否发布了 OpsMetric');
            end;
        end
      else
        begin
          FLog.Post('依赖网络建立失败');
          if FTunnel <> nil then
            begin
              DisposeObject(FTunnel);
              FTunnel := nil;
            end;
          SetConnectedUi(False);
        end;
    end;

  nowTick := GetTickCount;
  if (FCli <> nil) and (nowTick - FLastPoll >= CPollMs) then
    begin
      FLastPoll := nowTick;
      FCli.Snap(OnSnap);
    end;

  if FAuto and (FCli <> nil) and (nowTick - FLastReport >= CReportMs) then
    begin
      FLastReport := nowTick;
      DoReport;
    end;

  if nowTick - FLastUi >= 200 then
    begin
      FLastUi := nowTick;
      ApplyView;
      RefreshStat;
    end;
end;

procedure TFormMetricClient.ApplyView;
var
  copy: TArray<TOpsSample>;
  i: Integer;
  cpu, mem, lat: TArray<Double>;
begin
  FLock.Enter;
  try
    copy := FView;
  finally
    FLock.Leave;
  end;

  if Length(copy) = 0 then
    begin
      FChart.Clear;
      Exit;
    end;

  SetLength(cpu, Length(copy));
  SetLength(mem, Length(copy));
  SetLength(lat, Length(copy));
  for i := 0 to High(copy) do
    begin
      cpu[i] := copy[i].Cpu;
      mem[i] := copy[i].Mem;
      lat[i] := copy[i].Lat;
    end;
  FChart.SetBand(0, cpu);
  FChart.SetBand(1, mem);
  FChart.SetBand(2, lat);
  FChart.Repaint;
end;

procedure TFormMetricClient.RefreshStat;
var
  push: Integer;
  avg: Double;
  n: Integer;
begin
  FLock.Enter;
  try
    push := FPushCount;
    avg := FLastPushAvg;
    n := FSnapCount;
  finally
    FLock.Leave;
  end;
  FStatVals[0].Caption := IntToStr(FUp);
  FStatVals[1].Caption := IntToStr(n);
  FStatVals[2].Caption := IntToStr(push);
  FStatVals[3].Caption := FormatFloat('0.0', avg);
  FStatusLeft.Caption := '上报走上行隧道，窗口回读走下行；推送由服务端自己发起';
  FStatusRight.Caption := FmtClock;
end;

end.
