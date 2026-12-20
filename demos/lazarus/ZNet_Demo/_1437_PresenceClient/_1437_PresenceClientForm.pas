{$mode delphi}{$H+}
unit _1437_PresenceClientForm;

{ 1437 - client side of the presence pair.

  Register once, then beat every two seconds; the roster itself is never asked
  for, it is pushed by the server whenever something changes. The window keeps a
  small clock so a viewer can see the beat going out, which is the only thing this
  side actually does on a schedule. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_Ops,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormPresenceClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdName: TEdit;
    FEdRole: TEdit;
    FBtnHello: TButton;
    FBtnBye: TButton;
    FCapBeat: TLabel;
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
    procedure BtnHelloClick(Sender: TObject);
    procedure BtnByeClick(Sender: TObject);
  private
    FTunnel: TC40_PhysicsTunnel;
    FCli: TC40_Presence_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastBeat: Cardinal;
    FRegistered: Boolean;
    FBeats: Integer;
    FPushes: Integer;
    FOnline: Integer;
    FLock: TCriticalSection;
    FLines: TArray<string>;
    GBuildDone: Boolean;
    GBuildState: Boolean;

    FList: TRowList;

    procedure BuildDone(const state: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure OnRoster(const ALines: TArray<string>; const AOnline: Integer);
    procedure OnHello(Sender: TPeerIO; Result_: TDFE);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure RefreshBoard;
  end;

var
  FormPresenceClient: TFormPresenceClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10150;
  CBeatMs = 2000;

procedure TFormPresenceClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没收到名录：连上并登记后，服务端会把整张表推过来', 30);
  SetConnectedUi(False);
  RefreshBoard;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

end;

procedure TFormPresenceClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if (FCli <> nil) and FRegistered then
    FCli.Bye(Trim(FEdName.Text));
  if FCli <> nil then
    begin
      FCli.OnRoster := nil;
      FCli := nil;
    end;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FLock.Free;
end;


procedure TFormPresenceClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnHello.Enabled := AOn and (not FRegistered);
  FBtnBye.Enabled := AOn and FRegistered;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  FEdName.Enabled := AOn and (not FRegistered);
  FEdRole.Enabled := AOn and (not FRegistered);
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 OpsPresence 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormPresenceClient.BtnConnectClick(Sender: TObject);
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
  if not FTunnel.ResetDepend(Us('OpsPresence')) then
    FLog.Post('提示：OpsPresence 客户端类未注册，依赖不会成立');
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FLog.Post(Format('连接 %s:%d，声明依赖 OpsPresence', [host, port]));

  // FPC has no anonymous procedures: the callback is a real method below.
  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormPresenceClient.BuildDone(const state: Boolean);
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
          FLog.Post('依赖网络已建成：OpsPresence 的双隧道通了')
        else
          FLog.Post('依赖网络建立失败：确认 1436 已「启动服务」');
end;

procedure TFormPresenceClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  if (FCli <> nil) and FRegistered then
    FCli.Bye(Trim(FEdName.Text));
  FRegistered := False;
  if FCli <> nil then
    begin
      FCli.OnRoster := nil;
      FCli := nil;
    end;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  FLock.Enter;
  try
    FLines := nil;
    FOnline := 0;
  finally
    FLock.Leave;
  end;
  FList.Clear;
  FCapBeat.Caption := '心跳：未开始';
  FBadge.Caption := '未连接';
  FLog.Post('C4 隧道已断开');
  RefreshBoard;
end;

procedure TFormPresenceClient.BtnHelloClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FCli.Hello(Trim(FEdName.Text), Trim(FEdRole.Text), OnHello);
  FRegistered := True;
  FLastBeat := GetTickCount;
  FBeats := 0;
  SetConnectedUi(True);
  FCapBeat.Caption := '心跳：已登记，每 2 秒一次';
  FLog.Post(Format('已登记：%s（%s）', [Trim(FEdName.Text), Trim(FEdRole.Text)]));
  RefreshBoard;
end;

procedure TFormPresenceClient.BtnByeClick(Sender: TObject);
begin
  if FCli = nil then
    Exit;
  FCli.Bye(Trim(FEdName.Text));
  FRegistered := False;
  SetConnectedUi(True);
  FCapBeat.Caption := '心跳：已下线，不再发送';
  FLog.Post('已发下线通知');
  RefreshBoard;
end;

procedure TFormPresenceClient.OnHello(Sender: TPeerIO; Result_: TDFE);
var
  online: Integer;
begin
  online := Result_.R.ReadInteger;
  Result_.R.ReadCardinal; // server clock, not used on this side
  FLock.Enter;
  try
    FOnline := online;
  finally
    FLock.Leave;
  end;
end;

procedure TFormPresenceClient.OnRoster(const ALines: TArray<string>; const AOnline: Integer);
begin
  // IO thread: store the lines, let the timer draw them.
  FLock.Enter;
  try
    FLines := ALines;
    FOnline := AOnline;
    Inc(FPushes);
  finally
    FLock.Leave;
  end;
end;

procedure TFormPresenceClient.TimerTick(Sender: TObject);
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
              if FTunnel.DependNetworkClientPool[i] is TC40_Presence_Client then
                begin
                  FCli := TC40_Presence_Client(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.OnRoster := OnRoster;
              SetConnectedUi(True);
              FBadge.Caption := '已连接 127.0.0.1';
            end
          else
            begin
              PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 OpsPresence 客户端');
              FLog.Post('依赖建成但没找到客户端实例，检查 1436 是否发布了 OpsPresence');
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
  if FRegistered and (FCli <> nil) and (nowTick - FLastBeat >= CBeatMs) then
    begin
      FLastBeat := nowTick;
      FCli.Beat(Trim(FEdName.Text));
      Inc(FBeats);
      FCapBeat.Caption := Format('心跳：已发 %d 次，每 2 秒一次', [FBeats]);
    end;

  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

procedure TFormPresenceClient.RefreshBoard;
var
  lines: TArray<string>;
  rows: TArray<TRowItem>;
  i, beats, pushes, online: Integer;
  r: TRowItem;
begin
  beats := 0;
  pushes := 0;
  online := 0;
  FLock.Enter;
  try
    lines := FLines;
    beats := FBeats;
    pushes := FPushes;
    online := FOnline;
  finally
    FLock.Leave;
  end;

  SetLength(rows, Length(lines));
  for i := 0 to High(lines) do
    begin
      r.Text := lines[i];
      r.Color := clInk;
      r.Bold := Pos(Trim(FEdName.Text), lines[i]) = 1;
      rows[i] := r;
    end;
  FList.SetRows(rows);

  FStatVal1.Caption := IntToStr(beats);
  FStatVal2.Caption := IntToStr(pushes);
  FStatVal3.Caption := IntToStr(online);
  if FRegistered then
    FStatVal4.Caption := '已登记'
  else
    FStatVal4.Caption := '未登记';
  FStatusLeft.Caption := '心跳是单向的：服务端不回答，只在你状态变化时推整张表';
  FStatusRight.Caption := FmtClock;
end;

end.
