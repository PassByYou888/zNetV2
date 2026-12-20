unit _1425_PoolClientForm;

{ 1425 - C4 pool client.

  Declares one dependency, DemoWorker, and C4 hands back three NoAuth tunnels.
  Each job is handed to the pool with Select_And_Next_Cycle_Anchor, so the
  choice of backend is the pool's, not the caller's. The reply carries the
  worker id so the rotation is visible. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.Client.CrossSocket, Z.Net.C4,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TPoolReply = reference to procedure(const AText: string);

  TDemoWorkerClient = class(TC40_Base_NoAuth_Client)
  public
    OnReply: TPoolReply;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info;
      Param_: U_String); override;
    procedure DoWork(const Job: Int64);
    procedure DoWho;
  end;

  TFormPoolClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardLinkBox: TPanel;
    FCardLinkAccent: TShape;
    FCardLinkTitle: TLabel;
    FCardLinkBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardPoolBox: TPanel;
    FCardPoolAccent: TShape;
    FCardPoolTitle: TLabel;
    FCardPoolBody: TPanel;
    FCapPoolSize: TLabel;
    FValPoolSize: TLabel;
    FBtnOne: TButton;
    FBtnFive: TButton;
    FCapW1: TLabel;
    FValW1: TLabel;
    FCapW2: TLabel;
    FValW2: TLabel;
    FCapW3: TLabel;
    FValW3: TLabel;
    FCapNote: TLabel;
    FCardResultBox: TPanel;
    FCardResultAccent: TShape;
    FCardResultTitle: TLabel;
    FCardResultBody: TPanel;
    FCapLast: TLabel;
    FValLast: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnOneClick(Sender: TObject);
    procedure BtnFiveClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FTunnel: TC40_PhysicsTunnel;
    FTimer: TTimer;
    FJob: Int64;
    FPick: Integer;
    FLastUiTick: Cardinal;





    FLog: TLogPump;


    procedure DoLayout;
    procedure ShowReply(const AText: string);
    procedure SetConnectedUi(const AOn: Boolean);
    function PoolCount: Integer;
    procedure DispatchOne;

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormPoolClient: TFormPoolClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CLinkH = 152;
  CPoolH = 192;
  CResH = 98;
  CStatusH = 32;
  CDefaultPort = 10070;

var
  GLog: TLogPump;
  GLock: TCriticalSection;
  GBuildDone: Boolean;
  GBuildState: Boolean;
  GHits: array[0..2] of Integer;
  GLastText: string;
  GHasLast: Boolean;

function WorkerIdx(const S: string): Integer;
begin
  if SameText(S, 'W1') then
    Result := 0
  else if SameText(S, 'W2') then
    Result := 1
  else if SameText(S, 'W3') then
    Result := 2
  else
    Result := -1;
end;

{ TDemoWorkerClient }

constructor TDemoWorkerClient.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  OnReply := nil;
end;

procedure TDemoWorkerClient.DoWork(const Job: Int64);
var
  d: TDFE;
begin
  d := TDFE.Create;
  d.WriteInt64(Job);
  DTNoAuthClient.SendTunnel.SendStreamCmdP('pool/work', d,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      who: string;
      job2: Int64;
      idx: Integer;
    begin
      who := Result_.R.ReadString;
      job2 := Result_.R.ReadInt64;
      idx := WorkerIdx(who);
      GLock.Enter;
      try
        if idx >= 0 then
          Inc(GHits[idx]);
        GLastText := Format('作业 #%d 由 %s 完成', [job2, who]);
        GHasLast := True;
      finally
        GLock.Leave;
      end;
      if Assigned(OnReply) then
        OnReply(Format('作业 #%d → %s', [job2, who]));
    end);
  DisposeObject(d);
end;

procedure TDemoWorkerClient.DoWho;
var
  d: TDFE;
begin
  d := TDFE.Create;
  d.WriteString('who');
  DTNoAuthClient.SendTunnel.SendStreamCmdP('pool/who', d,
    procedure(Sender: TPeerIO; Result_: TDFE)
    var
      who: string;
    begin
      who := Result_.R.ReadString;
      if Assigned(OnReply) then
        OnReply('报工号：' + who);
    end);
  DisposeObject(d);
end;

{ TFormPoolClient }

