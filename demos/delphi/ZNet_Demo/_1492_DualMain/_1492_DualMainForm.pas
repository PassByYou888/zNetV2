unit _1492_DualMainForm;

{ 1492 - one process, two main threads.

  Thread 1 is the RTL boot thread and owns the VCL message loop. Thread 2 is a
  simulated main thread created by Begin_Simulator_Main_Thread: while it runs it
  becomes Z.Core's Main_Thread, so every soft-sync queue, every timer post and
  every TCompute.Sync target belongs to it instead of to the RTL.

  Everything ZNet - listener, client, command handler, reply callbacks - is
  created inside thread 2 and pumped by thread 2. Thread 1 never calls Progress
  on those objects; it only reads TInterlocked counters and paints them. That is
  why the UI heartbeat keeps its beat while thread 2 pushes a few thousand round
  trips through loopback.

  Two rules this page is built around:
    1. A second main thread is not a worker thread. It owns a sync queue, so it
       must pump Check_Soft_Thread_Synchronize itself; nothing else will.
    2. Objects created in thread 2 are stopped and freed in thread 2. The UI
       only raises a flag - calling StopService from the message loop would
       touch another thread's sockets while it is still using them.

  Refresh of Z:\ZNetDemo\Examples\146_C4_work_in_thread, which proved the same
  model on the console with C4 underneath. }

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.MMSystem,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket,
  _1400_Kit;

type
  TFormDualMain = class(TForm)
    // Every control the .dfm describes has to be declared in this published part
    // of the class. The streaming system only binds controls it can see there: a
    // field left in `private` loads as nil while the window still looks perfect,
    // and the first RefreshStat then dies with "Read of address 000002C4". The
    // click handlers live here for the same reason - an unpublished method makes
    // the form abort with "Property OnClick does not exist".
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;

    FCardThreads: TPanel;
    FDot1: TShape;
    FDot2: TShape;
    FLbT1: TLabel;
    FLbT2: TLabel;
    FLbIds: TLabel;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FHint1: TLabel;

    FCardNet: TPanel;
    FCapListen: TLabel;
    FValListen: TLabel;
    FCapLink: TLabel;
    FValLink: TLabel;
    FCapDone: TLabel;
    FValDone: TLabel;
    FCapFlight: TLabel;
    FValFlight: TLabel;
    FCapAvg: TLabel;
    FValAvg: TLabel;
    FCapMax: TLabel;
    FValMax: TLabel;
    FBtnPing: TButton;
    FBtnStress: TButton;
    FHint2: TLabel;

    FCardBeat: TPanel;
    FCapBeat: TLabel;
    FValBeat: TLabel;
    FCapBeatAvg: TLabel;
    FValBeatAvg: TLabel;
    FCapBeatMax: TLabel;
    FValBeatMax: TLabel;
    FBtnBeatReset: TButton;
    FHint3: TLabel;

    FCardLog: TPanel;
    FMemo: TMemo;

    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnPingClick(Sender: TObject);
    procedure BtnStressClick(Sender: TObject);
    procedure BtnBeatResetClick(Sender: TObject);
  private
    FTimer: TTimer;
    FLastUiTick: Int64;
    FLog: TLogPump;

    // Heartbeat of the UI thread: if ZNet ever ran on this thread, the gap
    // between two beats would jump to hundreds of milliseconds. Timestamps are
    // performance-counter ticks (microsecond sums) because the nominal period is
    // 30ms and GetTickCount steps in 15/16ms -- too coarse to see a stall of
    // two or three ticks, which is exactly the size we are watching for.
    FLastBeat: Int64;
    FBeats: Integer;
    FBeatSum: Int64;
    FBeatMax: Int64;

    procedure RefreshStat;
    procedure TimerTick(Sender: TObject);
    procedure StartPings(const ACount: Integer);
    // Server console handlers are method pointers, so this one must be a method.
    procedure SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
    // Client reply callbacks are anonymous-method types; this body neither reads
    // nor writes a VCL control, because it runs in thread 2.
    procedure OnEchoBody(Sender: TPeerIO; Result_: string);
    procedure PumpPings(cli: TZNet_Client);
  public
  end;

