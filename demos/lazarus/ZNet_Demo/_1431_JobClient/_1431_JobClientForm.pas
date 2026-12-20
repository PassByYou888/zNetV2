{ 1431 - remote job queue, dispatch side (client).

  This window never runs a task. It submits work, then keeps asking the work
  side for the whole board every 100 ms and paints exactly what came back - so
  every number on screen has crossed the wire. The round trip of that board
  request is shown as well, which makes the "these numbers are remote" claim
  checkable instead of rhetorical.

  The frame, the five cards, the kanban paint box and the status bar are all
  described in the .dfm; this unit only talks to the socket and paints.

  Port notes (Lazarus/FPC): the transport is TPhysicsClient (the FPC
  CrossSocket backend cannot handshake on this build), CheckSynchronize became
  CheckThreadSynchronize(10), and the size lives in the .lfm. }
{$mode delphi}{$H+}
unit _1431_JobClientForm;

interface

uses
  { Windows comes first and SyncObjs last: both LCLType and Windows publish their
    own TCriticalSection alias, and only the SyncObjs class has Enter/Leave. }
  { MSWINDOWS}Windows,{}
  SysUtils, Classes, Types, Math,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.PascalStrings, Z.Net, Z.Net.PhysicsIO,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormJobClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;

    FCardLink: TPanel;
    FCardLinkAccent: TShape;
    FCardLinkTitle: TLabel;
    FCardLinkBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnLink: TButton;
    FBtnCut: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;

    FCardSend: TPanel;
    FCardSendAccent: TShape;
    FCardSendTitle: TLabel;
    FCardSendBody: TPanel;
    FCapCount: TLabel;
    FEdCount: TEdit;
    FCapWork: TLabel;
    FEdMin: TEdit;
    FCapDash: TLabel;
    FEdMax: TEdit;
    FBtnSend: TButton;
    FBtnCancel: TButton;
    FBtnClear: TButton;
    FCapSendHint: TLabel;

    FCardBoard: TPanel;
    FCardBoardAccent: TShape;
    FCardBoardTitle: TLabel;
    FCardBoardBody: TPanel;
    FPaint: TPaintBox;

    FCardStat: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FStatGrid: TPanel;
    FCapSub: TLabel;
    FValSub: TLabel;
    FCapDone: TLabel;
    FValDone: TLabel;
    FCapRtt: TLabel;
    FValRtt: TLabel;
    FCapNote: TLabel;

    FCardLog: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;

    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    { Streamed from the .dfm: handlers are resolved by name, so they must be
      published rather than private. }
    procedure PaintBoard(Sender: TObject);
    procedure BtnLinkClick(Sender: TObject);
    procedure BtnCutClick(Sender: TObject);
    procedure BtnSendClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnClearClick(Sender: TObject);
  private
    FClient: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FPollPending: Boolean;
    FPollMark: Int64;
    FLastPoll: Cardinal;
    FLastUiTick: Cardinal;
    FLastRtt: Double;
    FShownCount: Integer;
    FSubmitted: Integer;

    FBoard: array[0..63] of TJobItem;
    FBoardCount: Integer;

    FBuf: TBitmap;
    FLog: TLogPump;

    procedure RefreshStat;
    procedure PollBoard;
    procedure ApplyBoard(const S: string);
    procedure BoardResult(Sender: TPeerIO; Result_: SystemString);
    procedure SubmitResult(Sender: TPeerIO; Result_: SystemString);
    procedure CancelResult(Sender: TPeerIO; Result_: SystemString);
    procedure ClearResult(Sender: TPeerIO; Result_: SystemString);
    function Snapshot: TJobItems;

    procedure TimerTick(Sender: TObject);
    procedure PumpTick(Sender: TObject);
  public
  end;

var
  FormJobClient: TFormJobClient;

implementation

{$R *.lfm}

const
  CDefPort = 10120;

{ FPC has no TStopwatch. The Windows performance counter is read directly; every
  other platform falls back to the millisecond tick, and the caller is told which
  resolution it is working with by the value it gets back. }
function PerfTick: Int64;
begin
{ MSWINDOWS}
  QueryPerformanceCounter(Result);
{}
  Result := GetTickCount64;
{}
end;

function PerfFrequency: Double;
{ MSWINDOWS}
var
  f: Int64;
{}
begin
{ MSWINDOWS}
  QueryPerformanceFrequency(f);
  Result := f;
{}
  Result := 1000;
{}
end;

