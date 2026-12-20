{$mode delphi}{$H+}
unit _1428_C4NatServerForm;

{ 1428 - private-network command gateway (public side), SERVER side.

  The XNAT service here owns the reachable address: 10110 for tunnel clients,
  10111 for callers. Nothing local listens behind 10111 - every call is carried
  to 1429 and answered there. Three commands plus a batch run make the latency of
  a round trip through the tunnel visible instead of just claiming it works.

  Calls are issued synchronously on purpose: in a process that also hosts an
  XNAT service the async result callbacks are not delivered, while the inline
  wait returns the reply correctly (measured under 200 ms locally).

  Every control, including the command combo box, is described in the .dfm.
  What is left here is behaviour: the XNAT endpoint, the one-call visitor, the
  batch driver and the statistics.

  Port notes (Lazarus/FPC): both XNAT engines are pinned to the Synapse classes
  (the FPC default CrossSocket backend cannot handshake on this build, see
  _PORT_STATUS.md), CheckSynchronize became CheckThreadSynchronize(10), the
  TGridPanel became a TPanel, and the size lives in the .lfm. }

interface

uses
  SysUtils, Classes, Types, Math,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.Net.XNAT.Service, Z.Net.XNAT.Physics,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  { One stranger on the internet, run on its own thread for the same reason as
    _1426: the tunnel this process hosts only moves bytes while the UI thread
    pumps TXNATService.Progress, so a blocking round trip on the UI thread would
    stall the link it is measuring. }
  TC4Probe = class(TCore_Thread)
  private
    FPort: Word;
    FCmd: string;
    FPayload: string;
    FText: string;
    FElapsed: Cardinal;
    FReady: Boolean;
    FDone: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(APort: Word; const ACmd, APayload: string);
    function Take(out Text: string; out Elapsed: Cardinal; out Ok: Boolean): Boolean;
  end;

  TFormC4NatServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;

    FCardEnd: TPanel;
    FCardEndAccent: TShape;
    FCardEndTitle: TLabel;
    FCardEndBody: TPanel;
    FCapListen: TLabel;
    FEdListen: TEdit;
    FCapVisit: TLabel;
    FEdVisit: TEdit;
    FCapName: TLabel;
    FEdName: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;

    FCardCall: TPanel;
    FCardCallAccent: TShape;
    FCardCallTitle: TLabel;
    FCardCallBody: TPanel;
    FCapCmd: TLabel;
    FCbCmd: TComboBox;
    FCapText: TLabel;
    FEdText: TEdit;
    FBtnSend: TButton;
    FBtnBatch: TButton;
    FCapReply: TLabel;
    FValReply: TLabel;

    FCardLat: TPanel;
    FCardLatAccent: TShape;
    FCardLatTitle: TLabel;
    FCardLatBody: TPanel;
    FStatGrid: TPanel;
    FCapLast: TLabel;
    FValLast: TLabel;
    FCapAvg: TLabel;
    FValAvg: TLabel;
    FCapMin: TLabel;
    FValMin: TLabel;
    FCapMax: TLabel;
    FValMax: TLabel;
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
    { Streamed from the .dfm: the loader resolves OnClick by name, so these four
      cannot live in the private section. }
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnSendClick(Sender: TObject);
    procedure BtnBatchClick(Sender: TObject);
  private
    FSvc: TXNATService;
    FProbe: TC4Probe;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;
    FLinked: Boolean;
    FPendingCmd: string;
    FPendingText: string;

    FBatchLeft: Integer;
    FBatchNext: Cardinal;
    FBatchSamples: array[0..19] of Cardinal;
    FBatchCount: Integer;

    FLog: TLogPump;

    procedure RefreshStat;
    procedure SetLinkedUi(const AOn: Boolean);
    procedure ResetBatch;
    procedure NoteRtt(const AMs: Cardinal);
    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormC4NatServer: TFormC4NatServer;

implementation

{$R *.lfm}

const
  CDefListenPort = 10110;
  CDefVisitPort = 10111;
  CWaitMs = 1500;
  CBatchSize = 20;

