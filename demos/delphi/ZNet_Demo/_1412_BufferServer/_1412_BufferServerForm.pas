unit _1412_BufferServerForm;

{ 1412 - complete-buffer bench, SERVER side.

  A complete buffer is one shot: the whole block arrives at the handler as a
  raw pointer plus a length, with no framing, no chunk callbacks and no reply
  channel. It is the cheapest way to hand a block of memory to the peer, and the
  reason it needs its own demo is that the application has to carry its own
  integrity check - the library will not do it for you.

  Layout used by the pair: [32 bytes of md5 text][payload]. The client fills the
  digest, the server recomputes it over the payload and answers with a console
  notification, because a complete-buffer handler has no OutData to write to. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormBufferServer = class(TForm)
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
    FCapS4: TLabel;
    FValS4: TLabel;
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
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FBlocks: Integer;
    FBytesIn: Int64;
    FOk: Integer;
    FBad: Integer;
    FLastText: string;
    FLock: TCriticalSection;




    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshCounters;

    procedure TimerTick(Sender: TObject);

    procedure SrvBuffer(Sender: TPeerIO; InData: PByte; DataSize: NativeInt);
  public
  end;

var
  FormBufferServer: TFormBufferServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CStatH = 172;
  CStatusH = 32;
  CDefaultPort = 10010;
  CMd5Len = 32;

procedure TFormBufferServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 完整缓冲台 · 服务端（1412）';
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
  FSrv.RegisterCompleteBuffer('demo/cbuf').OnExecute := SrvBuffer;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪：完整缓冲命令 demo/cbuf 已注册。');
end;

procedure TFormBufferServer.FormDestroy(Sender: TObject);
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
      { Disposal measured safe (D:\Temp\probe\DisposeProbe*.exe, ~200 ms with or
        without a peer); the old "it hangs" note was wrong and the leak kept IO
        threads alive past VCL teardown. }
      DisposeObject(FSrv);
      FSrv := nil;
    end;
  FreeAndNil(FLog);
  FreeAndNil(FLock);
end;

procedure TFormBufferServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormBufferServer.DoLayout;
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

procedure TFormBufferServer.RefreshCounters;
var
  last: string;
begin
  FValS1.Caption := IntToStr(TInterlocked.CompareExchange(FBlocks, 0, 0));
  FValS2.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesIn, 0, 0));
  FValS3.Caption := IntToStr(TInterlocked.CompareExchange(FOk, 0, 0));
  FValS4.Caption := IntToStr(TInterlocked.CompareExchange(FBad, 0, 0));

  FLock.Enter;
  try
    last := FLastText;
  finally
    FLock.Leave;
  end;
  FCapLast.Caption := '最近一块：' + last;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormBufferServer.TimerTick(Sender: TObject);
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
      RefreshCounters;
    end;
end;

procedure TFormBufferServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Report a bad port instead of binding 10010 behind a box that shows garbage.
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
  // A running listener must look running: buttons swapped, inputs frozen.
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
  FLog.Post(Format('已开始监听 %s:%d，等待完整缓冲', [Trim(FEdHost.Text), port]));
end;

procedure TFormBufferServer.BtnStopClick(Sender: TObject);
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

procedure TFormBufferServer.SrvBuffer(Sender: TPeerIO; InData: PByte; DataSize: NativeInt);
var
  claim, real_, verdict, flag: string;
  rawClaim: AnsiString;
  payload: PByte;
  payloadSize: NativeInt;
  pass: Boolean;
begin
  TInterlocked.Increment(FBlocks);
  payloadSize := DataSize - CMd5Len;
  if payloadSize < 0 then
    begin
      TInterlocked.Increment(FBad);
      FLock.Enter;
      try
        FLastText := Format('%s 收到 %d 字节，连 32 字节摘要都不够，已拒绝',
          [FmtClock, DataSize]);
      finally
        FLock.Leave;
      end;
      FLog.Post(Format('拒绝：块只有 %d 字节', [DataSize]));
      Exit;
    end;

  payload := InData;
  Inc(payload, CMd5Len);
  // The digest arrives as 32 plain bytes with no terminator; read it as ANSI,
  // not as UTF-16, or the claim turns into mojibake.
  SetLength(rawClaim, CMd5Len);
  Move(InData^, rawClaim[1], CMd5Len);
  claim := Trim(string(rawClaim));
  real_ := umlMD5Char(payload, payloadSize).Text;
  pass := SameText(claim, real_);
  if pass then
    begin
      verdict := '校验一致';
      flag := 'OK';
    end
  else
    begin
      verdict := '校验不一致';
      flag := 'BAD';
    end;

  TInterlocked.Add(FBytesIn, DataSize);
  if pass then
    TInterlocked.Increment(FOk)
  else
    TInterlocked.Increment(FBad);

  FLock.Enter;
  try
    FLastText := Format('%s  %s 数据 %s  声明 %s / 实算 %s',
      [FmtClock, verdict, FmtBytes(payloadSize), Copy(claim, 1, 8), Copy(real_, 1, 8)]);
  finally
    FLock.Leave;
  end;

  // A complete-buffer handler has no OutData, so the answer goes back as a
  // console notification to this one peer.
  if Sender <> nil then
      FSrv.SendConsoleNotifyCmd(Sender, 'demo/cbuf/ack',
        Format('%s|%d|%s', [flag, payloadSize, real_]));

  FLog.Post(Format('收到一块：数据 %s，%s', [FmtBytes(payloadSize), verdict]));
end;

end.
