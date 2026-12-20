{$mode delphi}{$H+}
unit _1411_BenchClientForm;

{ 1411 - latency bench, CLIENT side.

  Sends N echo requests one at a time, each one only after the previous answer,
  then reports the distribution. Pipeline rather than lock step: a lock step run
  only measures one round trip per timeout window, while the real question a
  service owner asks is "with this load, how bad is the tail".

  Every number on screen is measured here, in this process, from GetTickCount
  before the send to the moment its own callback fires. Percentiles P50/P90/P99
  rather than "average", because one slow answer hides in an average and cannot
  hide in P99.

  Port notes (Lazarus/FPC):
  - The sixteen result cells were NewLabel calls in FormCreate; they are
    FCapR0..7 / FValR0..7 in the .lfm now.
  - SendConsoleCmdP with an anonymous method becomes SendConsoleCmdM with two
    named methods. The captured t0 and the generation moved into a small ticket
    object handed over as Param2, which the callback frees on both the answered
    and the failed path, so a dropped request cannot leak.
  - TPhysicsClient instead of the CrossSocket class (FPC backend broken on
    this build), AsyncConnectP becomes AsyncConnectM, CheckThread plus
    CheckSynchronize become CheckThreadSynchronize.
  - ClientWidth/ClientHeight assignments dropped; the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  /// One in-flight request: who it is, which run it belongs to, when it left.
  TBenchTicket = class(TObject)
  public
    Gen: Integer;
    Idx: Integer;
    Tick: Cardinal;
    constructor Create(const AGen, AIdx: Integer);
  end;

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
    FCapR0: TLabel;
    FValR0: TLabel;
    FCapR1: TLabel;
    FValR1: TLabel;
    FCapR2: TLabel;
    FValR2: TLabel;
    FCapR3: TLabel;
    FValR3: TLabel;
    FCapR4: TLabel;
    FValR4: TLabel;
    FCapR5: TLabel;
    FValR5: TLabel;
    FCapR6: TLabel;
    FValR6: TLabel;
    FCapR7: TLabel;
    FValR7: TLabel;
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
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;

    FTotal: Integer;
    FDone: Integer;
    FSlot: Integer;
    FSamples: array of Int64;
    FStartTick: Cardinal;
    FRunning: Boolean;
    // Bumped by every start and every reset. A reply carries the generation it
    // was sent under and is dropped when it no longer matches, so a straggler
    // cannot land in the next run's sample array or push Done past Total.
    FGen: Integer;

    /// Handles onto the result grids the .lfm declares.
    FCapR: array[0..7] of TLabel;
    FValR: array[0..7] of TLabel;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshState;
    procedure ShowResult;

    procedure TimerTick(Sender: TObject);
    procedure ConnState(const State: Boolean);
    procedure BenchReply(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: string);
    procedure BenchReplyFailed(Sender: TPeerIO; Param1: Pointer;
      Param2: TObject; SendData: string);
    procedure SendNext(const idx: Integer);
  public
  end;

var
  FormBenchClient: TFormBenchClient;

implementation

{$R *.lfm}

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

constructor TBenchTicket.Create(const AGen, AIdx: Integer);
begin
  inherited Create;
  Gen := AGen;
  Idx := AIdx;
  Tick := GetTickCount;
end;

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
begin
  Caption := 'ZNet 延迟压测台 · 客户端（1411）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 720;

  FCapR[0] := FCapR0; FCapR[1] := FCapR1; FCapR[2] := FCapR2; FCapR[3] := FCapR3;
  FCapR[4] := FCapR4; FCapR[5] := FCapR5; FCapR[6] := FCapR6; FCapR[7] := FCapR7;
  FValR[0] := FValR0; FValR[1] := FValR1; FValR[2] := FValR2; FValR[3] := FValR3;
  FValR[4] := FValR4; FValR[5] := FValR5; FValR[6] := FValR6; FValR[7] := FValR7;

  Randomize;

  FCli := TPhysicsClient.Create;

  FTimer := TTimer.Create(Self);
  { This pair measures latency, so the pump has to run finer than the number it
  prints. At 30 ms the timer alone would add up to 30 ms to every sample and the
  report would describe the timer, not the transport. }
  FTimer.Interval := 5;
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
      { not disposed on purpose: DisposeObject on the client hangs the process on exit }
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
  FBtnConn.Enabled := not FLinked;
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

procedure TFormBenchClient.ConnState(const State: Boolean);
var
  host: string;
  port: Integer;
begin
  FLinked := State;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if State then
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
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormBenchClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  host := Trim(FEdHost.Text);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  FCli.AsyncConnectM(host, Word(port), ConnState);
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
      CheckThreadSynchronize(10);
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
  i: Integer;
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
  for i := 1 to 7 do
    FValR[i].Caption := '－';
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
  // batch.
  SendNext(1);

  RefreshState;
end;

procedure TFormBenchClient.SendNext(const idx: Integer);
var
  ticket: TBenchTicket;
  text: string;
begin
  text := Format('ping-%d', [idx]);
  { The ticket owns the generation, the row and the send time. It is freed in
    both callbacks, so an answered request and an abandoned one cost the same. }
  ticket := TBenchTicket.Create(FGen, idx);
  FCli.SendConsoleCmdM('bench/ping', text, nil, ticket, BenchReply, BenchReplyFailed);
end;

procedure TFormBenchClient.BenchReply(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData, Result_: string);
var
  ticket: TBenchTicket;
  next: Integer;
  resume: Boolean;
begin
  ticket := TBenchTicket(Param2);
  if ticket = nil then
    Exit;
  try
    // Reset or a new run happened while this request was in flight: its sample
    // belongs to a run that no longer exists, so drop it whole.
    if ticket.Gen <> FGen then
      Exit;
    if (ticket.Idx >= 1) and (ticket.Idx <= Length(FSamples)) then
      FSamples[ticket.Idx - 1] := Int64(GetTickCount) - Int64(ticket.Tick);
    TInterlocked.Increment(FDone);
    next := ticket.Idx + 1;
    resume := (FDone < FTotal) and FRunning;
    if resume then
      SendNext(next);
  finally
    ticket.Free;
  end;
end;

procedure TFormBenchClient.BenchReplyFailed(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData: string);
var
  ticket: TBenchTicket;
begin
  ticket := TBenchTicket(Param2);
  if ticket = nil then
    Exit;
  try
    if ticket.Gen = FGen then
      FLog.Post(Format('第 %d 条没有回执，本次压测就地停下', [ticket.Idx]));
  finally
    ticket.Free;
  end;
end;

end.