var
  FormDualMain: TFormDualMain;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CCard1H = 208;
  CCard2H = 204;
  CCard3H = 156;
  CStatusH = 32;
  CPortBase = 10952;
  // Eight commands in flight keeps the pipe busy without measuring nothing but
  // the send queue; a bigger burst inflates the figure we report as a round trip.
  CBurst = 8;
  CRttSlots = 8;
  CBeatWarnMs = 250;

type
  TDualState = (dsIdle, dsStarting, dsRunning, dsFailed, dsStopped);

var
  // Thread 2 owns the objects; these integers are the only things it shares
  // with the UI, and every reader goes through TInterlocked.
  GStop: Integer = 0;
  GState: Integer = Ord(dsIdle);
  GTid2: Cardinal = 0;
  GStarted: Cardinal = 0;
  GPort: Word = CPortBase;
  GLinkState: Integer = 0; // 0 not yet, 1 connected, -1 refused
  GListening: Integer = 0;
  GConnected: Integer = 0;
  GPingGoal: Integer = 0;
  GPingIssued: Integer = 0;
  GPingDone: Integer = 0;
  GPingInflight: Integer = 0;
  // Round trips are recorded in microseconds from the performance counter, not in
  // GetTickCount milliseconds: GetTickCount on this machine steps in 15/16ms, so
  // a real 0.6ms round trip either reads 0 or 16 and the whole card becomes
  // decoration. TStopwatch.GetTimeStamp is free-running and does not roll over.
  GPingRttSum: Int64 = 0;
  GPingRttLast: Int64 = 0;
  GPingRttMax: Int64 = 0;
  // The floor of the distribution. The average alone cannot tell "everything is
  // slow" from "a few outliers", and the floor is what the transport really costs.
  GPingRttMin: Int64 = 0;
  GPingBegin: Int64 = 0;
  GPingFinish: Int64 = 0;
  GLastReply: Int64 = 0;
  GStallWarned: Integer = 0;
  // Replies that spent more than 100ms in the pipe. One of them says the OS
  // scheduler stole a slice; many say the transport is really queueing, and the
  // finish line has to tell the reader which of the two happened.
  GPingSlow: Int64 = 0;
  // Written and read only by thread 2 (its issue loop and its own reply path).
  GSendTs: array[0..CRttSlots - 1] of Int64;
  GLog: TLogPump = nil;

function YesNo(const B: Boolean; const AYes, ANo: string): string;
begin
  if B then
    Result := AYes
  else
    Result := ANo;
end;

function TickPassed(ADeadline: Cardinal): Boolean;
begin
  // Wrap-safe: GetTickCount rolls over every 49.7 days.
  Result := (GetTickCount - ADeadline) < $80000000;
end;

function ParseSeq(const S: string): Integer;
var
  i: Integer;
begin
  Result := -1;
  i := LastDelimiter('-', S);
  if i > 0 then
    Result := StrToIntDef(Copy(S, i + 1, MaxInt), -1);
end;

procedure PostLine(const S: string);
begin
  if GLog <> nil then
    GLog.Post(S);
end;


{ ---- entry point of the simulated main thread ---- }
/// Begin_Simulator_Main_Thread hands us a fresh thread with its own sync queue,
/// and Z's Main_Thread points here until this procedure returns.
procedure SecondMain;
var
  // TPhysicsServer / TPhysicsClient are the CrossSocket-backed subclasses. The
  // bare TZNet_Server has no physics backend and StartService always fails.
  srv: TPhysicsServer;
  cli: TZNet_Client_CrossSocket;
  deadline: Cardinal;
  lastSay: Cardinal;
  attempt: Integer;
  ok: Boolean;
  leftOver: Integer;
