unit _1440_AuditServerForm;

{ 1440 - server side of the audit pair.

  OpsAudit is a checklist protocol: the server owns the sheet, every inspector
  pulls the same sheet, and each verdict is submitted as it is decided rather
  than as one batch at the end. That way the board here fills in while the
  inspection is still running, which is the whole point of the protocol. }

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
  TFormAuditServer = class(TForm)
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
    FSheetBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FSessBox: TPaintBox;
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
    FStatCap5: TLabel;
    FStatVal5: TLabel;
    FStatCap6: TLabel;
    FStatVal6: TLabel;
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
  private
    FStatVals: TArray<TLabel>;
    FPhySrv: TC40_PhysicsService;
    FSvc: TC40_Audit_Service;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FSheet: TRowList;
    FSess: TRowList;

    procedure TimerTick(Sender: TObject);
    procedure SvcLog(const S: string);
    procedure RefreshBoard;
    function PickService: TC40_Audit_Service;
  end;

var
  FormAuditServer: TFormAuditServer;

implementation

{$R *.dfm}

const
  CDefaultPort = 10170;

procedure TFormAuditServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FSheet := TRowList.CreateOn(FSheetBox, '服务还没起来：清单要等服务端发布才有', 30);
  FSess := TRowList.CreateOn(FSessBox, '还没有巡检员交回结果', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5, FStatVal6];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormAuditServer.FormDestroy(Sender: TObject);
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
      // with the main thread in Wait/Executive until it is killed (3 of 3 runs).
      // A console program disposing the same object exits in ~200 ms, so it is a
      // teardown defect under a VCL host, not this form. One object is reclaimed
      // by the OS at exit; a window that will not close is the worse trade.
      FPhySrv.StopService;
      FPhySrv := nil;
    end;
end;


function TFormAuditServer.PickService: TC40_Audit_Service;
var
  i: Integer;
begin
  Result := nil;
  if (FPhySrv = nil) or (FPhySrv.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
    if FPhySrv.DependNetworkServicePool[i] is TC40_Audit_Service then
      Exit(TC40_Audit_Service(FPhySrv.DependNetworkServicePool[i]));
end;

procedure TFormAuditServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of listening on 10170 silently.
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

  if not FPhySrv.BuildDependNetwork('OpsAudit') then
    FLog.Post('警告：OpsAudit 依赖构建返回失败');

  FSvc := PickService;
  if FSvc <> nil then
    FSvc.OnLog := SvcLog
  else
    FLog.Post('警告：物理服务起来了，但目录里找不到 OpsAudit 实例');

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 OpsAudit', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，OpsAudit 已实例化', [host, port]));
  if FSvc <> nil then
    FLog.Post(Format('清单共 %d 项，等巡检端来取', [FSvc.ItemCount]));
  RefreshBoard;
end;

procedure TFormAuditServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  // Tear the C4 service down completely: BuildDependNetwork makes a fresh
  // OpsAudit instance per call and the port is latched at construction, so a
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

procedure TFormAuditServer.SvcLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post('[svc] ' + S);
end;

procedure TFormAuditServer.RefreshBoard;
var
  names: TArray<string>;
  sheet, sess: TArray<TRowItem>;
  list: TArray<TOpsAuditSess>;
  i: Integer;
  r: TRowItem;
begin
  if FSvc = nil then
    begin
      FSheet.Clear;
      FSess.Clear;
      for i := 0 to 5 do
        if FStatVals[0 + (i)] <> nil then
          FStatVals[0 + (i)].Caption := '—';
      Exit;
    end;

  names := FSvc.ItemNames;
  list := FSvc.SessionList;

  // The sheet is configuration: the server publishes it and never edits it from
  // this board, so the rows only carry the order and the wording.
  SetLength(sheet, Length(names));
  for i := 0 to High(names) do
    begin
      r.Text := Format('%d. %s', [i + 1, names[i]]);
      r.Color := clInk;
      r.Bold := False;
      sheet[i] := r;
    end;
  FSheet.SetRows(sheet);

  SetLength(sess, Length(list));
  for i := 0 to High(list) do
    begin
      // Once every item is settled the elapsed time stops meaning anything, so
      // the row says so instead of counting up forever afterwards.
      if list[i].Done >= Length(names) then
        r.Text := Format('%s   交回 %d/%d   通过 %d   警告 %d   失败 %d   已完成',
          [list[i].Name, list[i].Done, Length(names), list[i].Pass, list[i].Warn,
           list[i].Fail])
      else
        r.Text := Format('%s   交回 %d/%d   通过 %d   警告 %d   失败 %d   已跑 %s',
          [list[i].Name, list[i].Done, Length(names), list[i].Pass, list[i].Warn,
           list[i].Fail, OpsSpan(GetTickCount - list[i].StartTick)]);
      if list[i].Fail > 0 then
        begin
          r.Color := clBad;
          r.Bold := True;
        end
      else if list[i].Warn > 0 then
        begin
          r.Color := clWarn;
          r.Bold := False;
        end
      else
        begin
          r.Color := clOk;
          r.Bold := False;
        end;
      sess[i] := r;
    end;
  FSess.SetRows(sess);

  FStatVals[0].Caption := IntToStr(FSvc.Results);
  FStatVals[1].Caption := IntToStr(FSvc.Sessions);
  FStatVals[2].Caption := IntToStr(FSvc.Finished);
  FStatVals[3].Caption := IntToStr(FSvc.TotalPass);
  FStatVals[4].Caption := IntToStr(FSvc.TotalWarn);
  FStatVals[5].Caption := IntToStr(FSvc.TotalFail);
  FBadge.Caption := Format('%d 位巡检员 · 清单 %d 项', [FSvc.Sessions, Length(names)]);
  FStatusLeft.Caption := '清单是服务端配置，巡检端只能照单判、逐项交，不能自己改题';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormAuditServer.TimerTick(Sender: TObject);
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