function PerfTickMs(const ADelta: Int64): Double;
begin
{ MSWINDOWS}
  Result := ADelta * 1000 / PerfFrequency;
{}
  Result := ADelta;
{}
end;

var
  GLog: TLogPump;
  GLock: TCriticalSection;

function ParseArg(const S: string; const AIndex: Integer): string;
var
  parts: TStringList;
begin
  Result := '';
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter := '|';
    parts.DelimitedText := S;
    if (AIndex >= 0) and (AIndex < parts.Count) then
      Result := parts[AIndex];
  finally
    parts.Free;
  end;
end;

{ TFormJobClient }

procedure TFormJobClient.FormCreate(Sender: TObject);
begin
  GLock := TCriticalSection.Create;
  FBoardCount := 0;
  FSubmitted := 0;

  // One timer does both jobs. Splitting the socket onto a 1 ms timer was tried
  // and made no difference: this Windows box ignores timeBeginPeriod, so any
  // window timer here really fires every 16 ms no matter what it asks for.
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 15;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('派活端就绪：先连上工作端，再派任务。');
end;

procedure TFormJobClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FBuf);
  FreeAndNil(FLog);
  if FClient <> nil then
    begin
      FClient.Disconnect;
      DisposeObject(FClient);
      FClient := nil;
    end;
  FreeAndNil(GLock);
end;

function TFormJobClient.Snapshot: TJobItems;
var
  i: Integer;
begin
  GLock.Enter;
  try
    SetLength(Result, FBoardCount);
    for i := 0 to FBoardCount - 1 do
      Result[i] := FBoard[i];
  finally
    GLock.Leave;
  end;
end;

procedure TFormJobClient.PaintBoard(Sender: TObject);
var
  jobs: TJobItems;
begin
  if FPaint = nil then
    Exit;
  // Paint into an off-screen bitmap and blit once: the board is repainted ten
  // times a second, and drawing straight to the screen lets the eye catch
  // half-finished frames.
  if FBuf = nil then
    FBuf := TBitmap.Create;
  if (FBuf.Width <> FPaint.ClientWidth) or (FBuf.Height <> FPaint.ClientHeight) then
    begin
      FBuf.Width := FPaint.ClientWidth;
      FBuf.Height := FPaint.ClientHeight;
    end;
  FBuf.Canvas.Brush.Color := clCardBg;
  FBuf.Canvas.FillRect(Rect(0, 0, FBuf.Width, FBuf.Height));
  jobs := Snapshot;
  if FLinked then
    DrawKanban(FBuf.Canvas, Rect(0, 0, FBuf.Width, FBuf.Height),
      jobs, GetTickCount, '板上还空着：点上面的「派一批任务」，看它们从左往右挪')
  else
    DrawKanban(FBuf.Canvas, Rect(0, 0, FBuf.Width, FBuf.Height),
      jobs, GetTickCount, '板子还没连线：点「连接」，再点「派一批任务」');
  FPaint.Canvas.Draw(0, 0, FBuf);
end;

procedure TFormJobClient.ApplyBoard(const S: string);
var
  rows: TStringList;
  i, st: Integer;
  one: string;
  n: Integer;
begin
  if FClosing then
    Exit;
  rows := TStringList.Create;
  try
    rows.StrictDelimiter := True;
    rows.Delimiter := ';';
    rows.DelimitedText := S;
    n := 0;
    GLock.Enter;
    try
      for i := 0 to rows.Count - 1 do
        begin
          one := rows[i];
          if Trim(one) = '' then
            Continue;
          if n > High(FBoard) then
            Break;
          FBoard[n].Id := ParseArg(one, 0);
          st := StrToIntDef(ParseArg(one, 1), 0);
          case st of
            0: FBoard[n].State := jsQueued;
            1: FBoard[n].State := jsRunning;
            2: FBoard[n].State := jsDone;
          else
            FBoard[n].State := jsCanceled;
          end;
          FBoard[n].WorkMs := StrToIntDef(ParseArg(one, 2), 0);
          FBoard[n].ElapsedMs := StrToIntDef(ParseArg(one, 3), 0);
          FBoard[n].Caption := ParseArg(one, 4);
          FBoard[n].StartedTick := 0;
          Inc(n);
        end;
      FBoardCount := n;
    finally
      GLock.Leave;
    end;
  finally
    rows.Free;
  end;
  // GetTickCount only moves in 15.6 ms steps, so it would report 0 or 16 for a
  // reply that actually took 2 ms. A stopwatch reads the performance counter and
  // tells the truth.
  FLastRtt := PerfTickMs(PerfTick - FPollMark);
  FPollPending := False;