begin
  srv := nil;
  cli := nil;
  // Windows wakes a Sleep(1) on the default 15.6ms tick, and this loop sleeps
  // once per pump. A round trip needs three or four pumps, so the tick alone
  // would add tens of milliseconds to every reading the page reports. Ask for
  // 1ms scheduling for as long as thread 2 lives; timeEndPeriod is in the
  // finally below, so the machine goes back to normal when the demo stops.
  timeBeginPeriod(1);
  TInterlocked.Exchange(GTid2, GetCurrentThreadId);
  TInterlocked.Exchange(GState, Ord(dsStarting));
  PostLine(Format('线程 2：启动，TID=%d，Z.Main_Thread_ID 现在指向这里',
    [GetCurrentThreadId]));
  try
   try
    srv := TPhysicsServer.Create;
    srv.RegisterConsole('dual/echo').OnExecute := FormDualMain.SrvEcho;
    ok := False;
    for attempt := 0 to 2 do
      begin
        GPort := CPortBase + attempt;
        if srv.StartService('127.0.0.1', GPort) then
          begin
            ok := True;
            Break;
          end;
        // Say why the port on screen is not 10952. Letting the number change in
        // silence makes the page look like it picked a port at random; in truth
        // another copy of this demo is sitting on the previous one.
        if attempt < 2 then
          PostLine(Format('线程 2：127.0.0.1:%d 起不来（同机多半已有一个实例），试下一个',
            [GPort]));
      end;
    if not ok then
      begin
        TInterlocked.Exchange(GState, Ord(dsFailed));
        PostLine(Format('线程 2：%d..%d 都起不来（端口被占用或后端未挂上）',
          [CPortBase, CPortBase + 2]));
        Exit;
      end;
    TInterlocked.Exchange(GListening, 1);
    PostLine(Format('线程 2：服务端已监听 127.0.0.1:%d', [GPort]));

    PostLine('线程 2：创建 CrossSocket 客户端对象');
    cli := TZNet_Client_CrossSocket.Create;
    TInterlocked.Exchange(GLinkState, 0);
    // Start the handshake asynchronously, then finish it by polling.
    //
    // The completion callback is not delivered on this build: measured here with
    // the socket already Established, the callback never ran and the page declared
    // a timeout over a perfectly good listener. 1431 and the notes in 1428 show the
    // same silence. Polling cli.Connected costs nothing and keeps the promise the
    // callback was supposed to keep - the callback is kept below so the page still
    // works wherever the async result really is delivered.
    PostLine('线程 2：发起异步连接 127.0.0.1:' + IntToStr(GPort));
    cli.AsyncConnectP('127.0.0.1', GPort,
      procedure(const State: Boolean)
      begin
        if State then
          TInterlocked.Exchange(GLinkState, 1)
        else
          TInterlocked.Exchange(GLinkState, -1);
      end);
    PostLine(Format('线程 2：AsyncConnectP 已返回，LinkState=%d',
      [TInterlocked.CompareExchange(GLinkState, 0, 0)]));

    // Drive both ends from this thread only. The listener owns its physics
    // thread, but the handshake needs Progress from the thread that started it.
    deadline := GetTickCount + 6000;
    lastSay := 0;
    while (TInterlocked.CompareExchange(GLinkState, 0, 0) = 0) and
      (TInterlocked.CompareExchange(GStop, 0, 0) = 0) and
      not TickPassed(deadline) do
      begin
        srv.Progress;
        cli.Progress;
        if cli.Connected then
          TInterlocked.Exchange(GLinkState, 1);
        // No timeout: drain this thread's sync queue once and return. Passing a
        // number here does NOT mean milliseconds - Check_Synchronize spins until
        // GetTimeTick advances past it and sleeps 1ms per round, and this machine
        // ticks in 15.6ms steps. One call with (1) therefore cost a full 15.6ms,
        // which is where every "31ms round trip" in the first build came from.
        Check_Soft_Thread_Synchronize;
        // One line per second while the handshake is on the wire: without it the
        // page only shows a stopped clock and nobody can tell "pumping, not yet
        // connected" from "thread died in the middle of the call".
        if (GetTickCount - lastSay) >= 1000 then
          begin
            lastSay := GetTickCount;
            PostLine(Format('线程 2：等连接 %d ms，LinkState=%d，Connected=%s，RemoteInited=%s，服务端连接数=%d',
              [GetTickCount - (deadline - 6000),
              TInterlocked.CompareExchange(GLinkState, 0, 0),
              YesNo(cli.Connected, 'True', 'False'),
              YesNo(cli.RemoteInited, 'True', 'False'),
              srv.PeerIO_HashPool.Num]));
          end;
        TCompute.Sleep(1);
      end;

    if TInterlocked.CompareExchange(GLinkState, 0, 0) <> 1 then
      begin
        TInterlocked.Exchange(GState, Ord(dsFailed));
        if TInterlocked.CompareExchange(GStop, 0, 0) <> 0 then
          PostLine('线程 2：连接途中收到停止标志，收尾')
        else
          PostLine('线程 2：客户端没连上（6 秒内既无回调也没到已连接）');
        Exit;
      end;

    TInterlocked.Exchange(GConnected, 1);
    GStarted := GetTickCount;
    TInterlocked.Exchange(GState, Ord(dsRunning));
    PostLine('线程 2：客户端已连上，从这一行起所有收发都在本线程内完成');

    while TInterlocked.CompareExchange(GStop, 0, 0) = 0 do
      begin
        srv.Progress;
        cli.Progress;
        FormDualMain.PumpPings(cli);
        // Same reason as in the connect pump: no argument, one drain, no wait.
        // Nobody else will pump this thread's soft-sync queue.
        Check_Soft_Thread_Synchronize;
        // Yield instead of sleeping while a batch is outstanding; a 1ms sleep
        // here would put the scheduler tick inside every round trip.
        if TInterlocked.CompareExchange(GPingInflight, 0, 0) > 0 then
          TCompute.Sleep(0)
        else
          TCompute.Sleep(1);
      end;

    PostLine('线程 2：收到停止标志，自己关连接、关监听');
   except
    on E: Exception do
      begin
        TInterlocked.Exchange(GState, Ord(dsFailed));
        PostLine('线程 2：异常中断 ' + E.ClassName + '：' + E.Message);
      end;
   end;
  finally
    GPingGoal := 0;
    // Commands still outstanding when the plug is pulled never get a reply: the
    // socket goes away and their callbacks will never fire. Zeroing this counter
    // is not cosmetic -- StartPings refuses to start while anything is in
    // flight, so a stale 8 would lock the page out of every later run. The line
    // below says outright that they were abandoned, instead of letting the page
    // keep claiming they are still travelling.
    leftOver := TInterlocked.Exchange(GPingInflight, 0);
    if cli <> nil then
      begin
        if cli.Connected then
          cli.Disconnect;
        DisposeObject(cli);
      end;
    if srv <> nil then
      begin
        srv.StopService;
        DisposeObject(srv);
      end;
    TInterlocked.Exchange(GListening, 0);
    TInterlocked.Exchange(GConnected, 0);
    TInterlocked.Exchange(GState, Ord(dsStopped));
    if leftOver > 0 then
      PostLine(Format('线程 2：停止时还有 %d 条在途命令，随连接一起作废（不会再有回执）',
        [leftOver]));
    PostLine('线程 2：监听、连接、回执全部已释放，线程退出');
    timeEndPeriod(1);
  end;
