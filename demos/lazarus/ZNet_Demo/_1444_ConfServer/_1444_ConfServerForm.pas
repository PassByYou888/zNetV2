{$mode delphi}{$H+}
unit _1444_ConfServerForm;

{ 1444 - server side of the configuration-centre pair.

  OpsVar is the official C4 Var service: named groups of typed values, kept on
  the server. A client opens a group, gets a local mirror, changes a value and
  the server's own pool changes with it - there is no second copy of the truth.

  The board below reads straight out of that pool and keeps a snapshot so it can
  tell the user which key moved, and from what to what. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.Number, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Var, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormConfServer = class(TForm)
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
    FPoolBox: TPaintBox;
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
    FHost: TC4ServerHost;
    FSvc: TC40_Var_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FSnap: TDictionary<string, string>;
    FCurGroup: string;
    FLine: string;
    FShown: Integer;
    FGroups: Integer;
    FVars: Integer;
    FChanges: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure DoGroup(const Name_: PSystemString; Obj_: TC40_Var_Service_NM_Pool);
    procedure DoVar(const Name_: PSystemString; Obj_: TNumberModule);
    procedure SeedPreset;
    procedure RefreshBoard;
  end;

var
  FormConfServer: TFormConfServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10190;

{ Text of one variable, as a human would read it. }
function VarText(const V: Variant): string;
begin
  if VarIsNull(V) or VarIsEmpty(V) then
    Result := '（空）'
  else
    Result := VarToStr(V);
end;

procedure TFormConfServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FSnap := TDictionary<string, string>.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没有配置组：启动服务后会自动铺两组示例配置', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormConfServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
  FSnap.Free;
end;


{ Two groups so the board has something real in it on the first run. Only filled
  when the group is still empty, so a restart of the window never wipes a value
  the client has just changed. }
procedure TFormConfServer.SeedPreset;
var
  nm: TC40_Var_Service_NM_Pool;
begin
  nm := FSvc.GetNM('渲染参数');
  if nm.List.Count = 0 then
    begin
      nm['分辨率'].Value := '1920x1080';
      nm['帧率'].AsInteger := 60;
      nm['码率'].AsInteger := 6000;
      nm['主题'].AsString := '深色';
      nm['垂直同步'].AsString := '开';
    end;

  nm := FSvc.GetNM('采集参数');
  if nm.List.Count = 0 then
    begin
      nm['设备'].AsString := 'USB 摄像头 0';
      nm['曝光'].AsInteger := 120;
      nm['增益'].AsInteger := 8;
    end;

  FLog.Post('已铺好示例配置：渲染参数 5 项、采集参数 3 项');
end;

procedure TFormConfServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FHost.Running then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  if not FHost.Start(host, Word(port), 'Var', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_Var_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 Var 实例');
      PaintLamp(FLamp, FState, clBad, '没有 Var 实例');
      Exit;
    end;

  SeedPreset;
  FSnap.Clear;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 Var', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，Var 已实例化', [host, port]));
  RefreshBoard;
end;

procedure TFormConfServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormConfServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ One group: name, how many keys, and the first few key=value pairs so the row
  stays one line no matter how wide the group grows. Also the place where a
  changed value is noticed: the snapshot holds what the board showed last time. }
procedure TFormConfServer.DoGroup(const Name_: PSystemString;
  Obj_: TC40_Var_Service_NM_Pool);
var
  line: string;
  r: TRowItem;
  cnt: Integer;
  gname: string;
begin
  if Obj_ = nil then
    Exit;
  Inc(FGroups);
  cnt := Integer(Obj_.List.Count);
  Inc(FVars, cnt);

  gname := Name_^;
  FCurGroup := gname;
  FLine := '';
  FShown := 0;
  Obj_.List.ProgressM(DoVar);

  line := FLine;
  if cnt > 4 then
    line := line + ' …';

  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   %d 个键   %s', [gname, cnt, line]);
  r.Color := clInk;
  r.Bold := True;
  FRows[High(FRows)] := r;
end;

{ One key of the group named in FCurGroup, called once per key by DoGroup. The
  snapshot is what makes "who changed what" answerable on the server side: every
  walk compares the value now against the value the last walk showed. }
procedure TFormConfServer.DoVar(const Name_: PSystemString; Obj_: TNumberModule);
var
  key, val, old: string;
begin
  if Obj_ = nil then
    Exit;
  key := FCurGroup + '.' + Name_^;
  val := VarText(Obj_.Value);
  if FShown < 4 then
    begin
      if FShown > 0 then
        FLine := FLine + '   ';
      FLine := FLine + Name_^ + '=' + val;
      Inc(FShown);
    end;
  if FSnap.TryGetValue(key, old) then
    begin
      if old <> val then
        begin
          Inc(FChanges);
          FLog.Post(Format('%s 被改：%s → %s', [key, old, val]));
        end;
    end;
  FSnap.AddOrSetValue(key, val);
end;
procedure TFormConfServer.RefreshBoard;
begin
  if FSvc = nil then
    begin
      FPool.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      Exit;
    end;

  FRows := nil;
  FGroups := 0;
  FVars := 0;
  FSvc.NMBigPool.ProgressM(DoGroup);
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FHost.PeerCount);
  FStatVal2.Caption := IntToStr(FGroups);
  FStatVal3.Caption := IntToStr(FVars);
  FStatVal4.Caption := IntToStr(FChanges);
  FBadge.Caption := Format('在线 %d 个客户端', [FHost.PeerCount]);
  FStatusLeft.Caption := '配置只有一份：客户端手里的只是镜像，改完立刻回到服务端';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormConfServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  FHost.Pump;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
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
