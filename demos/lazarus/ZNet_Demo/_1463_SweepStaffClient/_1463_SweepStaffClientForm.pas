{$mode delphi}{$H+}
unit _1463_SweepStaffClientForm;

{ 1463 - client side of the staff-sweep pair.

  One name in a box, four switches: 停用 / 启用 / 踢下线 / 删号. Everything goes
  through the official admin calls, and every action is followed by 查一下, so
  what the screen says afterwards is the store answering again, not the button
  reporting on itself. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.UnicodeMixedLib, Z.ZDB2, Z.ZDB2.Json, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormSweepStaffClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEdName: TEdit;
    FBtnCheck: TButton;
    FBtnDisable: TButton;
    FBtnEnable: TButton;
    FBtnKick: TButton;
    FBtnRemove: TButton;
    FEdPass: TEdit;
    FBtnLogin: TButton;
    FResult: TMemo;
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
    FCard1Ctl9: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FCard2Ctl1: TLabel;
    FCard2Ctl8: TLabel;
    FCard2Ctl9: TLabel;
    FCard2Ctl10: TLabel;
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
    procedure BtnCheckClick(Sender: TObject);
    procedure BtnDisableClick(Sender: TObject);
    procedure BtnEnableClick(Sender: TObject);
    procedure BtnKickClick(Sender: TObject);
    procedure BtnRemoveClick(Sender: TObject);
    procedure BtnLoginClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FUsr: TC40_UserDB_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FShown: Boolean;
    FLastUi: Cardinal;


    FArmed: Boolean;
    FArmedAt: Cardinal;

    FLock: TCriticalSection;
    FAnswer: string;
    FAnswered: Boolean;
    FChecked: Integer;
    FSwitched: Integer;
    FKicked: Integer;

    procedure OnAuthDone(Sender: TC40_UserDB_Client; State_: Boolean; info_: SystemString);
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure OnExistsDone(Sender: TC40_UserDB_Client; State_: Boolean);
    function RequireName: Boolean;
    procedure AskExists;
    procedure DisarmRemove;
    procedure ShowAnswer;
  end;

var
  FormSweepStaffClient: TFormSweepStaffClient;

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

procedure TFormSweepStaffClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FLink := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormSweepStaffClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FUsr := nil;
  FLink.Free;
  FLock.Free;
end;


procedure TFormSweepStaffClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormSweepStaffClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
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

  FShown := False;
  FUsr := nil;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');

  if not FLink.Connect(host, Word(port), 'UserDB', HostLog) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '还没连上');
      Exit;
    end;
end;

procedure TFormSweepStaffClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FUsr := nil;
  FShown := False;
  DisarmRemove;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开');
end;

function TFormSweepStaffClient.RequireName: Boolean;
begin
  Result := Trim(FEdName.Text) <> '';
  if not Result then
    FLog.Post('先填一个工号');
end;

procedure TFormSweepStaffClient.AskExists;
begin
  if FUsr = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if not RequireName then
    Exit;
  FLog.Post(Format('查一下「%s」在不在…', [Trim(FEdName.Text)]));
  FUsr.Usr_ExistsM(Trim(FEdName.Text), OnExistsDone);
end;

procedure TFormSweepStaffClient.OnExistsDone(Sender: TC40_UserDB_Client;
  State_: Boolean);
var
  s: string;
begin
  if State_ then
    s := '在册。要用「停用」断它的登录，或用「踢下线」断它当前的会话'
  else
    s := '查不到这个名字：要么拼错了，要么已经被删掉';
  FLock.Enter;
  try
    FAnswer := s;
    FAnswered := True;
  finally
    FLock.Leave;
  end;
end;

procedure TFormSweepStaffClient.ShowAnswer;
var
  s: string;
  now_: Boolean;
begin
  FLock.Enter;
  try
    s := FAnswer;
    now_ := FAnswered;
    FAnswered := False;
  finally
    FLock.Leave;
  end;

  if not now_ then
    Exit;
  Inc(FChecked);
  FResult.Lines.Add(Format('%s  查：%s', [FormatDateTime('hh:nn:ss', Now), s]));
  if FResult.Lines.Count > 8 then
    FResult.Lines.Delete(0);
  FStatVals[0].Caption := IntToStr(FChecked);
end;

procedure TFormSweepStaffClient.BtnCheckClick(Sender: TObject);
begin
  AskExists;
end;