end;

{ ---- form ---- }

procedure TFormDualMain.FormCreate(Sender: TObject);
begin
  // The window, the four cards and every label inside them come from the .dfm.
  // This body only wires what cannot be described there: the log pump, which
  // needs the memo it drains into, and the heartbeat timer.
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;

  // DoubleBuffered keeps the 30ms beat from repainting four cards into a flicker.
  FCardThreads.DoubleBuffered := True;
  FCardNet.DoubleBuffered := True;
  FCardBeat.DoubleBuffered := True;
  FCardLog.DoubleBuffered := True;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FLastBeat := TStopwatch.GetTimeStamp;
  FLog.Post(Format('线程 1（UI）：TID=%d，RTL 消息循环已就绪', [GetCurrentThreadId]));
  FLog.Post('点「启动第二个主线程」：它的创建、监听、连接、收发都发生在那个线程里。');
  RefreshStat;
end;

procedure TFormDualMain.FormDestroy(Sender: TObject);
var
  wait: Cardinal;
  st: Integer;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
  // Ask thread 2 to leave and give it time to free its own objects; pulling the
  // sockets out from under it would be the classic cross-thread shutdown race.
  TInterlocked.Exchange(GStop, 1);
  wait := GetTickCount + 4000;
  st := TInterlocked.CompareExchange(GState, 0, 0);
  while (st <> Ord(dsStopped)) and (st <> Ord(dsIdle)) and not TickPassed(wait) do
    begin
      Application.ProcessMessages;
      TCompute.Sleep(10);
      st := TInterlocked.CompareExchange(GState, 0, 0);
    end;
  gLog := nil;
  FreeAndNil(FLog);
end;

