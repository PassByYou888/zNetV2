{$mode delphi}{$H+}
unit _1442_RandServerForm;

{ 1442 - server side of the number-issuing pair.

  OpsSeed is the official C4 RandSeed service: a client asks for a number inside
  a range and a group name, the server keeps every issued number per group and
  never hands the same one out twice, until it is given back.

  The board here is read straight out of the service's own pool, so it shows what
  the server actually holds, not a copy kept by the UI. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_RandSeed, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormRandServer = class(TForm)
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
    FSvc: TC40_RandSeed_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FGroups: Integer;
    FUsed: Integer;
    FBiggest: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure DoSeedGroup(const Name_: PSystemString; Obj_: TUInt32HashPointerList);
    procedure RefreshBoard;
  end;

var
  FormRandServer: TFormRandServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10180;


procedure TFormRandServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没有号段：等客户端来取第一个号', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormRandServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormRandServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'RandSeed', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  try
    FSvc := TC40_RandSeed_Service(FHost.Service);
  except
    on e: Exception do
      begin
        FSvc := nil;
        FLog.Post('取服务实例异常：' + e.ClassName + ' ' + e.Message);
      end;
  end;
  if FSvc = nil then
    FLog.Post('警告：物理服务起来了，但目录里找不到 RandSeed 实例');

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 RandSeed', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，RandSeed 已实例化', [host, port]));
  RefreshBoard;
end;

procedure TFormRandServer.BtnStopClick(Sender: TObject);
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

procedure TFormRandServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ One group: its name plus up to eight numbers that are currently out. Written as
  a plain method rather than an anonymous one because a nested anonymous method
  cannot use the parameters of the anonymous method enclosing it. }
procedure TFormRandServer.DoSeedGroup(const Name_: PSystemString;
  Obj_: TUInt32HashPointerList);
var
  line: string;
  k: Integer;
  p: PUInt32HashListPointerStruct;
  r: TRowItem;
begin
  if Obj_ = nil then
    Exit;
  Inc(FGroups);
  Inc(FUsed, Integer(Obj_.Count));
  if Integer(Obj_.Count) > FBiggest then
    FBiggest := Integer(Obj_.Count);

  line := '';
  k := 0;
  p := Obj_.FirstPtr;
  while (p <> nil) and (k < 8) do
    begin
      if k > 0 then
        line := line + '、';
      line := line + IntToStr(p^.u32);
      Inc(k);
      p := p^.Next;
    end;
  if Integer(Obj_.Count) > 8 then
    line := line + ' …';

  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   已占用 %d 个   %s', [Name_^, Integer(Obj_.Count), line]);
  r.Color := clInk;
  r.Bold := Integer(Obj_.Count) > 0;
  FRows[High(FRows)] := r;
end;

procedure TFormRandServer.RefreshBoard;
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
  FUsed := 0;
  FBiggest := 0;
  FSvc.BigSeedPool.ProgressM(DoSeedGroup);
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FHost.PeerCount);
  FStatVal2.Caption := IntToStr(FGroups);
  FStatVal3.Caption := IntToStr(FUsed);
  FStatVal4.Caption := IntToStr(FBiggest);
  FBadge.Caption := Format('在线 %d 个客户端', [FHost.PeerCount]);
  FStatusLeft.Caption := '号是服务端发的：同一号段里发出去的号不会重复';
  FStatusRight.Caption := FmtClock;
end;
procedure TFormRandServer.TimerTick(Sender: TObject);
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
