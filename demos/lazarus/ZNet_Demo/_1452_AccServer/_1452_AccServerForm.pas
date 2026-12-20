{$mode delphi}{$H+}
unit _1452_AccServerForm;

{ 1452 - server side of the account-desk pair.

  UserDB is the official C4 account store: registration, password check, online
  presence, per-user JSON. The board below reads the store itself rather than a
  copy, so "how many accounts exist" is answered by the same data the client
  is registering into. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.UnicodeMixedLib, Z.ZDB2, Z.ZDB2.Json, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAccServer = class(TForm)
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
    FBookBox: TPaintBox;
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
    FHost: TC4ServerHost;
    FSvc: TC40_UserDB_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FBook: TRowList;
    FRows: TArray<TRowItem>;
    FUsers: Integer;
    FDisabled: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshBoard;
  end;

var
  FormAccServer: TFormAccServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10250;

procedure TFormAccServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FBook := TRowList.CreateOn(FBookBox, '还没有账号：用 1453 开一个，这里立刻出现一行', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormAccServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormAccServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'UserDB', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_UserDB_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 UserDB 实例');
      PaintLamp(FLamp, FState, clBad, '没有 UserDB 实例');
      Exit;
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 UserDB', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，UserDB 已实例化', [host, port]));
  FLog.Post('账号落在服务端的 ZDB2 表里：点「停止服务」会先刷盘再停');
  RefreshBoard;
end;

procedure TFormAccServer.BtnStopClick(Sender: TObject);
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

procedure TFormAccServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ One line per account. The time column matters more than it looks: it is the
  only evidence that a login actually reached the store. }
procedure TFormAccServer.RefreshBoard;
var
  j: TZDB2_Json;
  r: TRowItem;
  last_: string;
  enabled_: Boolean;
  desc: string;
begin
  FRows := nil;
  FUsers := 0;
  FDisabled := 0;

  if FSvc <> nil then
    begin
      if (FSvc.JsonDatabase <> nil) and (FSvc.JsonDatabase.Count > 0) then
        with FSvc.JsonDatabase.Invert_Repeat_ do
          repeat
            j := Queue^.Data;
            if j <> nil then
              begin
                Inc(FUsers);
                enabled_ := j.Data.B['Enabled'];
                if not enabled_ then
                  Inc(FDisabled);

                if j.Data.D['LastAuth'] > 0 then
                  last_ := FormatDateTime('mm-dd hh:nn', j.Data.D['LastAuth'])
                else
                  last_ := '从未登录';

                if enabled_ then
                  desc := '正常'
                else
                  desc := '已停用';

                SetLength(FRows, Length(FRows) + 1);
                r.Text := Format('%s   %s   %s', [j.Data.S['PrimaryIdentifier'], last_, desc]);
                r.Color := clInk;
                r.Bold := False;
                FRows[High(FRows)] := r;
              end;
          until not Prev;
    end;

  FBook.SetRows(FRows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      Exit;
    end;

  if FUsers = 0 then
    FBook.SetRows(FRows);

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(FUsers);
  FStatVals[2].Caption := IntToStr(FDisabled);
  if (FSvc <> nil) and (FSvc.JsonDatabase <> nil) then
    FStatVals[3].Caption := IntToStr(FSvc.JsonDatabase.Count)
  else
    FStatVals[3].Caption := '—';

  FBadge.Caption := Format('账号 %d 个 · 在线 %d 个客户端', [FUsers, FHost.PeerCount]);
  FStatusLeft.Caption := '口令不出服务端：客户端发的是口令，比较发生在这一侧';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormAccServer.TimerTick(Sender: TObject);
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
