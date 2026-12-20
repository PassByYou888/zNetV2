{$mode delphi}{$H+}
unit _1453_AccClientForm;

{ 1453 - client side of the account-desk pair.

  Four things a person actually does with an account: open one, sign in, change
  the password, ask whether a name is taken. Every answer is the server's, shown
  verbatim next to the button that asked - the client keeps no account list of
  its own. }

interface

uses
  SysUtils, Classes, Types, Math,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_UserDB, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAccClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnJoin: TButton;
    FBtnLeave: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdUser: TEdit;
    FEdPass: TEdit;
    FEdNewPass: TEdit;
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
    FCard2Ctl5: TLabel;
    FCard2Ctl7: TButton;
    FCard2Ctl8: TButton;
    FCard2Ctl9: TButton;
    FCard2Ctl10: TButton;
    FCard2Ctl11: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FResBox: TPaintBox;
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
    procedure BtnJoinClick(Sender: TObject);
    procedure BtnLeaveClick(Sender: TObject);
    procedure BtnRegClick(Sender: TObject);
    procedure BtnAuthClick(Sender: TObject);
    procedure BtnChangeClick(Sender: TObject);
    procedure BtnExistsClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FHost: TC4ClientHost;
    FCli: TC40_UserDB_Client;
    FAttached: Boolean;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FRes: TRowList;
    FRows: TArray<TRowItem>;
    FRegs: Integer;
    FOks: Integer;
    FFails: Integer;
    FChanges: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure DoReg(Sender: TC40_UserDB_Client; State_: Boolean; info_: SystemString);
    procedure DoAuth(Sender: TC40_UserDB_Client; State_: Boolean; info_: SystemString);
    procedure DoChangePassword(Sender: TC40_UserDB_Client; State_: Boolean; info_: SystemString);
    procedure DoExists(Sender: TC40_UserDB_Client; State_: Boolean);
    procedure AddResult(const S: string; Ok_: Boolean);
    procedure RefreshStats;
  end;

var
  FormAccClient: TFormAccClient;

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

procedure TFormAccClient.AddResult(const S: string; Ok_: Boolean);
var
  r: TRowItem;
begin
  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   %s', [FmtClock, S]);
  if Ok_ then
    r.Color := clOk
  else
    r.Color := clBad;
  r.Bold := Ok_;
  FRows[High(FRows)] := r;
  { The list has no scrollbar, so it keeps only what the card can show;
    the log below still has the whole story. }
  if Length(FRows) > 8 then
    begin
      FRows := Copy(FRows, Length(FRows) - 8, 8);
    end;
  FRes.SetRows(FRows);
end;

procedure TFormAccClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FRows := nil;
  FLog := TLogPump.Create(FLogMemo);
  FRes := TRowList.CreateOn(FResBox, '还没有操作：先连接，再开户或登录', 28);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormAccClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
end;


procedure TFormAccClient.BtnJoinClick(Sender: TObject);
var
  port: Integer;
begin
  if FHost.Tunnel <> nil then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if not FHost.Connect(Trim(FEdHost.Text), Word(port), 'UserDB', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '连不上');
      Exit;
    end;
  FBtnJoin.Enabled := False;
  FBtnLeave.Enabled := True;
  PaintLamp(FLamp, FState, clWarn, '等依赖…');
end;

procedure TFormAccClient.BtnLeaveClick(Sender: TObject);
begin
  FHost.Close;
  FCli := nil;
  FAttached := False;
  FBtnJoin.Enabled := True;
  FBtnLeave.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开，账号操作全部停用');
end;

procedure TFormAccClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormAccClient.BtnRegClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      AddResult('还没连上，先点「连接」', False);
      Exit;
    end;
  Inc(FRegs);
  AddResult(Format('开户：%s', [Trim(FEdUser.Text)]), True);
  FCli.Usr_RegM(Trim(FEdUser.Text), Trim(FEdPass.Text), DoReg);
  RefreshStats;
end;

procedure TFormAccClient.BtnAuthClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      AddResult('还没连上，先点「连接」', False);
      Exit;
    end;
  AddResult(Format('登录：%s', [Trim(FEdUser.Text)]), True);
  FCli.Usr_AuthM(Trim(FEdUser.Text), Trim(FEdPass.Text), DoAuth);
end;

procedure TFormAccClient.BtnChangeClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      AddResult('还没连上，先点「连接」', False);
      Exit;
    end;
  AddResult(Format('改口令：%s', [Trim(FEdUser.Text)]), True);
  FCli.Usr_ChangePasswordM(Trim(FEdUser.Text), Trim(FEdPass.Text), Trim(FEdNewPass.Text),
    DoChangePassword);
end;

procedure TFormAccClient.BtnExistsClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      AddResult('还没连上，先点「连接」', False);
      Exit;
    end;
  AddResult(Format('查在不在：%s', [Trim(FEdUser.Text)]), True);
  FCli.Usr_ExistsM(Trim(FEdUser.Text), DoExists);
end;

procedure TFormAccClient.DoReg(Sender: TC40_UserDB_Client; State_: Boolean;
  info_: SystemString);
begin
  AddResult('开户答复：' + info_, State_);
end;

procedure TFormAccClient.DoAuth(Sender: TC40_UserDB_Client; State_: Boolean;
  info_: SystemString);
begin
  if State_ then
    Inc(FOks)
  else
    Inc(FFails);
  AddResult('登录答复：' + info_, State_);
  RefreshStats;
end;

procedure TFormAccClient.DoChangePassword(Sender: TC40_UserDB_Client;
  State_: Boolean; info_: SystemString);
begin
  if State_ then
    Inc(FChanges);
  AddResult('改口令答复：' + info_, State_);
  RefreshStats;
end;

procedure TFormAccClient.DoExists(Sender: TC40_UserDB_Client; State_: Boolean);
begin
  AddResult(Format('查在不在：%s → %s', [Trim(FEdUser.Text), if_(State_, '在', '不在')]), State_);
end;

procedure TFormAccClient.RefreshStats;
begin
  FStatVals[0].Caption := IntToStr(FRegs);
  FStatVals[1].Caption := IntToStr(FOks);
  FStatVals[2].Caption := IntToStr(FFails);
  FStatVals[3].Caption := IntToStr(FChanges);
end;

procedure TFormAccClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
begin
  st := FHost.Poll;
  if st = lsLinked then
    begin
      if not FAttached then
        begin
          FAttached := True;
          FCli := TC40_UserDB_Client(FHost.Client);
          if FCli <> nil then
            begin
              PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 UserDB 就绪');
              FLog.Post('账号服务已连上，可以开户或登录了');
            end
          else
            PaintLamp(FLamp, FState, clBad, '依赖通了，但没有 UserDB 客户端');
        end;
    end
  else if st = lsFailed then
    begin
      if FAttached then
        begin
          FAttached := False;
          FCli := nil;
        end;
      PaintLamp(FLamp, FState, clBad, '依赖没建成');
    end;

  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 500 then
    begin
      FLastUi := nowTick;
      if (FRes <> nil) and (FCard3Body <> nil) and
        ((FResBox.Width <> FCard3Body.ClientWidth) or
         (FResBox.Height <> FCard3Body.ClientHeight)) then
        FResBox.SetBounds(0, 0, FCard3Body.ClientWidth, FCard3Body.ClientHeight);
      FBadge.Caption := if_(FCli = nil, '未连接', '已连接');
      FStatusLeft.Caption := '账号只存在服务端那张表里，重启客户端不会带走任何东西';
      FStatusRight.Caption := FmtClock;
    end;
end;

end.
