{$mode delphi}{$H+}
unit _1443_RandClientForm;

{ 1443 - client side of the number-issuing pair.

  Every number on this side came back from the server through the official
  RandSeed client: the form never invents one. Asking twice, or asking from two
  clients at once, still yields distinct numbers, which is the point of doing it
  on the server. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_RandSeed, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TSlot = record
    Group: string;
    Num: Cardinal;
    Returned: Boolean;
  end;

  TFormRandClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdGroup: TEdit;
    FEdMin: TEdit;
    FEdMax: TEdit;
    FBtnOne: TButton;
    FBtnTen: TButton;
    FBtnBack: TButton;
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
    FCard2Ctl10: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FListBox: TPaintBox;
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
    procedure BtnOneClick(Sender: TObject);
    procedure BtnTenClick(Sender: TObject);
    procedure BtnBackClick(Sender: TObject);
  private
    FHost: TC4ClientHost;
    FCli: TC40_RandSeed_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FSlots: TList<TSlot>;
    FIssued: Integer;
    FDupes: Integer;
    FReturned: Integer;
    FLastState: TC4LinkState;
    FLoggedLinked: Boolean;
    FList: TRowList;

    procedure TimerTick(Sender: TObject);
    procedure OnSeed(Sender: TC40_RandSeed_Client; Seed_: UInt32);
    procedure HostLog(const S: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure RefreshBoard;
    function CurGroup: string;
    function CurMin: Cardinal;
    function CurMax: Cardinal;
  end;

var
  FormRandClient: TFormRandClient;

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

procedure TFormRandClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FSlots := TList<TSlot>.Create;
  FLastState := lsIdle;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '还没有号：点「取一个」向服务端要', 28);
  SetConnectedUi(False);
  RefreshBoard;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

end;

procedure TFormRandClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    FCli := nil;
  FHost.Free;
  FSlots.Free;
end;


function TFormRandClient.CurGroup: string;
begin
  Result := Trim(FEdGroup.Text);
  if Result = '' then
    Result := '订单号';
end;

function TFormRandClient.CurMin: Cardinal;
begin
  Result := Cardinal(Max(0, StrToIntDef(Trim(FEdMin.Text), 1000)));
end;

function TFormRandClient.CurMax: Cardinal;
begin
  Result := Cardinal(Max(1, StrToIntDef(Trim(FEdMax.Text), 9999)));
  if Result <= CurMin then
    Result := CurMin + 1;
end;

procedure TFormRandClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnOne.Enabled := AOn;
  FBtnTen.Enabled := AOn;
  FBtnBack.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 RandSeed 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormRandClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FHost.Tunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FHost.Connect(host, Word(port), 'RandSeed', HostLog);
end;

procedure TFormRandClient.BtnCloseClick(Sender: TObject);
begin
  if FHost.Tunnel = nil then
    Exit;
  FCli := nil;
  FHost.Close;
  FLastState := lsIdle;
  SetConnectedUi(False);
  FLog.Post('C4 隧道已断开');
end;

procedure TFormRandClient.BtnOneClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FCli.MakeSeed_M(Us(CurGroup), CurMin, CurMax, OnSeed);
end;

procedure TFormRandClient.BtnTenClick(Sender: TObject);
var
  i: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  for i := 1 to 10 do
    FCli.MakeSeed_M(Us(CurGroup), CurMin, CurMax, OnSeed);
  FLog.Post(Format('连取 10 个：%s（%d~%d）', [CurGroup, CurMin, CurMax]));
end;

procedure TFormRandClient.BtnBackClick(Sender: TObject);
var
  i: Integer;
  s: TSlot;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  for i := FSlots.Count - 1 downto 0 do
    if not FSlots[i].Returned then
      begin
        s := FSlots[i];
        s.Returned := True;
        FSlots[i] := s;
        FCli.RemoveSeed(Us(s.Group), s.Num);
        Inc(FReturned);
        FLog.Post(Format('已归还 %s 的 %d，这个号可以被别人拿走', [s.Group, s.Num]));
        RefreshBoard;
        Exit;
      end;
  FLog.Post('手上没有还没归还的号');
end;

procedure TFormRandClient.OnSeed(Sender: TC40_RandSeed_Client; Seed_: UInt32);
var
  i: Integer;
  s: TSlot;
  dup: Boolean;
begin
  dup := False;
  for i := 0 to FSlots.Count - 1 do
    if FSlots[i].Num = Seed_ then
      begin
        dup := True;
        Break;
      end;
  if dup then
    Inc(FDupes);
  Inc(FIssued);
  s.Group := CurGroup;
  s.Num := Seed_;
  s.Returned := False;
  FSlots.Insert(0, s);
  FLog.Post(Format('拿到 %s 的号 %d', [s.Group, Seed_]));
end;

procedure TFormRandClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormRandClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
begin
  st := FHost.Poll;
  FLog.Drain;

  if st <> FLastState then
    begin
      FLastState := st;
      case st of
        lsLinked:
          begin
            FCli := nil;
            if FHost.Client <> nil then
              FCli := TC40_RandSeed_Client(FHost.Client);
            if FCli <> nil then
              begin
                SetConnectedUi(True);
                FBadge.Caption := '已连接 127.0.0.1';
                if not FLoggedLinked then
                  begin
                    FLoggedLinked := True;
                    FLog.Post('依赖网络已建成：RandSeed 的双隧道通了');
                  end;
              end
            else
              begin
                PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 RandSeed 客户端');
                FLog.Post('依赖建成但没找到客户端实例，检查 1442 是否发布了 RandSeed');
              end;
          end;
        lsFailed:
          begin
            FLog.Post('依赖网络建立失败：确认 1442 已「启动服务」');
            FHost.Close;
            SetConnectedUi(False);
          end;
      end;
    end;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 250 then
    begin
      FLastUi := nowTick;
      RefreshBoard;
    end;
end;

procedure TFormRandClient.RefreshBoard;
var
  rows: TArray<TRowItem>;
  i, distinct: Integer;
  r: TRowItem;
  seen: TDictionary<Cardinal, Boolean>;
begin
  seen := TDictionary<Cardinal, Boolean>.Create;
  try
    SetLength(rows, Min(FSlots.Count, 60));
    for i := 0 to High(rows) do
      begin
        seen.AddOrSetValue(FSlots[i].Num, True);
        if FSlots[i].Returned then
          begin
            r.Text := Format('%s   %d   已归还', [FSlots[i].Group, FSlots[i].Num]);
            r.Color := clInkFaint;
            r.Bold := False;
          end
        else
          begin
            r.Text := Format('%s   %d   持有', [FSlots[i].Group, FSlots[i].Num]);
            r.Color := clOk;
            r.Bold := False;
          end;
        rows[i] := r;
      end;
    distinct := seen.Count;
  finally
    seen.Free;
  end;

  FList.SetRows(rows);
  FStatVal1.Caption := IntToStr(FIssued);
  FStatVal2.Caption := IntToStr(distinct);
  FStatVal3.Caption := IntToStr(FDupes);
  FStatVal4.Caption := IntToStr(FReturned);
  FStatusLeft.Caption := '号是服务端算的，这一端只负责把它记下来';
  FStatusRight.Caption := FmtClock;
end;

end.
