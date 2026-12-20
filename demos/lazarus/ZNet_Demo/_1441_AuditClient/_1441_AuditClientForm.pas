{$mode delphi}{$H+}
unit _1441_AuditClientForm;

{ 1441 - client side of the audit pair.

  An inspector's side: pull the sheet from the server, then decide it item by
  item. Each verdict goes back the moment it is decided, so the server's board
  grows while this one is still working, and the summary card reads the server's
  own aggregation instead of trusting local counters. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_Ops,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAuditClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdName: TEdit;
    FBtnPull: TButton;
    FBtnRun: TButton;
    FBtnReset: TButton;
    FCapProg: TLabel;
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
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FSheetBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FSessBox: TPaintBox;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnPullClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure BtnResetClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FTunnel: TC40_PhysicsTunnel;
    FCli: TC40_Audit_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastStep: Cardinal;
    FLastReport: Cardinal;
    FRunning: Boolean;
    FReportBusy: Boolean;
    FRows: TArray<string>;
    FStates: TArray<Integer>;
    FDone, FPass, FWarn, FFail: Integer;
    FSessRows: TArray<TRowItem>;
    FSessionCount: Integer;
    FSheetCount: Integer;
    GBuildDone: Boolean;
    GBuildState: Boolean;

    FCbVerdict: TComboBox;
    FSheet: TRowList;
    FSess: TRowList;

    procedure BuildDone(const state: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure OnTask(Sender: TPeerIO; Result_: TDFE);
    procedure OnReport(Sender: TPeerIO; Result_: TDFE);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure RefreshBoard;
    function NextIndex: Integer;
    function VerdictFor(const AIndex: Integer): Integer;
    procedure SubmitOne(const AIndex: Integer);
  end;

var
  FormAuditClient: TFormAuditClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10170;
  CStepMs = 700;

procedure TFormAuditClient.FormCreate(Sender: TObject);
var
  card: TCard;
begin
  FLog := TLogPump.Create(FLogMemo);
  FSheet := TRowList.CreateOn(FSheetBox, '还没取清单：点「取清单」向服务端要一份', 30);
  FSess := TRowList.CreateOn(FSessBox, '服务端还没有收到任何结果', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FCbVerdict := TComboBox.Create(Self);
  FCbVerdict.Parent := FCard5Body;
  FCbVerdict.Left := 524;
  FCbVerdict.Top := 20;
  FCbVerdict.Width := 150;
  FCbVerdict.Style := csDropDownList;
  FCbVerdict.Font.Assign(UiFont(10));
  FCbVerdict.Items.Add('自动判定');
  FCbVerdict.Items.Add('全部通过');
  FCbVerdict.Items.Add('全部警告');
  FCbVerdict.Items.Add('全部失败');
  FCbVerdict.ItemIndex := 0;
  SetConnectedUi(False);
  RefreshBoard;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormAuditClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
end;


procedure TFormAuditClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnPull.Enabled := AOn;
  FBtnRun.Enabled := AOn;
  FBtnReset.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 OpsAudit 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormAuditClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FTunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);

  GBuildDone := False;
  GBuildState := False;

  // C4 builds its tunnel engine from this global class; left at the default it
  // picks the backend whose handshake never finishes on this machine.
  C40_PhysicsClientClass := TPhysicsClient;
  FTunnel := TC40_PhysicsTunnel.Create(Us(host), Word(port));
  if not FTunnel.ResetDepend(Us('OpsAudit')) then
    FLog.Post('提示：OpsAudit 客户端类未注册，依赖不会成立');
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FLog.Post(Format('连接 %s:%d，声明依赖 OpsAudit', [host, port]));

  // FPC has no anonymous procedures: the callback is a real method below.
  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormAuditClient.BuildDone(const state: Boolean);
    begin
      GBuildState := state;
      GBuildDone := True;
end;

procedure TFormAuditClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  FRunning := False;
  FBtnRun.Caption := '开始巡检';
  FCli := nil;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  FLog.Post('C4 隧道已断开');
end;

procedure TFormAuditClient.BtnPullClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FCli.Inspector := Trim(FEdName.Text);
  if FCli.Inspector = '' then
    FCli.Inspector := '巡检员';
  FCli.Task(OnTask);
  FLog.Post('已向服务端请求巡检清单');
end;

procedure TFormAuditClient.OnTask(Sender: TPeerIO; Result_: TDFE);
var
  n, i: Integer;
begin
  if FClosing or (Result_ = nil) then
    Exit;
  n := Result_.R.ReadInteger;
  SetLength(FRows, n);
  SetLength(FStates, n);
  for i := 0 to n - 1 do
    begin
      FRows[i] := Result_.R.ReadString;
      FStates[i] := -1;
    end;
  Result_.R.ReadCardinal; // server clock, not needed here
  FSheetCount := n;
  FDone := 0;
  FPass := 0;
  FWarn := 0;
  FFail := 0;
  FLog.Post(Format('收到清单 %d 项', [n]));
  RefreshBoard;
end;

procedure TFormAuditClient.BtnRunClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if Length(FRows) = 0 then
    begin
      FLog.Post('先点「取清单」，没有清单就没法巡检');
      Exit;
    end;
  if NextIndex < 0 then
    begin
      FLog.Post('这一份清单已经判完了，要重跑先「清空服务端」再「取清单」');
      Exit;
    end;
  FRunning := not FRunning;
  if FRunning then
    begin
      FBtnRun.Caption := '暂停巡检';
      FLog.Post(Format('开始巡检：%s，每 700 ms 判一项', [FCli.Inspector]));
    end
  else
    begin
      FBtnRun.Caption := '开始巡检';
      FLog.Post('巡检已暂停');
    end;
end;

procedure TFormAuditClient.BtnResetClick(Sender: TObject);
var
  i: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FCli.Reset;
  for i := 0 to High(FStates) do
    FStates[i] := -1;
  FDone := 0;
  FPass := 0;
  FWarn := 0;
  FFail := 0;
  FRunning := False;
  FBtnRun.Caption := '开始巡检';
  FLog.Post('已清空服务端结果，本端清单标记一并复位');
  RefreshBoard;
end;

function TFormAuditClient.NextIndex: Integer;
var
  i: Integer;
begin
  for i := 0 to High(FStates) do
    if FStates[i] < 0 then
      Exit(i);
  Result := -1;
end;

function TFormAuditClient.VerdictFor(const AIndex: Integer): Integer;
var
  pick: Integer;
begin
  pick := FCbVerdict.ItemIndex;
  if pick = 1 then
    Exit(0);
  if pick = 2 then
    Exit(1);
  if pick = 3 then
    Exit(2);

  // "Auto" is a fixed rule, not a coin toss, so the same sheet always produces
  // the same report: anything about spare capacity is the one that usually warns,
  // and a backup job that has not run is the one that fails.
  if AIndex < Length(FRows) then
    begin
      if Pos('余量', FRows[AIndex]) > 0 then
        Exit(1);
      if Pos('备份', FRows[AIndex]) > 0 then
        Exit(2);
    end;
  Result := 0;
end;

procedure TFormAuditClient.SubmitOne(const AIndex: Integer);
var
  st: Integer;
begin
  if (FCli = nil) or (AIndex < 0) or (AIndex >= Length(FStates)) then
    Exit;
  st := VerdictFor(AIndex);
  FStates[AIndex] := st;
  Inc(FDone);
  case st of
    0: Inc(FPass);
    1: Inc(FWarn);
  else
    Inc(FFail);
  end;
  FCli.Inspector := Trim(FEdName.Text);
  if FCli.Inspector = '' then
    FCli.Inspector := '巡检员';
  FCli.Submit(AIndex, st, '');
  FLog.Post(Format('第 %d 项 %s → %s', [AIndex + 1, FRows[AIndex], AuditStateText(st)]));
  RefreshBoard;
end;

procedure TFormAuditClient.OnReport(Sender: TPeerIO; Result_: TDFE);
var
  items, sess, i, done, pass, warn, fail: Integer;
  nm: string;
  r: TRowItem;
begin
  FReportBusy := False;
  if FClosing or (Result_ = nil) then
    Exit;
  items := Result_.R.ReadInteger;
  sess := Result_.R.ReadInteger;
  SetLength(FSessRows, sess);
  for i := 0 to sess - 1 do
    begin
      nm := Result_.R.ReadString;
      done := Result_.R.ReadInteger;
      pass := Result_.R.ReadInteger;
      warn := Result_.R.ReadInteger;
      fail := Result_.R.ReadInteger;
      r.Text := Format('%s   交回 %d/%d   通过 %d   警告 %d   失败 %d',
        [nm, done, items, pass, warn, fail]);
      if fail > 0 then
        begin
          r.Color := clBad;
          r.Bold := True;
        end
      else if warn > 0 then
        begin
          r.Color := clWarn;
          r.Bold := False;
        end
      else
        begin
          r.Color := clOk;
          r.Bold := False;
        end;
      FSessRows[i] := r;
    end;
  FSessionCount := sess;
  FSess.SetRows(FSessRows);
end;

procedure TFormAuditClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  i, idx: Integer;
begin
  if FTunnel <> nil then
    FTunnel.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  if GBuildDone and (FTunnel <> nil) then
    begin
      GBuildDone := False;
      if GBuildState then
        begin
          FCli := nil;
          if FTunnel.DependNetworkClientPool <> nil then
            for i := 0 to FTunnel.DependNetworkClientPool.Count - 1 do
              if FTunnel.DependNetworkClientPool[i] is TC40_Audit_Client then
                begin
                  FCli := TC40_Audit_Client(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.Inspector := Trim(FEdName.Text);
              SetConnectedUi(True);
              FBadge.Caption := '已连接 127.0.0.1';
              FLog.Post('依赖网络已建成：OpsAudit 的双隧道通了');
            end
          else
            begin
              PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 OpsAudit 客户端');
              FLog.Post('依赖建成但没找到客户端实例，检查 1440 是否发布了 OpsAudit');
            end;
        end
      else
        begin
          FLog.Post('依赖网络建立失败：确认 1440 已「启动服务」');
          if FTunnel <> nil then
            begin
              DisposeObject(FTunnel);
              FTunnel := nil;
            end;
          SetConnectedUi(False);
        end;
    end;

  nowTick := GetTickCount;
  if FRunning and (FCli <> nil) and (nowTick - FLastStep >= CStepMs) then
    begin
      FLastStep := nowTick;
      idx := NextIndex;
      if idx < 0 then
        begin
          FRunning := False;
          FBtnRun.Caption := '开始巡检';
          FLog.Post('清单已判完，结果都交上去了');
        end
      else
        SubmitOne(idx);
    end;

  // The summary card must show the server's numbers, not this side's, so it is
  // re-read from the server while connected.
  if (FCli <> nil) and (not FReportBusy) and (nowTick - FLastReport >= 1000) then
    begin
      FLastReport := nowTick;
      FReportBusy := True;
      FCli.Report(OnReport);
    end;

  if nowTick - FLastUi >= 250 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

procedure TFormAuditClient.RefreshBoard;
var
  rows: TArray<TRowItem>;
  i: Integer;
  r: TRowItem;
begin
  SetLength(rows, Length(FRows));
  for i := 0 to High(FRows) do
    begin
      if FStates[i] < 0 then
        begin
          r.Text := Format('%d. %s      待检', [i + 1, FRows[i]]);
          r.Color := clInkFaint;
          r.Bold := False;
        end
      else
        begin
          r.Text := Format('%d. %s      %s', [i + 1, FRows[i], AuditStateText(FStates[i])]);
          case FStates[i] of
            0:
              begin
                r.Color := clOk;
                r.Bold := False;
              end;
            1:
              begin
                r.Color := clWarn;
                r.Bold := False;
              end;
          else
            begin
              r.Color := clBad;
              r.Bold := True;
            end;
          end;
        end;
      rows[i] := r;
    end;
  FSheet.SetRows(rows);

  if FSheetCount > 0 then
    FCapProg.Caption := Format('%s：已判 %d / %d 项', [Trim(FEdName.Text), FDone, FSheetCount])
  else
    FCapProg.Caption := '清单未取';

  FStatVals[0].Caption := IntToStr(FDone);
  FStatVals[1].Caption := IntToStr(FPass);
  FStatVals[2].Caption := IntToStr(FWarn);
  FStatVals[3].Caption := IntToStr(FFail);
  FStatusLeft.Caption := '每判一项立刻交一项，服务端那边是边跑边涨的';
  FStatusRight.Caption := FmtClock;
  if FSessionCount > 0 then
    FBadge.Caption := Format('服务端已记录 %d 位巡检员', [FSessionCount]);
end;

end.
