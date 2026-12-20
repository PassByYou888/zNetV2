{$mode delphi}{$H+}
unit _1483_QuotaClientForm;

{ 1483 - console side of the rate-limit pair.

  The interesting thing to *see* here is not a number going up, it is the line
  being hit: a burst of requests that mostly passes, then a wall of refusals,
  then a trickle as tokens refill.  So the burst button sends its requests one
  at a time and draws a running total, and the curve underneath is the server's
  own per-second allowed/denied counts - not something this side computed.

  Click order that shows everything:

    1. 1482 「启动服务」
    2. here 「连接」
    3. 「应用策略」 with a small bucket (say capacity 5, refill 2/s)
    4. 「猛打一轮」 with 20 requests: the first five pass, the rest are refused
    5. wait three seconds, press it again: a few more pass as tokens came back
    6. 「清零今天」 clears today's usage on the server (not the curve history)
    7. restart 1482 and press 猛打: today's usage is still there, it was written
       to FS3 on the minute }

interface

uses
  SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3,
  Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2,
  Z.ZDB2.Thread.LiteData,
  LCLType, SyncObjs, Math, Generics.Collections, Generics.Defaults,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1400_Kit, _1440_Page, _1440_C4Host;

type
  TBucketView = record
    Name: string;
    Tokens: Double;
    Used: Int64;
    Allowed: Int64;
    Denied: Int64;
    LastSeen: string;
  end;

  TLabelArray = array of TLabel;

  TFormQuotaClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdCap: TEdit;
    FEdRate: TEdit;
    FEdQuota: TEdit;
    FBtnApply: TButton;
    FEdTenant: TEdit;
    FEdBurst: TEdit;
    FBtnBurst: TButton;
    FBtnSlow: TButton;
    FBtnReset: TButton;
    FPolicyHint: TLabel;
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
    FCard2Ctl8: TLabel;
    FCard2Ctl10: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FChartBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FTenViewBox: TPaintBox;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FStatCap5: TLabel;
    FStatVal5: TLabel;
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnApplyClick(Sender: TObject);
    procedure BtnBurstClick(Sender: TObject);
    procedure BtnSlowClick(Sender: TObject);
    procedure BtnResetClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TLabelArray;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FTimer: TTimer;
    FLock: TCriticalSection;
    FChart: TBandChart;
    FTenView: TRowList;
    FBuckets: TList<TBucketView>;
    FAllowSec: TArray<Double>;
    FDenySec: TArray<Double>;
    FCap: Double;
    FRate: Double;
    FQuota: Int64;
    FBlocks: Integer;
    FBurstLeft: Integer;
    FBurstTenant: string;
    FBurstAllow: Integer;
    FBurstDeny: Integer;
    FBurstReason: string;
    FBurstTotal: Integer;
    FPending: Integer;
    FSerial: Boolean;
    FShown: Boolean;
    FBusy: Boolean;
    FBusyAt: Cardinal;
    FPollAt: Cardinal;
    FLastUi: Cardinal;
    FLinkDownAt: Cardinal;
    FClosing: Boolean;
    FDirty: Boolean;
    FPendingStats: Boolean;
    FNoCliLogged: Boolean;

    procedure TimerTick(Sender: TObject);
    procedure PostText(const S: string);
    procedure AskStats;
    procedure SendPolicy;
    procedure SendAcquire(const nm: string);
    procedure SendReset(const nm: string);
    procedure OnStats(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnPolicy(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnAcquired(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnReset(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
    procedure RefreshView;
    procedure FormClose_(Sender: TObject; var Action: TCloseAction);
  end;

var
  FormQuotaClient: TFormQuotaClient;

implementation

{ FPC has no anonymous functions: the comparer is a plain unit level function.
  Heaviest users first, so the board reads as who is closest to the wall. }
function CompareViewByUsed(constref L, R: TBucketView): Integer;
begin
  Result := 0;
  if L.Used > R.Used then
      Result := -1
  else if L.Used < R.Used then
      Result := 1;
end;

{$R *.lfm}

const
  CDefaultPort = 10410;

{ ---- life --------------------------------------------------------------- }

procedure TFormQuotaClient.FormCreate(Sender: TObject);
begin
  FLink := TC4ClientHost.Create;
  FLock := TCriticalSection.Create;
  FBuckets := TList<TBucketView>.Create;
  FCap := 10;
  FRate := 2;
  FQuota := 200;
  OnClose := FormClose_;
  Font.Name := '微软雅黑';
  Font.Size := 10;
  FLog := TLogPump.Create(FLogMemo);
  FTenView := TRowList.CreateOn(FTenViewBox, '还没有租户：连上 1482 后「猛打一轮」试试', 26);
  FChart := TBandChart.CreateOn(FChartBox, '还没连上：连上之后这里长曲线');
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FChart.AddBand('每秒放行', clOk, $00EEF7EF);
  FChart.AddBand('每秒拒绝', clBad, $00FBEDED);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  PostText('准备好：先起 1482 服务端，再点这里的「连接」');
  RefreshView;
end;

procedure TFormQuotaClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FLink <> nil then
      FLink.Close;
  FCli := nil;
  FLock.Free;
  FBuckets.Free;
  FLink.Free;
end;


procedure TFormQuotaClient.FormClose_(Sender: TObject; var Action: TCloseAction);
begin
  if FLink <> nil then
      FLink.Close;
end;

procedure TFormQuotaClient.PostText(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ ---- connection --------------------------------------------------------- }

procedure TFormQuotaClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FShown then
      Exit;
  if FLink.Linked then
    begin
      FCli := TC40_FS3_Client(FLink.Client);
      FShown := True;
      FBtnConnect.Enabled := False;
      FBtnClose.Enabled := True;
      PaintLamp(FLamp, FState, clOk, '已连上');
      FPollAt := 0;
      FPendingStats := True;
      Exit;
    end;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;
  FCli := nil;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');
  if not FLink.Connect(host, Word(port), 'FS3', PostText) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '连不上 · 看日志');
      Exit;
    end;
  FBadge.Caption := '连接中 ' + host + ':' + IntToStr(port);
end;

procedure TFormQuotaClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBusy := False;
  FBurstLeft := 0;
  FPending := 0;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FBadge.Caption := '未连接';
  PostText('已断开；服务端的桶和今天用量都不受影响');
end;

{ ---- requests ----------------------------------------------------------- }

procedure TFormQuotaClient.AskStats;
var
  d: TDFE;
begin
  if (FCli = nil) or (not FShown) or FBusy then
      Exit;
  if FCli.DTNoAuthClient = nil then
    begin
      if not FNoCliLogged then
        begin
          FNoCliLogged := True;
          PostText('客户端还行：DTNoAuthClient 是空的，命令发不出去');
        end;
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(2);
  d.WriteInteger(120);
  FBusy := True;
  FBusyAt := GetTickCount;
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('Quota', d, nil, nil, OnStats, OnFail);
  DisposeObject(d);
end;

procedure TFormQuotaClient.SendPolicy;
var
  d: TDFE;
  cap_, rate_: Double;
  quota_: Int64;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  cap_ := StrToFloatDef(Trim(FEdCap.Text), 10);
  rate_ := StrToFloatDef(Trim(FEdRate.Text), 2);
  quota_ := StrToInt64Def(Trim(FEdQuota.Text), 0);
  if cap_ < 1 then
    begin
      PostText('桶容量至少 1');
      Exit;
    end;
  if rate_ < 0.1 then
    begin
      PostText('每秒补充至少 0.1');
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(0);
  d.WriteDouble(cap_);
  d.WriteDouble(rate_);
  d.WriteInt64(quota_);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('应用策略：桶 %.0f、每秒补 %.2f、日配额 %d', [cap_, rate_, quota_]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('Quota', d, nil, nil, OnPolicy, OnFail);
  DisposeObject(d);
end;

procedure TFormQuotaClient.SendAcquire(const nm: string);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(1);
  d.WriteString(nm);
  FBusy := True;
  FBusyAt := GetTickCount;
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('Quota', d, nil, nil, OnAcquired, OnFail);
  DisposeObject(d);
end;

procedure TFormQuotaClient.SendReset(const nm: string);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(3);
  d.WriteString(nm);
  FBusy := True;
  FBusyAt := GetTickCount;
  if nm = '' then
      PostText('清零：让服务端把今天的用量全部归零…')
  else
      PostText('清零：租户 ' + nm + ' 的今天用量归零…');
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('Quota', d, nil, nil, OnReset, OnFail);
  DisposeObject(d);
end;

{ ---- buttons ------------------------------------------------------------ }

procedure TFormQuotaClient.BtnApplyClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  SendPolicy;
end;

{ Burst: all N requests go out at once, without waiting for each answer.  That
  is the case a token bucket is actually for - the ten tokens in the bucket are
  consumed by the first ten packets and the rest hit the wall in the same
  second.  "慢速连发" is the other half of the picture: one at a time, slow
  enough that the refill puts tokens back and requests trickle through again. }
procedure TFormQuotaClient.BtnBurstClick(Sender: TObject);
var
  n, i: Integer;
  nm: string;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  if (FBurstLeft > 0) or (FPending > 0) then
    begin
      PostText('上一轮还没跑完，等它跑完');
      Exit;
    end;
  nm := Trim(FEdTenant.Text);
  if nm = '' then
      nm := 'anonymous';
  n := StrToIntDef(Trim(FEdBurst.Text), 20);
  if n < 1 then
      n := 1;
  if n > 200 then
      n := 200;
  FLock.Enter;
  try
    FBurstTenant := nm;
    FBurstTotal := n;
    FBurstAllow := 0;
    FBurstDeny := 0;
    FBurstReason := '';
    FBurstLeft := 0;
    FPending := n;
    FSerial := False;
  finally
    FLock.Leave;
  end;
  FDirty := True;
  PostText(Format('猛打 %s：一口气把 %d 条全发出去，不等回话', [nm, n]));
  for i := 1 to n do
      SendAcquire(nm);
end;

procedure TFormQuotaClient.BtnSlowClick(Sender: TObject);
var
  n: Integer;
  nm: string;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  if (FBurstLeft > 0) or (FPending > 0) then
    begin
      PostText('上一轮还没跑完，等它跑完');
      Exit;
    end;
  nm := Trim(FEdTenant.Text);
  if nm = '' then
      nm := 'anonymous';
  n := StrToIntDef(Trim(FEdBurst.Text), 20);
  if n < 1 then
      n := 1;
  if n > 200 then
      n := 200;
  FLock.Enter;
  try
    FBurstTenant := nm;
    FBurstTotal := n;
    FBurstAllow := 0;
    FBurstDeny := 0;
    FBurstReason := '';
    FBurstLeft := n;
    FPending := 0;
    FSerial := True;
  finally
    FLock.Leave;
  end;
  FDirty := True;
  PostText(Format('慢速连发 %s：%d 条，一条一条等回话', [nm, n]));
end;

procedure TFormQuotaClient.BtnResetClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  SendReset(Trim(FEdTenant.Text));
end;

{ ---- answers ------------------------------------------------------------ }

procedure TFormQuotaClient.OnStats(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  cnt, i, n, allow, deny: Integer;
  b: TBucketView;
  tmpB: TList<TBucketView>;
  tmpA, tmpD: TArray<Double>;
  cap_, rate_: Double;
  quota_: Int64;
  blocks: Integer;
begin
  tmpB := TList<TBucketView>.Create;
  SetLength(tmpA, 0);
  SetLength(tmpD, 0);
  cap_ := FCap;
  rate_ := FRate;
  quota_ := FQuota;
  blocks := FBlocks;
  try
    if Result_ <> nil then
      begin
        try
          cnt := Result_.R.ReadInteger;
          if cnt < 0 then cnt := 0;
          for i := 0 to cnt - 1 do
            begin
              if not Result_.R.NotEnd then
                  Break;
              b.Name := string(Result_.R.ReadString);
              b.Tokens := Result_.R.ReadDouble;
              b.Used := Result_.R.ReadInt64;
              b.Allowed := Result_.R.ReadInt64;
              b.Denied := Result_.R.ReadInt64;
              b.LastSeen := string(Result_.R.ReadString);
              tmpB.Add(b);
            end;
          n := Result_.R.ReadInteger;
          if n < 0 then n := 0;
          SetLength(tmpA, n);
          SetLength(tmpD, n);
          for i := 0 to n - 1 do
            begin
              if not Result_.R.NotEnd then
                  Break;
              allow := Result_.R.ReadInteger;
              deny := Result_.R.ReadInteger;
              tmpA[i] := allow;
              tmpD[i] := deny;
            end;
          cap_ := Result_.R.ReadDouble;
          rate_ := Result_.R.ReadDouble;
          quota_ := Result_.R.ReadInt64;
          blocks := Result_.R.ReadInteger;
        except
          on E: Exception do
              PostText('回包读不动：' + E.Message);
        end;
      end;
    FLock.Enter;
    try
      FBuckets.Clear;
      FBuckets.AddRange(tmpB);
      FAllowSec := tmpA;
      FDenySec := tmpD;
      FCap := cap_;
      FRate := rate_;
      FQuota := quota_;
      FBlocks := blocks;
      FDirty := True;
    finally
      FLock.Leave;
    end;
  finally
    tmpB.Free;
  end;
  FBusy := False;
end;

procedure TFormQuotaClient.OnPolicy(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  cap_, rate_: Double;
  quota_: Int64;
  ok: Boolean;
begin
  ok := False;
  cap_ := FCap;
  rate_ := FRate;
  quota_ := FQuota;
  if Result_ <> nil then
    begin
      try
        cap_ := Result_.R.ReadDouble;
        rate_ := Result_.R.ReadDouble;
        quota_ := Result_.R.ReadInt64;
        ok := True;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if not ok then
    begin
      PostText('策略没应用上：看 1482 的日志区');
      Exit;
    end;
  FLock.Enter;
  try
    FCap := cap_;
    FRate := rate_;
    FQuota := quota_;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  PostText(Format('策略已在服务端生效：桶 %.0f、每秒补 %.2f、日配额 %d',
    [cap_, rate_, quota_]));
  FPendingStats := True;
end;

procedure TFormQuotaClient.OnAcquired(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  allowed: Integer;
  tokens: Double;
  used: Int64;
  reason: string;
begin
  allowed := 0;
  tokens := 0;
  used := 0;
  reason := '';
  if Result_ <> nil then
    begin
      try
        allowed := Result_.R.ReadInteger;
        tokens := Result_.R.ReadDouble;
        used := Result_.R.ReadInt64;
        reason := string(Result_.R.ReadString);
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FLock.Enter;
  try
    if allowed = 1 then
        Inc(FBurstAllow)
    else
      begin
        Inc(FBurstDeny);
        FBurstReason := reason;
      end;
    if FSerial then
      begin
        if FBurstLeft > 0 then
            Dec(FBurstLeft);
      end
    else if FPending > 0 then
        Dec(FPending);
    FDirty := True;
  finally
    FLock.Leave;
  end;
  FBusy := False;
  if (FSerial and (FBurstLeft = 0)) or ((not FSerial) and (FPending = 0)) then
    begin
      if FBurstDeny > 0 then
          PostText(Format('这一轮打完了：放行 %d、拒绝 %d（最后一条被拒的原因：%s）',
            [FBurstAllow, FBurstDeny, FBurstReason]))
      else
          PostText(Format('这一轮打完了：%d 条全部放行（桶容量够，没碰到线）', [FBurstAllow]));
      FPendingStats := True;
    end;
end;

procedure TFormQuotaClient.OnReset(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  removed: Integer;
begin
  removed := 0;
  if Result_ <> nil then
    begin
      try
        removed := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  PostText(Format('清零完成（%d 个租户）', [removed]));
  FPendingStats := True;
end;

procedure TFormQuotaClient.OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData: TDFE);
begin
  FBusy := False;
  FBurstLeft := 0;
  FPending := 0;
  PostText('这一问没回：连接断了吗？点「断开」再「连接」试试');
end;

{ ---- clock -------------------------------------------------------------- }

procedure TFormQuotaClient.TimerTick(Sender: TObject);
var
  dirty: Boolean;
  nowTick: Cardinal;
begin
  nowTick := GetTickCount;
  FLog.Drain;
  case FLink.Poll of
    lsLinked:
      if not FShown then
        begin
          FShown := True;
          FCli := TC40_FS3_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连上 1482');
          FBadge.Caption := '已连上 ' + FEdHost.Text + ':' + FEdPort.Text;
          PostText('已连上 1482，先拉一次策略和租户');
          FPollAt := 0;
          FPendingStats := True;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          PaintLamp(FLamp, FState, clBad, '连不上 · 看日志');
        end;
  end;

  if FShown and (not FLink.Linked) then
    begin
      if FLinkDownAt = 0 then
          FLinkDownAt := nowTick
      else if nowTick - FLinkDownAt > 2500 then
        begin
          FShown := False;
          FBusy := False;
          FBurstLeft := 0;
          FPending := 0;
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clIdle, '连接断了');
          PostText('连接断了：点「连接」重来');
        end;
    end
  else
      FLinkDownAt := 0;

  if FBusy and (nowTick - FBusyAt > 15000) then
    begin
      FBusy := False;
      FBurstLeft := 0;
      FPending := 0;
      PostText('一问等太久，放弃并继续');
    end;

  if FShown and (not FBusy) then
    begin
      if FSerial and (FBurstLeft > 0) then
          SendAcquire(FBurstTenant)
      else if FPendingStats then
        begin
          FPendingStats := False;
          AskStats;
        end;
    end;

  if FShown and (not FBusy) and (FBurstLeft = 0) and (FPending = 0)
     and (nowTick - FPollAt >= 1200) then
    begin
      FPollAt := nowTick;
      AskStats;
    end;

  if nowTick - FLastUi >= 350 then
    begin
      FLastUi := nowTick;
      FLock.Enter;
      try
        dirty := FDirty;
        FDirty := False;
      finally
        FLock.Leave;
      end;
      if dirty then
          RefreshView;
    end;
end;

{ ---- painting ----------------------------------------------------------- }

procedure TFormQuotaClient.RefreshView;
var
  trows: TArray<TRowItem>;
  i, n, burstLeft: Integer;
  b: TBucketView;
  sorted: TList<TBucketView>;
  allowArr, denyArr: TArray<Double>;
  cap_, rate_: Double;
  quota_: Int64;
begin
  sorted := TList<TBucketView>.Create;
  FLock.Enter;
  try
    for b in FBuckets do
        sorted.Add(b);
    allowArr := Copy(FAllowSec);
    denyArr := Copy(FDenySec);
    cap_ := FCap;
    rate_ := FRate;
    quota_ := FQuota;
    burstLeft := FBurstLeft;
    if not FSerial then
        burstLeft := FPending;
  finally
    FLock.Leave;
  end;

  sorted.Sort(TComparer<TBucketView>.Construct(CompareViewByUsed));

  n := sorted.Count;
  SetLength(trows, n);
  for i := 0 to n - 1 do
    begin
      b := sorted[i];
      trows[i].Text := Format('%-16s 余 %5.1f 令牌   今日 %d/%d   放行 %d   拒绝 %d   最后 %s',
        [b.Name, b.Tokens, b.Used, quota_, b.Allowed, b.Denied, b.LastSeen]);
      if (quota_ > 0) and (b.Used >= quota_) then
          trows[i].Color := clBad
      else if b.Denied > 0 then
          trows[i].Color := clWarn
      else
          trows[i].Color := clInk;
    end;
  sorted.Free;

  if FTenView <> nil then
      FTenView.SetRows(trows);

  if FChart <> nil then
    begin
      FChart.SetBand(0, allowArr);
      FChart.SetBand(1, denyArr);
      FChart.Repaint;
    end;

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(n);
      FStatVals[1].Caption := IntToStr(Length(allowArr));
      FStatVals[2].Caption := IntToStr(FBlocks);
      FStatVals[3].Caption := IntToStr(FBurstAllow);
      FStatVals[4].Caption := IntToStr(FBurstDeny);
    end;

  begin
      if burstLeft > 0 then
          FBadge.Caption := Format('打着 · 还剩 %d 条 · %d/%d', [burstLeft, FBurstAllow, FBurstDeny])
      else
          FBadge.Caption := Format('%d 租户 · 桶 %.0f/补 %.2f · 配额 %d',
            [n, cap_, rate_, quota_]);
    end;
end;

end.