{$mode delphi}{$H+}
unit _1459_GateClientForm;

{ 1459 - client side of the gate pair.

  Two calls, in this order and no other: ask UserDB whether this person may come
  in, and only then ask DP where Var lives. Fail the first call and the address
  is never requested - the gate is the order, not a screen. }

interface

uses
  SysUtils, Classes, Types, Math,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormGateClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdUser: TEdit;
    FEdPass: TEdit;
    FBtnSwipe: TButton;
    FVerdict: TLabel;
    FDetail: TMemo;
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
    FCard2Ctl6: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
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
    procedure BtnSwipeClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FUsr: TC40_UserDB_Client;
    FDp: TC40_Dispatch_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLock: TCriticalSection;
    FVerdictText: string;
    FVerdictColor: TColor;
    FDetailLine: string;
    FTries: Integer;
    FPhase: Integer;
    FWaitingAddr: Boolean;
    FQueried: Boolean;
    FShown: Boolean;
    FLastAsk: Cardinal;
    FPassed: Integer;
    FDenied: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure OnAuthDone(Sender: TC40_UserDB_Client; State_: Boolean; info_: SystemString);
    procedure RefreshCounters;
    procedure AskAddress;
    function ShowAddr(const A: U_String): string;
  end;

var
  FormGateClient: TFormGateClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultHost = '127.0.0.1';
  CDefaultPort = 10290;
  CDependLogin = 'UserDB';
  CDependAddr = 'DP';
  CWantedService = 'Var';

procedure TFormGateClient.FormCreate(Sender: TObject);
begin
  FLink := TC4ClientHost.Create;
  FLock := TCriticalSection.Create;
  FLog := TLogPump.Create(FLogMemo);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshCounters;
end;

procedure TFormGateClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FUsr := nil;
  {FShown := False;}
  {FLastAsk := 0;}
  FDp := nil;
  FLink.Free;
  FLock.Free;
end;


function TFormGateClient.ShowAddr(const A: U_String): string;
begin
  Result := A.Text;
  if Result = '0.0.0.0' then
    Result := '127.0.0.1';
end;

procedure TFormGateClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
  pool: TC40_Custom_ClientPool;
  i: Integer;
  c: TC40_Custom_Client;
begin
  if FLink.Linked then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  if not FLink.Connect(host, Word(port), CDependLogin, HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '连不上（本端没有 UserDB 客户端）');
      Exit;
    end;

  FUsr := nil;
  FShown := False;
  FLastAsk := 0;
  FDp := nil;
  FQueried := False;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');
  FPhase := 1;
  FLog.Post(Format('第一步：连 %s:%d，只声明 UserDB', [host, port]));
end;

procedure TFormGateClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FUsr := nil;
  FShown := False;
  FLastAsk := 0;
  FDp := nil;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开');
end;

procedure TFormGateClient.BtnSwipeClick(Sender: TObject);
var
  name, pass: string;
begin
  if FUsr = nil then
    begin
      FLog.Post('还没连上门禁，先点「连接」');
      Exit;
    end;
  name := Trim(FEdUser.Text);
  pass := FEdPass.Text;
  if name = '' then
    begin
      FLog.Post('工号不能空');
      Exit;
    end;

  FLock.Enter;
  try
    Inc(FTries);
  finally
    FLock.Leave;
  end;

  FVerdict.Caption := '正在验…';
  FVerdict.Font.Color := clInkSoft;
  FLog.Post(Format('刷卡：「%s」，等 UserDB 回话', [name]));
  try
    FUsr.Usr_AuthM(name, pass, OnAuthDone);
  except
    on e: Exception do
      FLog.Post('刷卡异常：' + e.ClassName + ' ' + e.Message);
  end;
end;

{ Runs on the network thread: decide, then hand the verdict to the timer. The DP
  question happens here too, and only when the person was let through. }
procedure TFormGateClient.OnAuthDone(Sender: TC40_UserDB_Client; State_: Boolean;
  info_: SystemString);
var
  inf: TC40_Info;
  arry: TC40_Info_Array;
  addr: string;
  line: string;
  pass_: Boolean;
begin
  if State_ then
    begin
      line := '门禁：口令核对通过。' + info_;
      line := line + sLineBreak +
        '第二步还没做：正在把这条通道换成目录通道，换好才去问地址。';
      pass_ := True;
    end
  else
    begin
      line := '门禁：拒绝。' + info_ + sLineBreak +
        '地址没有去问：验不过的这一步就结束了。';
      pass_ := False;
    end;

  FLock.Enter;
  try
    if pass_ then
      begin
        Inc(FPassed);
        FVerdictText := '放行';
        FVerdictColor := clOk;
        FWaitingAddr := True;
      end
    else
      begin
        Inc(FDenied);
        FVerdictText := '拒绝';
        FVerdictColor := clBad;
      end;
    FDetailLine := line;
  finally
    FLock.Leave;
  end;
  FLog.Post(line);
end;

{ Only reached after a passed check: the address question is downstream of the
  password, which is the whole point of this pair. }
