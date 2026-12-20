{$mode delphi}{$H+}
unit _1481_JobQueueClientForm;

{ 1481 - client side of the job-queue pair.

  这是"操作员"窗口：提交作业、看它排队、跑、成或败，必要时取消或重试。它本身
  不执行任何作业——执行业务是 1480 的事，这里只是把状态机摊开给人看。

  两个刻意的设计：

    * 列表是轮询来的（每 700 ms 一问），因为作业是"会自己变"的东西；日志只记
      状态迁移，不记每次轮询，否则日志区三秒就滚没了。
    * 取消/重试针对的是"编号"，不是"选中行"。编号可以手输，演示和排障时不必先
      在列表里找到那一行——也和 1480 的契约（按 id 操作）一一对应。 }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TJobView = record
    Id: Integer;
    State: Integer;
    Tries: Integer;
    MaxTries: Integer;
    WorkMs: Integer;
    Progress: Integer;
    Title: string;
    Result: string;
    Bytes: Int64;
  end;

  TFormJobQueueClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdTitle: TEdit;
    FEdWork: TEdit;
    FEdMax: TEdit;
    FBtnSubmit: TButton;
    FEdFail: TEdit;
    FSubmitHint: TLabel;
    FEdId: TEdit;
    FBtnCancel: TButton;
    FBtnRetry: TButton;
    FBtnClear: TButton;
    FActHint: TLabel;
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
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FListViewBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FCard4Ctl1: TLabel;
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
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnSubmitClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnRetryClick(Sender: TObject);
    procedure BtnClearClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FShown: Boolean;
    FClosing: Boolean;
    FTimer: TTimer;
    FLastUi: Cardinal;
    FBusy: Boolean;
    FBusyAt: Cardinal;
    FListAt: Cardinal;
    FLinkDownAt: Cardinal;
    FNoCliLogged: Boolean;
    FLock: TCriticalSection;



    FListView: TRowList;



    FJobs: TList<TJobView>;
    FOld: TStringList;
    FJobSig: string;
    FSubmitN: Integer;
    FListN: Integer;
    FCancelN: Integer;
    FRetryN: Integer;

    FPendingList: Boolean;
    FPendingSubmit: Boolean;
    FPendingCancel: Boolean;
    FPendingRetry: Boolean;
    FPendingClear: Boolean;
    FPendCancelId: Integer;
    FPendRetryId: Integer;
    FPendTitle: string;
    FPendWork: Integer;
    FPendMax: Integer;
    FPendFail: Integer;
    FSubmitAt: Cardinal;

    procedure TimerTick(Sender: TObject);
    procedure PostText(const S: string);
    procedure AskList;
    procedure SendSubmit(const t: string; w, mx, fl: Integer);
    procedure SendCancel(id: Integer);
    procedure SendRetry(id: Integer);
    procedure SendClearDone;
    procedure RefreshView;

    procedure OnList(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnSubmitted(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnCanceled(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnRetried(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnCleared(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
  end;

var
  FormJobQueueClient: TFormJobQueueClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10400;
  CShowRows = 60;

function StateName(s: Integer): string;
begin
  case s of
    0: Result := '排队中';
    1: Result := '运行中';
    2: Result := '已完成';
    3: Result := '失败';
    4: Result := '已取消';
  else
    Result := '?';
  end;
end;

function StateColor(s: Integer): TColor;
begin
  case s of
    0: Result := clInkSoft;
    1: Result := clAccent;
    2: Result := clOk;
    3: Result := clBad;
    4: Result := clIdle;
  else
    Result := clInk;
  end;
end;

{ ---- life --------------------------------------------------------------- }

procedure TFormJobQueueClient.FormCreate(Sender: TObject);
begin
  FLink := TC4ClientHost.Create;
  FLock := TCriticalSection.Create;
  FJobs := TList<TJobView>.Create;
  FOld := TStringList.Create;
  FJobSig := '';
  Font.Name := '微软雅黑';
  Font.Size := 10;
  FLog := TLogPump.Create(FLogMemo);
  FListView := TRowList.CreateOn(FListViewBox, '队列是空的：连上 1480 后提交第一件', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  PostText('准备好：先起 1480 服务端，再点这里的「连接」');
  RefreshView;
end;

procedure TFormJobQueueClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FLink <> nil then
      FLink.Close;
  FCli := nil;
  FLock.Free;
  FJobs.Free;
  FOld.Free;
  FLink.Free;
end;


procedure TFormJobQueueClient.PostText(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ ---- connection --------------------------------------------------------- }

procedure TFormJobQueueClient.BtnConnectClick(Sender: TObject);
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
      FListAt := 0;
      FPendingList := True;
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

procedure TFormJobQueueClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBusy := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FBadge.Caption := '未连接';
  PostText('已断开；1480 那边队列照跑，重连后接着看');
end;

{ ---- requests ----------------------------------------------------------- }

procedure TFormJobQueueClient.AskList;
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
  d.WriteInteger(0);
  FBusy := True;
  FBusyAt := GetTickCount;
  Inc(FListN);
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('JobQ', d, nil, nil, OnList, OnFail);
  DisposeObject(d);
end;

procedure TFormJobQueueClient.SendSubmit(const t: string; w, mx, fl: Integer);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(1);
  d.WriteString(t);
  d.WriteInteger(w);
  d.WriteInteger(mx);
  d.WriteInteger(fl);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('提交中：%s（%.1f 秒，最多 %d 次，前 %d 次故意失败）…',
    [t, w / 1000, mx, fl]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('JobQ', d, nil, nil, OnSubmitted, OnFail);
  DisposeObject(d);
end;

procedure TFormJobQueueClient.SendCancel(id: Integer);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(2);
  d.WriteInteger(id);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('请服务端取消 #%.6d…', [id]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('JobQ', d, nil, nil, OnCanceled, OnFail);
  DisposeObject(d);
end;

procedure TFormJobQueueClient.SendRetry(id: Integer);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(3);
  d.WriteInteger(id);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('请服务端重排 #%.6d…', [id]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('JobQ', d, nil, nil, OnRetried, OnFail);
  DisposeObject(d);
end;

procedure TFormJobQueueClient.SendClearDone;
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(4);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText('清掉已完成的作业（块一起删）…');
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('JobQ', d, nil, nil, OnCleared, OnFail);
  DisposeObject(d);
end;

procedure TFormJobQueueClient.BtnSubmitClick(Sender: TObject);
var
  t: string;
  w, mx, fl: Integer;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  t := Trim(FEdTitle.Text);
  if t = '' then
    begin
      PostText('作业标题不能空着');
      Exit;
    end;
  w := StrToIntDef(Trim(FEdWork.Text), 4000);
  if w < 200 then w := 200;
  if w > 60000 then w := 60000;
  mx := StrToIntDef(Trim(FEdMax.Text), 2);
  if mx < 1 then mx := 1;
  if mx > 5 then mx := 5;
  fl := StrToIntDef(Trim(FEdFail.Text), 0);
  if fl < 0 then fl := 0;
  if fl > mx then fl := mx;
  FEdWork.Text := IntToStr(w);
  FEdMax.Text := IntToStr(mx);
  FEdFail.Text := IntToStr(fl);
  if FBusy then
    begin
      FPendingSubmit := True;
      FPendTitle := t;
      FPendWork := w;
      FPendMax := mx;
      FPendFail := fl;
      PostText('提交先排队：等这一问回来就发');
      Exit;
    end;
  SendSubmit(t, w, mx, fl);
end;

procedure TFormJobQueueClient.BtnCancelClick(Sender: TObject);
var
  id: Integer;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  id := StrToIntDef(Trim(FEdId.Text), 0);
  if id <= 0 then
    begin
      PostText('要取消哪一件？在「作业编号」里填个正整数');
      Exit;
    end;
  if FBusy then
    begin
      FPendingCancel := True;
      FPendCancelId := id;
      PostText(Format('取消 #%.6d 先排队：等这一问回来就发', [id]));
      Exit;
    end;
  SendCancel(id);
end;

procedure TFormJobQueueClient.BtnRetryClick(Sender: TObject);
var
  id: Integer;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  id := StrToIntDef(Trim(FEdId.Text), 0);
  if id <= 0 then
    begin
      PostText('要重试哪一件？在「作业编号」里填个正整数');
      Exit;
    end;
  if FBusy then
    begin
      FPendingRetry := True;
      FPendRetryId := id;
      PostText(Format('重试 #%.6d 先排队：等这一问回来就发', [id]));
      Exit;
    end;
  SendRetry(id);
end;

procedure TFormJobQueueClient.BtnClearClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  if FBusy then
    begin
      FPendingClear := True;
      PostText('清理先排队：等这一问回来就发');
      Exit;
    end;
  SendClearDone;
end;

{ ---- answers ------------------------------------------------------------ }

procedure TFormJobQueueClient.OnList(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  cnt, i: Integer;
  v: TJobView;
  oldSt: string;
  msgs: TStringList;
begin
  FBusy := False;
  if Result_ = nil then
      Exit;
  msgs := TStringList.Create;
  FLock.Enter;
  try
    cnt := Result_.R.ReadInteger;
    if cnt < 0 then
        cnt := 0;
    FJobs.Clear;
    for i := 0 to cnt - 1 do
      begin
        if not Result_.R.NotEnd then
            Break;
        v.Id := Result_.R.ReadInteger;
        v.State := Result_.R.ReadInteger;
        v.Tries := Result_.R.ReadInteger;
        v.MaxTries := Result_.R.ReadInteger;
        v.WorkMs := Result_.R.ReadInteger;
        v.Progress := Result_.R.ReadInteger;
        v.Title := string(Result_.R.ReadString);
        v.Result := string(Result_.R.ReadString);
        v.Bytes := Result_.R.ReadInt64;
        FJobs.Add(v);
      end;

    // 日志只记状态迁移，不记每次轮询：作业是会自动变的东西，把每 700ms 一次的
    // 全量列表写进日志，三秒就淹没真正有用的行。
    for i := 0 to FJobs.Count - 1 do
      begin
        v := FJobs[i];
        oldSt := FOld.Values[IntToStr(v.Id)];
        if oldSt = '' then
          begin
            if v.State = 0 then
                msgs.Add(Format('看到新作业 #%.6d：%s（%.1f 秒）', [v.Id, v.Title, v.WorkMs / 1000]));
          end
        else if oldSt <> IntToStr(v.State) then
          begin
            case v.State of
              1: msgs.Add(Format('#%.6d 开跑：%s', [v.Id, v.Title]));
              2: msgs.Add(Format('#%.6d 完成：%s', [v.Id, v.Title]));
              3: msgs.Add(Format('#%.6d 失败：%s', [v.Id, v.Result]));
              4: msgs.Add(Format('#%.6d 已取消', [v.Id]));
            end;
          end;
        FOld.Values[IntToStr(v.Id)] := IntToStr(v.State);
      end;
  finally
    FLock.Leave;
  end;
  for i := 0 to msgs.Count - 1 do
      PostText(msgs[i]);
  msgs.Free;
end;

procedure TFormJobQueueClient.OnSubmitted(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  id: Integer;
begin
  id := 0;
  if Result_ <> nil then
    begin
      try
        id := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if id <= 0 then
    begin
      PostText('提交没成功：看 1480 的日志区');
      Exit;
    end;
  Inc(FSubmitN);
  PostText(Format('已入队 #%.6d：等服务端排队执行', [id]));
  FEdId.Text := IntToStr(id);
  FListAt := 0;
end;

procedure TFormJobQueueClient.OnCanceled(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  ok: Integer;
begin
  ok := 0;
  if Result_ <> nil then
    begin
      try
        ok := Result_.R.ReadInteger;
      except
      end;
    end;
  FBusy := False;
  if ok = 1 then
    begin
      Inc(FCancelN);
      PostText('取消成功（原因是"被操作员取消"）');
    end
  else
      PostText('取消没通过：这件可能已经完成，或者编号不存在（看 1480 日志）');
  FListAt := 0;
end;

procedure TFormJobQueueClient.OnRetried(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  ok: Integer;
begin
  ok := 0;
  if Result_ <> nil then
    begin
      try
        ok := Result_.R.ReadInteger;
      except
      end;
    end;
  FBusy := False;
  if ok = 1 then
    begin
      Inc(FRetryN);
      PostText('重排成功：尝试数归零，回到队列末尾');
    end
  else
      PostText('重排没通过：只有失败/已取消的作业能重试');
  FListAt := 0;
end;

procedure TFormJobQueueClient.OnCleared(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  n: Integer;
begin
  n := 0;
  if Result_ <> nil then
    begin
      try
        n := Result_.R.ReadInteger;
      except
      end;
    end;
  FBusy := False;
  PostText(Format('清掉 %d 件已完成的作业', [n]));
  FListAt := 0;
end;

procedure TFormJobQueueClient.OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData: TDFE);
begin
  FBusy := False;
  PostText('这一问没回：连接断了吗？点「断开」再「连接」试试');
end;

{ ---- clock -------------------------------------------------------------- }

procedure TFormJobQueueClient.TimerTick(Sender: TObject);
var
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
          PaintLamp(FLamp, FState, clOk, '已连上 1480');
          FBadge.Caption := '已连上 ' + FEdHost.Text + ':' + FEdPort.Text;
          PostText('已连上 1480，开始每 0.7 秒问一次队列');
          FListAt := 0;
          FPendingList := True;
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
      PostText('一问等太久，放弃并继续');
    end;

  if FShown and (not FBusy) then
    begin
      if FPendingSubmit then
        begin
          FPendingSubmit := False;
          SendSubmit(FPendTitle, FPendWork, FPendMax, FPendFail);
        end
      else if FPendingCancel then
        begin
          FPendingCancel := False;
          SendCancel(FPendCancelId);
        end
      else if FPendingRetry then
        begin
          FPendingRetry := False;
          SendRetry(FPendRetryId);
        end
      else if FPendingClear then
        begin
          FPendingClear := False;
          SendClearDone;
        end
      else if FPendingList then
        begin
          FPendingList := False;
          AskList;
        end;
    end;

  if FShown and (not FBusy) and (nowTick - FListAt >= 700) then
    begin
      FListAt := nowTick;
      AskList;
    end;

  if nowTick - FLastUi >= 350 then
    begin
      FLastUi := nowTick;
      RefreshView;
    end;
end;

{ ---- painting ----------------------------------------------------------- }

procedure TFormJobQueueClient.RefreshView;
var
  rows: TArray<TRowItem>;
  i, n, q, r, d, f, c: Integer;
  v: TJobView;
  jobsCopy: TList<TJobView>;
begin
  jobsCopy := TList<TJobView>.Create;
  FLock.Enter;
  try
    for i := 0 to FJobs.Count - 1 do
        jobsCopy.Add(FJobs[i]);
  finally
    FLock.Leave;
  end;

  q := 0; r := 0; d := 0; f := 0; c := 0;
  SetLength(rows, jobsCopy.Count);
  n := 0;
  for i := 0 to jobsCopy.Count - 1 do
    begin
      v := jobsCopy[i];
      case v.State of
        0: Inc(q);
        1: Inc(r);
        2: Inc(d);
        3: Inc(f);
        4: Inc(c);
      end;
      if n < CShowRows then
        begin
          if v.Result <> '' then
              rows[n].Text := Format('#%.6d  %s  %d/%d 次  %d%%  %s  ·  %s',
                [v.Id, StateName(v.State), v.Tries, v.MaxTries, v.Progress, v.Title, v.Result])
          else
              rows[n].Text := Format('#%.6d  %s  %d/%d 次  %d%%  %s',
                [v.Id, StateName(v.State), v.Tries, v.MaxTries, v.Progress, v.Title]);
          rows[n].Color := StateColor(v.State);
          if v.State = 1 then
              rows[n].Bold := True;
          Inc(n);
        end;
    end;
  SetLength(rows, n);
  if FListView <> nil then
      FListView.SetRows(rows);

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(q);
      FStatVals[1].Caption := IntToStr(r);
      FStatVals[2].Caption := IntToStr(d);
      FStatVals[3].Caption := IntToStr(f);
      FStatVals[4].Caption := IntToStr(c);
    end;
  FBadge.Caption := Format('排 %d · 跑 %d · 成 %d · 败 %d · 共 %d',
        [q, r, d, f, jobsCopy.Count]);

  jobsCopy.Free;
end;

end.
