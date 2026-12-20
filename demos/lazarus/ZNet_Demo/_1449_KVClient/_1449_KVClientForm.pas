{$mode delphi}{$H+}
unit _1449_KVClientForm;

{ 1449 - client side of the small data store pair.

  The whole table comes down in one answer (GetTE), so the client can show it as
  text without guessing at the layout: sections are the bracketed lines, keys are
  the ones with an equals sign. Writing a key goes back as one small command. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.TextDataEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_TEKeyValue, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormKVClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdTable: TEdit;
    FEdSection: TEdit;
    FEdKey: TEdit;
    FEdValue: TEdit;
    FBtnGet: TButton;
    FBtnWrite: TButton;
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
    FCard3Ctl7: TLabel;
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
    procedure BtnGetClick(Sender: TObject);
    procedure BtnWriteClick(Sender: TObject);
  private
    FHost: TC4ClientHost;
    FCli: TC40_TEKeyValue_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastState: TC4LinkState;
    FLoggedLinked: Boolean;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FSections: Integer;
    FItems: Integer;
    FWrote: Integer;
    FFetched: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure OnTE(Sender: TC40_TEKeyValue_Client; TE: THashTextEngine);
    procedure RefreshBoard;
  end;

var
  FormKVClient: TFormKVClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10230;

procedure TFormKVClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没连上：连上后这里就是那张表的原文', 26);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormKVClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
end;


procedure TFormKVClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnGet.Enabled := AOn;
  FBtnWrite.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 TEKeyValue 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormKVClient.BtnConnectClick(Sender: TObject);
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
  FHost.Connect(host, Word(port), 'TEKeyValue', HostLog);
end;

procedure TFormKVClient.BtnCloseClick(Sender: TObject);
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

procedure TFormKVClient.BtnGetClick(Sender: TObject);
var
  nm: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  nm := Trim(FEdTable.Text);
  if nm = '' then
    begin
      FLog.Post('表名是空的');
      Exit;
    end;
  FCli.GetTE_M(nm, OnTE);
  Inc(FFetched);
  FLog.Post('要整张表：「' + nm + '」');
end;

procedure TFormKVClient.BtnWriteClick(Sender: TObject);
var
  t, s, k, v: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  t := Trim(FEdTable.Text);
  s := Trim(FEdSection.Text);
  k := Trim(FEdKey.Text);
  v := Trim(FEdValue.Text);
  if (t = '') or (s = '') or (k = '') then
    begin
      FLog.Post('表名、节、键都要填');
      Exit;
    end;
  FCli.SetTextValue(t, s, k, v);
  Inc(FWrote);
  FLog.Post(Format('写：%s / %s / %s = %s', [t, s, k, v]));
  FCli.GetTE_M(t, OnTE);
end;

procedure TFormKVClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ The answer is already a text engine, so the table itself is the display: walk
  its text and mark the bracketed lines as section headers. }
procedure TFormKVClient.OnTE(Sender: TC40_TEKeyValue_Client; TE: THashTextEngine);
var
  lines: TStringList;
  i: Integer;
  s: string;
  r: TRowItem;
begin
  FRows := nil;
  FSections := 0;
  FItems := 0;
  if TE = nil then
    begin
      FLog.Post('服务端没有这张表');
      FPool.SetRows(FRows);
      Exit;
    end;

  FSections := Length(TE.GetSectionNameArry);
  FItems := TE.Count;
  lines := TStringList.Create;
  try
    lines.Text := TE.AsText;
    for i := 0 to lines.Count - 1 do
      begin
        s := Trim(lines[i]);
        if s = '' then
          Continue;
        SetLength(FRows, Length(FRows) + 1);
        if (s[1] = '[') then
          begin
            r.Text := s;
            r.Color := clAccent;
            r.Bold := True;
          end
        else
          begin
            r.Text := '    ' + s;
            r.Color := clInk;
            r.Bold := False;
          end;
        FRows[High(FRows)] := r;
      end;
  finally
    lines.Free;
  end;
  FPool.SetRows(FRows);
  FLog.Post(Format('拿到整张表：%d 节 %d 项', [FSections, FItems]));
  RefreshBoard;
end;

procedure TFormKVClient.RefreshBoard;
begin
  FStatVal1.Caption := IntToStr(FSections);
  FStatVal2.Caption := IntToStr(FItems);
  FStatVal3.Caption := IntToStr(FWrote);
  FStatVal4.Caption := IntToStr(FFetched);
  if FCli = nil then
    FBadge.Caption := '未连接'
  else
    FBadge.Caption := Format('%d 节 %d 项', [FSections, FItems]);
  FStatusLeft.Caption := '这张表是刚才从服务端整张取下来的副本';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormKVClient.TimerTick(Sender: TObject);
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
              FCli := TC40_TEKeyValue_Client(FHost.Client);
            if FCli <> nil then
              begin
                SetConnectedUi(True);
                if not FLoggedLinked then
                  begin
                    FLoggedLinked := True;
                    FLog.Post('依赖网络已建成：TEKeyValue 的双隧道通了');
                    FCli.GetTE_M(Trim(FEdTable.Text), OnTE);
                  end;
              end
            else
              begin
                PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 TEKeyValue 客户端');
                FLog.Post('依赖建成但没找到客户端实例，检查 1448 是否发布了 TEKeyValue');
              end;
          end;
        lsFailed:
          begin
            FLog.Post('依赖网络建立失败：确认 1448 已「启动服务」');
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
