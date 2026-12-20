{$mode delphi}{$H+}
unit _1447_AliasClientForm;

{ 1447 - client side of the name-book pair.

  Everything here is a query against the server's table: look one name up, look
  all of them up with an empty filter, write one, drop one. The list on screen is
  whatever the server last answered, never a local guess. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Alias, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAliasClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdName: TEdit;
    FEdTarget: TEdit;
    FBtnLook: TButton;
    FBtnAll: TButton;
    FBtnSet: TButton;
    FBtnDrop: TButton;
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
    FCard3Ctl5: TLabel;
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
    procedure BtnLookClick(Sender: TObject);
    procedure BtnAllClick(Sender: TObject);
    procedure BtnSetClick(Sender: TObject);
    procedure BtnDropClick(Sender: TObject);
  private
    FHost: TC4ClientHost;
    FCli: TC40_Alias_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastState: TC4LinkState;
    FLoggedLinked: Boolean;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FNames: Integer;
    FLooked: Integer;
    FSet: Integer;
    FDropped: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure OnAlias(Sender: TC40_Alias_Client; NameKey_: THashStringList);
    procedure DoRow(Sender: THashStringList; Name_: PSystemString;
      const V: SystemString);
    procedure RefreshBoard;
  end;

var
  FormAliasClient: TFormAliasClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10220;

procedure TFormAliasClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没连上：连上后会列出服务端那整张表', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormAliasClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
end;


procedure TFormAliasClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnLook.Enabled := AOn;
  FBtnAll.Enabled := AOn;
  FBtnSet.Enabled := AOn;
  FBtnDrop.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 Alias 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormAliasClient.BtnConnectClick(Sender: TObject);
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
  FHost.Connect(host, Word(port), 'Alias', HostLog);
end;

procedure TFormAliasClient.BtnCloseClick(Sender: TObject);
begin
  if FHost.Tunnel = nil then
    Exit;
  FCli := nil;
  FHost.Close;
  FLastState := lsIdle;
  FLoggedLinked := False;
  SetConnectedUi(False);
  FLog.Post('C4 隧道已断开');
  FPool.Clear;
  RefreshBoard;
end;

procedure TFormAliasClient.BtnLookClick(Sender: TObject);
var
  arr: U_ArrayString;
  nm: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  nm := Trim(FEdName.Text);
  if nm = '' then
    begin
      FLog.Post('要查的名字是空的');
      Exit;
    end;
  SetLength(arr, 1);
  arr[0] := nm;
  FCli.GetAlias_M(arr, OnAlias);
  Inc(FLooked);
  FLog.Post('查：「' + nm + '」');
end;

procedure TFormAliasClient.BtnAllClick(Sender: TObject);
begin
  if FCli = nil then
    Exit;
  FCli.SearchAlias_M('', OnAlias);
  FLog.Post('要了整张表（空过滤等于全部）');
end;

procedure TFormAliasClient.BtnSetClick(Sender: TObject);
var
  nm, tg: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  nm := Trim(FEdName.Text);
  tg := Trim(FEdTarget.Text);
  if (nm = '') or (tg = '') then
    begin
      FLog.Post('短名和目标都要填');
      Exit;
    end;
  FCli.SetAlias(nm, tg);
  Inc(FSet);
  FLog.Post(Format('记下：%s → %s', [nm, tg]));
  FCli.SearchAlias_M('', OnAlias);
end;

procedure TFormAliasClient.BtnDropClick(Sender: TObject);
var
  nm: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  nm := Trim(FEdName.Text);
  if nm = '' then
    begin
      FLog.Post('要删的名字是空的');
      Exit;
    end;
  FCli.RemoveAlias(nm);
  Inc(FDropped);
  FLog.Post('删了：「' + nm + '」');
  FCli.SearchAlias_M('', OnAlias);
end;

procedure TFormAliasClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormAliasClient.DoRow(Sender: THashStringList;
  Name_: PSystemString; const V: SystemString);
var
  r: TRowItem;
begin
  Inc(FNames);
  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   →   %s', [Name_^, V]);
  r.Color := clInk;
  r.Bold := False;
  FRows[High(FRows)] := r;
end;

procedure TFormAliasClient.OnAlias(Sender: TC40_Alias_Client;
  NameKey_: THashStringList);
begin
  FRows := nil;
  FNames := 0;
  if NameKey_ <> nil then
    NameKey_.ProgressM(DoRow);
  FPool.SetRows(FRows);
  if FNames = 0 then
    FLog.Post('服务端答：没有匹配的名字')
  else
    FLog.Post(Format('服务端答了 %d 条', [FNames]));
  FStatVal1.Caption := IntToStr(FNames);
end;

procedure TFormAliasClient.RefreshBoard;
begin
  FStatVal2.Caption := IntToStr(FLooked);
  FStatVal3.Caption := IntToStr(FSet);
  FStatVal4.Caption := IntToStr(FDropped);
  if FCli = nil then
    FBadge.Caption := '未连接'
  else
    FBadge.Caption := Format('表里 %d 条', [FNames]);
  FStatusLeft.Caption := '这张表在服务端，本地只是刚才那次答复';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormAliasClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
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
              FCli := TC40_Alias_Client(FHost.Client);
            if FCli <> nil then
              begin
                SetConnectedUi(True);
                if not FLoggedLinked then
                  begin
                    FLoggedLinked := True;
                    FLog.Post('依赖网络已建成：Alias 的双隧道通了');
                    FCli.SearchAlias_M('', OnAlias);
                  end;
              end
            else
              begin
                PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 Alias 客户端');
                FLog.Post('依赖建成但没找到客户端实例，检查 1446 是否发布了 Alias');
              end;
          end;
        lsFailed:
          begin
            FLog.Post('依赖网络建立失败：确认 1446 已「启动服务」');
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
