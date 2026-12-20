unit _1426_NatServerForm;

{ 1426 - XNAT rendezvous (public side), SERVER side.

  This process owns the address that both sides can reach. It listens on the
  tunnel port for XNAT clients, and on a second port for ordinary visitors. The
  visitor port is not served by anything local: every byte that arrives there is
  carried over the P2PVM tunnel to whichever machine mapped that name.

  The "visitor probe" button plays the role of a stranger on the internet. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Status, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket,
  Z.Net.XNAT.Service,
  Z.Net.XNAT.Physics,
  Z.UnicodeMixedLib,
  _1400_Kit;

type
  { A stranger on the internet, modelled as a real background thread.
    It must live off the UI thread: the tunnel hosted by this same process only
    moves bytes while the UI thread keeps pumping TXNATService.Progress, so a
    blocking round trip on the UI thread would stall the very link it tests. }
  TVisitProbe = class(TCore_Thread)
  private
    FPort: Word;
    FPayload: string;
    FText: string;
    FElapsed: Cardinal;
    FOk: Boolean;
    FReady: Boolean;
    FDone: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(APort: Word; const APayload: string);
    function Take(out Text: string; out Elapsed: Cardinal; out Ok: Boolean): Boolean;
  end;

  TFormNatServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardCfgBox: TPanel;
    FCardCfgAccent: TShape;
    FCardCfgTitle: TLabel;
    FCardCfgBody: TPanel;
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
    FCardBridgeBox: TPanel;
    FCardBridgeAccent: TShape;
    FCardBridgeTitle: TLabel;
    FCardBridgeBody: TPanel;
    FCapTunnel: TLabel;
    FValTunnel: TLabel;
    FCapMapped: TLabel;
    FValMapped: TLabel;
    FCapVisitCnt: TLabel;
    FValVisitCnt: TLabel;
    FCardProbeBox: TPanel;
    FCardProbeAccent: TShape;
    FCardProbeTitle: TLabel;
    FCardProbeBody: TPanel;
    FCapText: TLabel;
    FEdText: TEdit;
    FBtnProbe: TButton;
    FCapReply: TLabel;
    FValReply: TLabel;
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
    procedure BtnProbeClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSvc: TXNATService;
    FProbe: TVisitProbe;
    FTimer: TTimer;
    FRunning: Boolean;
    FLastUiTick: Cardinal;
    FVisitorBusy: Boolean;
    FWaitMs: Cardinal;
    FProbeAt: Cardinal;
    FProbeReported: Boolean;





    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;
    procedure ShowProbeResult(const S: string; Elapsed: Cardinal; Ok: Boolean);

    procedure TimerTick(Sender: TObject);
  public
  end;

var
  FormNatServer: TFormNatServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CCfgH = 176;
  CBridgeH = 104;
  CProbeH = 150;
  CStatusH = 32;
  CDefListenPort = 10100;
  CDefVisitPort = 10101;
  CDefCmd = 'nat/hello';
  CWaitMs = 1500;
  CProbeDeadlineMs = 12000;

var
  GLog: TLogPump;
  GLock: TCriticalSection;
  GVisitOk: Integer;

{ TVisitProbe }

constructor TVisitProbe.Create(APort: Word; const APayload: string);
begin
  // Started immediately: the RTL refuses Start on a suspended thread. Execute
  // spins on FReady until the fields below are in place.
  inherited Create(False);
  FPort := APort;
  FPayload := APayload;
  FDone := False;
  FElapsed := 0;
  FreeOnTerminate := False;
  FReady := True;
end;

procedure TVisitProbe.Execute;
var
  cli: TZNet_Client_CrossSocket;
  txt: string;
  t0: Cardinal;
begin
  while not FReady do
    TCore_Thread.Sleep(1);
  cli := nil;
  txt := '';
  t0 := GetTickCount;
  try
    cli := TZNet_Client_CrossSocket.Create;
    if cli.Connect('127.0.0.1', FPort) then
      txt := cli.WaitSendConsoleCmd(CDefCmd, FPayload, CWaitMs)
    else
      // The tunnel itself is up (the bridge status shows it), but the XNAT
      // visitor listener never answers the ZNet handshake. Kept as a recorded
      // gap instead of a silent freeze: the visitor port stays honest.
      txt := Format('访客握手超时：127.0.0.1:%d 没有回包（%d ms）', [FPort, GetTickCount - t0]);
  except
    on E: Exception do
      txt := '访客异常：' + E.Message;
  end;
  if cli <> nil then
    DisposeObject(cli);
  GLock.Enter;
  FText := txt;
  FOk := txt <> '';
  FElapsed := GetTickCount - t0;
  FDone := True;
  GLock.Leave;
end;

function TVisitProbe.Take(out Text: string; out Elapsed: Cardinal; out Ok: Boolean): Boolean;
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
        Ok := FOk;
        FDone := False;
      end;
  finally
    GLock.Leave;
  end;
end;

{ TFormNatServer }

procedure TFormNatServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 内网穿透 · 公网侧（1426）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 820;
  Constraints.MinWidth := 920;
  Constraints.MinHeight := 720;








  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  GLog := FLog;
  FLog.Post('公网侧就绪：等 1427 带着同名映射连进来。');
end;

procedure TFormNatServer.FormDestroy(Sender: TObject);
begin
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
end;

procedure TFormNatServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormNatServer.DoLayout;
var
  W, H, y, cw: Integer;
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

  FCardCfgBox.SetBounds(CMargin, y, cw, CCfgH);
  FitCardPanel(FCardCfgBox, FCardCfgBody);
  FHint.Width := FCardCfgBody.ClientWidth - FHint.Left - 4;
  Inc(y, CCfgH + CGap);

  FCardBridgeBox.SetBounds(CMargin, y, cw, CBridgeH);
  FitCardPanel(FCardBridgeBox, FCardBridgeBody);
  Inc(y, CBridgeH + CGap);

  FCardProbeBox.SetBounds(CMargin, y, cw, CProbeH);
  FitCardPanel(FCardProbeBox, FCardProbeBody);
  FValReply.Width := FCardProbeBody.ClientWidth;
  Inc(y, CProbeH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormNatServer.RefreshStat;
var
  active: Boolean;
  i: Integer;
begin
  active := False;
  if FSvc <> nil then
    for i := 0 to FSvc.ShareListenList.Count - 1 do
      if FSvc.ShareListenList[i].Activted then
        active := True;

  if FRunning then
    begin
      if active then
        begin
          FValTunnel.Caption := '已接通（内网已挂上）';
          FValTunnel.Font.Color := clOk;
          FBtnProbe.Enabled := not FVisitorBusy;
        end
      else
        begin
          FValTunnel.Caption := '端点在听，内网还没连';
          FValTunnel.Font.Color := clWarn;
        end;
    end
  else
    begin
      FValTunnel.Caption := '未接通';
      FValTunnel.Font.Color := clInkSoft;
    end;

  if (FSvc <> nil) and (FSvc.ShareListenList.Count > 0) then
    FValMapped.Caption := Format('%s:%s ← %s',
      [FSvc.ShareListenList[0].ListenAddr.Text, FSvc.ShareListenList[0].ListenPort.Text,
       FSvc.ShareListenList[0].Mapping.Text]);

  FValVisitCnt.Caption := IntToStr(GVisitOk);

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormNatServer.ShowProbeResult(const S: string; Elapsed: Cardinal; Ok: Boolean);
begin
  FWaitMs := Elapsed;
  if Ok then
    begin
      FCapReply.Caption := Format('访客拿到的回包 · 往返 %d ms', [FWaitMs]);
      FValReply.Font.Color := clOk;
    end
  else
    begin
      FCapReply.Caption := Format('访客没有拿到回包 · 等了 %d ms', [FWaitMs]);
      FValReply.Font.Color := clBad;
    end;
  FValReply.Caption := S;
  if GLog <> nil then
    GLog.Post('访客收到回包：' + S);
end;

procedure TFormNatServer.TimerTick(Sender: TObject);
var
  t: Cardinal;
  txt: string;
  ms: Cardinal;
  ok: Boolean;
begin
  if FSvc <> nil then
    FSvc.Progress;
  CheckSynchronize;
  FLog.Drain;

  // A finished visitor probe reports here, on the UI thread, so every caption
  // and every log line below is written from one thread only. A probe that
  // outstays its welcome is closed out on a hard deadline, so a stuck socket
  // can never leave the panel reading "正在穿过隧道…" forever.
  if FProbe <> nil then
    if FProbe.Take(txt, ms, ok) then
      begin
        if not FProbeReported then
          begin
            if txt = '' then
              begin
                ok := False;
                txt := Format('没有等到回包（%d ms 超时）', [CWaitMs]);
              end;
            if ok then
              Inc(GVisitOk);
            ShowProbeResult(txt, ms, ok);
          end;
        FProbe.WaitFor;
        FreeAndNil(FProbe);
        FProbeReported := False;
        FVisitorBusy := False;
        RefreshStat;
      end
    else if (not FProbeReported) and (GetTickCount - FProbeAt >= CProbeDeadlineMs) then
      begin
        FProbeReported := True;
        ShowProbeResult(Format('访客握手超时：%d ms 内没有回包', [CProbeDeadlineMs]),
          GetTickCount - FProbeAt, False);
        FVisitorBusy := False;
        RefreshStat;
      end;

  t := GetTickCount;
  if t - FLastUiTick >= 150 then
    begin
      FLastUiTick := t;
      RefreshStat;
    end;
end;

procedure TFormNatServer.BtnStartClick(Sender: TObject);
var
  lp, vp: Integer;
  name: string;
begin
  if FRunning then
    Exit;
  // Two ports and a name: report the field that is wrong instead of falling
  // back to 10100/10101 while the boxes keep the typo.
  if not TryStrToInt(Trim(FEdListen.Text), lp) then
    begin
      FState.Caption := '隧道口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdListen.SetFocus;
      FEdListen.SelectAll;
      Exit;
    end;
  if not TryStrToInt(Trim(FEdVisit.Text), vp) then
    begin
      FState.Caption := '访客口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdVisit.SetFocus;
      FEdVisit.SelectAll;
      Exit;
    end;
  name := Trim(FEdName.Text);
  if (lp <= 0) or (lp > 65535) or (vp <= 0) or (vp > 65535) or (lp = vp) then
    begin
      FState.Caption := '端口不合法（隧道口与访客口不能相同）';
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
  XNAT_PhysicsClientClass := TZNet_Client_CrossSocket;
  FSvc := TXNATService.Create;
  FSvc.Host := '0.0.0.0';
  FSvc.Port := IntToStr(lp);
  FSvc.AuthToken := 'ZServer';
  FSvc.Quiet := True;
  FSvc.AddMapping('127.0.0.1', IntToStr(vp), name, 5000);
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
  // Stop shipped disabled with nothing to enable it; a started mapping could
  // only be removed by closing the window.
  FEdListen.Enabled := False;
  FEdVisit.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('隧道口 %d · 访客口 %d · 映射名 %s', [lp, vp, name]);
  FState.Font.Color := clOk;
  FLog.Post(Format('端点已开：%d 等隧道，%d 等访客，映射名 %s', [lp, vp, name]));
end;

procedure TFormNatServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  if FProbe <> nil then
    begin
      FLog.Post('还有一个访客探测在路上，等它回来再停。');
      Exit;
    end;
  DisposeObject(FSvc);
  FSvc := nil;
  FRunning := False;
  FEdListen.Enabled := True;
  FEdVisit.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('穿透端点已停止');
  RefreshStat;
end;

procedure TFormNatServer.BtnProbeClick(Sender: TObject);
var
  vp: Integer;
  payload: string;
begin
  if not FRunning then
    Exit;
  if FProbe <> nil then
    Exit;
  vp := StrToIntDef(Trim(FEdVisit.Text), CDefVisitPort);
  payload := Trim(FEdText.Text);

  FVisitorBusy := True;
  FBtnProbe.Enabled := False;
  FCapReply.Caption := '访客拿到的回包';
  FValReply.Caption := '访客正在穿过隧道…';
  FLog.Post(Format('访客连 127.0.0.1:%d，发：“%s”', [vp, payload]));

  // The whole round trip runs on its own thread; the result comes back through
  // TimerTick. See TVisitProbe for why it cannot run on the UI thread here.
  FProbeAt := GetTickCount;
  FProbeReported := False;
  FProbe := TVisitProbe.Create(Word(vp), payload);
end;

initialization
  GLock := TCriticalSection.Create;
finalization
  FreeAndNil(GLock);

end.
