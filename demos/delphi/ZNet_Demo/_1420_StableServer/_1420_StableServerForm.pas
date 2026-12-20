unit _1420_StableServerForm;

{ 1420 - stable session, SERVER side.

  The stable layer keeps a session alive across a dropped socket: the client
  reconnects underneath and the session continues. This side simply answers
  pings on the stable channel and counts them, so the pair can prove that the
  count keeps climbing even when the physical link is cut on purpose. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormStableServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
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
    FHint: TLabel;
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
    FCapLast: TLabel;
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FStableSrv: TZNet_StableServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FPings: Integer;
    FLastText: string;
    FLock: TCriticalSection;




    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);

    procedure SrvPing(Sender: TPeerIO; InData: string; var OutData: string);
  public
  end;

var
  FormStableServer: TFormStableServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 178;
  CStatH = 168;
  CStatusH = 32;
  CDefaultPort = 10050;

procedure TFormStableServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 断线保持台 · 服务端（1420）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 800;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 700;







  FLock := TCriticalSection.Create;
  FLastText := '－';

  FSrv := TPhysicsServer.Create;
  // Two command tables: a stable session is hosted by its own server instance,
  // so the same handler has to be registered on both, or pings sent through the
  // stable channel never reach it.
  FSrv.RegisterConsole('demo/ping').OnExecute := SrvPing;
  FStableSrv := FSrv.StableIO;
  if FStableSrv <> nil then
    FStableSrv.RegisterConsole('demo/ping').OnExecute := SrvPing;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪：稳定层已建立，回声命令 demo/ping 已注册。');
end;

procedure TFormStableServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      // The probe in D:\Temp\probe disposed a physics server in ~200 ms, so the
      // old "hangs on exit" note was simply wrong and leaked the whole server.
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormStableServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormStableServer.DoLayout;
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

  FCardListenBox.SetBounds(CMargin, y, cw, CListenH);
  FitCardPanel(FCardListenBox, FCardListenBody);
  FHint.Width := FCardListenBody.ClientWidth - FHint.Left - 4;
  Inc(y, CListenH + CGap);

  FCardStatBox.SetBounds(CMargin, y, cw, CStatH);
  FitCardPanel(FCardStatBox, FCardStatBody);
  FCapLast.Width := FCardStatBody.ClientWidth;
  Inc(y, CStatH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormStableServer.RefreshStat;
var
  p: Integer;
  s: string;
begin
  p := TInterlocked.CompareExchange(FPings, 0, 0);
  FLock.Enter;
  try
    s := FLastText;
  finally
    FLock.Leave;
  end;
  FValS1.Caption := IntToStr(p);
  if FStableSrv <> nil then
    FValS2.Caption := Format('%d / %d', [FSrv.Count, FStableSrv.Count])
  else
    FValS2.Caption := IntToStr(FSrv.Count);
  if FRunning then
    begin
      FValS3.Caption := '监听中';
      FValS3.Font.Color := clOk;
    end
  else
    begin
      FValS3.Caption := '未启动';
      FValS3.Font.Color := clInkSoft;
    end;
  FCapLast.Caption := '最近一次回声：' + s;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormStableServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThread;
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshStat;
    end;
end;

procedure TFormStableServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Refuse a typo instead of listening on 10050 silently.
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
  if Trim(FEdHost.Text) = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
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
  // 停止监听 shipped disabled and nothing enabled it.
  FEdHost.Text := Trim(FEdHost.Text);
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d（稳定层已就绪）', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d', [Trim(FEdHost.Text), port]));
end;

procedure TFormStableServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
end;

procedure TFormStableServer.SrvPing(Sender: TPeerIO; InData: string;
  var OutData: string);
var
  n: Integer;
begin
  n := TInterlocked.Increment(FPings);
  OutData := Format('pong|%d', [n]);
  FLock.Enter;
  try
    FLastText := Format('%s 收到第 %s 次心跳，回复第 %d 次', [FmtClock, InData, n]);
  finally
    FLock.Leave;
  end;
end;

end.
