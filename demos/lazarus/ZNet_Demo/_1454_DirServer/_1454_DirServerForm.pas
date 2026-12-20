{$mode delphi}{$H+}
unit _1454_DirServerForm;

{ 1454 - server side of the service-directory pair.

  DP is the official C4 dispatch service. It does not hold a list that anyone
  types in: it walks the services running inside this physics service and
  publishes what it finds, workload included. To have something to publish, this
  window starts DP plus two members (Var and Alias) in the same process.

  All three are built before the physics service is switched on: a member that
  opens a ZDB2 space binds its tunnels during construction, and building it
  after StartService left the third service half made. }

interface

uses
  SysUtils, Classes, Types, Math,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Var, Z.Net.C4_RandSeed, Z.UnicodeMixedLib, _1400_Kit, _1440_Page,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormDirServer = class(TForm)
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
    FRegBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FPhy: TC40_PhysicsService;
    FPhy2: TC40_PhysicsService;
    FDp: TC40_Dispatch_Service;
    FRunning: Boolean;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FReg: TRowList;
    FRows: TArray<TRowItem>;
    FBusy: Integer;
    FKindCount: Integer;
    FLastSendKey: string;

    procedure TimerTick(Sender: TObject);
    procedure Log(const S: string);
    procedure RefreshBoard;
  end;

var
  FormDirServer: TFormDirServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10270;

