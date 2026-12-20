unit _1424_PoolServerForm;

{ 1424 - C4 service pool host, SERVER side.

  One physics endpoint, three instances of the same service type. Each instance
  answers with its own worker id, so the partner client can show that a single
  dependency name fans out into three backends. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TDemoWorkerService = class(TC40_Base_NoAuth_Service)
  protected
    FName: string;
    procedure cmdWork(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmdWho(Sender: TPeerIO; InData, OutData: TDFE);
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    property WorkerName: string read FName;
  end;

  TFormPoolServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardListenBox: TPanel;
    FCardListenAccent: TShape;
    FCardListenTitle: TLabel;
    FCardListenBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardPoolBox: TPanel;
    FCardPoolAccent: TShape;
    FCardPoolTitle: TLabel;
    FCardPoolBody: TPanel;
    FCapPool: TLabel;
    FValPool: TLabel;
    FBtnFanout: TButton;
    FCapW1: TLabel;
    FValW1: TLabel;
    FCapW2: TLabel;
    FValW2: TLabel;
    FCapW3: TLabel;
    FValW3: TLabel;
    FCapNote: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnFanoutClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FPhySrv: TC40_PhysicsService;
    FTimer: TTimer;
    FRunning: Boolean;
    FLastUiTick: Cardinal;




    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormPoolServer: TFormPoolServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CPoolH = 192;
  CStatusH = 32;
  CDefaultPort = 10070;

var
  GWork: array[0..2] of Integer;
  GLock: TCriticalSection;
  GLog: TLogPump;

function WorkerIndexOf(const S: string): Integer;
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

{ TDemoWorkerService }

constructor TDemoWorkerService.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  FName := 'W?';
  if Pos('name=', string(Param_)) > 0 then
    FName := Trim(Copy(string(Param_), Pos('name=', string(Param_)) + 5, MaxInt));
  if FName = '' then
    FName := 'W?';
  DTNoAuthService.RecvTunnel.RegisterStream('pool/work').OnExecute := cmdWork;
  DTNoAuthService.RecvTunnel.RegisterStream('pool/who').OnExecute := cmdWho;
  // Three instances of one type must be allowed here.
  ServiceInfo.OnlyInstance := False;
  UpdateToGlobalDispatch;
end;

procedure TDemoWorkerService.cmdWork(Sender: TPeerIO; InData, OutData: TDFE);
var
  job: Int64;
  idx: Integer;
begin
  job := InData.R.ReadInt64;
  idx := WorkerIndexOf(FName);
  if idx >= 0 then
    begin
      GLock.Enter;
      try
        Inc(GWork[idx]);
      finally
        GLock.Leave;
      end;
    end;
  OutData.WriteString(FName);
  OutData.WriteInt64(job);
  if GLog <> nil then
    GLog.Post(Format('%s 接单 #%d，来自 %s', [FName, job, Sender.GetPeerIP]));
end;

procedure TDemoWorkerService.cmdWho(Sender: TPeerIO; InData, OutData: TDFE);
begin
  OutData.WriteString(FName);
end;

{ TFormPoolServer }

procedure TFormPoolServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet C4 服务池 · 服务端（1424）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 800;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 700;




  // Top 2 instead of a negative value: the body starts right under the title
  // strip, so -4 drew the count on top of the card title.




  GLock := TCriticalSection.Create;
  GWork[0] := 0;
  GWork[1] := 0;
  GWork[2] := 0;

  RegisterC40('DemoWorker', TDemoWorkerService, nil);

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('服务端就绪：DemoWorker 已注册，等待启动。');
end;

procedure TFormPoolServer.FormDestroy(Sender: TObject);
begin
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FPhySrv <> nil then
    begin
      if FRunning then
        FPhySrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FPhySrv := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormPoolServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormPoolServer.DoLayout;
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

  FCardListenBox.SetBounds(CMargin, y, cw, CListenH);
  FitCardPanel(FCardListenBox, FCardListenBody);
  FHint.Width := FCardListenBody.ClientWidth - FHint.Left - 4;
  Inc(y, CListenH + CGap);

  FCardPoolBox.SetBounds(CMargin, y, cw, CPoolH);
  FitCardPanel(FCardPoolBox, FCardPoolBody);
  // Anchor the right hand cluster to the card frame, not to the body width:
  // body width and box width drifted apart by 8 px in the first build, and the
  // button then hung over the card's right padding (the audit measured 6 px
  // past the body at both window widths). 36 = the body inset used by
  // FitCardBody (20 left + 16 right), so the result is a 16 px inner margin at
  // every width.
  FBtnFanout.Left := CardRightX2(FCardPoolBox, FBtnFanout.Width);
  FValPool.Left := FBtnFanout.Left - 90;
  FCapNote.Width := CardRightX2(FCardPoolBox, 0) - FCapNote.Left;
  Inc(y, CPoolH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormPoolServer.RefreshStat;
var
  n: array[0..2] of Integer;
  i, cnt: Integer;
begin
  GLock.Enter;
  try
    for i := 0 to 2 do
      n[i] := GWork[i];
  finally
    GLock.Leave;
  end;
  FValW1.Caption := IntToStr(n[0]);
  FValW2.Caption := IntToStr(n[1]);
  FValW3.Caption := IntToStr(n[2]);

  cnt := 0;
  if (FPhySrv <> nil) and (FPhySrv.DependNetworkServicePool <> nil) then
    for i := 0 to FPhySrv.DependNetworkServicePool.Count - 1 do
      if FPhySrv.DependNetworkServicePool[i] is TDemoWorkerService then
        Inc(cnt);
  FValPool.Caption := IntToStr(cnt);

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormPoolServer.TimerTick(Sender: TObject);
var
  t: Cardinal;
begin
  if FPhySrv <> nil then
    FPhySrv.Progress;
  FLog.Drain;
  t := GetTickCount;
  if t - FLastUiTick >= 150 then
    begin
      FLastUiTick := t;
      RefreshStat;
    end;
end;

procedure TFormPoolServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  // Refuse a typo instead of silently binding 10070.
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
        FDot.Brush.Color := clBad;
        FDot.Pen.Color := clBad;
        FState.Caption := '启动失败：' + e.Message;
        FState.Font.Color := clBad;
        FLog.Post('启动失败：' + e.Message);
        Exit;
      end;
  end;

  // Three dependency entries, same type, different name parameter.
  if not FPhySrv.BuildDependNetwork('DemoWorker@name=W1|DemoWorker@name=W2|DemoWorker@name=W3') then
    FLog.Post('警告：三个实例没有全部铺成功');

  FRunning := True;
  // The stop button shipped disabled and nothing ever enabled it, so a running
  // pool could not be shut down from the UI at all.
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('运行中 %s:%d · 池内 3 个工位', [host, port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('C4 物理服务已启动 %s:%d，已铺 W1/W2/W3', [host, port]));
  RefreshStat;
end;

procedure TFormPoolServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FPhySrv.StopService;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('C4 物理服务已停止');
  RefreshStat;
end;

procedure TFormPoolServer.BtnFanoutClick(Sender: TObject);
begin
  if not FRunning then
    begin
      FLog.Post('先启动服务再铺实例');
      Exit;
    end;
  if FPhySrv.BuildDependNetwork('DemoWorker@name=W1|DemoWorker@name=W2|DemoWorker@name=W3') then
    FLog.Post('已再铺一次（同名同参的实例不会重复创建）')
  else
    FLog.Post('再铺失败：目录里没有 DemoWorker');
  RefreshStat;
end;

end.
