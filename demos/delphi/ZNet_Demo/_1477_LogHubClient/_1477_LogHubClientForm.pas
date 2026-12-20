unit _1477_LogHubClientForm;

{ 1477 - client side of the log-hub pair.

  The partner (1476) keeps one running sequence number over every log line that
  arrives and answers "what came after N". That answer is the whole client: this
  screen never asks for "the log", it always asks for "what I have not seen
  yet", so a viewer that was closed for a while catches up in a few calls and a
  viewer that is already current gets an empty answer, not a re-read.

  How the pieces line up:

    1. One question is in flight at a time. The tunnel carries a single stream
       command; a second question asked while the first is unanswered replaces
       its handler, and the first answer is lost. FBusy keeps them serial.
    2. The cursor (FSince) only moves forward, and only to a sequence number
       actually received. Nothing is skipped by counting.
    3. The filter boxes are display-side only: the cursor keeps walking through
       the whole stream, so widening a filter later does not need a re-query and
       does not lose the lines that were filtered out at the time.
    4. "从头重取" is the one deliberate exception: it drops the cursor to 0 and
       lets the stream come again from the store, which is also the way to see
       that the lines really are in the FS3 blocks and not just in memory. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.DateUtils,
  System.Math, System.SyncObjs, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData,
  Z.UnicodeMixedLib, Z.MemoryStream,
  _1400_Kit, _1440_Page, _1440_C4Host;

type
  TLogLine = record
    Seq: Int64;
    Time_: string;
    Level: string;
    Source: string;
    Msg: string;
  end;

  TFormLogHubClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdSendSource: TEdit;
    FEdCount: TEdit;
    FBtnFeed: TButton;
    FEdOne: TEdit;
    FBtnOne: TButton;
    FFeedHint: TLabel;
    FEdFilterSource: TEdit;
    FEdFilterKey: TEdit;
    FBtnClearView: TButton;
    FBtnReload: TButton;
    FFilterHint: TLabel;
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
    FCard2Ctl4: TLabel;
    FCard2Ctl7: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard3Ctl2: TLabel;
    FCard3Ctl4: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FViewBox: TPaintBox;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FStatGrid: TGridPanel;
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
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnFeedClick(Sender: TObject);
    procedure BtnOneClick(Sender: TObject);
    procedure BtnClearViewClick(Sender: TObject);
    procedure BtnReloadClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FShown: Boolean;
    FShownN: Integer;
    FClosing: Boolean;
    FTimer: TTimer;
    FLastUi: Cardinal;
    FLinkDownAt: Cardinal;
    FBusy: Boolean;
    FBusyAt: Cardinal;
    FAskAt: Cardinal;
    FDirty: Boolean;
    FNoCliLogged: Boolean;
    FQueryN: Integer;
    FFeedPending: Boolean;
    FOnePending: Boolean;
    FFeedN: Integer;


    FCbSendLevel: TComboBox;

    FCbFilterLevel: TComboBox;

    FView: TRowList;

    FLock: TCriticalSection;
    FLines: TList<TLogLine>;
    FSince: Int64;
    FTotal: Int64;

    procedure FilterChanged(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure PostText(const S: string);
    procedure SendFeed(n: Integer);
    procedure SendOne;
    procedure AskQuery;
    procedure RefreshView;
    procedure RefreshCounters;

    procedure OnAppend(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnQuery(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
  end;

var
  FormLogHubClient: TFormLogHubClient;

implementation

{$R *.dfm}

const
  CDefaultPort = 10380;
  CPageSize = 600;
  CKeepLines = 5000;
  CShowRows = 60;

procedure TFormLogHubClient.FormCreate(Sender: TObject);
var
  card: TCard;
begin
  FLink := TC4ClientHost.Create;
  FLines := TList<TLogLine>.Create;
  FLock := TCriticalSection.Create;
  FSince := 0;
  FTotal := 0;
  Randomize;
  Font.Name := '微软雅黑';
  Font.Size := 10;
  FLog := TLogPump.Create(FLogMemo);
  FView := TRowList.CreateOn(FViewBox, '这一屏没有日志：点上面「灌一批」，或把过滤条件放宽', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FCbSendLevel := TComboBox.Create(Self);
  FCbSendLevel.Parent := FCard5Body;
  FCbSendLevel.Left := 166;
  FCbSendLevel.Top := 20;
  FCbSendLevel.Width := 110;
  FCbSendLevel.Style := csDropDownList;
  FCbSendLevel.Font.Assign(UiFont(11));
  FCbSendLevel.Items.Add('信息');
  FCbSendLevel.Items.Add('警告');
  FCbSendLevel.Items.Add('错误');
  FCbSendLevel.ItemIndex := 0;
  FCbFilterLevel := TComboBox.Create(Self);
  FCbFilterLevel.Parent := FCard5Body;
  FCbFilterLevel.Left := 0;
  FCbFilterLevel.Top := 20;
  FCbFilterLevel.Width := 120;
  FCbFilterLevel.Style := csDropDownList;
  FCbFilterLevel.Font.Assign(UiFont(11));
  FCbFilterLevel.Items.Add('全部');
  FCbFilterLevel.Items.Add('信息');
  FCbFilterLevel.Items.Add('警告');
  FCbFilterLevel.Items.Add('错误');
  FCbFilterLevel.ItemIndex := 0;
  FCbFilterLevel.OnChange := FilterChanged;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  PostText('准备好：先起 1476 服务端，再点这里的「连接」');
  RefreshView;
end;

procedure TFormLogHubClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FLink <> nil then
      FLink.Close;
  FCli := nil;
  FreeAndNil(FLines);
  FLock.Free;
  FLink.Free;
end;


procedure TFormLogHubClient.PostText(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ ---- connection --------------------------------------------------------- }

procedure TFormLogHubClient.BtnConnectClick(Sender: TObject);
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
      FAskAt := 0;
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

procedure TFormLogHubClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBusy := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FBadge.Caption := '未连接';
  PostText('已断开；日志留在 1476 的库里，重连后从游标接着取');
end;

{ ---- feeding lines ------------------------------------------------------ }

procedure TFormLogHubClient.BtnFeedClick(Sender: TObject);
var
  n: Integer;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  n := StrToIntDef(Trim(FEdCount.Text), 600);
  if n < 1 then n := 1;
  if n > 3000 then n := 3000;
  { One question at a time on this tunnel: if the cursor poll is still in the
    air, hold the batch instead of dropping the click. }
  if FBusy then
    begin
      FFeedPending := True;
      FFeedN := n;
      PostText(Format('%d 条先排队：等这一问回来就发', [n]));
      Exit;
    end;
  SendFeed(n);
end;

procedure TFormLogHubClient.SendFeed(n: Integer);
var
  d: TDFE;
  i, r, lv: Integer;
  src, msg, tm: string;
const
  Srcs: array[0..2] of string = ('订单服务', '支付网关', '库存同步');
  Msgs: array[0..7] of string = ('订单 %d 已创建', '订单 %d 支付成功',
    '库存不足 SKU-%d', '查询耗时 %d ms', '第 %d 次重试', '缓存命中率 %d%%',
    '连接池等待 %d ms', '批次 %d 已提交');
begin
  d := TDFE.Create;
  d.WriteInteger(0);
  d.WriteInteger(n);
  for i := 0 to n - 1 do
    begin
      tm := FormatDateTime('hh:nn:ss.zzz', Now);
      src := Srcs[Random(3)];
      r := Random(100);
      if r < 8 then
          lv := 2
      else if r < 25 then
          lv := 1
      else
          lv := 0;
      msg := Format(Msgs[Random(8)], [1000 + Random(9000)]);
      d.WriteString(tm);
      if lv = 2 then
          d.WriteString('错误')
      else if lv = 1 then
          d.WriteString('警告')
      else
          d.WriteString('信息');
      d.WriteString(src);
      d.WriteString(msg);
    end;

  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('送出 %d 条（三来源随机级别）…', [n]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('LogHub', d, nil, nil, OnAppend, OnFail);
  DisposeObject(d);
end;

procedure TFormLogHubClient.BtnOneClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  if Trim(FEdOne.Text) = '' then
    begin
      PostText('单条内容为空');
      Exit;
    end;
  if FBusy then
    begin
      FOnePending := True;
      PostText('这一条先排队：等这一问回来就发');
      Exit;
    end;
  SendOne;
end;

procedure TFormLogHubClient.SendOne;
var
  d: TDFE;
  lv: string;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  case FCbSendLevel.ItemIndex of
    1: lv := '警告';
    2: lv := '错误';
  else
    lv := '信息';
  end;
  d := TDFE.Create;
  d.WriteInteger(0);
  d.WriteInteger(1);
  d.WriteString(FormatDateTime('hh:nn:ss.zzz', Now));
  d.WriteString(lv);
  d.WriteString(Trim(FEdSendSource.Text));
  d.WriteString(Trim(FEdOne.Text));
  FBusy := True;
  FBusyAt := GetTickCount;
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('LogHub', d, nil, nil, OnAppend, OnFail);
  DisposeObject(d);
end;
{ ---- view side --------------------------------------------------------- }

procedure TFormLogHubClient.BtnClearViewClick(Sender: TObject);
begin
  FLock.Enter;
  try
    FLines.Clear;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  RefreshView;
  RefreshCounters;
  PostText('清屏：只擦了这一屏，游标还在 ' + IntToStr(FSince) + '，新来的照样进');
end;

procedure TFormLogHubClient.BtnReloadClick(Sender: TObject);
begin
  FLock.Enter;
  try
    FLines.Clear;
    FSince := 0;
    FTotal := 0;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  FAskAt := 0;
  RefreshView;
  RefreshCounters;
  PostText('游标归零：从库里第 1 条重新读（证明日志真的在块里，不只是内存里）');
end;

procedure TFormLogHubClient.FilterChanged(Sender: TObject);
begin
  RefreshView;
  RefreshCounters;
end;

procedure TFormLogHubClient.AskQuery;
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
  d.WriteInteger(1);
  FLock.Enter;
  try
    d.WriteInt64(FSince);
  finally
    FLock.Leave;
  end;
  d.WriteInteger(CPageSize);
  d.WriteString('');
  d.WriteString('');
  d.WriteString('');
  FBusy := True;
  FBusyAt := GetTickCount;
  Inc(FQueryN);
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('LogHub', d, nil, nil, OnQuery, OnFail);
  DisposeObject(d);
end;

procedure TFormLogHubClient.OnQuery(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  total, seq: Int64;
  cnt, i: Integer;
  ll: TLogLine;
  got: Integer;
begin
  got := 0;
  total := 0;
  if Result_ <> nil then
    begin
      try
        total := Result_.R.ReadInt64;
        cnt := Result_.R.ReadInteger;
        if cnt < 0 then cnt := 0;
        FLock.Enter;
        try
          for i := 0 to cnt - 1 do
            begin
              if not Result_.R.NotEnd then
                  Break;
              seq := Result_.R.ReadInt64;
              ll.Seq := seq;
              ll.Time_ := string(Result_.R.ReadString);
              ll.Level := string(Result_.R.ReadString);
              ll.Source := string(Result_.R.ReadString);
              ll.Msg := string(Result_.R.ReadString);
              FLines.Add(ll);
              if seq > FSince then
                  FSince := seq;
              Inc(got);
            end;
          while FLines.Count > CKeepLines do
              FLines.Delete(0);
          FTotal := total;
          FDirty := True;
        finally
          FLock.Leave;
        end;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if got > 0 then
      PostText(Format('取到 %d 条，游标 %d / 总 %d', [got, FSince, FTotal]));
end;

procedure TFormLogHubClient.OnAppend(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  seq: Int64;
  got: Integer;
begin
  got := 0;
  seq := 0;
  if Result_ <> nil then
    begin
      try
        seq := Result_.R.ReadInt64;
        got := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  FAskAt := 0;
  if got > 0 then
      PostText(Format('服务端收下 %d 条，最新序号 %d', [got, seq]))
  else
      PostText('服务端没报收下的条数（看 1476 的日志区）');
end;

procedure TFormLogHubClient.OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData: TDFE);
begin
  FBusy := False;
  PostText('这一问没回：连接断了吗？点「断开」再「连接」试试');
end;

{ ---- the clock --------------------------------------------------------- }

procedure TFormLogHubClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  dirty: Boolean;
  gapMs: Integer;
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
          PaintLamp(FLamp, FState, clOk, '已连上 1476');
          FBadge.Caption := '已连上 ' + FEdHost.Text + ':' + FEdPort.Text;
          PostText('已连上 1476，开始按游标取增量');
          FAskAt := 0;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          PaintLamp(FLamp, FState, clBad, '连不上 · 服务端起了吗');
        end;
  end;

  if FShown and (not FLink.Linked) then
    begin
      if FLinkDownAt = 0 then
          FLinkDownAt := nowTick;
      if nowTick - FLinkDownAt >= 3000 then
        begin
          FLinkDownAt := 0;
          FShown := False;
          FCli := nil;
          FBusy := False;
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clIdle, '连接断了');
          FBadge.Caption := '未连接';
          PostText('连接断了：点「连接」重来，游标停在 ' + IntToStr(FSince) + '，接着取');
        end;
    end
  else
      FLinkDownAt := 0;

  if FBusy and (nowTick - FBusyAt > 15000) then
    begin
      FBusy := False;
      PostText('一问等太久，放弃并继续');
    end;

  if FShown and (not FBusy) then
    begin
      if FFeedPending then
        begin
          FFeedPending := False;
          SendFeed(FFeedN);
        end
      else if FOnePending then
        begin
          FOnePending := False;
          SendOne;
        end;
    end;

  if FShown and (not FBusy) then
    begin
      { Caught up? then only look again every two seconds; behind? then
        pull back-to-back so a burst lands fast without polling hard when idle. }
      gapMs := 400;
      FLock.Enter;
      try
        if FTotal <= FSince then
            gapMs := 2000;
      finally
        FLock.Leave;
      end;
      if nowTick - FAskAt >= Cardinal(gapMs) then
        begin
          FAskAt := nowTick;
          AskQuery;
        end;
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
      RefreshCounters;
    end;
end;

{ ---- painting ---------------------------------------------------------- }

procedure TFormLogHubClient.RefreshView;
var
  rows: TArray<TRowItem>;
  i, n: Integer;
  ll: TLogLine;
  lv, src, kw: string;
  pass: Boolean;
  body: string;
begin
  lv := FCbFilterLevel.Text;
  src := Trim(FEdFilterSource.Text);
  kw := Trim(FEdFilterKey.Text);
  SetLength(rows, 0);
  FLock.Enter;
  try
    n := 0;
    for i := FLines.Count - 1 downto 0 do
      begin
        ll := FLines[i];
        pass := True;
        if (lv <> '') and (lv <> '全部') and (ll.Level <> lv) then
            pass := False;
        if pass and (src <> '') and (Pos(src, ll.Source) = 0) then
            pass := False;
        if pass and (kw <> '') and (Pos(kw, ll.Msg) = 0) then
            pass := False;
        if not pass then
            Continue;
        if n >= CShowRows then
            Break;
        body := ll.Msg;
        if Length(body) > 120 then
            body := Copy(body, 1, 120) + '…';
        SetLength(rows, n + 1);
        rows[n].Text := Format('#%d  %s  %s  %s  %s', [ll.Seq, ll.Time_, ll.Level, ll.Source, body]);
        if ll.Level = '错误' then
            rows[n].Color := clBad
        else if ll.Level = '警告' then
            rows[n].Color := clWarn
        else
            rows[n].Color := clInk;
        rows[n].Bold := (ll.Level = '错误');
        Inc(n);
      end;
  finally
    FLock.Leave;
  end;
  FShownN := n;
  if FView <> nil then
      FView.SetRows(rows);
end;

procedure TFormLogHubClient.RefreshCounters;
var
  since, total: Int64;
  cnt: Integer;
begin
  FLock.Enter;
  try
    since := FSince;
    total := FTotal;
    cnt := FLines.Count;
  finally
    FLock.Leave;
  end;
  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(since);
      FStatVals[1].Caption := IntToStr(total);
      if total > since then
          FStatVals[2].Caption := IntToStr(total - since)
      else
          FStatVals[2].Caption := '0';
      FStatVals[3].Caption := IntToStr(FShownN);
      FStatVals[4].Caption := IntToStr(FQueryN);
    end;
  if FShown then
      FBadge.Caption := Format('序号 %d / 总 %d', [since, total]);
end;

end.