procedure TFormDirServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FReg := TRowList.CreateOn(FRegBox, '还没有条目：启动服务后，Var、RandSeed 和 DP 会依次出现在这里', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormDirServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  BtnStopClick(nil);
  if FPhy2 <> nil then
    begin
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FPhy2 := nil;
    end;
  if FPhy <> nil then
    begin
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FPhy := nil;
    end;
end;


procedure TFormDirServer.Log(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormDirServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
  i: Integer;
  s: TC40_Custom_Service;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  if FPhy = nil then
    begin
      try
        FPhy := TC40_PhysicsService.Create(Us(host), Word(port), TPhysicsServer.Create);
        FPhy.AutoFreePhysicsTunnel := True;
      except
        on e: Exception do
          begin
            FPhy := nil;
            PaintLamp(FLamp, FState, clBad, '建不起来');
            Log('创建物理服务异常：' + e.ClassName + ' ' + e.Message);
            Exit;
          end;
      end;
    end;

  { Built while the physics service is still down on purpose: each member binds
    its tunnels during construction. }
  try
    FPhy.BuildDependNetwork(Us('DP'));
    Log('已建 DP');
  except
    on e: Exception do
      Log('建 DP 失败：' + e.ClassName + ' ' + e.Message);
  end;
  try
    FPhy.BuildDependNetwork(Us('Var'));
    Log('已建 Var');
  except
    on e: Exception do
      Log('建 Var 失败：' + e.ClassName + ' ' + e.Message);
  end;


  { A second physics port, so the board has two addresses to choose from. Note
    what this window cannot do: a process may open only one ZDB2-backed C4
    service. Either Alias or TEKeyValue added here dies in its own constructor
    with a read of $28, so the two members picked are the ones that keep their
    state in memory. }
  try
    FPhy2 := TC40_PhysicsService.Create(Us(host), Word(port + 1), TPhysicsServer.Create);
    FPhy2.AutoFreePhysicsTunnel := True;
    FPhy2.BuildDependNetwork(Us('RandSeed'));
    Log('已建 RandSeed（独立端口 ' + IntToStr(port + 1) + '）');
  except
    on e: Exception do
      Log('建 RandSeed 失败：' + e.ClassName + ' ' + e.Message);
  end;

  if FPhy2 <> nil then
    begin
      try
        FPhy2.StartService;
      except
        on e: Exception do
          Log('第二个物理服务启动失败：' + e.Message);
      end;
    end;

  try
    FPhy.StartService;
  except
    on e: Exception do
      begin
        PaintLamp(FLamp, FState, clBad, '启动失败');
        Log('启动失败：' + e.Message);
        Exit;
      end;
  end;

  FDp := nil;
  for i := 0 to FPhy.DependNetworkServicePool.Count - 1 do
    begin
      s := FPhy.DependNetworkServicePool[i];
      if (s <> nil) and (s.ServiceInfo <> nil) and
        SameText(s.ServiceInfo.ServiceTyp.Text, 'DP') then
        FDp := TC40_Dispatch_Service(s);
    end;

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;

  if FDp = nil then
    begin
      PaintLamp(FLamp, FState, clBad, '没有 DP 实例');
      Log('警告：物理服务起来了，但目录里找不到 DP 实例');
      Exit;
    end;

  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 DP', [host, port]));
  Log(Format('C4 物理服务已启动 %s:%d 与 %d', [host, port, port + 1]));
  RefreshBoard;
end;

procedure TFormDirServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  if FPhy2 <> nil then
    FPhy2.StopService;
  if FPhy <> nil then
    FPhy.StopService;
  FRunning := False;
  FDp := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  Log('C4 物理服务已停止');
end;

{ One line per registered service: type, where it lives, how loaded it is. The
  two tunnel ports are what a client actually connects to, so they are shown
  even though they are not something a person would ever type. }
procedure TFormDirServer.RefreshBoard;
var
  i: Integer;
  inf: TC40_Info;
  r: TRowItem;
  kinds: TStringList;
  SendArry: TIO_Array;
  SendOk: Integer;
  ID_: Cardinal;
  IO_: TPeerIO;
  Key_: string;
begin
  FRows := nil;
  FBusy := 0;
  FKindCount := 0;
  kinds := TStringList.Create;
  kinds.Sorted := True;
  kinds.Duplicates := dupIgnore;

  if (FDp <> nil) and (FDp.Service_Info_Pool <> nil) then
    with FDp.Service_Info_Pool do
      for i := 0 to Count - 1 do
        begin
          inf := Items[i];
          if inf = nil then
            Continue;
          Inc(FBusy, inf.Workload);
          kinds.Add(inf.ServiceTyp.Text);
          SetLength(FRows, Length(FRows) + 1);
          r.Text := Format('%s   %s:%d   隧道 %d/%d   负载 %d/%d',
            [inf.ServiceTyp.Text, inf.PhysicsAddr.Text, inf.PhysicsPort,
             inf.p2pVM_RecvTunnel_Port, inf.p2pVM_SendTunnel_Port,
             inf.Workload, inf.MaxWorkload]);
          r.Color := clInk;
          r.Bold := True;
          FRows[High(FRows)] := r;
        end;

  FReg.SetRows(FRows);
  if kinds.Count > 0 then
    FKindCount := kinds.Count;
  kinds.Free;

  if FDp = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FPhy.PhysicsTunnel.Count);
  FStatVals[1].Caption := IntToStr(Length(FRows));
  FStatVals[2].Caption := IntToStr(FKindCount);
  FStatVals[3].Caption := IntToStr(FBusy);

  { What the DP sees on its own send side. If this reads 0 while a client is
    connected, the table never leaves the building and nothing else matters. }
  if FDp.Service <> nil then
    begin
      SendArry := nil;
      SendOk := 0;
      FDp.Service.SendTunnel.GetIO_Array(SendArry);
      for ID_ in SendArry do
        begin
          IO_ := FDp.Service.SendTunnel[ID_];
          if (IO_ <> nil) and (IO_.UserDefine <> nil) and
            TService_SendTunnel_UserDefine_NoAuth(IO_.UserDefine).LinkOk then
            Inc(SendOk);
        end;
      Key_ := Format('%d/%d', [SendOk, Length(SendArry)]);
      if Key_ <> FLastSendKey then
        begin
          FLastSendKey := Key_;
          FLog.Post(Format('DP 发送通道 已就绪 %d / 共 %d', [SendOk, Length(SendArry)]));
        end;
    end;

  FBadge.Caption := Format('条目 %d 个 · 在线 %d 个客户端',
    [Length(FRows), FPhy.PhysicsTunnel.Count]);
  FStatusLeft.Caption := '这张表是 DP 自己扫出来的：服务下线，条目自己消失';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormDirServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  { The timed half of a C4 service - the DP's delayed broadcast included - is
    driven from the global pools, not from the physics service. }
  C40Progress(0);
  if FPhy2 <> nil then
    FPhy2.Progress;
  if FPhy <> nil then
    FPhy.Progress;
  FLog.Drain;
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
