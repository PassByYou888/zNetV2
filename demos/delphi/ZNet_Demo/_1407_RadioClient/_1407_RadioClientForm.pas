unit _1407_RadioClientForm;

{ 1407 - broadcast bench, CLIENT side.

  Connects, announces itself, then waits. Every broadcast the server pushes runs
  through the notify registration, which is the direction that is easy to forget:
  the client registers a handler for a command the server sends, not the other
  way round.

  Run several copies of this window at once - that is the point of the pair. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormRadioClient = class(TForm)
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
    FCardHelloBox: TPanel;
    FCardHelloAccent: TShape;
    FCardHelloTitle: TLabel;
    FCardHelloBody: TPanel;
    FCapName: TLabel;
    FEdName: TEdit;
    FBtnHello: TButton;
    FHelloHint: TLabel;
    FCardRecvBox: TPanel;
    FCardRecvAccent: TShape;
    FCardRecvTitle: TLabel;
    FCardRecvBody: TPanel;
    FCapRecv: TLabel;
    FCapLast: TLabel;
    FMemoRecv: TMemo;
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
    procedure BtnHelloClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FLinked: Boolean;
    // Set from the click until the socket answers, so a double click cannot
    // start two handshakes and leave the label showing the loser's result.
    FConnecting: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FRecvCount: Integer;
    FLastRecv: string;
    FRecvList: TStringList;
    FLock: TCriticalSection;





    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);

    procedure CliBroadcast(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormRadioClient: TFormRadioClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
  CHelloH = 138;
  CRecvH = 232;
  CStatusH = 32;
  CDefaultPort = 9950;

procedure TFormRadioClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 广播台 · 客户端（1407）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 820;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;





  FMemoRecv.Font.Assign(UiFont(11, False, CFaceMono));



  FLock := TCriticalSection.Create;
  FRecvList := TStringList.Create;
  FLastRecv := '－';

  FCli := TZNet_Client_CrossSocket.Create;
  FCli.RegisterConsoleNotify('demo/broadcast').OnExecute := CliBroadcast;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1406 服务端。');
end;

procedure TFormRadioClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
  FreeAndNil(FRecvList);
  FreeAndNil(FLock);
end;

procedure TFormRadioClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormRadioClient.DoLayout;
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
  Inc(y, CConnH + CGap);

  FCardHelloBox.SetBounds(CMargin, y, cw, CHelloH);
  FitCardPanel(FCardHelloBox, FCardHelloBody);
  FHelloHint.Width := FCardHelloBody.ClientWidth;
  Inc(y, CHelloH + CGap);

  FCardRecvBox.SetBounds(CMargin, y, cw, CRecvH);
  FitCardPanel(FCardRecvBox, FCardRecvBody);
  FCapRecv.Width := FCardRecvBody.ClientWidth;
  FCapLast.Width := FCardRecvBody.ClientWidth;
  FMemoRecv.SetBounds(0, 52, FCardRecvBody.ClientWidth, FCardRecvBody.ClientHeight - 52);
  Inc(y, CRecvH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormRadioClient.RefreshState;
var
  list: TStringList;
  last: string;
  cnt: Integer;
begin
  FBtnHello.Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := (not FLinked) and (not FConnecting);
  FEdHost.Enabled := (not FLinked) and (not FConnecting);
  FEdPort.Enabled := (not FLinked) and (not FConnecting);
  FEdName.Enabled := (not FLinked) and (not FConnecting);

  list := TStringList.Create;
  try
    FLock.Enter;
    try
      list.Assign(FRecvList);
      last := FLastRecv;
      cnt := FRecvCount;
    finally
      FLock.Leave;
    end;
    if cnt = 0 then
      FCapRecv.Caption := '还没有收到广播。'
    else
      FCapRecv.Caption := Format('已收到 %d 条广播', [cnt]);
    FCapLast.Caption := '最后一条：' + last;
    FMemoRecv.Lines.BeginUpdate;
    try
      FMemoRecv.Lines.Assign(list);
    finally
      FMemoRecv.Lines.EndUpdate;
    end;
  finally
    list.Free;
  end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormRadioClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      CheckThread;
  CheckSynchronize;
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshState;
    end;
end;

procedure TFormRadioClient.BtnHelloClick(Sender: TObject);
var
  name: string;
begin
  if not FLinked then
    Exit;
  name := Trim(FEdName.Text);
  // An empty roster name is worse than no announcement: the server would list
  // the peer with a blank label and nobody could tell who it is.
  if name = '' then
    begin
      FLog.Post('昵称不能为空，先填写再通报');
      FEdName.SetFocus;
      Exit;
    end;
  FEdName.Text := name;
  FCli.SendConsoleNotifyCmd('demo/hello', name);
  FLog.Post('已发送上线通报：' + name);
end;

procedure TFormRadioClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked or FConnecting then
    Exit;
  // A silent fallback to 9950 hid typos; refuse and point at the field instead.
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
  host := Trim(FEdHost.Text);
  if host = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  if Trim(FEdName.Text) = '' then
    begin
      FState.Caption := '昵称不能为空，先填写再连接';
      FState.Font.Color := clBad;
      FEdName.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdPort.Text := IntToStr(port);
  FConnecting := True;
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  RefreshState;
  FCli.AsyncConnectP(host, Word(port),
    procedure(const cState: Boolean)
    begin
      // The socket answers on its worker thread; hand it to the UI thread.
      TThread.Queue(nil,
        procedure
        var
          nm: string;
        begin
          if FClosing then
            Exit;
          FConnecting := False;
          FLinked := cState;
          if cState then
            begin
              FDot.Brush.Color := clOk;
              FDot.Pen.Color := clOk;
              FState.Caption := Format('已连接 %s:%d', [host, port]);
              FState.Font.Color := clOk;
              FLog.Post(Format('连接成功 %s:%d', [host, port]));
              // Announce straight away: the roster is only useful if a client
              // shows up in it without the presenter having to press a second key.
              nm := Trim(FEdName.Text);
              if nm <> '' then
                begin
                  FCli.SendConsoleNotifyCmd('demo/hello', nm);
                  FLog.Post('已自动发送上线通报：' + nm);
                end;
            end
          else
            begin
              FDot.Brush.Color := clBad;
              FDot.Pen.Color := clBad;
              FState.Caption := '连接失败，请确认 1406 已开始监听';
              FState.Font.Color := clBad;
              FLog.Post('连接失败：请先启动 1406 并点击开始监听');
            end;
          RefreshState;
        end);
    end);
end;

procedure TFormRadioClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开连接');
  RefreshState;
end;

procedure TFormRadioClient.CliBroadcast(Sender: TPeerIO; InData: string);
begin
  // Runs on the protocol thread that drains the receive queue, so it stages the
  // line and lets the timer put it on screen.
  FLock.Enter;
  try
    Inc(FRecvCount);
    FLastRecv := InData;
    if FRecvList.Count >= 200 then
      FRecvList.Delete(0);
    FRecvList.Add(Format('%s  %s', [FmtClock, InData]));
  finally
    FLock.Leave;
  end;
end;

end.