end;

procedure TFormJobClient.PollBoard;
begin
  if (not FLinked) or FPollPending or (FClient = nil) then
    Exit;
  FPollPending := True;
  FPollMark := PerfTick;
  FClient.SendConsoleCmdM('q/board', '', BoardResult);
  // Push it out now instead of at the next tick: one timer hop less on the way
  // there, and the number on the card gets one third smaller.
  PumpTick(nil);
end;
procedure TFormJobClient.ClearResult(Sender: TPeerIO; Result_: SystemString);
begin
  if GLog <> nil then
    GLog.Post('清空回执：' + Result_);
end;

procedure TFormJobClient.CancelResult(Sender: TPeerIO; Result_: SystemString);
begin
  if GLog <> nil then
    GLog.Post('撤回回执：' + Result_);
end;

procedure TFormJobClient.SubmitResult(Sender: TPeerIO; Result_: SystemString);
begin
  // Named method where the Delphi source had a closure; FPC 3.2.2 has none.
  if GLog <> nil then
    GLog.Post('提交回执：' + Result_);
end;

procedure TFormJobClient.BoardResult(Sender: TPeerIO; Result_: SystemString);
begin
  // Kept as a named method: FPC 3.2.2 has no anonymous procedures, and this is
  // the whole callback body.
  ApplyBoard(Result_);
end;

procedure TFormJobClient.RefreshStat;
var
  i, done, ended, queued: Integer;
  jobs: TJobItems;
begin
  jobs := Snapshot;
  // Count what the board says, not what this window remembers sending: a fresh
  // window hooked to a busy board must not show '已派 0 / 已完成 8'.
  FValSub.Caption := IntToStr(Length(jobs));
  done := 0;
  ended := 0;
  for i := 0 to High(jobs) do
    begin
      if jobs[i].State = jsDone then
        Inc(done);
      if jobs[i].State in [jsDone, jsCanceled] then
        Inc(ended);
    end;
  FValDone.Caption := IntToStr(done);
  // A cancel button that only ever answers 'nothing to cancel' teaches the
  // user nothing; grey it out until the board actually holds a queued job.
  queued := 0;
  for i := 0 to High(jobs) do
    if jobs[i].State = jsQueued then
      Inc(queued);
  FBtnCancel.Enabled := FLinked and (queued > 0);
  if FLinked and (FLastRtt > 0) then
    begin
      if FLastRtt < 10 then
        FValRtt.Caption := Format('%.1f ms', [FLastRtt])
      else
        FValRtt.Caption := Format('%.0f ms', [FLastRtt]);
    end
  else
    FValRtt.Caption := '—';

  if FLinked then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已连上 · 板上 %d 个任务，%d 个已结束', [Length(jobs), ended]);
      FState.Font.Color := clOk;
      FStatusLeft.Caption := '1431 · 派活端 · 已连上工作端';
    end
  else if FClient <> nil then
    begin
      FDot.Brush.Color := clWarn;
      FDot.Pen.Color := clWarn;
      FState.Caption := '正在连…';
      FState.Font.Color := clWarn;
      FStatusLeft.Caption := '1431 · 派活端 · 正在连接';
    end
  else
    begin
      FDot.Brush.Color := clIdle;
      FDot.Pen.Color := clIdle;
      FState.Caption := '还没连';
      FState.Font.Color := clInkSoft;
      FStatusLeft.Caption := '1431 · 派活端 · 未连接';
    end;

  // The clock sits in a right-anchored label described by the .dfm; nothing to
  // reposition here.
  FStatusRight.Caption := FmtClock;
end;

