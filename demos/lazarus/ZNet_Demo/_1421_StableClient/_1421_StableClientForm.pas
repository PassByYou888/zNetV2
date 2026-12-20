{$mode delphi}{$H+}
unit _1421_StableClientForm;

{ 1421 - stable session bench, CLIENT side.

  Opens a stable session over a physical connection, then heartbeats every
  CPingGap ms. "Cut physical" drops only the socket: the stable layer keeps the
  session and rebuilds the transport, so the counter of responses should carry on
  and the session token should stay the same.

  Port notes (Lazarus/FPC):
  - TPhysicsClient replaces TZNet_Client_CrossSocket (the FPC CrossSocket
    backend cannot handshake on this build, see _PORT_STATUS.md).
  - AsyncConnectP becomes AsyncConnectM with the named method ConnState; the
    stable client keeps the three argument overload TOnState_M.
  - SendConsoleCmdP becomes SendConsoleCmdM with the named method PingResult.
  - CheckSynchronize became CheckThreadSynchronize, needed because both the
    stable client and its owner client queue work.
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormStableClient = class(TForm)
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
    FHint: TLabel;
    FCardBeatBox: TPanel;
    FCardBeatAccent: TShape;
    FCardBeatTitle: TLabel;
    FCardBeatBody: TPanel;
    FBtnPing: TButton;
    FBtnHoldPing: TButton;
    FBtnCut: TButton;
    FDotBeat: TShape;
    FBeatState: TLabel;
    FCapS1: TLabel;
    FValS1: TLabel;
    FCapS2: TLabel;
    FValS2: TLabel;
    FCapS3: TLabel;
    FValS3: TLabel;
    FCapLast: TLabel;
    FCapToken: TLabel;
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
    procedure BtnPingClick(Sender: TObject);
    procedure BtnHoldPingClick(Sender: TObject);
    procedure BtnCutClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TPhysicsClient;
    FStable: TZNet_StableClient;
    FTimer: TTimer;
    FPingTimer: TTimer;
    FLinked: Boolean;
    FPinging: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FSent: Integer;
    FRecv: Integer;
    FDrops: Integer;
    FAutoBack: Integer;
    FWaiting: Boolean;
    FLastToken: Cardinal;
    FLastText: string;
    FLock: TCriticalSection;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);
    procedure PingTick(Sender: TObject);

    procedure ConnState(const State: Boolean);
    procedure PingResult(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData, Result_: string);
    procedure PingFailed(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData: string);

    procedure DoPing;
  public
  end;

var
  FormStableClient: TFormStableClient;

implementation


