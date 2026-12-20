unit _1430_JobServerForm;

{ 1430 - remote job queue, work side (server).

  Jobs arrive from the dispatch side as console commands, wait in a queue, run
  at most N at a time, and each finished job keeps its real duration on the
  board. The board is the same three-column drawing the client uses, so both
  windows describe one machine in one language.

  Ordering rule: handlers fired by the transport run on IO threads, so every
  touch of the job list happens under GLock. The UI timer is the only place
  that advances time. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormJobServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardDeskBox: TPanel;
    FCardDeskAccent: TShape;
    FCardDeskTitle: TLabel;
    FCardDeskBody: TPanel;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FCapConc: TLabel;
    FEdConc: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FBtnClear: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardBoardBox: TPanel;
    FCardBoardAccent: TShape;
    FCardBoardTitle: TLabel;
    FCardBoardBody: TPanel;
    FCardFlowBox: TPanel;
    FCardFlowAccent: TShape;
    FCardFlowTitle: TLabel;
    FCardFlowBody: TPanel;
    FCapDone: TLabel;
    FValDone: TLabel;
    FCapAvg: TLabel;
    FValAvg: TLabel;
    FCapPeak: TLabel;
    FValPeak: TLabel;
    FCapNote: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnClearClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastPaint: Cardinal;
    FLastSig: string;
    FRunNow: Integer;

    FJobs: array[0..63] of TJobItem;
    FJobCount: Integer;
    FSeq: Integer;
    FConc: Integer;
    FDoneCount: Integer;
    FSumDoneMs: Int64;
    FPeakRun: Integer;



    FPaint: TPaintBox;
    FBuf: TBitmap;


    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;
    procedure PaintBoard(Sender: TObject);
    procedure Advance(const ANow: Cardinal);
    function Snapshot: string;

    procedure SrvSubmit(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvCancel(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvBoard(Sender: TPeerIO; InData: string; var OutData: string);
    procedure SrvClear(Sender: TPeerIO; InData: string; var OutData: string);

    procedure TimerTick(Sender: TObject);
    procedure PumpTick(Sender: TObject);
    function BoardSig: string;
  public
  end;

var
  FormJobServer: TFormJobServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CDeskH = 150;
  CFlowH = 122;
  CStatusH = 32;
  CDefPort = 10120;
  CDefConc = 3;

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

{ TFormJobServer }

procedure TFormJobServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 远程任务队列 · 工作端（1430）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 900;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 780;




  FPaint := TPaintBox.Create(Self);
  FPaint.Parent := FCardBoardBody;
  FPaint.OnPaint := PaintBoard;
  FPaint.Color := clCardBg;




  GLock := TCriticalSection.Create;
  FJobCount := 0;
  FSeq := 0;
  FDoneCount := 0;
  FSumDoneMs := 0;
  FPeakRun := 0;
  FConc := CDefConc;

  // One timer does both jobs: pump the socket, then move the schedule. 15 ms is
  // as fine as a window timer gets on Windows - asking for 1 ms only pretends.
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 15;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('工作端就绪：等派活端连上来提交任务。');
end;

procedure TFormJobServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  gLog := nil;
  FreeAndNil(FBuf);
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      FSrv.StopService;
      // The probe in D:\Temp\probe disposed a physics server in ~200 ms, so the
      // old "hangs on exit" note was simply wrong and leaked the whole server.
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormJobServer.FormResize(Sender: TObject);
begin
  DoLayout;
  // The board only repaints when something changed, so a resize has to ask for
  // one explicitly or the cards keep the old column width. Guarded because the
  // first resize arrives while the form is still being built.
  if FPaint <> nil then
    FPaint.Invalidate;
end;

procedure TFormJobServer.DoLayout;
var
  W, H, y, cw, logH, logTop, flowTop, boardH, step: Integer;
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

  FCardDeskBox.SetBounds(CMargin, y, cw, CDeskH);
  FitCardPanel(FCardDeskBox, FCardDeskBody);
  FState.Width := FCardDeskBody.ClientWidth - 22;
  FHint.Width := FCardDeskBody.ClientWidth - 22;
  Inc(y, CDeskH + CGap);

  // Reserve the two fixed blocks from the bottom first, then let the board
  // swallow everything in between: the board is the one thing people stare at,
  // so it must be the thing that grows when the window is dragged.
  logH := 128;
  logTop := H - CStatusH - CMargin - logH;
  flowTop := logTop - CGap - CFlowH;

  boardH := flowTop - CGap - y;
  if boardH < 160 then
    boardH := 160;
  FCardBoardBox.SetBounds(CMargin, y, cw, boardH);
  FitCardPanel(FCardBoardBox, FCardBoardBody);
  FPaint.SetBounds(0, 0, FCardBoardBody.ClientWidth, FCardBoardBody.ClientHeight);

  FCardFlowBox.SetBounds(CMargin, flowTop, cw, CFlowH);
  FitCardPanel(FCardFlowBox, FCardFlowBody);
  FCapNote.Width := FCardFlowBody.ClientWidth;
  // Same three-even-columns rule as the dispatch side: numbers spread out so a
  // wide window does not leave two thirds of the card empty.
  step := FCardFlowBody.ClientWidth div 3;
  if step < 200 then
    step := 200;
  FCapDone.Left := 0;
  FValDone.Left := 0;
  FCapAvg.Left := step;
  FValAvg.Left := step;
  FCapPeak.Left := step * 2;
  FValPeak.Left := step * 2;

  FCardLogBox.SetBounds(CMargin, logTop, cw, logH);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormJobServer.PaintBoard(Sender: TObject);
var
  i: Integer;
  jobs: array of TJobItem;
begin
  if FPaint = nil then
    Exit;
  // Paint into an off-screen bitmap and blit once: the board is repainted
  // several times a second, and drawing straight to the screen lets the eye
  // catch half-finished frames.
  if FBuf = nil then
    FBuf := TBitmap.Create;
  if (FBuf.Width <> FPaint.ClientWidth) or (FBuf.Height <> FPaint.ClientHeight) then
    begin
      FBuf.Width := FPaint.ClientWidth;
      FBuf.Height := FPaint.ClientHeight;
    end;
  FBuf.Canvas.Brush.Color := clCardBg;
  FBuf.Canvas.FillRect(Rect(0, 0, FBuf.Width, FBuf.Height));

  SetLength(jobs, 0);
  GLock.Enter;
  try
    SetLength(jobs, FJobCount);
    for i := 0 to FJobCount - 1 do
      jobs[i] := FJobs[i];
  finally
    GLock.Leave;
  end;

  DrawKanban(FBuf.Canvas, Rect(0, 0, FBuf.Width, FBuf.Height),
    jobs, GetTickCount, '派活端连上来以后，任务会从左边一路挪到右边');
  FPaint.Canvas.Draw(0, 0, FBuf);
end;

function TFormJobServer.Snapshot: string;
var
  i: Integer;
  sb: TStringBuilder;
begin
  // Guarded by the caller: this reads the live job list.
  sb := TStringBuilder.Create;
  try
    for i := 0 to FJobCount - 1 do
      begin
        if i > 0 then
          sb.Append(';');
        sb.Append(FJobs[i].Id).Append('|')
          .Append(IntToStr(Ord(FJobs[i].State))).Append('|')
          .Append(IntToStr(FJobs[i].WorkMs)).Append('|')
          .Append(IntToStr(FJobs[i].ElapsedMs)).Append('|')
          .Append(FJobs[i].Caption);
      end;
    Result := sb.ToString;
  finally
    sb.Free;
  end;
end;

procedure TFormJobServer.SrvSubmit(Sender: TPeerIO; InData: string;
  var OutData: string);
var
  cap, work, id: string;
  n: Integer;
begin
  cap := ParseArg(InData, 0);
  work := ParseArg(InData, 1);
  if cap = '' then
    cap := '任务';
  n := StrToIntDef(work, 800);
  n := EnsureRange(n, 100, 20000);

  GLock.Enter;
  try
    if FJobCount >= Length(FJobs) then
      begin
        OutData := 'full|板子满了，先清空';
        Exit;
      end;
    Inc(FSeq);
    id := 'J' + IntToStr(FSeq);
    FJobs[FJobCount].Id := id;
    FJobs[FJobCount].Caption := cap;
    FJobs[FJobCount].WorkMs := n;
    FJobs[FJobCount].ElapsedMs := 0;
    FJobs[FJobCount].State := jsQueued;
    FJobs[FJobCount].StartedTick := 0;
    Inc(FJobCount);
    OutData := 'ok|' + id;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post(Format('收到任务 %s（%d ms），来自 %s', [id, n, Sender.GetPeerIP]));
end;

procedure TFormJobServer.SrvCancel(Sender: TPeerIO; InData: string;
  var OutData: string);
var
  i: Integer;
  id: string;
begin
  id := Trim(InData);
  OutData := 'no|没找到这个任务';
  GLock.Enter;
  try
    for i := 0 to FJobCount - 1 do
      if FJobs[i].Id = id then
        begin
          if FJobs[i].State = jsQueued then
            begin
              FJobs[i].State := jsCanceled;
              OutData := 'ok|' + id;
            end
          else if FJobs[i].State = jsRunning then
            OutData := 'busy|已经在跑了，撤不回来'
          else
            OutData := 'late|这个任务已经结束了';
          Break;
        end;
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post('撤回请求 ' + id + ' → ' + OutData);
end;

procedure TFormJobServer.SrvBoard(Sender: TPeerIO; InData: string;
  var OutData: string);
begin
  GLock.Enter;
  try
    OutData := Snapshot;
  finally
    GLock.Leave;
  end;
end;

procedure TFormJobServer.SrvClear(Sender: TPeerIO; InData: string;
  var OutData: string);
var
  i, running: Integer;
begin
  GLock.Enter;
  try
    running := 0;
    for i := 0 to FJobCount - 1 do
      if FJobs[i].State = jsRunning then
        Inc(running);
    if running > 0 then
      begin
        OutData := 'busy|还有任务在跑，等它们结束再清';
        Exit;
      end;
    FJobCount := 0;
    FDoneCount := 0;
    FSumDoneMs := 0;
    FPeakRun := 0;
    FSeq := 0;
    OutData := 'ok|板子已清空';
  finally
    GLock.Leave;
  end;
  if GLog <> nil then
    GLog.Post('板子被派活端清空');
end;

procedure TFormJobServer.Advance(const ANow: Cardinal);
var
  i, running: Integer;
begin
  GLock.Enter;
  try
    running := 0;
    for i := 0 to FJobCount - 1 do
      if FJobs[i].State = jsRunning then
        begin
          FJobs[i].ElapsedMs := Integer(ANow - FJobs[i].StartedTick);
          if FJobs[i].ElapsedMs >= FJobs[i].WorkMs then
            begin
              FJobs[i].ElapsedMs := Integer(ANow - FJobs[i].StartedTick);
              FJobs[i].State := jsDone;
              Inc(FDoneCount);
              Inc(FSumDoneMs, FJobs[i].ElapsedMs);
              if GLog <> nil then
                GLog.Post(Format('%s 完成，用时 %d ms', [FJobs[i].Id, FJobs[i].ElapsedMs]));
            end
          else
            Inc(running);
        end;

    // Fill the free slots in submission order: a queue is fair only if it is
    // drained front to back.
    for i := 0 to FJobCount - 1 do
      begin
        if running >= FConc then
          Break;
        if FJobs[i].State = jsQueued then
          begin
            FJobs[i].State := jsRunning;
            FJobs[i].StartedTick := ANow;
            FJobs[i].ElapsedMs := 0;
            Inc(running);
            if GLog <> nil then
              GLog.Post(Format('%s 开始执行（%d ms）', [FJobs[i].Id, FJobs[i].WorkMs]));
          end;
      end;

    if running > FPeakRun then
      FPeakRun := running;
  finally
    GLock.Leave;
  end;
end;

procedure TFormJobServer.RefreshStat;
var
  done, peak, run, wait, ended: Integer;
  avg: string;
  sum: Int64;
begin
  GLock.Enter;
  try
    done := FDoneCount;
    peak := FPeakRun;
    sum := FSumDoneMs;
    run := 0;
    wait := 0;
    ended := 0;
    begin
      var i: Integer;
      for i := 0 to FJobCount - 1 do
        case FJobs[i].State of
          jsRunning: Inc(run);
          jsQueued: Inc(wait);
          jsDone, jsCanceled: Inc(ended);
        end;
    end;
  finally
    GLock.Leave;
  end;

  FRunNow := run;
  FValDone.Caption := IntToStr(done);
  FValPeak.Caption := IntToStr(peak);
  if done > 0 then
    avg := Format('%.0f ms', [sum / done])
  else
    avg := '—';
  FValAvg.Caption := avg;

  if FRunning then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('在听 · 执行 %d / 排队 %d / 已结束 %d', [run, wait, ended]);
      FState.Font.Color := clOk;
      FStatusLeft.Caption := Format('1430 · 工作端 · 在听，并发上限 %d', [FConc]);
    end
  else
    begin
      FDot.Brush.Color := clIdle;
      FDot.Pen.Color := clIdle;
      FStatusLeft.Caption := '1430 · 工作端 · 未启动';
    end;
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
  // Clearing the board is refused while a job is still running, so say so with
  // the button rather than with a log line nobody reads in time.
  FBtnClear.Enabled := FRunning and (run = 0);
end;

procedure TFormJobServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Refuse a typo instead of binding 10120 behind a box that shows garbage.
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
  FConc := EnsureRange(StrToIntDef(Trim(FEdConc.Text), CDefConc), 1, 8);
  FEdConc.Text := IntToStr(FConc);

  FSrv := TPhysicsServer.Create;
  // QuietMode stays off: the socket needs its own pump, otherwise every reply
  // waits for this window's 30 ms timer.
  FSrv.RegisterConsole('q/submit').OnExecute := SrvSubmit;
  FSrv.RegisterConsole('q/cancel').OnExecute := SrvCancel;
  FSrv.RegisterConsole('q/board').OnExecute := SrvBoard;
  FSrv.RegisterConsole('q/clear').OnExecute := SrvClear;
  if not FSrv.StartService('0.0.0.0', Word(port)) then
    begin
      FState.Caption := '启动失败，端口可能被占用';
      FState.Font.Color := clBad;
      FLog.Post('启动失败：端口 ' + IntToStr(port));
      DisposeObject(FSrv);
      FSrv := nil;
      Exit;
    end;

  FRunning := True;
  // 停止 shipped disabled and nothing enabled it, so a running queue could not
  // be stopped without closing the window.
  FEdPort.Enabled := False;
  FEdConc.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FState.Caption := Format('在听 0.0.0.0:%d，同时执行 %d 个', [port, FConc]);
  FState.Font.Color := clOk;
  RefreshStat;
  FLog.Post(Format('服务已起：端口 %d，并发 %d，四个命令就绪', [port, FConc]));
end;

procedure TFormJobServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  if FSrv <> nil then
    begin
      FSrv.StopService;
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FRunning := False;
  FEdPort.Enabled := True;
  FEdConc.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('服务已停止');
end;

procedure TFormJobServer.BtnClearClick(Sender: TObject);
var
  i, running: Integer;
begin
  GLock.Enter;
  try
    running := 0;
    for i := 0 to FJobCount - 1 do
      if FJobs[i].State = jsRunning then
        Inc(running);
    if running > 0 then
      begin
        FLog.Post('还有任务在跑，先等它们结束');
        Exit;
      end;
    FJobCount := 0;
    FDoneCount := 0;
    FSumDoneMs := 0;
    FPeakRun := 0;
    FSeq := 0;
  finally
    GLock.Leave;
  end;
  FLog.Post('板子已清空');
  FPaint.Invalidate;
end;

function TFormJobServer.BoardSig: string;
var
  i: Integer;
  sb: TStringBuilder;
begin
  sb := TStringBuilder.Create;
  try
    GLock.Enter;
    try
      for i := 0 to FJobCount - 1 do
        sb.Append(Char(Ord('0') + Ord(FJobs[i].State)));
    finally
      GLock.Leave;
    end;
    Result := sb.ToString;
  finally
    sb.Free;
  end;
end;

procedure TFormJobServer.PumpTick(Sender: TObject);
begin
  // Socket only: this is called from the timer before any counting or painting,
  // and from the command handlers right after they queue a reply.
  if FSrv <> nil then
    FSrv.Progress;
end;

procedure TFormJobServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  sig: string;
  moved, ticking: Boolean;
begin
  PumpTick(nil);
  FLog.Drain;

  nowTick := GetTickCount;
  if not FRunning then
    Exit;

  // Advance first, then refresh the numbers, then repaint: the strip and the
  // board must never tell two different stories in the same frame.
  Advance(nowTick);
  sig := BoardSig;
  moved := sig <> FLastSig;
  ticking := FRunNow > 0;
  if moved or (ticking and (nowTick - FLastPaint >= 60)) then
    begin
      FLastSig := sig;
      FLastPaint := nowTick;
      RefreshStat;
      FPaint.Invalidate;
    end;
end;

end.