procedure TFormPoolClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet C4 服务池 · 客户端（1425）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 840;
  Constraints.MinWidth := 920;
  Constraints.MinHeight := 740;










  GLock := TCriticalSection.Create;
  GBuildDone := False;
  GBuildState := False;
  GHits[0] := 0;
  GHits[1] := 0;
  GHits[2] := 0;
  GHasLast := False;
  FJob := 0;
  FPick := 0;

  RegisterC40('DemoWorker', nil, TDemoWorkerClient);

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('客户端就绪：DemoWorker 客户端类已注册。');
end;

procedure TFormPoolClient.FormDestroy(Sender: TObject);
begin
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormPoolClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormPoolClient.DoLayout;
var
  W, H, y, cw: Integer;
begin
  if not FUiReady then
    Exit;
  if (FHeader = nil) or (FCardLogBox = nil) then
    Exit;
  W := ClientWidth;
  H := ClientHeight;

  FHeader.SetBounds(0, 0, W, CHeaderH);
  FBadge.Left := W - 24 - FBadge.Width;

  y := CHeaderH + CGap;
  cw := W - 2 * CMargin;

  FCardLinkBox.SetBounds(CMargin, y, cw, CLinkH);
  FitCardPanel(FCardLinkBox, FCardLinkBody);
  FHint.Width := FCardLinkBody.ClientWidth - FHint.Left - 4;
  Inc(y, CLinkH + CGap);

  FCardPoolBox.SetBounds(CMargin, y, cw, CPoolH);
  FitCardPanel(FCardPoolBox, FCardPoolBody);
  FCapNote.Width := FCardPoolBody.ClientWidth;
  Inc(y, CPoolH + CGap);

  FCardResultBox.SetBounds(CMargin, y, cw, CResH);
  FitCardPanel(FCardResultBox, FCardResultBody);
  FValLast.Width := FCardResultBody.ClientWidth;
  Inc(y, CResH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

function TFormPoolClient.PoolCount: Integer;
begin
  Result := 0;
  if (FTunnel <> nil) and (FTunnel.DependNetworkClientPool <> nil) then
    Result := FTunnel.DependNetworkClientPool.Count;
end;

procedure TFormPoolClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnOne.Enabled := AOn;
  FBtnFive.Enabled := AOn;
  if AOn then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Font.Color := clOk;
    end
  else
    begin
      FDot.Brush.Color := clIdle;
      FDot.Pen.Color := clIdle;
      FState.Font.Color := clInkSoft;
    end;
end;

procedure TFormPoolClient.ShowReply(const AText: string);
begin
  GLock.Enter;
  try
    GLastText := AText;
    GHasLast := True;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post(AText);
end;

procedure TFormPoolClient.DispatchOne;
var
  i: Integer;
  cli: TC40_Custom_Client;
begin
  if (FTunnel = nil) or (FTunnel.DependNetworkClientPool = nil) then
    Exit;
  if FTunnel.DependNetworkClientPool.Count = 0 then
    Exit;
  // The pool ships Select_And_Next_Cycle_Anchor, an anchor based selector. It is
  // not a fair round robin for two or three items, so this demo drives the
  // rotation by index and leaves the policy obvious to the reader.
  if FPick >= FTunnel.DependNetworkClientPool.Count then
    FPick := 0;
  cli := FTunnel.DependNetworkClientPool[FPick];
  FPick := FPick + 1;
  if cli = nil then
    Exit;
  if not (cli is TDemoWorkerClient) then
    begin
      FLog.Post('池里出现了非预期客户端类型，跳过');
      Exit;
    end;
  Inc(FJob);
  TDemoWorkerClient(cli).OnReply := ShowReply;
  TDemoWorkerClient(cli).DoWork(FJob);
  // Keep the remaining clients wired as well, in case the anchor picks them next.
  for i := 0 to FTunnel.DependNetworkClientPool.Count - 1 do
    if (FTunnel.DependNetworkClientPool[i] is TDemoWorkerClient) and
      (TDemoWorkerClient(FTunnel.DependNetworkClientPool[i]).OnReply = nil) then
      TDemoWorkerClient(FTunnel.DependNetworkClientPool[i]).OnReply := ShowReply;
end;

procedure TFormPoolClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FTunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of dialling 10070 behind a box that shows garbage.
  if not TryStrToInt(Trim(FEdPort.Text), port) then
    begin
      FState.Caption := '端口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口超出 1~65535';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if host = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);
  // Lock the target while the tunnel is being built, unlock on 断开.
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;

  GLock.Enter;
  try
    GBuildDone := False;
    GBuildState := False;
  finally
    GLock.Leave;
  end;

  // C4 builds its tunnel engine from this global class; left at the default it
  // picks the backend whose handshake never finishes on this machine.
  C40_PhysicsClientClass := TZNet_Client_CrossSocket;
  FTunnel := TC40_PhysicsTunnel.Create(host, Word(port));
  if not FTunnel.ResetDepend('DemoWorker') then
    FLog.Post('提示：DemoWorker 客户端类未注册');
  FState.Caption := '正在建立依赖连接…';
  FState.Font.Color := clWarn;
  FDot.Brush.Color := clWarn;
  FDot.Pen.Color := clWarn;
  FLog.Post(Format('连接 %s:%d，声明依赖 DemoWorker', [host, port]));

  FTunnel.BuildDependNetworkP(
    procedure(const state: Boolean)
    begin
      GLock.Enter;
      try
        GBuildState := state;
        GBuildDone := True;
      finally
        GLock.Leave;
      end;
      if GLog <> nil then
        if state then
          GLog.Post('依赖已建成，池子可以派活了')
        else
          GLog.Post('依赖建立失败：确认 1424 已启动并铺了实例');
    end);
