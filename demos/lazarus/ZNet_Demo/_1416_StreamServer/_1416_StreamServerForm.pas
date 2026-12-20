{$mode delphi}{$H+}
unit _1416_StreamServerForm;

{ 1416 - telemetry subscription bench, SERVER side.

  A stream notification is one way: the client pushes a TDFE frame and gets no
  answer, so there is no back pressure and no place for a slow consumer to hide.
  This side counts what arrives, samples a rate once per second and keeps the
  last frame on screen. The pause checkbox keeps the transport working and only
  stops the counting, which is the only honest way to show how the two differ.

  Port notes (Lazarus/FPC):
  - This form is laid out with Align=alTop stacking plus BorderSpacing, which
    LCL supports, so the designer keeps ownership of the layout. Only the two
    right-anchored labels are repositioned on resize, because a label has no
    Anchor for its own parent's width.
  - TPhysicsServer replaces the TPhysicsServer alias, CheckThread became
    CheckThreadSynchronize (FPC CrossSocket backend is broken on this build).
  - The pause checkbox hook moved from code into the .lfm (`OnClick =
    ChkPauseClick`); a converted .dfm never carries it. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormStreamServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FCardListenBox: TPanel;
    FCardListenAccent: TShape;
    FCardListenTitle: TLabel;
    FCardListenBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FChkPause: TCheckBox;
    FCardStatBox: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FCapS1: TLabel;
    FValS1: TLabel;
    FCapS2: TLabel;
    FValS2: TLabel;
    FCapS3: TLabel;
    FValS3: TLabel;
    FCapS4: TLabel;
    FValS4: TLabel;
    FCardValsBox: TPanel;
    FCardValsAccent: TShape;
    FCardValsTitle: TLabel;
    FCardValsBody: TPanel;
    FCapT: TLabel;
    FValT: TLabel;
    FCapP: TLabel;
    FValP: TLabel;
    FCapF: TLabel;
    FValF: TLabel;
    FCapSeq: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure ChkPauseClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FLock: TCriticalSection;
    Frames: Integer;
    SecFrames: Integer;
    Bytes: Int64;
    Dropped: Integer;
    Rate: Integer;
    FLastSecTick: Cardinal;
    FLastLogTick: Cardinal;
  { Highest frame count already written to the log; the tick only posts when
    this moves, so an idle stream no longer repeats the same line forever. }
  FLastLoggedFrames: Integer;

    LastSeq: Int64;
    LastTemp: Double;
    LastPress: Double;
    LastFlow: Double;
    LastText: string;

    FLog: TLogPump;

    procedure RefreshStat;
    procedure AnchorRight;

    procedure TimerTick(Sender: TObject);

    procedure SrvFrame(Sender: TPeerIO; InData: TDFE);
  public
  end;

var
  FormStreamServer: TFormStreamServer;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 108;
  CStatusH = 32;
  CDefaultPort = 10030;

procedure TFormStreamServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 遥测订阅台 · 服务端（1416）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 740;

  FLock := TCriticalSection.Create;
  LastText := '还没有收到任何一帧';
  FLastSecTick := GetTickCount;

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterStreamNotify('demo/telemetry').OnExecute := SrvFrame;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  AnchorRight;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪：demo/telemetry 已注册，等待订阅方推帧。');
end;

procedure TFormStreamServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FSrv := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormStreamServer.FormResize(Sender: TObject);
begin
  if not FUiReady then
    Exit;
  AnchorRight;
end;

/// Keep the two right-hand labels on the right edge. Everything else is placed
/// by the alignment the .lfm declares.
procedure TFormStreamServer.AnchorRight;
begin
  if FBadge = nil then
    Exit;
  FBadge.Left := FHeader.ClientWidth - 24 - FBadge.Width;
  FStatusRight.Left := FStatus.ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormStreamServer.RefreshStat;
var
  nowTick: Cardinal;
  f, d: Integer;
  b: Int64;
  t, p, fl: Double;
  seq: Int64;
  s: string;
begin
  nowTick := GetTickCount;
  if nowTick - FLastSecTick >= 1000 then
    begin
      Rate := TInterlocked.CompareExchange(SecFrames, 0, 0);
      TInterlocked.Exchange(SecFrames, 0);
      FLastSecTick := nowTick;
    end;

  f := TInterlocked.CompareExchange(Frames, 0, 0);
  b := TInterlocked.CompareExchange(Bytes, 0, 0);
  d := TInterlocked.CompareExchange(Dropped, 0, 0);

  FLock.Enter;
  try
    t := LastTemp;
    p := LastPress;
    fl := LastFlow;
    seq := LastSeq;
    s := LastText;
  finally
    FLock.Leave;
  end;

  FValS1.Caption := IntToStr(f);
  FValS2.Caption := FmtBytes(b);
  FValS3.Caption := Format('%d 帧/秒', [Rate]);
  FValS4.Caption := IntToStr(d);
  if seq > 0 then
    begin
      FValT.Caption := Format('%.2f', [t]);
      FValP.Caption := Format('%.2f', [p]);
      FValF.Caption := Format('%.2f', [fl]);
    end;
  FCapSeq.Caption := s;

  // One line every three seconds, so a headless run leaves a readable record of
  // what the counters were doing instead of relying on a screenshot. Posted
  // only when the frame count actually moved: repeating the identical line
  // every tick made a stalled stream look like a working one.
  if (nowTick - FLastLogTick >= 3000) then
    begin
      FLastLogTick := nowTick;
      if (f > 0) and (f <> FLastLoggedFrames) then
        begin
          FLastLoggedFrames := f;
          FLog.Post(Format('已收 %d 帧 / %s · 丢弃 %d · 最近：%s', [f, FmtBytes(b), d, s]));
        end;
    end;

  FStatusRight.Caption := FmtClock;
  AnchorRight;
end;

procedure TFormStreamServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      { Both queues: the stream notify arrives through synchronize. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormStreamServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;
  if not FSrv.StartService(Trim(FEdHost.Text), Word(port)) then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('监听失败，端口 %d 可能被占用', [port]);
      FState.Font.Color := clBad;
      FLog.Post(Format('监听失败：端口 %d 无法绑定', [port]));
      Exit;
    end;
  FRunning := True;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d，等待遥测帧', [Trim(FEdHost.Text), port]));
end;

procedure TFormStreamServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
end;

procedure TFormStreamServer.ChkPauseClick(Sender: TObject);
begin
  if FChkPause.Checked then
    FLog.Post('统计已暂停：帧照旧到达，只是不再计数')
  else
    FLog.Post('统计已恢复');
end;

procedure TFormStreamServer.SrvFrame(Sender: TPeerIO; InData: TDFE);
var
  kind: string;
  seq: Int64;
  temp, press, flow: Double;
  sz: Int64;
begin
  sz := InData.ComputeEncodeSize;
  TInterlocked.Add(Bytes, sz);

  if FChkPause.Checked then
    begin
      TInterlocked.Increment(Dropped);
      Exit;
    end;

  kind := '';
  if InData.Count > 0 then
    kind := InData.Reader.ReadString;
  seq := 0;
  if InData.Count > 0 then
    seq := InData.Reader.ReadInt64;
  temp := 0;
  if InData.Count > 0 then
    temp := InData.Reader.ReadDouble;
  press := 0;
  if InData.Count > 0 then
    press := InData.Reader.ReadDouble;
  flow := 0;
  if InData.Count > 0 then
    flow := InData.Reader.ReadDouble;

  TInterlocked.Increment(Frames);
  TInterlocked.Increment(SecFrames);

  FLock.Enter;
  try
    LastSeq := seq;
    LastTemp := temp;
    LastPress := press;
    LastFlow := flow;
    LastText := Format('%s 第 %d 帧 · %s · 温度 %.2f℃ 压力 %.2f kPa 流量 %.2f L/min',
      [FmtClock, seq, kind, temp, press, flow]);
  finally
    FLock.Leave;
  end;
end;

end.

