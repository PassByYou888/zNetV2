unit _1434_AlertServerForm;

{ 1434 - server side of the alert pair.

  The interesting half of OpsAlert is not the list, it is the de-duplication: the
  same source saying the same sentence inside a five second window is one
  incident with a counter, not five rows. The server keeps that judgement, and
  pushes the merged record to every connected client the moment it changes, which
  is the broadcast path a question-and-answer protocol never exercises. }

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
  TFormAlertServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FBtnClear: TButton;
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
    procedure BtnClearClick(Sender: TObject);
  private
    FPhySrv: TC40_PhysicsService;
    FSvc: TC40_Alert_Service;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUi: Cardinal;

    FList: TRowList;

    procedure TimerTick(Sender: TObject);
    procedure SvcLog(const S: string);
    procedure RefreshBoard;
    function PickService: TC40_Alert_Service;
  end;

var
  FormAlertServer: TFormAlertServer;

implementation

{$R *.dfm}

const
  CDefaultPort = 10140;

function LevelText(const L: Integer): string;
begin
  case L of
    0: Result := '提示';
    1: Result := '警告';
  else
    Result := '严重';
  end;
end;

function LevelColor(const L: Integer): TColor;
begin
  case L of
    0: Result := clInkSoft;
    1: Result := clWarn;
  else
    Result := clBad;
  end;
end;

procedure TFormAlertServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没有告警：服务端在等客户端上报第一条', 28);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormAlertServer.FormDestroy(Sender: TObject);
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


function TFormAlertServer.PickService: TC40_Alert_Service;
var
  i: Integer;
begin
  Result := nil;
  if (FPhySrv = nil) or (FPhySrv.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
    if FPhySrv.DependNetworkServicePool[i] is TC40_Alert_Service then
      Exit(TC40_Alert_Service(FPhySrv.DependNetworkServicePool[i]));
end;

procedure TFormAlertServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of listening on 10140 silently.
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

  if not FPhySrv.BuildDependNetwork('OpsAlert') then
    FLog.Post('警告：OpsAlert 依赖构建返回失败');

  FSvc := PickService;
  if FSvc <> nil then
    FSvc.OnLog := SvcLog
  else
    FLog.Post('警告：物理服务起来了，但目录里找不到 OpsAlert 实例');

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 OpsAlert', [host, port]));
  FBadge.Caption := '在线 0 个客户端';
  FLog.Post(Format('C4 物理服务已启动 %s:%d，OpsAlert 已实例化', [host, port]));
end;

procedure TFormAlertServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  // Tear the C4 service down completely: BuildDependNetwork makes a fresh
  // OpsAlert instance per call and the port is latched at construction, so a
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

procedure TFormAlertServer.BtnClearClick(Sender: TObject);
begin
  if FSvc = nil then
    begin
      FLog.Post('服务还没启动，先点「启动服务」');
      Exit;
    end;
  FSvc.ClearBoard;
  RefreshBoard;
end;

procedure TFormAlertServer.SvcLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post('[svc] ' + S);
end;

procedure TFormAlertServer.RefreshBoard;
var
  items: TArray<TOpsAlertRec>;
  rows: TArray<TRowItem>;
  i: Integer;
  r: TRowItem;
  times: string;
begin
  if FSvc = nil then
    begin
      FList.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      FStatusLeft.Caption := '服务端是告警板的唯一作者：客户端只投递，不裁定';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  items := FSvc.Items;
  SetLength(rows, Length(items));
  for i := 0 to High(items) do
    begin
      if items[i].Count > 1 then
        times := Format('×%d', [items[i].Count])
      else
        times := '';
      r.Text := Format('%s前   %s   %s %s   %s', [
        OpsSpan(GetTickCount - items[i].Tick),
        LevelText(items[i].Level),
        items[i].Src, times, items[i].Text]);
      r.Color := LevelColor(items[i].Level);
      r.Bold := items[i].Level >= 2;
      rows[i] := r;
    end;
  FList.SetRows(rows);

  FStatVal1.Caption := IntToStr(FSvc.CountOf(0));
  FStatVal2.Caption := IntToStr(FSvc.CountOf(1));
  FStatVal3.Caption := IntToStr(FSvc.CountOf(2));
  FStatVal4.Caption := IntToStr(FSvc.Suppressed);
  FBadge.Caption := Format('在线 %d 个客户端', [FSvc.PeerCount]);
  FStatusLeft.Caption := Format('收到 %d 条上报，其中 %d 条被合并；每条变化都立刻推给所有客户端',
    [FSvc.Received, FSvc.Suppressed]);
  FStatusRight.Caption := FmtClock;
end;

procedure TFormAlertServer.TimerTick(Sender: TObject);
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
