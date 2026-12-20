{$mode delphi}{$H+}
unit _1458_GateServerForm;

{ 1458 - server side of the gate pair.

  Two official modules in one window, doing what they are good at: UserDB holds
  who may come in, DP holds where the thing they want actually lives. The gate
  itself is nothing but that order - check the person, then hand out an address.
  A client that fails the check never learns the address. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.Net.C4_Var, Z.UnicodeMixedLib, Z.Cipher, Z.ZDB2, Z.ZDB2.Json, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormGateServer = class(TForm)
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
    FListBox: TPaintBox;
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
    FDp: TC40_Dispatch_Service;
    FUsr: TC40_UserDB_Service;
    FRunning: Boolean;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;
    FRows: TArray<TRowItem>;
    FAuth: Integer;
    FKindCount: Integer;

    procedure TimerTick(Sender: TObject);
    procedure Log(const S: string);
    procedure RefreshBoard;
    procedure SeedGate;
    procedure PeekPool;
  end;

var
  FormGateServer: TFormGateServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10290;

procedure TFormGateServer.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '名单是空的：启动门禁时会自动补一个「值班员 / 123456」', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormGateServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  BtnStopClick(nil);
  if FPhy <> nil then
    begin
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FPhy := nil;
    end;
end;


procedure TFormGateServer.Log(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ One known person, so the demo can be driven without inventing an account
  first. Only when the store is empty - otherwise a deleted account comes back
  every restart, which is exactly the bug this family already paid for once. }
procedure TFormGateServer.PeekPool;
var
  i: Integer;
  inf: TC40_Info;
begin
  if (FDp = nil) or (FDp.Service_Info_Pool = nil) then
    Exit;
  for i := 0 to FDp.Service_Info_Pool.Count - 1 do
    begin
      inf := FDp.Service_Info_Pool[i];
      if inf <> nil then
        Log(Format('目录：%s %s:%d 隧道 %d/%d', [inf.ServiceTyp.Text, inf.PhysicsAddr.Text,
          inf.PhysicsPort, inf.p2pVM_RecvTunnel_Port, inf.p2pVM_SendTunnel_Port]));
    end;
end;

procedure TFormGateServer.SeedGate;
var
  j: TZDB2_Json;
  nm, pw: U_String;
  cs: TUPascalString;
begin
  if (FUsr = nil) or (FUsr.JsonDatabase = nil) then
    Exit;
  if FUsr.JsonDatabase.Count > 0 then
    Exit;
  nm := '值班员';
  pw := '123456';
  try
    { Written straight into the store, with the same password transform the
      registration command uses. A seeded account that could not log in would
      be worse than no seed at all. }
    j := FUsr.JsonDatabase.NewData;
    j.Data.A['Identifier'].Add(nm.Text);
    j.Data.S['PrimaryIdentifier'] := nm;
    { FPC does not honour TUPascalString's Delphi-style Implicit operators, so the
      password goes through an explicit TUPascalString. Passing the TPascalString
      straight in fails with "Got TPascalString, expected TUPascalString". }
    cs := '';
    { LowerText already returns the native string, so no second .Text is needed -
      writing pw.LowerText.Text is an "Illegal qualifier" on a function result. }
    cs.Text := pw.LowerText;
    j.Data.S['Password'] := GenerateQuantumCryptographyPassword(cs);
    j.Data.D['RegTime'] := umlNow;
    j.Data.D['LastAuth'] := 0;
    j.Data.B['Enabled'] := True;
    FUsr.UserIdentifierHash.Add(nm, j);
    Log('门禁名单为空，已补一个「值班员 / 123456」');
  except
    on e: Exception do
      Log('补预置账号失败：' + e.ClassName + ' ' + e.Message);
  end;
end;

procedure TFormGateServer.BtnStartClick(Sender: TObject);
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

  { Everything is built before the switch is thrown: a member that owns a ZDB2
    space binds its tunnels while it is being constructed. }
  try
    FPhy.BuildDependNetwork(Us('UserDB'));
    Log('已建 UserDB');
  except
    on e: Exception do
      begin
        { UserDB keeps one account table per machine, and that table is a single
          file: the 1452 账号台 holds it while it is running. Two windows, one
          table - the second one to open it gets an access violation from inside
          ZDB2, which says nothing to a reader. Say what it means. }
        if e is EAccessViolation then
          Log('建 UserDB 失败：账号表正被另一个窗口占着（多半是 1452 账号台还开着）。' +
            '关掉它再点「启动门禁」。')
        else
          Log('建 UserDB 失败：' + e.ClassName + ' ' + e.Message);
      end;
  end;
  try
    FPhy.BuildDependNetwork(Us('Var'));
    Log('已建 Var');
  except
    on e: Exception do
      Log('建 Var 失败：' + e.ClassName + ' ' + e.Message);
  end;
  try
    FPhy.BuildDependNetwork(Us('DP'));
    Log('已建 DP');
  except
    on e: Exception do
      Log('建 DP 失败：' + e.ClassName + ' ' + e.Message);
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

  FUsr := nil;
  FDp := nil;
  for i := 0 to FPhy.DependNetworkServicePool.Count - 1 do
    begin
      s := FPhy.DependNetworkServicePool[i];
      if s = nil then
        Continue;
      if s is TC40_UserDB_Service then
        FUsr := TC40_UserDB_Service(s)
      else if s is TC40_Dispatch_Service then
        FDp := TC40_Dispatch_Service(s);
    end;

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;

  if (FUsr = nil) or (FDp = nil) then
    begin
      { Half a gate is worse than none: put the whole thing down so the next
        attempt starts from a clean slate instead of reusing a partial service. }
      Log('警告：门禁要的是 UserDB + DP，现在没凑齐，先把这半套关掉');
      try
        FPhy.StopService;
      except
        on e: Exception do
          Log('收摊时又出错：' + e.ClassName + ' ' + e.Message);
      end;
      { The physics service is not disposed: its teardown waits on IO threads and
        hangs the process when the tunnel is already half dead (see the port
        status notes). Stopping it and dropping the reference is the exit that
        actually terminates. }
      FPhy := nil;
      FUsr := nil;
      FDp := nil;
      FRunning := False;
      FBtnStart.Enabled := True;
      FBtnStop.Enabled := False;
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      RefreshBoard;
      Exit;
    end;

  SeedGate;
  PeekPool;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 验人 + 给址就绪', [host, port]));
  Log(Format('门禁已开：%s:%d 上挂着 UserDB、Var、DP', [host, port]));
  RefreshBoard;
end;

procedure TFormGateServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  { Same rule as the account desk: flush before stopping, or the last change is
    gone. }
  if FUsr <> nil then
    try
      FUsr.JsonDatabase.Flush;
      Log('名单已刷盘');
    except
      on e: Exception do
        Log('刷盘异常：' + e.Message);
    end;
  if FPhy <> nil then
    FPhy.StopService;
  FRunning := False;
  FUsr := nil;
  FDp := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  Log('门禁已关');
end;

procedure TFormGateServer.RefreshBoard;
var
  j: TZDB2_Json;
  r: TRowItem;
  total, authed: Integer;
  kinds: TStringList;
  i: Integer;
  inf: TC40_Info;
  last_: string;
begin
  FRows := nil;
  total := 0;
  authed := 0;
  FKindCount := 0;
  kinds := TStringList.Create;
  kinds.Sorted := True;
  kinds.Duplicates := dupIgnore;
  try
    if FUsr <> nil then
      begin
        if (FUsr.JsonDatabase <> nil) and (FUsr.JsonDatabase.Count > 0) then
          with FUsr.JsonDatabase.Invert_Repeat_ do
            repeat
              j := Queue^.Data;
              if j <> nil then
                begin
                  Inc(total);
                  if j.Data.D['LastAuth'] > 0 then
                    begin
                      Inc(authed);
                      last_ := FormatDateTime('mm-dd hh:nn', j.Data.D['LastAuth']);
                    end
                  else
                    last_ := '从未刷卡';
                  SetLength(FRows, Length(FRows) + 1);
                  r.Text := Format('%s   %s   %s',
                    [j.Data.S['PrimaryIdentifier'], last_,
                     if_(j.Data.B['Enabled'], '在册', '已停用')]);
                  r.Color := clInk;
                  r.Bold := False;
                  FRows[High(FRows)] := r;
                end;
            until not Prev;
      end;

    if (FDp <> nil) and (FDp.Service_Info_Pool <> nil) then
      with FDp.Service_Info_Pool do
        for i := 0 to Count - 1 do
          begin
            inf := Items[i];
            if inf <> nil then
              kinds.Add(inf.ServiceTyp.Text);
          end;

    FKindCount := kinds.Count;
    FAuth := authed;
  finally
    kinds.Free;
  end;

  FList.SetRows(FRows);

  if (FUsr = nil) or (FDp = nil) then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FPhy.PhysicsTunnel.Count);
  FStatVals[1].Caption := IntToStr(total);
  FStatVals[2].Caption := IntToStr(FAuth);
  FStatVals[3].Caption := IntToStr(FKindCount);

  FBadge.Caption := Format('名单 %d 人 · 在线 %d 个客户端',
    [total, FPhy.PhysicsTunnel.Count]);
  FStatusLeft.Caption := '验不过的人拿不到地址：门禁把两步合成了一步';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormGateServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  C40Progress(0);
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
