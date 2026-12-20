{$mode delphi}{$H+}
unit _1462_SweepStaffServerForm;

{ 1462 - server side of the staff-sweep pair.

  Same account table as 1452, seen as a roster instead of a form: who is in it,
  who is switched off, who logged in last. 1463 is the hand that flips the switch
  (Usr_Disable / Usr_Enabled / Usr_Kick / Usr_Remove); this board is where the
  consequence has to show up, because that is the only proof it happened. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.UnicodeMixedLib, Z.ZDB2, Z.ZDB2.Json, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormSweepStaffServer = class(TForm)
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
    FRosterBox: TPaintBox;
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
    FRoster: TRowList;
    FRows: TArray<TRowItem>;
    FUsers: Integer;
    FDisabled: Integer;
    FOnline: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshBoard;
  end;

var
  FormSweepStaffServer: TFormSweepStaffServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10310;

procedure TFormSweepStaffServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FRoster := TRowList.CreateOn(FRosterBox, '花名册是空的：先用 1453 开一个户，再回到 1463 动手', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormSweepStaffServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormSweepStaffServer.BtnStartClick(Sender: TObject);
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
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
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
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 花名册已开门', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，UserDB 已实例化', [host, port]));
  FLog.Post('和 1452 共用同一张账号表：两个窗口不要同时开');
  RefreshBoard;
end;

procedure TFormSweepStaffServer.BtnStopClick(Sender: TObject);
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

procedure TFormSweepStaffServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ A disabled account is shown in the warning colour: on a roster that is the one
  fact a person is scanning for. }
procedure TFormSweepStaffServer.RefreshBoard;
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
                  begin
                    desc := '在册';
                    r.Color := clInk;
                  end
                else
                  begin
                    desc := '已停用';
                    r.Color := clBad;
                  end;

                SetLength(FRows, Length(FRows) + 1);
                r.Text := Format('%s   %s   %s', [j.Data.S['PrimaryIdentifier'], last_, desc]);
                r.Bold := not enabled_;
                FRows[High(FRows)] := r;
              end;
          until not Prev;

      if FSvc.JsonDatabase <> nil then
        FOnline := FSvc.JsonDatabase.Count
      else
        FOnline := 0;
    end
  else
    FOnline := 0;

  FRoster.SetRows(FRows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      FBadge.Caption := '未启动';
      FStatusLeft.Caption := '花名册还没开门：点「启动服务」';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(FUsers);
  FStatVals[2].Caption := IntToStr(FDisabled);
  FStatVals[3].Caption := IntToStr(FOnline);

  FBadge.Caption := Format('在册 %d · 停用 %d', [FUsers, FDisabled]);
  FStatusLeft.Caption := '停用的账号还能被查、能被改成启用，但登录会被这一侧挡掉';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormSweepStaffServer.TimerTick(Sender: TObject);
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