procedure TFormDualMain.RefreshStat;
var
  st: Integer;
  done, goal, inflight: Integer;
  tid2: Cardinal;
  up: Double;
  split: Boolean;
begin
  st := TInterlocked.CompareExchange(GState, 0, 0);

  FLbT1.Caption := Format('线程 1 · RTL 引导线程 / UI：TID %d · 消息循环在跑',
    [GetCurrentThreadId]);

  tid2 := GTid2;
  case TDualState(st) of
    dsIdle:
      begin
        FLbT2.Caption := '线程 2 · Z 模拟主线程：未启动';
        FLbT2.Font.Color := clInkSoft;
        FDot2.Brush.Color := clIdle;
        FDot2.Pen.Color := clIdle;
      end;
    dsStarting:
      begin
        FLbT2.Caption := Format('线程 2 · 正在建监听与连接：TID %d', [tid2]);
        FLbT2.Font.Color := clWarn;
        FDot2.Brush.Color := clWarn;
        FDot2.Pen.Color := clWarn;
      end;
    dsRunning:
      begin
        up := (GetTickCount - GStarted) / 1000;
        FLbT2.Caption := Format('线程 2 · 运行中：TID %d · 已运行 %.1f s', [tid2, up]);
        FLbT2.Font.Color := clOk;
        FDot2.Brush.Color := clOk;
        FDot2.Pen.Color := clOk;
      end;
    dsFailed:
      begin
        FLbT2.Caption := '线程 2 · 启动失败，原因见下方日志';
        FLbT2.Font.Color := clBad;
        FDot2.Brush.Color := clBad;
        FDot2.Pen.Color := clBad;
      end;
    dsStopped:
      begin
        FLbT2.Caption := Format('线程 2 · 已结束（旧 TID %d 已回收）', [tid2]);
        FLbT2.Font.Color := clInkFaint;
        FDot2.Brush.Color := clIdle;
        FDot2.Pen.Color := clIdle;
      end;
  end;

  // Ping buttons follow the thread state, so they can never be pressed against
  // a client that belongs to an exited thread.
  FBtnPing.Enabled := TDualState(st) = dsRunning;
  FBtnStress.Enabled := TDualState(st) = dsRunning;

  // The point of the whole page: while thread 2 runs, Z's main thread id moves
  // and the RTL's does not.
  split := Main_Thread_ID <> System.MainThreadID;
  FLbIds.Caption := Format('Z.Main_Thread_ID = %d    System.MainThreadID = %d    %s',
    [Main_Thread_ID, System.MainThreadID,
    YesNo(split, '两个主线程已经分开', '两个 ID 相同：还只有一个主线程')]);
  if split then
    FLbIds.Font.Color := clOk
  else
    FLbIds.Font.Color := clInkFaint;

  FValListen.Caption := YesNo(TInterlocked.CompareExchange(GListening, 0, 0) = 1,
    ':' + IntToStr(GPort), '-');
  FValLink.Caption := YesNo(TInterlocked.CompareExchange(GConnected, 0, 0) = 1,
    '已连接', '-');

  done := TInterlocked.CompareExchange(GPingDone, 0, 0);
  goal := TInterlocked.CompareExchange(GPingGoal, 0, 0);
  inflight := TInterlocked.CompareExchange(GPingInflight, 0, 0);
  // The goal lives in the button and in the log, not in this figure: "20000 /
  // 20000" at 20pt is wider than its 150px column and bled into "在途". The
  // climbing count is the progress; the label stays fixed and short.
  if done > 0 then
    FValDone.Caption := Format('%d 次', [done])
  else
    FValDone.Caption := '0';
  FValFlight.Caption := IntToStr(inflight);
  if done > 0 then
    begin
      // Stored in microseconds, shown in milliseconds with two decimals: at this
  // latency one decimal would round every figure to "0.0 ms".
  FValAvg.Caption := Format('%.2f ms',
        [TInterlocked.CompareExchange(GPingRttSum, 0, 0) / done / 1000]);
      FValMax.Caption := Format('%.2f ms',
        [TInterlocked.CompareExchange(GPingRttMax, 0, 0) / 1000]);
    end
  else
    begin
      FValAvg.Caption := '-';
      FValMax.Caption := '-';
    end;

  FValBeat.Caption := IntToStr(FBeats);
  if FBeats > 0 then
    begin
      // Same unit story as the round trips: microseconds stored, ms shown.
      FValBeatAvg.Caption := Format('%.1f ms', [FBeatSum / FBeats / 1000]);
      FValBeatMax.Caption := Format('%.1f ms', [FBeatMax / 1000]);
      if FBeatMax >= Int64(CBeatWarnMs) * 1000 then
        FValBeatMax.Font.Color := clBad
      else
        FValBeatMax.Font.Color := clInk;
    end
  else
    begin
      FValBeatAvg.Caption := '- ms';
      FValBeatMax.Caption := '- ms';
    end;

  FStatusRight.Caption := FmtClock;
