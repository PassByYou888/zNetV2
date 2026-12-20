{$mode delphi}{$H+}
unit _1439_WatchClientForm;

{ 1439 - client side of the water-mark pair.

  This half is the one being watched: it produces a water mark that walks up and
  then falls back, which is enough to make the server flip its verdict twice. The
  threshold is not this side's business - it sends a sample and lets the server
  decide - so a 0 in the limit field means "use yours". }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_Ops,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormWatchClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdSrc: TEdit;
    FBtnOnce: TButton;
    FBtnAuto: TButton;
    FBtnAck: TButton;
    FCapValue: TLabel;
    FCapLimit: TLabel;
    FGauge: TPaintBox;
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
    FCard2Ctl9: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FListBox: TPaintBox;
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
    procedure BtnAckClick(Sender: TObject);
    procedure GaugePaint(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FTunnel: TC40_PhysicsTunnel;
    FCli: TC40_Watch_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastReport: Cardinal;
    FAuto: Boolean;
    FValue: Double;
    FLimitSeen: Double;
    FReports: Integer;
    FAlarms: Integer;
    FRecovers: Integer;
    FAcked: Integer;
    FLastAlarmId: Integer;
    FLock: TCriticalSection;
    FItems: TArray<TOpsAlarm>;
    GBuildDone: Boolean;
    GBuildState: Boolean;

    FList: TRowList;

    procedure BuildDone(const state: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure OnAlarm(const ARecover: Boolean; const AId: Integer;
      const ASrc, AKind: string; const AValue, ALimit: Double);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure RefreshBoard;
    procedure Push(const ARecover: Boolean; const AId: Integer; const ASrc,
      AKind: string; const AValue, ALimit: Double);
    procedure Step;
  end;

var
  FormWatchClient: TFormWatchClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10160;
  CReportMs = 500;

procedure TFormWatchClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FValue := 24;
  FLimitSeen := 0;
  FLastAlarmId := -1;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没有事件：等服务端判定你越线', 28);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  SetConnectedUi(False);
  RefreshBoard;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormWatchClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    begin
      FCli.OnAlarm := nil;
      FCli := nil;
    end;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FLock.Free;
end;


procedure TFormWatchClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnOnce.Enabled := AOn;
  FBtnAuto.Enabled := AOn;
  FBtnAck.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 OpsWatch 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormWatchClient.BtnConnectClick(Sender: TObject);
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
  if not FTunnel.ResetDepend(Us('OpsWatch')) then
    FLog.Post('提示：OpsWatch 客户端类未注册，依赖不会成立');
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FLog.Post(Format('连接 %s:%d，声明依赖 OpsWatch', [host, port]));

  // FPC has no anonymous procedures: the callback is a real method below.
  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormWatchClient.BuildDone(const state: Boolean);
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
          FLog.Post('依赖网络已建成：OpsWatch 的双隧道通了')
        else
          FLog.Post('依赖网络建立失败：确认 1438 已「启动服务」');
end;

procedure TFormWatchClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  FAuto := False;
  FBtnAuto.Caption := '自动灌水';
  if FCli <> nil then
    begin
      FCli.OnAlarm := nil;
      FCli := nil;
    end;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  FLock.Enter;
  try
    FItems := nil;
  finally
    FLock.Leave;
  end;
  FList.Clear;
  FBadge.Caption := '未连接';
  FLog.Post('C4 隧道已断开');
  RefreshBoard;
end;

procedure TFormWatchClient.Step;
begin
  // Up in small steps, then back to the bottom when it runs out of headroom:
  // one sweep produces exactly one crossing and one recovery.
  FValue := FValue + RandomRange(3, 9);
  if FValue > 118 then
    FValue := 8 + Random(6);
  FGauge.Invalidate;
end;

procedure TFormWatchClient.BtnOnceClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  Step;
  // Limit 0 means "judge with yours": the threshold belongs to the server.
  FCli.Water(Trim(FEdSrc.Text), '水位', FValue, 0);
  Inc(FReports);
  FLog.Post(Format('上报水位 %.0f', [FValue]));
  RefreshBoard;
end;

procedure TFormWatchClient.BtnAutoClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FAuto := not FAuto;
  if FAuto then
    begin
      FBtnAuto.Caption := '停止灌水';
      FLog.Post('已开始自动灌水：每 500 ms 一个样本');
    end
  else
    begin
      FBtnAuto.Caption := '自动灌水';
      FLog.Post('已停止自动灌水');
    end;
end;

procedure TFormWatchClient.BtnAckClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if FLastAlarmId < 0 then
    begin
      FLog.Post('还没有可确认的报警');
      Exit;
    end;
  FCli.Ack(FLastAlarmId);
  Inc(FAcked);
  FLog.Post(Format('已确认报警 #%d', [FLastAlarmId]));
  RefreshBoard;
end;

procedure TFormWatchClient.OnAlarm(const ARecover: Boolean; const AId: Integer;
  const ASrc, AKind: string; const AValue, ALimit: Double);
begin
  Push(ARecover, AId, ASrc, AKind, AValue, ALimit);
  FLock.Enter;
  try
    if ARecover then
      Inc(FRecovers)
    else
      begin
        Inc(FAlarms);
        FLastAlarmId := AId;
      end;
    FLimitSeen := ALimit;
  finally
    FLock.Leave;
  end;
end;

procedure TFormWatchClient.Push(const ARecover: Boolean; const AId: Integer;
  const ASrc, AKind: string; const AValue, ALimit: Double);
var
  i: Integer;
  rec: TOpsAlarm;
begin
  rec.Id := AId;
  rec.Tick := GetTickCount;
  rec.Src := ASrc;
  rec.Kind := AKind;
  rec.Value := AValue;
  rec.Limit := ALimit;
  rec.Recover := ARecover;
  rec.Acks := 0;

  FLock.Enter;
  try
    SetLength(FItems, Length(FItems) + 1);
    for i := High(FItems) downto 1 do
      FItems[i] := FItems[i - 1];
    FItems[0] := rec;
    if Length(FItems) > 40 then
      SetLength(FItems, 40);
  finally
    FLock.Leave;
  end;
end;

procedure TFormWatchClient.GaugePaint(Sender: TObject);
var
  r: TRect;
  ratio, limRatio: Double;
  fill: TColor;
  x: Integer;
  lim: Double;
begin
  if FGauge.Width < 40 then
    Exit;
  r := Rect(0, 20, FGauge.Width, FGauge.Height - 4);
  lim := FLimitSeen;
  if lim <= 0 then
    lim := 80;
  ratio := EnsureRange(FValue / 130, 0, 1);
  limRatio := EnsureRange(lim / 130, 0, 1);

  if FValue >= lim then
    fill := clBad
  else if FValue >= lim * 0.8 then
    fill := clWarn
  else
    fill := clOk;

  DrawMeter(FGauge.Canvas, r, ratio, fill, clPanelTint, 6);

  // The threshold line is drawn on top of the bar: it is the only thing that
  // explains why a value that looks fine is about to be called an alarm.
  x := Round((r.Right - r.Left) * limRatio);
  FGauge.Canvas.Pen.Color := clInk;
  FGauge.Canvas.Pen.Width := 2;
  FGauge.Canvas.MoveTo(x, r.Top - 14);
  FGauge.Canvas.LineTo(x, r.Bottom + 2);
  FGauge.Canvas.Pen.Width := 1;
end;

procedure TFormWatchClient.TimerTick(Sender: TObject);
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
              if FTunnel.DependNetworkClientPool[i] is TC40_Watch_Client then
                begin
                  FCli := TC40_Watch_Client(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.OnAlarm := OnAlarm;
              SetConnectedUi(True);
              FBadge.Caption := '已连接 127.0.0.1';
            end
          else
            begin
              PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 OpsWatch 客户端');
              FLog.Post('依赖建成但没找到客户端实例，检查 1438 是否发布了 OpsWatch');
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
  if FAuto and (FCli <> nil) and (nowTick - FLastReport >= CReportMs) then
    begin
      FLastReport := nowTick;
      Step;
      FCli.Water(Trim(FEdSrc.Text), '水位', FValue, 0);
      Inc(FReports);
    end;

  if nowTick - FLastUi >= 250 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

procedure TFormWatchClient.RefreshBoard;
var
  items: TArray<TOpsAlarm>;
  rows: TArray<TRowItem>;
  i, reps, al, re, ak: Integer;
  r: TRowItem;
begin
  reps := 0;
  al := 0;
  re := 0;
  ak := 0;
  FLock.Enter;
  try
    items := FItems;
    reps := FReports;
    al := FAlarms;
    re := FRecovers;
    ak := FAcked;
  finally
    FLock.Leave;
  end;

  SetLength(rows, Length(items));
  for i := 0 to High(items) do
    begin
      if items[i].Recover then
        begin
          r.Text := Format('恢复   %s   %.1f < %.0f', [items[i].Src, items[i].Value, items[i].Limit]);
          r.Color := clOk;
          r.Bold := False;
        end
      else
        begin
          r.Text := Format('越线   %s   %.1f ≥ %.0f   #%d',
            [items[i].Src, items[i].Value, items[i].Limit, items[i].Id]);
          r.Color := clBad;
          r.Bold := True;
        end;
      rows[i] := r;
    end;
  FList.SetRows(rows);

  FStatVals[0].Caption := IntToStr(reps);
  FStatVals[1].Caption := IntToStr(al);
  FStatVals[2].Caption := IntToStr(re);
  FStatVals[3].Caption := IntToStr(ak);
  if FCapValue <> nil then
    FCapValue.Caption := Format('当前水位 %.0f', [FValue]);
  if FCapLimit <> nil then
    begin
      if FLimitSeen > 0 then
        FCapLimit.Caption := Format('阈值 %.0f（服务端定）', [FLimitSeen])
      else
        FCapLimit.Caption := '阈值以服务端为准';
    end;
  FStatusLeft.Caption := '这一端只产生样本：越线与恢复的判定都在服务端';
  FStatusRight.Caption := FmtClock;
end;

end.
