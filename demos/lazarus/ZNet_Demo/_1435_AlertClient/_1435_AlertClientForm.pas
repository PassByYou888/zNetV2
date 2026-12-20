{$mode delphi}{$H+}
unit _1435_AlertClientForm;

{ 1435 - client side of the alert pair.

  Two directions in one window. Up: Post hands the server one event. Down: the
  server pushes a/evt at every linked client the moment a record changes, so the
  board here updates without asking. The list is filled both ways - by the push
  and by one a/list fetch on connect - and the merged counter on a repeated event
  is the visible proof that the server, not this window, decides what is one
  incident. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_Ops,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAlertClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdSrc: TEdit;
    FEdText: TEdit;
    FBtnInfo: TButton;
    FBtnWarn: TButton;
    FBtnBad: TButton;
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
    FCard2Ctl3: TLabel;
    FCard2Ctl8: TLabel;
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
    procedure BtnPostClick(Sender: TObject);
  private
    FTunnel: TC40_PhysicsTunnel;
    FCli: TC40_Alert_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FPosted: Integer;
    FPushed: Integer;
    FTotal: Integer;
    FLock: TCriticalSection;
    FItems: TArray<TOpsAlertRec>;
    GBuildDone: Boolean;
    GBuildState: Boolean;

    FList: TRowList;

    procedure BuildDone(const state: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure OnEvt(const AId, ALevel, ACount: Integer; const ASrc, AText: string);
    procedure OnList(Sender: TPeerIO; Result_: TDFE);
    procedure Post(const ALevel: Integer; const AText: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure RefreshBoard;
    procedure MergeEvent(const AId, ALevel, ACount: Integer; const ASrc, AText: string);
  end;

var
  FormAlertClient: TFormAlertClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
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

procedure TFormAlertClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没连上：连上之后这里显示服务端推来的记录', 28);
  SetConnectedUi(False);
  RefreshBoard;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

end;

procedure TFormAlertClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    begin
      FCli.OnEvent := nil;
      FCli := nil;
    end;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FLock.Free;
end;


procedure TFormAlertClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnInfo.Enabled := AOn;
  FBtnWarn.Enabled := AOn;
  FBtnBad.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 OpsAlert 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormAlertClient.BtnConnectClick(Sender: TObject);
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
  if not FTunnel.ResetDepend(Us('OpsAlert')) then
    FLog.Post('提示：OpsAlert 客户端类未注册，依赖不会成立');
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FLog.Post(Format('连接 %s:%d，声明依赖 OpsAlert', [host, port]));

  // FPC has no anonymous procedures: the callback is a real method below.
  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormAlertClient.BuildDone(const state: Boolean);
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
          FLog.Post('依赖网络已建成：OpsAlert 的双隧道通了')
        else
          FLog.Post('依赖网络建立失败：确认 1434 已「启动服务」');
end;

procedure TFormAlertClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  if FCli <> nil then
    begin
      FCli.OnEvent := nil;
      FCli := nil;
    end;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  FLock.Enter;
  try
    FItems := nil;
    FTotal := 0;
  finally
    FLock.Leave;
  end;
  FList.Clear;
  FBadge.Caption := '未连接';
  FLog.Post('C4 隧道已断开');
end;

procedure TFormAlertClient.Post(const ALevel: Integer; const AText: string);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FCli.Post(Trim(FEdSrc.Text), AText, ALevel);
  Inc(FPosted);
  FLog.Post(Format('已投递 %s：%s', [LevelText(ALevel), AText]));
  RefreshBoard;
end;

procedure TFormAlertClient.BtnPostClick(Sender: TObject);
var
  lvl: Integer;
begin
  if Sender = FBtnBad then
    lvl := 2
  else if Sender = FBtnWarn then
    lvl := 1
  else
    lvl := 0;
  Post(lvl, Trim(FEdText.Text));
end;

procedure TFormAlertClient.MergeEvent(const AId, ALevel, ACount: Integer;
  const ASrc, AText: string);
var
  i: Integer;
  rec: TOpsAlertRec;
begin
  rec.Id := AId;
  rec.Tick := GetTickCount;
  rec.Level := ALevel;
  rec.Count := ACount;
  rec.Src := ASrc;
  rec.Text := AText;

  FLock.Enter;
  try
    for i := 0 to High(FItems) do
      if FItems[i].Id = AId then
        begin
          FItems[i] := rec;
          Exit;
        end;
    // New id: newest first, and the board keeps the same length as the server's.
    SetLength(FItems, Length(FItems) + 1);
    for i := High(FItems) downto 1 do
      FItems[i] := FItems[i - 1];
    FItems[0] := rec;
    if Length(FItems) > 60 then
      SetLength(FItems, 60);
  finally
    FLock.Leave;
  end;
end;

procedure TFormAlertClient.OnEvt(const AId, ALevel, ACount: Integer;
  const ASrc, AText: string);
begin
  MergeEvent(AId, ALevel, ACount, ASrc, AText);
  FLock.Enter;
  try
    Inc(FPushed);
  finally
    FLock.Leave;
  end;
end;

procedure TFormAlertClient.OnList(Sender: TPeerIO; Result_: TDFE);
var
  n, i: Integer;
  lvl, cnt, id: Integer;
  tick: Cardinal;
  src, text: string;
  rec: TOpsAlertRec;
  v: TArray<TOpsAlertRec>;
begin
  // The fetch answer replaces the board wholesale: the server's list is the
  // truth, and a client that has been disconnected should not keep stale rows.
  n := Result_.R.ReadInteger;
  SetLength(v, n);
  for i := 0 to n - 1 do
    begin
      id := Result_.R.ReadInteger;
      tick := Result_.R.ReadCardinal;
      lvl := Result_.R.ReadInteger;
      cnt := Result_.R.ReadInteger;
      src := Result_.R.ReadString;
      text := Result_.R.ReadString;
      rec.Id := id;
      rec.Tick := GetTickCount;
      rec.Level := lvl;
      rec.Count := cnt;
      rec.Src := src;
      rec.Text := text;
      v[i] := rec;
    end;

  FLock.Enter;
  try
    FItems := v;
    FTotal := n;
  finally
    FLock.Leave;
  end;
end;

procedure TFormAlertClient.TimerTick(Sender: TObject);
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
              if FTunnel.DependNetworkClientPool[i] is TC40_Alert_Client then
                begin
                  FCli := TC40_Alert_Client(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.OnEvent := OnEvt;
              SetConnectedUi(True);
              FBadge.Caption := '已连接 127.0.0.1';
              FCli.Fetch(OnList);
            end
          else
            begin
              PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 OpsAlert 客户端');
              FLog.Post('依赖建成但没找到客户端实例，检查 1434 是否发布了 OpsAlert');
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
  if nowTick - FLastUi >= 250 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

procedure TFormAlertClient.RefreshBoard;
var
  items: TArray<TOpsAlertRec>;
  rows: TArray<TRowItem>;
  i, best, push, posted, total: Integer;
  r: TRowItem;
  times: string;
begin
  push := 0;
  posted := 0;
  total := 0;
  best := -1;
  FLock.Enter;
  try
    items := FItems;
    push := FPushed;
    posted := FPosted;
    total := FTotal;
  finally
    FLock.Leave;
  end;

  SetLength(rows, Length(items));
  for i := 0 to High(items) do
    begin
      if items[i].Count > 1 then
        times := Format('×%d', [items[i].Count])
      else
        times := '';
      r.Text := Format('%s   %s %s   %s', [LevelText(items[i].Level), items[i].Src, times, items[i].Text]);
      r.Color := LevelColor(items[i].Level);
      r.Bold := items[i].Level >= 2;
      rows[i] := r;
      if items[i].Level > best then
        best := items[i].Level;
    end;
  FList.SetRows(rows);

  FStatVal1.Caption := IntToStr(posted);
  FStatVal2.Caption := IntToStr(push);
  FStatVal3.Caption := IntToStr(Max(total, Length(items)));
  if best < 0 then
    FStatVal4.Caption := '—'
  else
    FStatVal4.Caption := LevelText(best);
  FStatusLeft.Caption := '收到即画：每条推送都改一行，不需要再问服务端';
  FStatusRight.Caption := FmtClock;
end;

end.