procedure TFormJobClient.BtnLinkClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FClient <> nil then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefPort);
  host := Trim(FEdHost.Text);
  if (host = '') or (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '地址或端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  FClient := TPhysicsClient.Create;
  FLog.Post(Format('正在连 %s:%d…', [host, port]));
  if FClient.Connect(host, Word(port)) then
    begin
      FLinked := True;
      FLog.Post('已连上工作端');
      FPaint.Invalidate;
    end
  else
    begin
      FLinked := False;
      FLog.Post('连接失败：对端没应答，先看工作端起没起');
    end;
  FBtnLink.Enabled := False;
  FBtnCut.Enabled := True;
  FBtnSend.Enabled := False;
  FBtnCancel.Enabled := False;
  FBtnClear.Enabled := False;
end;
procedure TFormJobClient.BtnCutClick(Sender: TObject);
begin
  if FClient = nil then
    Exit;
  FLinked := False;
  FPollPending := False;
  FClient.Disconnect;
  DisposeObject(FClient);
  FClient := nil;
  FBtnLink.Enabled := True;
  FBtnCut.Enabled := False;
  FBtnSend.Enabled := False;
  FBtnCancel.Enabled := False;
  FBtnClear.Enabled := False;
  // Drop the board with the link: a frozen picture of a board we are no longer
  // asking looks like the app stopped working.
  GLock.Enter;
  try
    FBoardCount := 0;
  finally
    GLock.Leave;
  end;
  FShownCount := 0;
  FLastRtt := 0;
  FLog.Post('已断开');
  FPaint.Invalidate;
end;

procedure TFormJobClient.BtnSendClick(Sender: TObject);
var
  i, n, lo, hi, work: Integer;
begin
  if not FLinked then
    Exit;
  n := EnsureRange(StrToIntDef(Trim(FEdCount.Text), 8), 1, 12);
  lo := EnsureRange(StrToIntDef(Trim(FEdMin.Text), 600), 100, 20000);
  hi := EnsureRange(StrToIntDef(Trim(FEdMax.Text), 1200), 100, 20000);
  if hi < lo then
    begin
      i := lo;
      lo := hi;
      hi := i;
    end;

  // Number the new batch after whatever is already on the board, so a window
  // that opens on a busy board does not hand out numbers that are taken.
  FSubmitted := Length(Snapshot);
  for i := 1 to n do
    begin
      work := lo + Random(hi - lo + 1);
      FClient.SendConsoleCmdM('q/submit',
        Format('任务 %s|%d', [Format('%.2d', [FSubmitted + i]), work]),
        SubmitResult);
    end;
  Inc(FSubmitted, n);
  FLog.Post(Format('派出 %d 个任务，每个 %d~%d ms', [n, lo, hi]));
end;

procedure TFormJobClient.BtnCancelClick(Sender: TObject);
var
  jobs: TJobItems;
  i: Integer;
  pick: string;
begin
  if not FLinked then
    Exit;
  jobs := Snapshot;
  // Cancel the last one in the queue, not the first: the head is the job most
  // likely to have started already, and 'it is running, cannot take it back'
  // is an honest answer but a poor demo.
  pick := '';
  for i := 0 to High(jobs) do
    if jobs[i].State = jsQueued then
      pick := jobs[i].Id;
  if pick <> '' then
    begin
      FClient.SendConsoleCmdM('q/cancel', pick, CancelResult);
      Exit;
    end;
  FLog.Post('板上没有排队中的任务可撤');
end;

procedure TFormJobClient.BtnClearClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FClient.SendConsoleCmdM('q/clear', '', ClearResult);
  FSubmitted := 0;
  FPaint.Invalidate;
end;

procedure TFormJobClient.PumpTick(Sender: TObject);
begin
  // Kept so the socket is pumped the moment it has something: this is what the
  // send in PollBoard calls to push the request out without waiting a tick.
  if FClient <> nil then
    FClient.Progress;
  // Outbound frames are queued through the RTL synchronize list, so the reply
  // only becomes visible once this pump drains it.
  CheckThreadSynchronize(10);
end;

procedure TFormJobClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  jobs: TJobItems;
begin
  PumpTick(nil);
  FLog.Drain;

  nowTick := GetTickCount;
  if FLinked and (nowTick - FLastPoll >= 100) then
    begin
      FLastPoll := nowTick;
      PollBoard;
    end;

  if nowTick - FLastUiTick >= 100 then
    begin
      FLastUiTick := nowTick;
      if FLinked then
        begin
          FBtnSend.Enabled := True;
          FBtnCancel.Enabled := True;
          FBtnClear.Enabled := True;
          jobs := Snapshot;
          // Repaint when there is something moving, and once more when the board
          // went empty - otherwise the last cards stay on screen after a clear.
          if (Length(jobs) > 0) or (FShownCount <> 0) then
            FPaint.Invalidate;
          FShownCount := Length(jobs);
        end;
      RefreshStat;
    end;
end;

end.