end;

procedure TFormPoolClient.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  DisposeObject(FTunnel);
  FTunnel := nil;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  SetConnectedUi(False);
  FState.Caption := '已断开';
  FValPoolSize.Caption := '0';
  FLog.Post('C4 隧道已断开');
end;

procedure TFormPoolClient.BtnOneClick(Sender: TObject);
begin
  DispatchOne;
end;

procedure TFormPoolClient.BtnFiveClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 1 to 5 do
    DispatchOne;
  FLog.Post('已连续派 5 个活，观察三个工位的接单数是否均匀');
end;

procedure TFormPoolClient.TimerTick(Sender: TObject);
var
  done, state: Boolean;
  hadLast: Boolean;
  lastText: string;
  h: array[0..2] of Integer;
  t: Cardinal;
begin
  if FTunnel <> nil then
    FTunnel.Progress;
  CheckSynchronize;
  FLog.Drain;

  GLock.Enter;
  try
    done := GBuildDone;
    state := GBuildState;
    if done then
      GBuildDone := False;
  finally
    GLock.Leave;
  end;
  if done then
    begin
      if state and (FTunnel <> nil) then
        begin
          SetConnectedUi(True);
          FState.Caption := Format('已连接 · 池内 %d 条隧道', [PoolCount]);
          FValPoolSize.Caption := IntToStr(PoolCount);
        end
      else
        begin
          // Drop the half-built tunnel, otherwise the next 连接 click hits
          // "if FTunnel <> nil then Exit" and the button looks dead forever.
          if FTunnel <> nil then
            begin
              DisposeObject(FTunnel);
              FTunnel := nil;
            end;
          FEdHost.Enabled := True;
          FEdPort.Enabled := True;
          SetConnectedUi(False);
          FState.Caption := '依赖建立失败';
          FState.Font.Color := clBad;
          FDot.Brush.Color := clBad;
          FDot.Pen.Color := clBad;
        end;
    end;

  GLock.Enter;
  try
    hadLast := GHasLast;
    if hadLast then
      begin
        lastText := GLastText;
        GHasLast := False;
      end;
    h[0] := GHits[0];
    h[1] := GHits[1];
    h[2] := GHits[2];
  finally
    GLock.Leave;
  end;
  FValW1.Caption := IntToStr(h[0]);
  FValW2.Caption := IntToStr(h[1]);
  FValW3.Caption := IntToStr(h[2]);
  if hadLast then
    begin
      FCapLast.Caption := '最近一次回包';
      FValLast.Caption := lastText;
    end;

  t := GetTickCount;
  if t - FLastUiTick >= 150 then
    begin
      FLastUiTick := t;
      FStatusRight.Caption := FmtClock;
      FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
    end;
end;

end.