end;

procedure TFormDualMain.TimerTick(Sender: TObject);
var
  now, gap: Int64;
  st, inflight: Integer;
begin
  now := TStopwatch.GetTimeStamp;

  // CrossSocket posts its inbound packets through the RTL sync queue, which may
  // only be drained from the main thread - so this timer is the one that does
  // it, while the worker keeps pumping the sockets themselves.
  CheckSynchronize;

  // Drain the staging list: Post is thread safe, only this call may touch the
  // memo, and without it the log card stays empty forever.
  if FLog <> nil then
    FLog.Drain;

  // Heartbeat: measure this thread's own cadence, not the network. Stored in
  // microseconds so a 30ms period keeps two meaningful decimals.
  gap := Int64(now - FLastBeat) * 1000000 div TStopwatch.Frequency;
  if gap > 0 then
    begin
      Inc(FBeats);
      Inc(FBeatSum, gap);
      if gap > FBeatMax then
        FBeatMax := gap;
    end;
  FLastBeat := now;

  // The UI never calls Progress on thread 2's objects; it only watches them.
  st := TInterlocked.CompareExchange(GState, 0, 0);
  inflight := TInterlocked.CompareExchange(GPingInflight, 0, 0);
  if (st = Ord(dsRunning)) and (inflight > 0) and (GLastReply <> 0) and
    ((now - GLastReply) * 1000 div TStopwatch.Frequency > 5000) and
    (TInterlocked.CompareExchange(GStallWarned, 0, 0) = 0) then
    begin
      TInterlocked.Exchange(GStallWarned, 1);
      PostLine(Format('看门狗：%d 条在途超过 5 秒没回，网络可能断了', [inflight]));
    end;

  // One line when a batch finishes: wall time, then the shape of the
  // distribution. The three numbers together say whether the cost is the
  // transport floor (min) or a handful of slow ticks (max >> min).
  if (TInterlocked.CompareExchange(GPingGoal, 0, 0) > 0) and
    (TInterlocked.CompareExchange(GPingDone, 0, 0) >=
    TInterlocked.CompareExchange(GPingGoal, 0, 0)) and (GPingFinish = 0) and
    (GPingBegin <> 0) then
    begin
      GPingFinish := now;
      // QPC ticks to milliseconds, then to seconds with three decimals: a batch
      // now finishes in tens of milliseconds and "%.2f s" would print 0.05 or
      // 0.04 depending on rounding alone.
      PostLine(Format('线程 1：读线程 2 的计数器 —— %d 次跑完，用时 %.3f s，往返 最快 %.2f / 平均 %.2f / 最慢 %.2f ms',
        [TInterlocked.CompareExchange(GPingDone, 0, 0),
        Int64(now - GPingBegin) * 1000 / TStopwatch.Frequency / 1000,
        TInterlocked.CompareExchange(GPingRttMin, 0, 0) / 1000,
        TInterlocked.CompareExchange(GPingRttSum, 0, 0) /
        TInterlocked.CompareExchange(GPingDone, 0, 0) / 1000,
        TInterlocked.CompareExchange(GPingRttMax, 0, 0) / 1000]));
      // Its own line on purpose: appended to the line above it ran past the memo
      // width in a 1040 window and was silently cut, and an all-quiet run should
      // not advertise an empty bucket. One 1s spike must be named, otherwise the
      // reader is left wondering why the max is 500x the average.
      if TInterlocked.CompareExchange(GPingSlow, 0, 0) > 0 then
        PostLine(Format('　　其中 %d 条超过 100ms：最慢那条就是它们之一',
          [TInterlocked.CompareExchange(GPingSlow, 0, 0)]));
    end;

  if (Int64(now - FLastUiTick) * 1000000 div TStopwatch.Frequency) >= 150000 then
    begin
      FLastUiTick := now;
      RefreshStat;
    end;