{ These three are fire-and-forget on the wire: the call only sends the command.
  So each one is followed by a fresh 查一下, and the answer - not the click - is
  what the screen reports. }
procedure TFormSweepStaffClient.BtnDisableClick(Sender: TObject);
var
  name: string;
begin
  if (FUsr = nil) or (not RequireName) then
    begin
      if FUsr = nil then
        FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  name := Trim(FEdName.Text);
  FUsr.Usr_Disable(name);
  Inc(FSwitched);
  FStatVals[1].Caption := IntToStr(FSwitched);
  FLog.Post(Format('已发停用：%s。断线重连也登不进来，直到有人点「启用」', [name]));
  Sleep(300);
  AskExists;
end;

procedure TFormSweepStaffClient.BtnEnableClick(Sender: TObject);
var
  name: string;
begin
  if (FUsr = nil) or (not RequireName) then
    begin
      if FUsr = nil then
        FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  name := Trim(FEdName.Text);
  FUsr.Usr_Enabled(name);
  Inc(FSwitched);
  FStatVals[1].Caption := IntToStr(FSwitched);
  FLog.Post(Format('已发启用：%s', [name]));
  Sleep(300);
  AskExists;
end;

procedure TFormSweepStaffClient.BtnKickClick(Sender: TObject);
var
  name: string;
begin
  if (FUsr = nil) or (not RequireName) then
    begin
      if FUsr = nil then
        FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  name := Trim(FEdName.Text);
  FUsr.Usr_Kick(name);
  Inc(FKicked);
  FStatVals[2].Caption := IntToStr(FKicked);
  FLog.Post(Format('已发踢下线：%s（只断当前会话，账号还在）', [name]));
  Sleep(300);
  AskExists;
end;

procedure TFormSweepStaffClient.DisarmRemove;
begin
  FArmed := False;
  FBtnRemove.Caption := '删号';
end;

procedure TFormSweepStaffClient.BtnRemoveClick(Sender: TObject);
var
  name: string;
begin
  if (FUsr = nil) or (not RequireName) then
    begin
      if FUsr = nil then
        FLog.Post('还没连上，先点「连接」');
      Exit;
    end;

  if not FArmed then
    begin
      FArmed := True;
      FArmedAt := GetTickCount;
      FBtnRemove.Caption := '真删？再点';
      FLog.Post('删号不能撤销：再点一次才真删，5 秒内有效');
      Exit;
    end;

  DisarmRemove;
  name := Trim(FEdName.Text);
  FUsr.Usr_Remove(name);
  FLog.Post(Format('已发删号：%s', [name]));
  Sleep(400);
  AskExists;
end;

{ The store answers the password check, not this window: with the account
  disabled the same password that worked a minute ago comes back refused. }
procedure TFormSweepStaffClient.OnAuthDone(Sender: TC40_UserDB_Client;
  State_: Boolean; info_: SystemString);
var
  s: string;
begin
  if State_ then
    s := Format('登录通过：%s', [string(info_)])
  else
    s := Format('登录被拒：%s', [string(info_)]);
  FLock.Enter;
  try
    FAnswer := s;
    FAnswered := True;
  finally
    FLock.Leave;
  end;
end;

procedure TFormSweepStaffClient.BtnLoginClick(Sender: TObject);
begin
  if FUsr = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if not RequireName then
    Exit;
  FLog.Post(Format('用「%s」试登录一次…', [Trim(FEdName.Text)]));
  FUsr.Usr_AuthM(Trim(FEdName.Text), Trim(FEdPass.Text), OnAuthDone);
end;

procedure TFormSweepStaffClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
begin
  if FClosing then
    Exit;
  st := FLink.Poll;
  FLog.Drain;

  case st of
    lsLinked:
      if not FShown then
        begin
          FShown := True;
          FUsr := TC40_UserDB_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连接 · 花名册在手（UserDB）');
          FLog.Post('UserDB 通道已就绪：可以停用、启用、踢人、删号了');
          FBadge.Caption := '已连接 · UserDB';
          FStatVals[3].Caption := '在岗';
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clBad, '依赖没建成');
          FStatVals[3].Caption := '未连';
          FLog.Post('连不上：先确认 1462 已经点过「启动服务」，端口一致');
        end;
  end;

  if FArmed then
    if GetTickCount - FArmedAt > 5000 then
      begin
        DisarmRemove;
        FLog.Post('上膛超时，已收手；要删就再点两次');
      end;

  ShowAnswer;
end;

end.
