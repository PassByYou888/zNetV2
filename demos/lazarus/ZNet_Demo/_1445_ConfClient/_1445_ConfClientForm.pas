{$mode delphi}{$H+}
unit _1445_ConfClientForm;

{ 1445 - client side of the configuration-centre pair.

  The client never owns a value: it opens a named group on the server, keeps a
  local mirror, and every change it makes goes back over the tunnel. When the
  server pushes a change the mirror is refreshed, so two windows never disagree.

  Numbers stay numbers here: a value that is already an integer is sent back as
  an integer, otherwise the server would quietly turn 帧率 into text. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.Number, Z.Expression, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Var, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormConfClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdGroup: TEdit;
    FEdKey: TEdit;
    FEdValue: TEdit;
    FEdExpr: TEdit;
    FBtnChange: TButton;
    FBtnScript: TButton;
    FBtnGet: TButton;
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
    FPoolBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard3Ctl3: TLabel;
    FCard3Ctl5: TLabel;
    FCard3Ctl9: TLabel;
    FHint2: TLabel;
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
    procedure BtnChangeClick(Sender: TObject);
    procedure BtnScriptClick(Sender: TObject);
    procedure BtnGetClick(Sender: TObject);
  private
    FHost: TC4ClientHost;
    FCli: TC40_Var_Client;
    FPool0: TNumberModulePool;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastState: TC4LinkState;
    FLoggedLinked: Boolean;
    FAttached: Boolean;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FCurGroup: string;
    FGroups: Integer;
    FVars: Integer;
    FChanged: Integer;
    FPushed: Integer;

    procedure TimerTick(Sender: TObject);
    procedure TickInner;
    procedure HostLog(const S: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure DoGroup(const Name_: PSystemString; Obj_: TC40_Var_Service_NM_Pool);
    procedure DoVar(const Name_: PSystemString; Obj_: TNumberModule);
    procedure OnGot(Sender: TC40_Var_Client; L: TC40_Var_NumberModulePool_List);
    procedure OnScript(Sender: TC40_Var_Client; Result_: TExpressionValueVector);
    procedure OnServerChange(Sender: TC40_Var_Client;
      NMPool_: TC40_Var_Service_NM_Pool; NM: TNumberModule);
    procedure RefreshBoard;
  end;

var
  FormConfClient: TFormConfClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10190;

function VarText(const V: Variant): string;
begin
  if VarIsNull(V) or VarIsEmpty(V) then
    Result := '（空）'
  else
    Result := VarToStr(V);
end;

procedure TFormConfClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  { NM_Init insists on a real pool object even when nothing is pre-seeded: it
    walks the list to serialise it, so nil would be read as a crash. }
  FPool0 := TNumberModulePool.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没连上：连上后这里会列出服务端发来的全部键值', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormConfClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
  FPool0.Free;
end;


procedure TFormConfClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnChange.Enabled := AOn;
  FBtnScript.Enabled := AOn;
  FBtnGet.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 Var 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormConfClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FHost.Tunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FHost.Connect(host, Word(port), 'Var', HostLog);
end;

procedure TFormConfClient.BtnCloseClick(Sender: TObject);
begin
  if FHost.Tunnel = nil then
    Exit;
  FCli := nil;
  FHost.Close;
  FLastState := lsIdle;
  FLoggedLinked := False;
  FAttached := False;
  SetConnectedUi(False);
  FLog.Post('C4 隧道已断开');
  RefreshBoard;
end;

procedure TFormConfClient.BtnGetClick(Sender: TObject);
var
  arr: U_StringArray;
begin
  if FCli = nil then
    Exit;
  SetLength(arr, 2);
  arr[0] := '渲染参数';
  arr[1] := '采集参数';
  FCli.NM_GetM(arr, OnGot);
  FLog.Post('向服务端要了这两组的最新值');
end;

procedure TFormConfClient.BtnChangeClick(Sender: TObject);
var
  g, k, v: string;
  pool: TC40_Var_Service_NM_Pool;
  m: TNumberModule;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  g := Trim(FEdGroup.Text);
  k := Trim(FEdKey.Text);
  v := Trim(FEdValue.Text);
  if (g = '') or (k = '') then
    begin
      FLog.Post('组名和键名都要填');
      Exit;
    end;

  { Keep the type the server already has: integers stay integers. }
  pool := FCli.GetNM(g);
  m := nil;
  if pool <> nil then
    m := pool.List[k];
  if (m <> nil) and VarIsOrdinal(m.Value) then
    FCli.NM_Change(g, k, StrToIntDef(v, 0))
  else
    FCli.NM_Change(g, k, v);

  Inc(FChanged);
  FLog.Post(Format('改：%s.%s = %s', [g, k, v]));
end;

procedure TFormConfClient.BtnScriptClick(Sender: TObject);
var
  expr: U_StringArray;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  SetLength(expr, 1);
  expr[0] := Trim(FEdExpr.Text);
  if expr[0] = '' then
    begin
      FLog.Post('表达式是空的');
      Exit;
    end;
  FCli.NM_ScriptM(Trim(FEdGroup.Text), expr, OnScript);
  FLog.Post('算：「' + expr[0] + '」');
end;

procedure TFormConfClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormConfClient.OnGot(Sender: TC40_Var_Client;
  L: TC40_Var_NumberModulePool_List);
var
  i: Integer;
begin
  if L = nil then
    begin
      FLog.Post('服务端没有返回这两组配置');
      Exit;
    end;
  FLog.Post(Format('拿到 %d 组配置的本地镜像', [L.Count]));
  for i := 0 to L.Count - 1 do
    if L[i] <> nil then
      FLog.Post(Format('  %s：%d 个键', [L[i].Name.Text, Integer(L[i].List.Count)]));
  RefreshBoard;
end;

procedure TFormConfClient.OnScript(Sender: TC40_Var_Client;
  Result_: TExpressionValueVector);
var
  i: Integer;
begin
  if Length(Result_) = 0 then
    begin
      FLog.Post('服务端没算出结果，看看表达式里的键名对不对');
      Exit;
    end;
  for i := 0 to High(Result_) do
    FLog.Post(Format('  结果 = %s', [VarText(Result_[i])]));
end;

procedure TFormConfClient.OnServerChange(Sender: TC40_Var_Client;
  NMPool_: TC40_Var_Service_NM_Pool; NM: TNumberModule);
begin
  if (NMPool_ = nil) or (NM = nil) then
    Exit;
  Inc(FPushed);
  FLog.Post(Format('推送：%s.%s = %s', [NMPool_.Name.Text, NM.Name, VarText(NM.Value)]));
end;

procedure TFormConfClient.DoGroup(const Name_: PSystemString;
  Obj_: TC40_Var_Service_NM_Pool);
begin
  if Obj_ = nil then
    Exit;
  Inc(FGroups);
  Inc(FVars, Integer(Obj_.List.Count));
  FCurGroup := Name_^;
  Obj_.List.ProgressM(DoVar);
  FCurGroup := '';
end;

procedure TFormConfClient.DoVar(const Name_: PSystemString; Obj_: TNumberModule);
var
  r: TRowItem;
begin
  if Obj_ = nil then
    Exit;
  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   ·   %s = %s', [FCurGroup, Name_^, VarText(Obj_.Value)]);
  r.Color := clInk;
  r.Bold := False;
  FRows[High(FRows)] := r;
end;

procedure TFormConfClient.RefreshBoard;
begin
  FRows := nil;
  FGroups := 0;
  FVars := 0;
  if FCli <> nil then
    try
      FCli.NMBigPool.ProgressM(DoGroup);
    except
      on e: Exception do
        FLog.Post('刷新池异常：' + e.ClassName + ' ' + e.Message);
    end;
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FGroups);
  FStatVal2.Caption := IntToStr(FVars);
  FStatVal3.Caption := IntToStr(FChanged);
  FStatVal4.Caption := IntToStr(FPushed);
  if FCli = nil then
    FBadge.Caption := '未连接'
  else
    FBadge.Caption := Format('镜像里 %d 项', [FVars]);
  FStatusLeft.Caption := '这些值不是本地存的，是服务端那份的镜像';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormConfClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
  arr: U_StringArray;
begin
  try
    TickInner;
  except
    on e: Exception do
      begin
        FLog.Post('界面循环异常：' + e.ClassName + ' ' + e.Message);
        try
          FLog.Drain;
        except
        end;
      end;
  end;
end;

procedure TFormConfClient.TickInner;
var
  st: TC4LinkState;
  nowTick: Cardinal;
  arr: U_StringArray;
begin
  FLog.Drain;

  st := FHost.Poll;
  if st <> FLastState then
    begin
      FLastState := st;
      case st of
        lsLinked:
          begin
            FCli := nil;
            if FHost.Client <> nil then
              FCli := TC40_Var_Client(FHost.Client);
            if FCli <> nil then
              begin
                FCli.OnChange := OnServerChange;
                SetConnectedUi(True);
                if not FLoggedLinked then
                  begin
                    FLoggedLinked := True;
                    FLog.Post('依赖网络已建成：Var 的双隧道通了');
                  end;
                if not FAttached then
                try
                  FAttached := True;
                  FCli.NM_Init('渲染参数', True, FPool0);
                  FCli.NM_Init('采集参数', True, FPool0);
                  SetLength(arr, 2);
                  arr[0] := '渲染参数';
                  arr[1] := '采集参数';
                  FCli.NM_GetM(arr, OnGot);
                  FLog.Post('已声明打开「渲染参数」「采集参数」，正在拉值');
                except
                  on e: Exception do
                    FLog.Post('连接分支异常：' + e.ClassName + ' ' + e.Message);
                end;
              end
            else
              begin
                PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 Var 客户端');
                FLog.Post('依赖建成但没找到客户端实例，检查 1444 是否发布了 Var');
              end;
          end;
        lsFailed:
          begin
            FLog.Post('依赖网络建立失败：确认 1444 已「启动服务」');
            FHost.Close;
            SetConnectedUi(False);
          end;
      end;
    end;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      try
        RefreshBoard;
      except
        on e: Exception do
          FLog.Post('刷新异常：' + e.ClassName + ' ' + e.Message);
      end;
    end;
end;

end.