end;

procedure TFormDualMain.BtnStartClick(Sender: TObject);
var
  st: Integer;
begin
  st := TInterlocked.CompareExchange(GState, 0, 0);
  if (st = Ord(dsStarting)) or (st = Ord(dsRunning)) then
    begin
      PostLine('线程 2 已经在跑，不用再启动一次');
      Exit;
    end;

  TInterlocked.Exchange(GStop, 0);
  TInterlocked.Exchange(GState, Ord(dsStarting));
  TInterlocked.Exchange(GTid2, 0);
  TInterlocked.Exchange(GListening, 0);
  TInterlocked.Exchange(GConnected, 0);
  TInterlocked.Exchange(GLinkState, 0);
  TInterlocked.Exchange(GPingGoal, 0);
  TInterlocked.Exchange(GPingIssued, 0);
  TInterlocked.Exchange(GPingDone, 0);
  TInterlocked.Exchange(GPingInflight, 0);
  TInterlocked.Exchange(GPingRttSum, 0);
  TInterlocked.Exchange(GPingRttMax, 0);
  TInterlocked.Exchange(GPingRttMin, 0);
  TInterlocked.Exchange(GPingSlow, 0);
  TInterlocked.Exchange(GPingRttLast, 0);
  TInterlocked.Exchange(GStallWarned, 0);
  GLastReply := 0;
  GPingBegin := 0;
  GPingFinish := 0;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  // The heartbeat starts measuring from this click, so the figure describes the
  // window that matters instead of the form's own start-up cost.
  FBeats := 0;
  FBeatSum := 0;
  FBeatMax := 0;
  FLastBeat := TStopwatch.GetTimeStamp;
  PostLine(Format('线程 1：调用 Begin_Simulator_Main_Thread（当前 TID=%d）',
    [GetCurrentThreadId]));
  Begin_Simulator_Main_Thread(SecondMain);
end;

procedure TFormDualMain.BtnStopClick(Sender: TObject);
var
  st: Integer;
begin
  st := TInterlocked.CompareExchange(GState, 0, 0);
  if (st <> Ord(dsStarting)) and (st <> Ord(dsRunning)) then
    begin
      PostLine('线程 2 没在跑');
      Exit;
    end;
  // Only a flag: thread 2 owns the sockets and closes them itself.
  TInterlocked.Exchange(GPingGoal, 0);
  TInterlocked.Exchange(GStop, 1);
  PostLine('线程 1：已置停止标志，等线程 2 自己收尾');
  FBtnStop.Enabled := False;
  FBtnStart.Enabled := True;
  FBtnPing.Enabled := False;
  FBtnStress.Enabled := False;
end;

procedure TFormDualMain.StartPings(const ACount: Integer);
var
  inflight, st: Integer;
begin
  st := TInterlocked.CompareExchange(GState, 0, 0);
  if st <> Ord(dsRunning) then
    begin
      PostLine('先把第二个主线程启动起来');
      Exit;
    end;
  inflight := TInterlocked.CompareExchange(GPingInflight, 0, 0);
  if inflight > 0 then
    begin
      // Resetting counters under a live run would let an old reply land in the
      // new statistics, which is exactly how 1411 once showed "1 / 0".
      PostLine(Format('上一轮还有 %d 条在途，等它们回来再开新一轮', [inflight]));
      Exit;
    end;

  TInterlocked.Exchange(GPingGoal, 0);
  TInterlocked.Exchange(GPingIssued, 0);
  TInterlocked.Exchange(GPingDone, 0);
  TInterlocked.Exchange(GPingRttSum, 0);
  TInterlocked.Exchange(GPingRttMax, 0);
  TInterlocked.Exchange(GPingRttMin, 0);
  TInterlocked.Exchange(GPingSlow, 0);
  TInterlocked.Exchange(GPingRttLast, 0);
  TInterlocked.Exchange(GStallWarned, 0);
  GPingBegin := 0;
  GPingFinish := 0;
  GLastReply := TStopwatch.GetTimeStamp;
  TInterlocked.Exchange(GPingGoal, ACount);
  PostLine(Format('线程 1：下单 %d 次往返，实际发送与统计都在线程 2', [ACount]));
