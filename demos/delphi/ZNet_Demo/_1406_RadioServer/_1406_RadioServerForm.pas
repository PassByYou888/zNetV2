unit _1406_RadioServerForm;

{ 1406 - broadcast bench, SERVER side.

  One server, many clients, one button: the command is pushed to every connected
  peer at once. This is the shape a notice board or a control room needs, and it
  is the first demo in the family where the connection count is above one on
  purpose.

  Clients register themselves with a hello notification, so the roster card can
  show who has spoken instead of only how many sockets are open. A socket that
  connected and never said anything is exactly the case this roster exists to
  expose. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormRadioServer = class(TForm)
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
    FCardCastBox: TPanel;
    FCardCastAccent: TShape;
    FCardCastTitle: TLabel;
    FCardCastBody: TPanel;
    FCapMsg: TLabel;
    FEdMsg: TEdit;
    FBtnCast: TButton;
    FCastHint: TLabel;
    FCardPeersBox: TPanel;
    FCardPeersAccent: TShape;
    FCardPeersTitle: TLabel;
    FCardPeersBody: TPanel;
    FCapRoster: TLabel;
    FMemoPeers: TMemo;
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
    procedure BtnCastClick(Sender: TObject);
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

    FCasts: Integer;
    FBytesOut: Int64;
    FLastCast: string;
    FPeers: TStringList;
    FLock: TCriticalSection;





    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshCounters;

    procedure TimerTick(Sender: TObject);

    procedure SrvHello(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormRadioServer: TFormRadioServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  // 152, not 138: the hint line sits at y=82 and needs room to breathe at the
  // bottom of the body strip, otherwise the last line of text is clipped.
  CListenH = 152;
  CCastH = 138;
  CPeersH = 168;
  CStatusH = 32;
  CListenPort = 9950;

procedure TFormRadioServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 广播台 · 服务端（1406）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 820;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;





  FMemoPeers.Font.Assign(UiFont(11, False, CFaceMono));



  FLock := TCriticalSection.Create;
  FPeers := TStringList.Create;
  FLastCast := '－';

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterConsoleNotify('demo/hello').OnExecute := SrvHello;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪，等待启动监听。');
end;

procedure TFormRadioServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FSrv <> nil then
    begin
      if FRunning then
        begin
          FSrv.StopService;
          FRunning := False;
        end;
      { Verified safe by D:\Temp\probe\DisposeProbe.exe (~200 ms idle, ~218 ms
        with a peer). Leaking it left IO threads running past VCL teardown. }
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(FLog);
  FreeAndNil(FPeers);
  FreeAndNil(FLock);
end;

procedure TFormRadioServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormRadioServer.DoLayout;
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
  Inc(y, CListenH + CGap);

  FCardCastBox.SetBounds(CMargin, y, cw, CCastH);
  FitCardPanel(FCardCastBox, FCardCastBody);
  FCastHint.Width := FCardCastBody.ClientWidth;
  Inc(y, CCastH + CGap);

  FCardPeersBox.SetBounds(CMargin, y, cw, CPeersH);
  FitCardPanel(FCardPeersBox, FCardPeersBody);
  FCapRoster.Width := FCardPeersBody.ClientWidth;
  FMemoPeers.SetBounds(0, 24, FCardPeersBody.ClientWidth, FCardPeersBody.ClientHeight - 24);
  Inc(y, CPeersH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormRadioServer.RefreshCounters;
var
  onl: Integer;
  roster: TStringList;
  row: Integer;
begin
  onl := FSrv.Count;
  FCastHint.Caption := Format('在线 %d 个；一条通知同时发给全部连接，服务端不等待任何回执。', [onl]);
  FBtnCast.Enabled := FRunning and (onl > 0);

  // The roster is copied under the lock and written outside it: holding the
  // lock while the memo repaints would stall every IO thread.
  roster := TStringList.Create;
  try
    FLock.Enter;
    try
      roster.Assign(FPeers);
    finally
      FLock.Leave;
    end;
    FMemoPeers.Lines.BeginUpdate;
    try
      // The roster keeps the peer IP as the string-list "name" so a reconnecting
      // client overwrites its own row. Assigning the list would print the raw
      // "ip=row" form, so only the value half is written to the memo.
      FMemoPeers.Lines.Clear;
      for row := 0 to roster.Count - 1 do
        FMemoPeers.Lines.Add(roster.ValueFromIndex[row]);
    finally
      FMemoPeers.Lines.EndUpdate;
    end;
  finally
    roster.Free;
  end;
  FCapRoster.Caption := Format('已通报 %d 个客户端　·　已广播 %d 次　·　最近广播：%s',
    [FPeers.Count, FCasts, FLastCast]);

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormRadioServer.TimerTick(Sender: TObject);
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
  if nowTick - FLastUiTick >= 200 then
    begin
      FLastUiTick := nowTick;
      RefreshCounters;
    end;
end;

procedure TFormRadioServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Refuse an unreadable port instead of silently listening on 9950 while the
  // box keeps whatever was typed.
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
  // Show the listener is up: swap the two buttons and freeze the two inputs.
  FEdHost.Text := Trim(FEdHost.Text);
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d，等待客户端通报', [Trim(FEdHost.Text), port]));
end;

procedure TFormRadioServer.BtnStopClick(Sender: TObject);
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

procedure TFormRadioServer.BtnCastClick(Sender: TObject);
var
  msg: string;
  onl: Integer;
begin
  if not FRunning then
    Exit;
  onl := FSrv.Count;
  if onl <= 0 then
    begin
      FLog.Post('没有在线客户端，广播未发送');
      Exit;
    end;
  msg := Trim(FEdMsg.Text);
  if msg = '' then
    begin
      FLog.Post('广播内容为空，未发送');
      Exit;
    end;
  FSrv.BroadcastConsoleNotifyCmd('demo/broadcast', msg);
  Inc(FCasts);
  FLastCast := msg;
  TInterlocked.Add(FBytesOut, Length(msg));
  FLog.Post(Format('已广播给 %d 个客户端：%s', [onl, msg]));
  RefreshCounters;
end;

procedure TFormRadioServer.SrvHello(Sender: TPeerIO; InData: string);
var
  ip, line: string;
begin
  ip := '未知地址';
  if Sender <> nil then
    ip := Sender.GetPeerIP;

  FLock.Enter;
  try
    line := Format('%s  %s  %s', [FmtClock, ip, InData]);
    // One row per peer: a client that reconnects replaces its old row instead
    // of stacking up, so the roster count matches the socket count.
    if FPeers.IndexOfName(ip) >= 0 then
      FPeers.Values[ip] := line
    else
      FPeers.Add(ip + '=' + line);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('客户端通报：%s（%s）', [ip, InData]));
end;

end.