{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 178;
  CBeatH = 262;
  CStatusH = 32;
  CDefaultPort = 10050;
  CPingGap = 1500;

procedure TFormStableClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 断线保持台 · 客户端（1421）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;

  FLock := TCriticalSection.Create;
  FLastText := '－';

  FCli := TPhysicsClient.Create;
  FStable := TZNet_StableClient.Create;
  FStable.OwnerIOClient := FCli;
  FStable.AutoProgressOwnerIOClient := True;
  FStable.AutomatedConnection := True;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FPingTimer := TTimer.Create(Self);
  FPingTimer.Interval := CPingGap;
  FPingTimer.OnTimer := PingTick;
  FPingTimer.Enabled := False;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪：稳定层已包住物理连接，自动重连已开启。');
end;

procedure TFormStableClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  FPinging := False;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FPingTimer <> nil then
    FPingTimer.Enabled := False;
  FreeAndNil(FLog);
  if FStable <> nil then
    begin
      // Same defect #5 guard as the button: a stable-layer Disconnect can wait
      // forever, and a process that never exits is worse than a leaked handle.
      FStable.AutomatedConnection := False;
      DisposeObject(FStable);
      FStable := nil;
    end;
  if FCli <> nil then
    begin
      FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormStableClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormStableClient.DoLayout;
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

  FCardConnBox.SetBounds(CMargin, y, cw, CConnH);
  FitCardPanel(FCardConnBox, FCardConnBody);
  FHint.Width := FCardConnBody.ClientWidth - FHint.Left - 4;
  Inc(y, CConnH + CGap);

  FCardBeatBox.SetBounds(CMargin, y, cw, CBeatH);
  FitCardPanel(FCardBeatBox, FCardBeatBody);
  FCapLast.Width := FCardBeatBody.ClientWidth;
  FCapToken.Width := FCardBeatBody.ClientWidth;
  Inc(y, CBeatH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormStableClient.RefreshStat;
var
  s, r, d, b: Integer;
  lt: string;
begin
  FLock.Enter;
  try
    s := FSent;
    r := FRecv;
    d := FDrops;
    b := FAutoBack;
    lt := FLastText;
  finally
    FLock.Leave;
  end;

  FValS1.Caption := IntToStr(s);
  FValS2.Caption := IntToStr(r);
  FValS3.Caption := Format('%d / %d', [d, b]);
  FCapLast.Caption := '最近一条：' + lt;

  if FLinked and (FStable.StableClientIO <> nil) and
     (FStable.StableClientIO.Connection_Token <> 0) then
    FCapToken.Caption := Format('稳定会话 token：%d（断线重连后应保持不变）',
      [FStable.StableClientIO.Connection_Token])
  else
    FCapToken.Caption := '稳定会话 token：－（断线重连后应保持不变）';

  FBtnConn.Enabled := not FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnPing.Enabled := FLinked and (not FPinging);
  FBtnHoldPing.Enabled := FLinked and FPinging;
  FBtnCut.Enabled := FLinked;

  if FPinging then
    begin
      FBeatState.Caption := Format('心跳中 · 每 %d ms 一次', [CPingGap]);
      FBeatState.Font.Color := clOk;
    end
  else
    begin
      FBeatState.Caption := '心跳未开始';
      FBeatState.Font.Color := clInkSoft;
    end;

  if FWaiting then
    begin
      FDotBeat.Brush.Color := clWarn;
      FDotBeat.Pen.Color := clWarn;
      FBeatState.Caption := '物理连接已断，稳定层正在接回 ...';
      FBeatState.Font.Color := clWarn;
    end
  else if FPinging then
    begin
      FDotBeat.Brush.Color := clOk;
      FDotBeat.Pen.Color := clOk;
    end
  else
    begin
      FDotBeat.Brush.Color := clIdle;
      FDotBeat.Pen.Color := clIdle;
    end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormStableClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  was: Boolean;
begin
  was := FWaiting;
  if FStable <> nil then
    FStable.Progress;
  CheckThreadSynchronize(10);

  // Connected stays True across a reconnection - that is the whole point of the
  // stable layer - so the evidence has to come from inside it: WaitConnecting
  // reports the gap, and Connection_Token changes every time a new physical
  // link is bound underneath.
  if FLinked and (FStable.StableClientIO <> nil) then
    begin
      if FStable.StableClientIO.WaitConnecting then
        begin
          if not FWaiting then
            begin
              FWaiting := True;
              FLock.Enter;
              try
                Inc(FDrops);
                FLastText := Format('%s 物理连接断开，稳定层正在重连', [FmtClock]);
              finally
                FLock.Leave;
              end;
              FLog.Post('物理连接断开，稳定层开始自动重连');
            end;
        end
      else
        begin
          if FWaiting then
            begin
              FWaiting := False;
              FLock.Enter;
              try
                Inc(FAutoBack);
                FLastText := Format('%s 已接回，心跳未中断', [FmtClock]);
              finally
                FLock.Leave;
              end;
              FLog.Post('稳定层已接回，会话 token 不变，心跳继续');
            end;
        end;

      // The session token identifies the stable session itself, so it is the
      // thing that must *not* change when the transport is rebuilt underneath.
      if FStable.StableClientIO.Connection_Token <> 0 then
        FLastToken := FStable.StableClientIO.Connection_Token;
    end;

  if was <> FWaiting then
    RefreshStat;

  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormStableClient.ConnState(const State: Boolean);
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
      FState.Caption := Format('已连接 %s:%d（稳定会话已建立）', [host, port]);
      FState.Font.Color := clOk;
      FLog.Post(Format('稳定会话已建立 %s:%d', [host, port]));
      // Keep the heartbeat running so a drop is visible without extra clicks.
      FPinging := True;
      FPingTimer.Enabled := True;
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1420 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshStat;
end;

procedure TFormStableClient.BtnConnClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FLinked then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  FStable.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormStableClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FPinging := False;
  FPingTimer.Enabled := False;
  // Library defect, see _PORT_STATUS.md #5: TZNet_CustomStableClient.Disconnect
  // spins on while IOBusy do ProgressWaitSend and IOBusy can stay set after a
  // link loss, so the call may never return. Turn the auto-reconnect off and close
  // the physical socket instead - that path is bounded and always returns.
  FStable.AutomatedConnection := False;
  if FCli.Connected then
      FCli.Disconnect;
  FLog.Post('已关闭物理连接并停用自动重连（未调用稳定层 Disconnect，见缺陷 #5）');
  FLinked := False;
  FWaiting := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开稳定会话');
  RefreshStat;
end;

procedure TFormStableClient.DoPing;
var
  no: Integer;
begin
  if not FLinked then
    Exit;
  if not FStable.Connected then
    Exit;
  no := TInterlocked.Increment(FSent);
  FStable.SendConsoleCmdM('demo/ping', IntToStr(no), Pointer(PtrInt(no)), nil,
    PingResult, PingFailed);
end;

procedure TFormStableClient.PingResult(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData, Result_: string);
begin
  // After the operator closes the session, replies already in flight still show
  // up here. They belong to the old session, so they are counted and named, not
  // treated as a live heartbeat.
  if not FLinked then
    begin
      FLog.Post(Format('断开后到达的迟到回声：%s', [Result_]));
      Exit;
    end;
  TInterlocked.Increment(FRecv);
  FLock.Enter;
  try
    FLastText := Format('%s 心跳得到回应：%s', [FmtClock, Result_]);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('心跳回声：%s', [Result_]));
end;

procedure TFormStableClient.PingFailed(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData: string);
begin
  // A failed heartbeat during a reconnection is expected, not an error case.
  FLog.Post(Format('心跳 %s 在重连期间没有得到回应', [SendData]));
end;

procedure TFormStableClient.PingTick(Sender: TObject);
begin
  DoPing;
end;

procedure TFormStableClient.BtnPingClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FPinging := True;
  FPingTimer.Enabled := True;
  FLog.Post('心跳已开始');
  RefreshStat;
end;

procedure TFormStableClient.BtnHoldPingClick(Sender: TObject);
begin
  if not FPinging then
    Exit;
  FPinging := False;
  FPingTimer.Enabled := False;
  FLog.Post('心跳已停止');
  RefreshStat;
end;

procedure TFormStableClient.BtnCutClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  // Cut only the physical socket: the stable layer above it is left intact, so
  // it can notice the loss and rebuild the transport on its own.
  FCli.Disconnect;
  FLog.Post('已掐断物理连接（稳定层仍认为会话存在）');
end;

end.

