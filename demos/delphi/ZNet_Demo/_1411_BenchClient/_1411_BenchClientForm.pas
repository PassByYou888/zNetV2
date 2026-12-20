unit _1411_BenchClientForm;

{ 1411 - latency bench, CLIENT side.

  Sends N echo requests without waiting for each answer, then reports the
  distribution. Pipeline rather than lock step on purpose: a lock step run only
  measures one round trip per timeout window, while the real question a service
  owner asks is "with this load, how bad is the tail".

  Every number on screen is measured here, in this process, from GetTickCount
  before the send to the moment its own callback fires. The talk says percentiles
  P50/P90/P99 rather than "average", because one slow answer hides in an average
  and cannot hide in P99. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormBenchClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardConnBox: TPanel;
    FCardConnAccent: TShape;
    FCardConnTitle: TLabel;
    FCardConnBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnConn: TButton;
    FBtnDisc: TButton;
    FDot: TShape;
    FState: TLabel;
    FCardRunBox: TPanel;
    FCardRunAccent: TShape;
    FCardRunTitle: TLabel;
    FCardRunBody: TPanel;
    FCapCount: TLabel;
    FEdCount: TEdit;
    FBtnRun: TButton;
    FBtnReset: TButton;
    FHint: TLabel;
    FCardResultBox: TPanel;
    FCardResultAccent: TShape;
    FCardResultTitle: TLabel;
    FCardResultBody: TPanel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure BtnResetClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FLinked: Boolean;
    // One handshake at a time: a second click while connecting is ignored.
    FConnecting: Boolean;
    FClosing: Boolean;

    FTotal: Integer;
    FDone: Integer;
    FSlot: Integer;
    FSamples: array of Int64;
    FStartTick: Cardinal;
    FRunning: Boolean;
    // Bumped by every start and every reset. A reply carries the generation it
    // was sent under and is dropped when it no longer matches, so a straggler
    // cannot land in the next run's sample array or push Done past Total (the
    // "1 / 0" the audit caught).
    FGen: Integer;




    FCapR: array[0..7] of TLabel;
    FValR: array[0..7] of TLabel;

    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshState;
    procedure ShowResult;

    procedure TimerTick(Sender: TObject);
    procedure SendNext(const idx: Integer);
  public
  end;

var
  FormBenchClient: TFormBenchClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
  CRunH = 138;
  CResH = 178;
  CStatusH = 32;
  CDefaultPort = 9970;
  CDefaultCount = 200;
  CMaxCount = 5000;

/// In place ascending order. Insertion sort keeps it to a page of code and the
/// sample count is bounded by CMaxCount, so the quadratic case never bites.
procedure SortAsc(var a: array of Int64);
var
  i, j: Integer;
  v: Int64;
begin
  for i := 1 to High(a) do
    begin
      v := a[i];
      j := i - 1;
      while (j >= 0) and (a[j] > v) do
        begin
          a[j + 1] := a[j];
          Dec(j);
        end;
      a[j + 1] := v;
    end;
end;

function Percentile(const a: array of Int64; const p: Double): Int64;
var
  idx: Integer;
begin
  if Length(a) = 0 then
    begin
      Result := 0;
      Exit;
    end;
  idx := Round((Length(a) - 1) * p);
  if idx < 0 then
    idx := 0;
  if idx > High(a) then
    idx := High(a);
  Result := a[idx];
end;

procedure TFormBenchClient.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  Caption := 'ZNet 延迟压测台 · 客户端（1411）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 820;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 720;





  FCapR[0] := NewLabel(Self, FCardResultBody, '完成 / 总数', 11, clInkFaint);
  FCapR[1] := NewLabel(Self, FCardResultBody, '整体耗时', 11, clInkFaint);
  FCapR[2] := NewLabel(Self, FCardResultBody, '平均', 11, clInkFaint);
  FCapR[3] := NewLabel(Self, FCardResultBody, 'P50', 11, clInkFaint);
  FCapR[4] := NewLabel(Self, FCardResultBody, 'P90', 11, clInkFaint);
  FCapR[5] := NewLabel(Self, FCardResultBody, 'P99', 11, clInkFaint);
  FCapR[6] := NewLabel(Self, FCardResultBody, '最大', 11, clInkFaint);
  FCapR[7] := NewLabel(Self, FCardResultBody, '吞吐', 11, clInkFaint);
  FValR[0] := NewLabel(Self, FCardResultBody, '0 / 0', 18, clInk, True);
  FValR[1] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[2] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[3] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[4] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[5] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[6] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  FValR[7] := NewLabel(Self, FCardResultBody, '－', 18, clInk, True);
  for i := 0 to 7 do
    begin
      FCapR[i].AutoSize := False;
      FValR[i].AutoSize := False;
    end;



  FCli := TZNet_Client_CrossSocket.Create;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1410 服务端。');
end;

procedure TFormBenchClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
end;

procedure TFormBenchClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormBenchClient.DoLayout;
var
  W, H, y, cw, i, colW, row: Integer;
begin
  if not FUiReady then
    Exit;
  if (FHeader = nil) or (FCardLogBox = nil) then
    Exit;
  W := ClientWidth;
  H := ClientHeight;

  FHeader.SetBounds(0, 0, W, CHeaderH);
  FBadge.Left := W - 24 - FBadge.Width;

  y := CHeaderH + CGap;
  cw := W - 2 * CMargin;

  FCardConnBox.SetBounds(CMargin, y, cw, CConnH);
  FitCardPanel(FCardConnBox, FCardConnBody);
  Inc(y, CConnH + CGap);

  FCardRunBox.SetBounds(CMargin, y, cw, CRunH);
  FitCardPanel(FCardRunBox, FCardRunBody);
  Inc(y, CRunH + CGap);

  FCardResultBox.SetBounds(CMargin, y, cw, CResH);
  FitCardPanel(FCardResultBox, FCardResultBody);
  // Eight cells, two rows of four: the same column width on both rows so the
  // numbers line up when the window is widened.
  colW := (cw - 40) div 4;
  for i := 0 to 7 do
    begin
      row := i div 4;
      FCapR[i].SetBounds((i mod 4) * colW, 6 + row * 64, colW - 8, 18);
      FValR[i].SetBounds((i mod 4) * colW, 26 + row * 64, colW - 8, 30);
    end;
  Inc(y, CResH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormBenchClient.RefreshState;
begin
  FBtnRun.Enabled := FLinked and not FRunning;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := (not FLinked) and (not FConnecting);
  // Address fields are in use while connected; freeze them so the displayed
  // address always matches the live socket.
  FEdHost.Enabled := (not FLinked) and (not FConnecting);
  FEdPort.Enabled := (not FLinked) and (not FConnecting);
  FValR[0].Caption := Format('%d / %d', [FDone, FTotal]);
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormBenchClient.ShowResult;
var
  n, i: Integer;
  sum, elapsed: Int64;
  rate: Double;
begin
  n := FDone;
  // Defensive clamp: n indexes FSamples below, and a counter that somehow ran
  // past the array would turn a wrong number into an access violation.
  if n > Length(FSamples) then
    n := Length(FSamples);
  if (n = 0) or (Length(FSamples) = 0) then
    Exit;
  SortAsc(FSamples);
  sum := 0;
  for i := 0 to n - 1 do
    Inc(sum, FSamples[i]);
  elapsed := GetTickCount - FStartTick;
  if elapsed <= 0 then
    elapsed := 1;
  rate := n * 1000 / elapsed;

  FValR[0].Caption := Format('%d / %d', [n, FTotal]);
  FValR[1].Caption := Format('%d ms', [elapsed]);
  FValR[2].Caption := Format('%.1f ms', [sum / n]);
  FValR[3].Caption := Format('%d ms', [Percentile(FSamples, 0.50)]);
  FValR[4].Caption := Format('%d ms', [Percentile(FSamples, 0.90)]);
  FValR[5].Caption := Format('%d ms', [Percentile(FSamples, 0.99)]);
  FValR[6].Caption := Format('%d ms', [FSamples[n - 1]]);
  FValR[7].Caption := Format('%.0f 条/秒', [rate]);

  FLog.Post(Format('压测完成：%d 条，总耗时 %d ms，平均 %.1f ms，P50 %d ms，P90 %d ms，P99 %d ms，最大 %d ms',
    [n, elapsed, sum / n, Percentile(FSamples, 0.50), Percentile(FSamples, 0.90),
     Percentile(FSamples, 0.99), FSamples[n - 1]]));
end;

procedure TFormBenchClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked or FConnecting then
    Exit;
  // A bad port used to be replaced by 9970 without telling anybody.
  if not TryStrToInt(Trim(FEdPort.Text), port) then
    begin
      FState.Caption := '端口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口超出 1~65535';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  host := Trim(FEdHost.Text);
  if host = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);
  FConnecting := True;
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  RefreshState;
  FCli.AsyncConnectP(host, Word(port),
    procedure(const cState: Boolean)
    begin
      // Apply the answer on the UI thread; the socket reports on its worker.
      TThread.Queue(nil,
        procedure
        begin
          if FClosing then
            Exit;
          FConnecting := False;
          FLinked := cState;
          if cState then
            begin
              FDot.Brush.Color := clOk;
              FDot.Pen.Color := clOk;
              FState.Caption := Format('已连接 %s:%d', [host, port]);
              FState.Font.Color := clOk;
              FLog.Post(Format('连接成功 %s:%d', [host, port]));
            end
          else
            begin
              FDot.Brush.Color := clBad;
              FDot.Pen.Color := clBad;
              FState.Caption := '连接失败，请确认 1410 已开始监听';
              FState.Font.Color := clBad;
              FLog.Post('连接失败：请先启动 1410 并点击开始监听');
            end;
          RefreshState;
        end);
    end);
end;

procedure TFormBenchClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  // Dropping the link with a run in flight leaves the chain waiting for a reply
  // that will never come; retire the generation so the half finished run cannot
  // be reported as if it had completed.
  if FRunning then
    begin
      Inc(FGen);
      FRunning := False;
      FLog.Post('压测中止：连接已断开，已完成的样本仍保留在统计里');
    end;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开连接');
  RefreshState;
end;

procedure TFormBenchClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      CheckThread;
  CheckSynchronize;
    end;
  FLog.Drain;
  if FRunning and (FDone >= FTotal) and (FTotal > 0) then
    begin
      FRunning := False;
      ShowResult;
    end;
  RefreshState;
end;

procedure TFormBenchClient.BtnResetClick(Sender: TObject);
var
  wasRunning: Boolean;
begin
  // Reset doubles as the abort: a 5000 request run has no other way out except
  // dropping the link, and a run that cannot be stopped is worse than one whose
  // counters start over. The generation bump is what makes the abort safe.
  wasRunning := FRunning;
  Inc(FGen);
  FTotal := 0;
  FDone := 0;
  FSlot := 0;
  FRunning := False;
  SetLength(FSamples, 0);
  FValR[0].Caption := '0 / 0';
  FValR[1].Caption := '－';
  FValR[2].Caption := '－';
  FValR[3].Caption := '－';
  FValR[4].Caption := '－';
  FValR[5].Caption := '－';
  FValR[6].Caption := '－';
  FValR[7].Caption := '－';
  if wasRunning then
    FLog.Post('统计已重置：本次压测已中止，在途的那一条回执作废')
  else
    FLog.Post('统计已重置');
  RefreshState;
end;

procedure TFormBenchClient.BtnRunClick(Sender: TObject);
var
  count: Integer;
begin
  if not FLinked then
    Exit;
  if FRunning then
    Exit;
  count := StrToIntDef(Trim(FEdCount.Text), CDefaultCount);
  if count < 1 then
    count := 1;
  if count > CMaxCount then
    count := CMaxCount;
  FEdCount.Text := IntToStr(count);

  FTotal := count;
  FDone := 0;
  FSlot := 0;
  FRunning := True;
  Inc(FGen);
  SetLength(FSamples, count);
  FStartTick := GetTickCount;
  FLog.Post(Format('压测开始：逐条发出 %d 条，上一条回执回来才发下一条', [count]));

  // One request at a time: the next is only sent from the previous reply, so a
  // sample is a pure round trip and never contains queueing behind its own
  // batch. Firing the whole batch at once measured the server drain rate, not
  // the latency.
  SendNext(1);

  RefreshState;
end;

procedure TFormBenchClient.SendNext(const idx: Integer);
var
  t0: Cardinal;
  gen: Integer;
begin
  t0 := GetTickCount;
  gen := FGen;
  FCli.SendConsoleCmdP('bench/ping', Format('ping-%d', [idx]),
    procedure(Sender: TPeerIO; Result_: string)
    begin
      // Reset or a new run happened while this request was in flight: its
      // sample belongs to a run that no longer exists, so drop it whole.
      if gen <> FGen then
        Exit;
      if (idx >= 1) and (idx <= Length(FSamples)) then
        FSamples[idx - 1] := Int64(GetTickCount) - Int64(t0);
      TInterlocked.Increment(FDone);
      if (FDone < FTotal) and FRunning then
        SendNext(idx + 1);
    end);
end;

end.
