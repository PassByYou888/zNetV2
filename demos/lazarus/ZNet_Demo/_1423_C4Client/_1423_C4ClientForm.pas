{$mode delphi}{$H+}
unit _1423_C4ClientForm;

{ 1423 - C4 client console.

  The client does not dial a port and start talking. It connects to the C4
  physics service, states which named services it depends on, and C4 negotiates
  the rest: catalogue query, per-service client instantiation, double tunnel
  link. After that the three commands are ordinary stream calls.

  Port notes (Lazarus/FPC):
  - C40_PhysicsClientClass is set to TPhysicsClient; the library default
    still points at the CrossSocket client, whose handshake never completes on
    this build (see _PORT_STATUS.md #1).
  - The three P-style callbacks (build, query, stream) became M-style named
    methods, FPC has no anonymous methods. The add operands are kept in fields
    between the call and its reply.
  - The catalogue list box lives in the .lfm now, it used to be built in code.
  - CheckSynchronize became CheckThreadSynchronize.
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  { Client half of the published service. Registers nothing on the receive
    tunnel unless we want server pushes; it only sends and reads the reply. }
  TDemoEchoClient = class(TC40_Base_NoAuth_Client)
  public
    OnReply: procedure(const ATag, AText: string) of object;
    procedure PingDone(Sender: TPeerIO; Result_: TDFE);
    procedure AddDone(Sender: TPeerIO; Result_: TDFE);
    procedure TimeDone(Sender: TPeerIO; Result_: TDFE);
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info;
      Param_: U_String); override;
    procedure DoPing;
    procedure DoAdd(const A, B: Int64);
    procedure DoTime;
  end;

  TFormC4Client = class(TForm)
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
    FCardCatBox: TPanel;
    FCardCatAccent: TShape;
    FCardCatTitle: TLabel;
    FCardCatBody: TPanel;
    FCapCatTitle: TLabel;
    FBtnRefresh: TButton;
    FListCat: TListBox;
    FCardCallBox: TPanel;
    FCardCallAccent: TShape;
    FCardCallTitle: TLabel;
    FCardCallBody: TPanel;
    FBtnPing: TButton;
    FBtnTime: TButton;
    FCapA: TLabel;
    FEdA: TEdit;
    FCapB: TLabel;
    FEdB: TEdit;
    FBtnAdd: TButton;
    FCapResult: TLabel;
    FValResult: TLabel;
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
    procedure BtnRefreshClick(Sender: TObject);
    procedure BtnPingClick(Sender: TObject);
    procedure BtnTimeClick(Sender: TObject);
    procedure BtnAddClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FTunnel: TC40_PhysicsTunnel;
    FCli: TDemoEchoClient;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUiTick: Cardinal;
    FSendA: Int64;
    FSendB: Int64;
    FLog: TLogPump;

    procedure DoLayout;
    procedure ShowReply(const ATag, AText: string);
    procedure SetConnectedUi(const AOn: Boolean);

    procedure TimerTick(Sender: TObject);

    procedure BuildDone(const State: Boolean);
    procedure QueryDone(Sender: TC40_PhysicsTunnel; L: TC40_InfoList);
  public
  end;

var
  FormC4Client: TFormC4Client;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CLinkH = 152;
  CCatH = 152;
  CCallH = 176;
  CStatusH = 32;
  CDefaultPort = 10060;

{ FPC has no implicit string-to-U_String conversion (those operators are Delphi
  only), so names handed to the C4 API are built through the Text property. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

var
  GLock: TCriticalSection;
  GCatLines: TStringList;
  GBuildDone: Boolean = False;
  GBuildState: Boolean = False;
  GHasReply: Boolean = False;
  GReplyTag: string;
  GReplyText: string;
  GLog: TLogPump;

{ TDemoEchoClient }

constructor TDemoEchoClient.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  OnReply := nil;
end;

procedure TDemoEchoClient.PingDone(Sender: TPeerIO; Result_: TDFE);
var
  s: string;
  stamp: Int64;
  rtt: Int64;
begin
  s := Result_.R.ReadString;
  stamp := Result_.R.ReadInt64;
  rtt := Int64(GetTickCount) - stamp;
  if Assigned(OnReply) then
    OnReply('ping', Format('回包 %s，往返 %d ms', [s, rtt]));
end;

procedure TDemoEchoClient.AddDone(Sender: TPeerIO; Result_: TDFE);
var
  r: Int64;
begin
  r := Result_.R.ReadInt64;
  if Assigned(OnReply) then
    OnReply('add', Format('%d + %d = %d', [FormC4Client.FSendA, FormC4Client.FSendB, r]));
end;

procedure TDemoEchoClient.TimeDone(Sender: TPeerIO; Result_: TDFE);
var
  s: string;
begin
  s := Result_.R.ReadString;
  if Assigned(OnReply) then
    OnReply('time', '服务端时钟 ' + s);
end;

procedure TDemoEchoClient.DoPing;
var
  d: TDFE;
begin
  d := TDFE.Create;
  d.WriteString('ping');
  DTNoAuthClient.SendTunnel.SendStreamCmdM('demo/ping', d, PingDone);
  DisposeObject(d);
end;

procedure TDemoEchoClient.DoAdd(const A, B: Int64);
var
  d: TDFE;
begin
  d := TDFE.Create;
  d.WriteInt64(A);
  d.WriteInt64(B);
  DTNoAuthClient.SendTunnel.SendStreamCmdM('demo/add', d, AddDone);
  DisposeObject(d);
end;

procedure TDemoEchoClient.DoTime;
var
  d: TDFE;
begin
  d := TDFE.Create;
  d.WriteString('now');
  DTNoAuthClient.SendTunnel.SendStreamCmdM('demo/time', d, TimeDone);
  DisposeObject(d);
end;

{ TFormC4Client }

procedure TFormC4Client.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet C4 服务台 · 客户端（1423）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 920;
  Constraints.MinHeight := 740;

  FListCat.Font.Assign(UiFont(11, False, CFaceMono));
  FListCat.ItemHeight := 20;

  GLock := TCriticalSection.Create;
  GCatLines := TStringList.Create;
  GBuildDone := False;
  GBuildState := False;
  GHasReply := False;

  RegisterC40(Us('DemoEcho'), nil, TDemoEchoClient);

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('客户端就绪：DemoEcho 客户端类已注册，等待连接。');
end;

procedure TFormC4Client.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  FCli := nil;
  if FTunnel <> nil then
    begin
      DisposeObject(FTunnel);
      FTunnel := nil;
    end;
  FreeAndNil(GCatLines);
  FreeAndNil(GLock);
end;

procedure TFormC4Client.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormC4Client.DoLayout;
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

  FCardCatBox.SetBounds(CMargin, y, cw, CCatH);
  FitCardPanel(FCardCatBox, FCardCatBody);
  FBtnRefresh.Left := FCardCatBody.ClientWidth - 110;
  FCapCatTitle.Width := FCardCatBody.ClientWidth - 130;
  // The refresh button dips two pixels above its caption row, so the list starts
  // below 34, not below 24, or the two share pixels (audit OVER).
  FListCat.SetBounds(0, 34, FCardCatBody.ClientWidth, FCardCatBody.ClientHeight - 36);
  Inc(y, CCatH + CGap);

  FCardCallBox.SetBounds(CMargin, y, cw, CCallH);
  FitCardPanel(FCardCallBox, FCardCallBody);
  FValResult.Width := FCardCallBody.ClientWidth;
  Inc(y, CCallH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormC4Client.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnPing.Enabled := AOn;
  FBtnTime.Enabled := AOn;
  FBtnAdd.Enabled := AOn;
  FBtnRefresh.Enabled := AOn;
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

procedure TFormC4Client.ShowReply(const ATag, AText: string);
begin
  GLock.Enter;
  try
    GReplyTag := ATag;
    GReplyText := AText;
    GHasReply := True;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post('[' + ATag + '] ' + AText);
end;

procedure TFormC4Client.BuildDone(const State: Boolean);
begin
  GLock.Enter;
  try
    GBuildState := State;
    GBuildDone := True;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    if State then
      GLog.Post('依赖网络已建成：DemoEcho 的 NoAuth 双隧道通了')
    else
      GLog.Post('依赖网络建立失败，检查服务端是否已启动并发布 DemoEcho');
end;

procedure TFormC4Client.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FTunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  GLock.Enter;
  try
    GBuildDone := False;
    GBuildState := False;
  finally
    GLock.Leave;
  end;

  // C4 builds its tunnel engine from this global class; left at the default it
  // picks the backend whose handshake never finishes on this machine.
  C40_PhysicsClientClass := TPhysicsClient;
  FTunnel := TC40_PhysicsTunnel.Create(Us(host), Word(port));
  if not FTunnel.ResetDepend(Us('DemoEcho')) then
    FLog.Post('提示：DemoEcho 客户端类未注册，依赖不会成立');
  FState.Caption := '正在建立依赖连接…';
  FState.Font.Color := clWarn;
  FDot.Brush.Color := clWarn;
  FDot.Pen.Color := clWarn;
  FLog.Post(Format('连接 %s:%d，声明依赖 DemoEcho', [host, port]));

  FTunnel.BuildDependNetworkM(BuildDone);
end;

procedure TFormC4Client.BtnCloseClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  FCli := nil;
  DisposeObject(FTunnel);
  FTunnel := nil;
  SetConnectedUi(False);
  FState.Caption := '已断开';
  FListCat.Items.Clear;
  FValResult.Caption := '还没有调用';
  FLog.Post('C4 隧道已断开');
end;

procedure TFormC4Client.QueryDone(Sender: TC40_PhysicsTunnel; L: TC40_InfoList);
var
  i: Integer;
  info: TC40_Info;
begin
  GLock.Enter;
  try
    GCatLines.Clear;
    for i := 0 to L.Count - 1 do
      begin
        info := L[i];
        GCatLines.Add(info.ServiceTyp.Text + ' · ' +
          info.PhysicsAddr.Text + ':' + IntToStr(info.PhysicsPort) +
          ' · p2pVM ' + info.p2pVM_RecvTunnel_Addr.Text + ':' +
          IntToStr(info.p2pVM_RecvTunnel_Port) +
          ' · 负载 ' + IntToStr(info.Workload) + '/' + IntToStr(info.MaxWorkload));
      end;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post(Format('目录返回 %d 条服务', [L.Count]));
end;

procedure TFormC4Client.BtnRefreshClick(Sender: TObject);
begin
  if FTunnel = nil then
    Exit;
  FTunnel.QueryInfoM(QueryDone);
end;

procedure TFormC4Client.BtnPingClick(Sender: TObject);
begin
  if FCli = nil then
    Exit;
  FCli.DoPing;
end;

procedure TFormC4Client.BtnAddClick(Sender: TObject);
var
  a, b: Int64;
begin
  if FCli = nil then
    Exit;
  a := StrToInt64Def(Trim(FEdA.Text), 0);
  b := StrToInt64Def(Trim(FEdB.Text), 0);
  // Keep the operands: the reply arrives on another thread and only carries the
  // sum, so the row text has to be rebuilt from these fields.
  FSendA := a;
  FSendB := b;
  FCli.DoAdd(a, b);
end;

procedure TFormC4Client.BtnTimeClick(Sender: TObject);
begin
  if FCli = nil then
    Exit;
  FCli.DoTime;
end;

procedure TFormC4Client.TimerTick(Sender: TObject);
var
  done, state: Boolean;
  i: Integer;
  lines: TStringList;
  tag, txt: string;
  has: Boolean;
  nowTick: Cardinal;
begin
  if FTunnel <> nil then
    FTunnel.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  // Dependency build finished? Pick up the instantiated client from the pool.
  GLock.Enter;
  try
    done := GBuildDone;
    state := GBuildState;
    if done then
      GBuildDone := False;
  finally
    GLock.Leave;
  end;
  if done and (FTunnel <> nil) then
    begin
      if state then
        begin
          FCli := nil;
          if FTunnel.DependNetworkClientPool <> nil then
            for i := 0 to FTunnel.DependNetworkClientPool.Count - 1 do
              if FTunnel.DependNetworkClientPool[i] is TDemoEchoClient then
                begin
                  FCli := TDemoEchoClient(FTunnel.DependNetworkClientPool[i]);
                  Break;
                end;
          if FCli <> nil then
            begin
              FCli.OnReply := ShowReply;
              SetConnectedUi(True);
              FState.Caption := '已连接 · 依赖 DemoEcho 就绪';
              BtnRefreshClick(nil);
            end
          else
            begin
              FState.Caption := '依赖建成但没找到 DemoEcho 客户端';
              FState.Font.Color := clBad;
            end;
        end
      else
        begin
          SetConnectedUi(False);
          FState.Caption := '依赖建立失败';
          FState.Font.Color := clBad;
          FDot.Brush.Color := clBad;
          FDot.Pen.Color := clBad;
        end;
    end;

  // Catalogue lines collected on an IO thread.
  GLock.Enter;
  try
    lines := nil;
    if GCatLines.Count > 0 then
      begin
        lines := TStringList.Create;
        lines.Assign(GCatLines);
        GCatLines.Clear;
      end;
    tag := GReplyTag;
    txt := GReplyText;
    has := GHasReply;
    if has then
      GHasReply := False;
  finally
    GLock.Leave;
  end;
  if lines <> nil then
    begin
      FListCat.Items.Assign(lines);
      lines.Free;
    end;
  if has then
    begin
      FCapResult.Caption := '最近一次结果 · ' + tag;
      FValResult.Caption := txt;
    end;

  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      FStatusRight.Caption := FmtClock;
      FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
    end;
end;

end.

