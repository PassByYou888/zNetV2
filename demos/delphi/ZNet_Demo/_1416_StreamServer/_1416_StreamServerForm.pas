unit _1416_StreamServerForm;

{ 1416 - telemetry subscription, SERVER side.

  A stream notification is the "many small frames, no answer" channel: the
  client pushes frames as fast as it likes and never waits. Unlike the 1404 big
  stream (one large transfer split into parts), this demo is about a continuous
  feed - the server counts frames, measures the arrival rate and can stop
  accounting at any moment to show how frames keep coming anyway. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormStreamServer = class(TForm)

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
    FChkPause: TCheckBox;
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

    Frames: Integer;
    Bytes: Int64;
    Dropped: Integer;
    SecFrames: Integer;
    Rate: Integer;
    FLastSecTick: Cardinal;

    LastTemp, LastPress, LastFlow: Double;
    LastSeq: Int64;
    LastText: string;
    FLock: TCriticalSection;





    FLog: TLogPump;


    procedure RefreshStat;

    procedure TimerTick(Sender: TObject);
    procedure ChkPauseClick(Sender: TObject);

    procedure SrvFrame(Sender: TPeerIO; InData: TDFE);
  public
  end;

var
  FormStreamServer: TFormStreamServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 178;
  CStatH = 132;
  CValsH = 148;
  CStatusH = 32;
  CDefaultPort = 10030;

procedure TFormStreamServer.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 遥测订阅台 · 服务端（1416）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 840;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 740;



  FChkPause.OnClick := ChkPauseClick;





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
  { layout lives in the .dfm: every card is alTop with AlignWithMargins }
end;

procedure TFormStreamServer.RefreshStat;
var
  nowTick: Cardinal;
  f: Integer;
  b: Int64;
  d: Integer;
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

  FStatusRight.Caption := FmtClock;
end;

procedure TFormStreamServer.TimerTick(Sender: TObject);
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