{ FPC has no implicit TPascalString conversion: every U_String parameter of the
  library is built explicitly. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

var
  GLog: TLogPump;
  GLock: TCriticalSection;

{ TC4Probe }

constructor TC4Probe.Create(APort: Word; const ACmd, APayload: string);
begin
  // The RTL refuses Start on a suspended thread, so start at once and let
  // Execute spin on FReady until the fields below are in place.
  inherited Create(False);
  FPort := APort;
  FCmd := ACmd;
  FPayload := APayload;
  FText := '';
  FElapsed := 0;
  FDone := False;
  FreeOnTerminate := False;
  FReady := True;
end;

procedure TC4Probe.Execute;
var
  cli: TPhysicsClient;
  txt: string;
  t0: Cardinal;
begin
  while not FReady do
    TCore_Thread.Sleep(1);
  cli := nil;
  txt := '';
  t0 := GetTickCount;
  try
    // One connection per call: a fresh visitor is exactly what a stranger does,
    // and it shows the handshake really crosses the tunnel every time.
    cli := TPhysicsClient.Create;
    if cli.Connect('127.0.0.1', FPort) then
      txt := cli.WaitSendConsoleCmd(FCmd, FPayload, CWaitMs)
    else
      txt := Format('访客握手超时：127.0.0.1:%d 没有回包', [FPort]);
  except
    on E: Exception do
      txt := '访客异常：' + E.Message;
  end;
  if cli <> nil then
    DisposeObject(cli);
  GLock.Enter;
  FText := txt;
  FElapsed := GetTickCount - t0;
  FDone := True;
  GLock.Leave;
end;

function TC4Probe.Take(out Text: string; out Elapsed: Cardinal; out Ok: Boolean): Boolean;
begin
  Text := '';
  Elapsed := 0;
  Ok := False;
  GLock.Enter;
  try
    Result := FDone;
    if Result then
      begin
        Text := FText;
        Elapsed := FElapsed;
        Ok := FText <> '';
        FDone := False;
      end;
  finally
    GLock.Leave;
  end;
end;

{ TFormC4NatServer }

procedure TFormC4NatServer.FormCreate(Sender: TObject);
begin
  GLock := TCriticalSection.Create;
  FBatchLeft := 0;
  FBatchCount := 0;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('公网侧就绪：等 1429 带着同名映射连上来。');
end;

procedure TFormC4NatServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  gLog := nil;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FProbe <> nil then
    begin
      FProbe.WaitFor;
      FreeAndNil(FProbe);
    end;
  if FSvc <> nil then
    begin
      DisposeObject(FSvc);
      FSvc := nil;
    end;
  FreeAndNil(GLock);
end;

procedure TFormC4NatServer.RefreshStat;
begin
  if FSvc = nil then
    FStatusLeft.Caption := '1428 · 公网侧 · 未启动'
  else if (FSvc.ShareListenList.Count > 0) and FSvc.ShareListenList[0].Activted then
    FStatusLeft.Caption := '1428 · 公网侧 · 隧道已通'
  else
    FStatusLeft.Caption := '1428 · 公网侧 · 端点在听';
  // The clock lives in a right-anchored label: the .dfm keeps it 16 px off the
  // right edge, so there is nothing to reposition here.
  FStatusRight.Caption := FmtClock;
end;

procedure TFormC4NatServer.SetLinkedUi(const AOn: Boolean);
begin
  FBtnSend.Enabled := AOn;
  FBtnBatch.Enabled := AOn and (FBatchLeft = 0);
end;

procedure TFormC4NatServer.ResetBatch;
begin
  FBatchLeft := 0;
  FBatchCount := 0;
  FValAvg.Caption := '—';
  FValMin.Caption := '—';
  FValMax.Caption := '—';
end;

procedure TFormC4NatServer.NoteRtt(const AMs: Cardinal);
var
  i: Integer;
  sum, mn, mx: Cardinal;
begin
  FValLast.Caption := IntToStr(AMs) + ' ms';
  if FBatchLeft > 0 then
    begin
      if FBatchCount <= High(FBatchSamples) then
        begin
          FBatchSamples[FBatchCount] := AMs;
          Inc(FBatchCount);
        end;
      Dec(FBatchLeft);
    end;
  if FBatchCount > 0 then
    begin
      sum := 0;
      mn := High(Cardinal);
      mx := 0;
      for i := 0 to FBatchCount - 1 do
        begin
          Inc(sum, FBatchSamples[i]);
          if FBatchSamples[i] < mn then
            mn := FBatchSamples[i];
          if FBatchSamples[i] > mx then
            mx := FBatchSamples[i];
        end;
      FValAvg.Caption := Format('%.1f ms / %d 次', [sum / FBatchCount, FBatchCount]);
      FValMin.Caption := IntToStr(mn) + ' ms';
      FValMax.Caption := IntToStr(mx) + ' ms';
    end;
  if FBatchLeft = 0 then
    FBtnBatch.Enabled := FLinked;
end;

procedure TFormC4NatServer.BtnStartClick(Sender: TObject);
var
  lp, vp: Integer;
  name: string;
begin
  if FRunning then
    Exit;
  lp := StrToIntDef(Trim(FEdListen.Text), CDefListenPort);
  vp := StrToIntDef(Trim(FEdVisit.Text), CDefVisitPort);
  name := Trim(FEdName.Text);
  if (lp <= 0) or (lp > 65535) or (vp <= 0) or (vp > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;
  if name = '' then
    begin
      FState.Caption := '映射名不能为空';
      FState.Font.Color := clBad;
      Exit;
    end;

  // XNAT builds its dial-out engine from this global; the machine default
  // never finishes the handshake, so the Delphi CrossSocket client is pinned.
  XNAT_PhysicsServerClass := TPhysicsServer;
  XNAT_PhysicsClientClass := TPhysicsClient;
  FSvc := TXNATService.Create;
  FSvc.Host := Us('0.0.0.0');
  FSvc.Port := Us(IntToStr(lp));
  FSvc.AuthToken := Us('ZServer');
  FSvc.Quiet := True;
  FSvc.AddMapping(Us('127.0.0.1'), Us(IntToStr(vp)), Us(name), 5000);
  try
    FSvc.OpenTunnel;
  except
    on e: Exception do
      begin
        FState.Caption := '启动失败：' + e.Message;
        FState.Font.Color := clBad;
        FLog.Post('启动失败：' + e.Message);
        DisposeObject(FSvc);
        FSvc := nil;
        Exit;
      end;
  end;

  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('隧道口 %d · 访客口 %d · 映射名 %s', [lp, vp, name]);
  FState.Font.Color := clOk;
  FLog.Post(Format('端点已开：%d 等隧道，%d 等访客，映射名 %s', [lp, vp, name]));
end;

procedure TFormC4NatServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FLinked := False;
  if FProbe <> nil then
    begin
      FLog.Post('还有一个访客探测在路上，等它回来再停。');
      Exit;
    end;
  DisposeObject(FSvc);
  FSvc := nil;
  FRunning := False;
  ResetBatch;
  SetLinkedUi(False);
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('穿透端点已停止');
end;

procedure TFormC4NatServer.BtnSendClick(Sender: TObject);
var
  vp: Integer;
begin
  if (not FRunning) or (FProbe <> nil) then
    Exit;
  vp := StrToIntDef(Trim(FEdVisit.Text), CDefVisitPort);

  case FCbCmd.ItemIndex of
    0: FPendingCmd := 'gw/echo';
    1: FPendingCmd := 'gw/stat';
  else
    FPendingCmd := 'gw/time';
  end;
  FPendingText := Trim(FEdText.Text);

  FLinked := False;
  SetLinkedUi(False);
  FValReply.Caption := '正在穿过隧道…';
  FLog.Post(Format('%s 发往 127.0.0.1:%d，内容：“%s”',
    [FPendingCmd, vp, FPendingText]));

  FProbe := TC4Probe.Create(Word(vp), FPendingCmd, FPendingText);
end;

procedure TFormC4NatServer.BtnBatchClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  if FBatchLeft <> 0 then
    Exit;
  FBatchLeft := CBatchSize;
  FBatchCount := 0;
  ResetBatch;
  FBatchLeft := CBatchSize;
  FBatchNext := GetTickCount;
  FCbCmd.ItemIndex := 0;
  FBtnBatch.Enabled := False;
  FLog.Post(Format('开始连发 %d 次，用于统计往返分布', [CBatchSize]));
  BtnSendClick(nil);
end;

procedure TFormC4NatServer.TimerTick(Sender: TObject);
var
  txt: string;
  rtt: Cardinal;
  ok: Boolean;
  nowTick: Cardinal;
begin
  if FSvc <> nil then
    FSvc.Progress;
  CheckThreadSynchronize(10);
  FLog.Drain;

  if (FSvc <> nil) and (FSvc.ShareListenList.Count > 0) then
    begin
      if FSvc.ShareListenList[0].Activted then
        begin
          if not FLinked and (FProbe = nil) and (FPendingCmd = '') then
            begin
              FLinked := True;
              SetLinkedUi(True);
            end;
        end
      else
        begin
          if not FRunning then
            FLinked := False;
        end;
    end;

  // The probe reports here, on the UI thread: one place writes captions and log.
  if FProbe <> nil then
    if FProbe.Take(txt, rtt, ok) then
      begin
        if not ok then
          txt := Format('没有等到回包（%d ms 超时）', [CWaitMs]);
        FValReply.Caption := txt;
        NoteRtt(rtt);
        if GLog <> nil then
          GLog.Post(Format('回包 %d ms：%s', [rtt, txt]));
        FProbe.WaitFor;
        FreeAndNil(FProbe);
        FPendingCmd := '';
        SetLinkedUi(FRunning);
      end;

  // Batch driver: fire the next sample a little after the previous one returned.
  if (FBatchLeft > 0) and (FProbe = nil) and (FPendingCmd = '') then
    if GetTickCount >= FBatchNext then
      begin
        FBatchNext := GetTickCount + 120;
        if FBatchLeft > 0 then
          begin
            FEdText.Text := '批量第 ' + IntToStr(CBatchSize - FBatchLeft + 1) + ' 次';
            FCbCmd.ItemIndex := 0;
            BtnSendClick(nil);
          end;
      end;

  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

end.