procedure TFormGateClient.AskAddress;
var
  pool: TC40_Custom_ClientPool;
  i: Integer;
  c: TC40_Custom_Client;
  inf: TC40_Info;
  arry: TC40_Info_Array;
  line: string;
begin
  if FDp = nil then
    begin
      FDp := nil;
      if (FLink.Tunnel <> nil) and (FLink.Tunnel.DependNetworkClientPool <> nil) then
        begin
          pool := FLink.Tunnel.DependNetworkClientPool;
          for i := 0 to pool.Count - 1 do
            begin
              c := pool[i];
              if c is TC40_Dispatch_Client then
                FDp := TC40_Dispatch_Client(c);
            end;
        end;
    end;
  if FDp = nil then
    begin
      FLog.Post('目录通道上没有 DP 客户端，问不到地址');
      Exit;
    end;
  if FDp.Service_Info_Pool.Count = 0 then
    begin
      { Every RequestUpdate restarts DP's one second delay, so asking faster
        than that means the table never arrives. Ask at most once a second. }
      if GetTickCount - FLastAsk >= 2500 then
        begin
          if FLastAsk = 0 then
            FLog.Post('目录还是空的，向 DP 要一次整表…');
          FLastAsk := GetTickCount;
          FDp.RequestUpdate;
        end;
      Exit;
    end;

  FQueried := True;
  arry := FDp.Service_Info_Pool.SearchMinWorkload(CWantedService);
  if Length(arry) > 0 then
    inf := arry[0]
  else
    inf := nil;

  if inf <> nil then
    line := Format('放行：%s 服务在 %s:%d，当前负载 %d/%d。',
      [CWantedService, ShowAddr(inf.PhysicsAddr), inf.PhysicsPort,
       inf.Workload, inf.MaxWorkload])
  else
    line := Format('人验过了，但目录里没有 %s 服务：门开了，里面没人。', [CWantedService]);

  FLock.Enter;
  try
    FDetailLine := line;
  finally
    FLock.Leave;
  end;
  FLog.Post(line);
end;

procedure TFormGateClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormGateClient.RefreshCounters;
begin
  FLock.Enter;
  try
    FStatVals[0].Caption := IntToStr(FTries);
    FStatVals[1].Caption := IntToStr(FPassed);
    FStatVals[2].Caption := IntToStr(FDenied);
    FStatVals[3].Caption := if_(FLink.Linked, '在岗', '未连');

    if FVerdictText <> '' then
      begin
        FVerdict.Caption := FVerdictText;
        FVerdict.Font.Color := FVerdictColor;
        FVerdictText := '';
      end;
    if FDetailLine <> '' then
      begin
        FDetail.Text := FDetailLine;
        FDetailLine := '';
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormGateClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
begin
  if not FClosing then
    begin
      st := FLink.Poll;
      case st of
        lsLinked:
          begin
            { The button is put out of reach before the handshake finishes, so it
              cannot serve as the "first time here" mark. Keep a flag instead. }
            if not FShown then
              begin
                FShown := True;
                FBtnConnect.Enabled := False;
                FBtnClose.Enabled := True;
                if FPhase = 1 then
                  begin
                    FUsr := TC40_UserDB_Client(FLink.Client);
                    PaintLamp(FLamp, FState, clOk, '已连上 · 人册在手（UserDB）');
                    FLog.Post('人册通道就绪：可以刷卡了');
                  end
                else
                  begin
                    FUsr := nil;
                    PaintLamp(FLamp, FState, clOk, '已连上 · 目录在手（DP）');
                    AskAddress;
                  end;
              end
            else if (FPhase = 2) and (not FQueried) then
              AskAddress;
          end;
        lsWaiting:
          ;
        lsFailed:
          begin
            if FBtnConnect.Enabled = False then
              begin
                FBtnConnect.Enabled := True;
                FBtnClose.Enabled := False;
                PaintLamp(FLamp, FState, clBad, '连接失败');
                FLog.Post('连接失败：检查 1458 是否已开门');
              end;
          end;
      end;

      { The swap between the two channels happens here, on the UI thread, never
        inside the network callback that learned the verdict. }
      if FWaitingAddr then
        begin
          FWaitingAddr := False;
          FLink.Close;
          FUsr := nil;
          FShown := False;
          FLastAsk := 0;
          if FLink.Connect(Trim(FEdHost.Text), Word(StrToIntDef(Trim(FEdPort.Text), CDefaultPort)),
            CDependAddr, HostLog) then
            begin
              FPhase := 2;
              FQueried := False;
              PaintLamp(FLamp, FState, clWarn, '换目录通道…');
              FLog.Post('第二步：人验过了，现在才去连 DP 问地址');
            end
          else
            FLog.Post('连不上 DP：本端缺少 DP 客户端');
        end;
    end;

  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      RefreshCounters;
      FBadge.Caption := Format('刷 %d · 放 %d · 拒 %d', [FTries, FPassed, FDenied]);
      FStatusLeft.Caption := '口令只在这条链路上跑一次，比对发生在 1458 那侧';
      FStatusRight.Caption := FmtClock;
    end;
end;

end.
