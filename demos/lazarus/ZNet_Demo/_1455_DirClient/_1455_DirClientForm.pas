{$mode delphi}{$H+}
unit _1455_DirClientForm;

{ 1455 - client side of the service-directory pair.

  The dispatch client keeps a local copy of the registry the server publishes.
  Two things a person can do with it: see who is alive, and ask "for this
  service type, which address should I dial?" - the answer is chosen by
  workload, not by order. }

interface

uses
  SysUtils, Classes, Types, Math,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormDirClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnJoin: TButton;
    FBtnLeave: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdAsk: TEdit;
    FAnswer: TLabel;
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
    FCard3Ctl1: TLabel;
    FCard3Ctl3: TButton;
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
    procedure BtnAskClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FHost: TC4ClientHost;
    FCli: TC40_Dispatch_Client;
    FAttached: Boolean;
    FLastAsk: Cardinal;
    FAskTries: Integer;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FReg: TRowList;
    FRows: TArray<TRowItem>;
    FAsked: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure DirChanged(Sender: TCore_Object; Pool: TC40_InfoList);
    procedure RefreshBoard;
  end;

var
  FormDirClient: TFormDirClient;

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

procedure TFormDirClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FRows := nil;
  FLog := TLogPump.Create(FLogMemo);
  FReg := TRowList.CreateOn(FRegBox, '目录还是空的：连接上之后服务端会推一次整表', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

procedure TFormDirClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
end;


procedure TFormDirClient.BtnJoinClick(Sender: TObject);
var
  port: Integer;
begin
  if FHost.Tunnel <> nil then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if not FHost.Connect(Trim(FEdHost.Text), Word(port), 'DP', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '连不上');
      Exit;
    end;
  FBtnJoin.Enabled := False;
  FBtnLeave.Enabled := True;
  PaintLamp(FLamp, FState, clWarn, '等依赖…');
end;

procedure TFormDirClient.BtnLeaveClick(Sender: TObject);
begin
  FHost.Close;
  FCli := nil;
  FAttached := False;
  FBtnJoin.Enabled := True;
  FBtnLeave.Enabled := False;
  FReg.Clear;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开，目录不再更新');
end;

procedure TFormDirClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ The DP only speaks up when its own table changes, so the panel has to know
  when a push actually landed - otherwise "目录还是空的" and "推送丢了" look the
  same from the outside. }
procedure TFormDirClient.DirChanged(Sender: TCore_Object; Pool: TC40_InfoList);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(Format('目录已同步：%d 条（1454 的 DP 推来的整表）', [Pool.Count]));
end;

{ Ask the dispatch client for the least loaded instance of one service type.
  An empty answer is a real answer: it means nobody publishes that type. }
procedure TFormDirClient.BtnAskClick(Sender: TObject);
var
  typ: string;
  best: TC40_Info_Array;
begin
  Inc(FAsked);
  if FCli = nil then
    begin
      FAnswer.Caption := '还没连上，先在左边点「连接」';
      Exit;
    end;
  typ := Trim(FEdAsk.Text);
  best := FCli.Service_Info_Pool.SearchMinWorkload(typ);
  if Length(best) = 0 then
    begin
      FAnswer.Caption := Format('问「%s」：目录里没有这个服务，可能还没启动', [typ]);
      FLog.Post(Format('寻址 %s：没有条目', [typ]));
      Exit;
    end;
  FAnswer.Caption := Format('问「%s」：连 %s:%d，它现在负载 %d/%d',
    [typ, best[0].PhysicsAddr.Text, best[0].PhysicsPort,
     best[0].Workload, best[0].MaxWorkload]);
  FLog.Post(Format('寻址 %s：%s:%d（负载 %d）',
    [typ, best[0].PhysicsAddr.Text, best[0].PhysicsPort, best[0].Workload]));
end;

procedure TFormDirClient.RefreshBoard;
var
  i: Integer;
  inf: TC40_Info;
  r: TRowItem;
  busy: Integer;
begin
  if FCli = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := IntToStr(FAsked);
      Exit;
    end;

  FRows := nil;
  busy := 0;
  with FCli.Service_Info_Pool do
    for i := 0 to Count - 1 do
      begin
        inf := Items[i];
        if inf = nil then
          Continue;
        Inc(busy, inf.Workload);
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

  FStatVals[0].Caption := IntToStr(Length(FRows));
  FStatVals[1].Caption := IntToStr(FCli.Service_Info_Pool.Count);
  FStatVals[2].Caption := IntToStr(busy);
  FStatVals[3].Caption := IntToStr(FAsked);
end;

procedure TFormDirClient.TimerTick(Sender: TObject);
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
          FCli := TC40_Dispatch_Client(FHost.Client);
          if FCli <> nil then
            begin
              FCli.OnServiceInfoChange := DirChanged;
              PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 DP 就绪');
              FLog.Post('已连上 1454：DP 依赖就绪，向它对一次账');
              FAskTries := 0;
              FCli.RequestUpdate;
            end
          else
            PaintLamp(FLamp, FState, clBad, '依赖通了，但没有 DP 客户端');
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

  { DP only pushes when its own table changes, so a client that joins a quiet
    directory has to keep asking. Eight tries over ten seconds is enough: after
    that the directory is genuinely empty and nagging looks broken. }
  if (FCli <> nil) and (FAskTries < 8) then
    begin
      nowTick := GetTickCount;
      if nowTick - FLastAsk >= 1200 then
        begin
          FLastAsk := nowTick;
          if FCli.Service_Info_Pool.Count = 0 then
            begin
              Inc(FAskTries);
              FCli.RequestUpdate;
              FLog.Post(Format('第 %d 次问 DP 要目录…', [FAskTries]));
            end
          else
            FAskTries := 8;
        end;
    end;

  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
      FBadge.Caption := Format('目录 %d 条', [Length(FRows)]);
      FStatusLeft.Caption := '目录是本地的副本，源头在 1454 那边的 DP';
      FStatusRight.Caption := FmtClock;
    end;
end;

end.