end;

procedure TFormDualMain.BtnPingClick(Sender: TObject);
begin
  StartPings(2000);
end;

procedure TFormDualMain.BtnStressClick(Sender: TObject);
begin
  StartPings(20000);
end;

procedure TFormDualMain.BtnBeatResetClick(Sender: TObject);
begin
  FBeats := 0;
  FBeatSum := 0;
  FBeatMax := 0;
  FLastBeat := TStopwatch.GetTimeStamp;
  PostLine('心跳统计已清零');
  RefreshStat;
end;

{ ---- handlers that run in thread 2 ---- }

procedure TFormDualMain.SrvEcho(Sender: TPeerIO; InData: string; var OutData: string);
begin
  // Runs in thread 2 on its Progress. Touches no VCL control on purpose.
  OutData := 'pong ' + InData;
end;

procedure TFormDualMain.OnEchoBody(Sender: TPeerIO; Result_: string);
var
  seq, slot: Integer;
  rtt: Int64;
begin
  TInterlocked.Decrement(GPingInflight);
  TInterlocked.Increment(GPingDone);
  GLastReply := TStopwatch.GetTimeStamp;
  seq := ParseSeq(Result_);
  if (seq >= 1) and (seq <= GPingIssued) then
    begin
      slot := (seq - 1) mod CRttSlots;
      // Microseconds from the performance counter: (ticks * 1e6) div frequency.
      // Divided this way round so the product fits an Int64 for any plausible gap.
      rtt := Int64(TStopwatch.GetTimeStamp - GSendTs[slot]) * 1000000 div
        TStopwatch.Frequency;
      // A slot can be rewritten while its reply is still in flight, which makes
      // the subtraction negative. Clamping keeps one wrap from poisoning the sum
      // and the floor; the max keeps whatever really happened.
      if rtt < 0 then
        rtt := 0;
      if rtt >= 100000 then
        TInterlocked.Increment(GPingSlow);
      TInterlocked.Exchange(GPingRttSum,
        TInterlocked.CompareExchange(GPingRttSum, 0, 0) + rtt);
      TInterlocked.Exchange(GPingRttLast, rtt);
      if rtt > TInterlocked.CompareExchange(GPingRttMax, 0, 0) then
        TInterlocked.Exchange(GPingRttMax, rtt);
      if (TInterlocked.CompareExchange(GPingRttMin, 0, 0) = 0) or
        (rtt < TInterlocked.CompareExchange(GPingRttMin, 0, 0)) then
        TInterlocked.Exchange(GPingRttMin, rtt);
    end;
end;

procedure TFormDualMain.PumpPings(cli: TZNet_Client);
var
  goal, issued, done, seq: Integer;
  data: string;
begin
  goal := TInterlocked.CompareExchange(GPingGoal, 0, 0);
  if goal <= 0 then
    Exit;
  if not cli.Connected then
    Exit;
  while True do
    begin
      issued := TInterlocked.CompareExchange(GPingIssued, 0, 0);
      done := TInterlocked.CompareExchange(GPingDone, 0, 0);
      if issued >= goal then
        Break;
      if (issued - done) >= CBurst then
        Break;
      Inc(issued);
      seq := issued;
      if seq = 1 then
        GPingBegin := TStopwatch.GetTimeStamp;
      GSendTs[(seq - 1) mod CRttSlots] := TStopwatch.GetTimeStamp;
      TInterlocked.Increment(GPingIssued);
      TInterlocked.Increment(GPingInflight);
      data := Format('seq-%d', [seq]);
      // The reply callback type is an anonymous method, so it is written inline.
      cli.SendConsoleCmdP('dual/echo', data,
        procedure(Sender: TPeerIO; Result_: string)
        begin
          OnEchoBody(Sender, Result_);
        end);
    end;
end;


initialization
  // A window described in the .dfm is built by name lookup, so every class it
  // mentions must be registered before the form is created. When no line of code
  // touches one of them the smart linker can drop its VCL unit, registration and
  // all, and the page dies at start-up with "Class TPanel not found". Registering
  // here is idempotent and costs nothing when the unit was linked anyway.
  RegisterClasses([TPanel, TShape, TLabel, TMemo, TButton]);
end.