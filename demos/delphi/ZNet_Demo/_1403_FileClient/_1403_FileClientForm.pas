unit _1403_FileClientForm;

{ 1403 - file service over a double tunnel, CLIENT side.

  Two physical links, one service. The port mapping is the part people get
  wrong, so it is written on screen and not just in a comment:

    this client's RECEIVE tunnel connects to the SERVER's SEND port
    this client's SEND tunnel    connects to the SERVER's RECEIVE port

  AsyncConnectP takes both ports from the client's point of view, which is why
  the two fields below are 9931 and 9930 rather than 9930 and 9931.

  After both links are up the pairing handshake still has to run. Until it does,
  FileSystem stays false and every file command is silently dropped by the
  server - which is exactly the symptom this demo is here to make visible. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.Net.DoubleTunnelIO.NoAuth, Z.UnicodeMixedLib,
  Z.Status,
  _1400_Kit;

type
  TFormFileClient = class(TForm)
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
    FCapRecv: TLabel;
    FEdRecv: TEdit;
    FCapSend: TLabel;
    FEdSend: TEdit;
    FBtnConn: TButton;
    FBtnDisc: TButton;
    FDot: TShape;
    FState: TLabel;
    FCapMap: TLabel;
    FCardActBox: TPanel;
    FCardActAccent: TShape;
    FCardActTitle: TLabel;
    FCardActBody: TPanel;
    FCapFile: TLabel;
    FEdFile: TEdit;
    FBtnInfo: TButton;
    FBtnPull: TButton;
    FCapInfo: TLabel;
    FCapPull: TLabel;
    FCardStatusBox: TPanel;
    FCardStatusAccent: TShape;
    FCardStatusTitle: TLabel;
    FCardStatusBody: TPanel;
    FCapStream: TLabel;
    FMemoStatus: TMemo;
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
    procedure BtnInfoClick(Sender: TObject);
    procedure BtnPullClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FRecvCli: TZNet_Client_CrossSocket;
    FSendCli: TZNet_Client_CrossSocket;
    FClient: TDTClient_NoAuth;
    FTimer: TTimer;
    FClosing: Boolean;
    FHooked: Boolean;
    FLastUiTick: Cardinal;

    FPhysReady: Integer;
    FLinked: Integer;
    FLinkNote: Boolean;
    FInfoDone: Integer;
    FInfoExisted: Integer;
    FInfoSize: Int64;
    FPullDone: Integer;
    FPullSize: Int64;
    FPullMd5: string;
    FPullTick: Cardinal;
    FAskTick: Cardinal;

    FStatusLog: TStringList;
    FLock: TCriticalSection;





    FLog: TLogPump;


    procedure DoLayout;
    procedure MaybePair;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);

    procedure OnFileInfo(const UserData: Pointer; const UserObject: TCore_Object;
      const fileName: string; const Existed: Boolean; const fSiz: Int64);
    procedure OnFileData(const UserData: Pointer; const UserObject: TCore_Object;
      stream: TCore_Stream; const fileName: string);
  public
  end;

var
  FormFileClient: TFormFileClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 186;
  CActH = 178;
  CStreamH = 168;
  CStatusH = 32;
  // Client side view of the ports; see the mapping note at the top.
  CDefaultRecvPort = 9931;
  CDefaultSendPort = 9930;
  CPayloadSize = 48 * 1024;

/// The payload the server serves is generated from a fixed formula, so the
/// client can rebuild the same bytes locally and compare digests without the
/// server having to send a checksum down a second channel.
function ExpectedMd5: string;
var
  buf: TMemoryStream;
  p: PInt64;
  i: Int64;
begin
  buf := TMemoryStream.Create;
  try
    buf.SetSize(CPayloadSize);
    p := buf.Memory;
    for i := 1 to CPayloadSize div SizeOf(Int64) do
      begin
        p^ := (i * 2654435761) xor Int64($5A5A5A5A);
        Inc(p);
      end;
    Result := umlMD5Char(buf.Memory, buf.Size).Text;
  finally
    buf.Free;
  end;
end;

function StreamMd5(AStream: TStream): string;
var
  ms: TMemoryStream;
begin
  Result := '';
  if AStream = nil then
    Exit;
  ms := TMemoryStream.Create;
  try
    AStream.Position := 0;
    ms.CopyFrom(AStream, AStream.Size);
    Result := umlMD5Char(ms.Memory, ms.Size).Text;
  finally
    ms.Free;
  end;
end;

procedure TFormFileClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 双隧道文件服务 · 客户端（1403）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 860;
  Constraints.MinWidth := 940;
  // 820, not 760: the three cards above plus the status bar need 716 px, and a
  // log strip below ~96 px is not worth showing, so the window must not be
  // allowed to shrink into a 40 px log the user can barely read.
  Constraints.MinHeight := 820;





  FMemoStatus.Font.Assign(UiFont(11, False, CFaceMono));



  FLock := TCriticalSection.Create;
  FStatusLog := TStringList.Create;

  FRecvCli := TZNet_Client_CrossSocket.Create;
  FSendCli := TZNet_Client_CrossSocket.Create;
  FClient := TDTClient_NoAuth.Create(FRecvCli, FSendCli);
  FClient.RegisterCommand;
  FClient.WaitCommandTimeout := 8000;

  AddDoStatusHookP(FClient,
    procedure(Text_: string; const ID: Integer)
    begin
      FLock.Enter;
      try
        FStatusLog.Add(Text_);
        while FStatusLog.Count > 40 do
          FStatusLog.Delete(0);
      finally
        FLock.Leave;
      end;
    end);
  FHooked := True;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1402 服务端并点击启动文件服务。');
end;

procedure TFormFileClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FHooked and (FClient <> nil) then
    begin
      DeleteDoStatusHook(FClient);
      FHooked := False;
    end;
  if FClient <> nil then
    begin
      if FClient.Connected then
        FClient.Disconnect;
      DisposeObject(FClient);
      FClient := nil;
    end;
  if FRecvCli <> nil then
    DisposeObject(FRecvCli);
  if FSendCli <> nil then
    DisposeObject(FSendCli);
  FreeAndNil(FStatusLog);
  FreeAndNil(FLock);
end;

procedure TFormFileClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormFileClient.DoLayout;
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
  FCapMap.Width := FCardConnBody.ClientWidth;
  Inc(y, CConnH + CGap);

  FCardActBox.SetBounds(CMargin, y, cw, CActH);
  FitCardPanel(FCardActBox, FCardActBody);
  FCapInfo.Width := FCardActBody.ClientWidth;
  FCapPull.Width := FCardActBody.ClientWidth;
  Inc(y, CActH + CGap);

  FCardStatusBox.SetBounds(CMargin, y, cw, CStreamH);
  FitCardPanel(FCardStatusBox, FCardStatusBody);
  FCapStream.Width := FCardStatusBody.ClientWidth;
  FMemoStatus.SetBounds(0, 24, FCardStatusBody.ClientWidth, FCardStatusBody.ClientHeight - 24);
  Inc(y, CStreamH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

/// The pairing handshake must start on the UI thread: it issues a wait command
/// of its own, so running it inside a network callback would deadlock.
procedure TFormFileClient.MaybePair;
begin
  if (TInterlocked.CompareExchange(FPhysReady, 0, 0) = 1) and
    (TInterlocked.CompareExchange(FLinked, 0, 0) = 0) then
    begin
      TInterlocked.Exchange(FLinked, 2);
      FState.Caption := '两条链路已建立，正在配对 ...';
      FState.Font.Color := clWarn;
      FLog.Post('两条物理链路已建立，开始 TunnelLink 配对');
      FClient.TunnelLinkP(
        procedure(const State: Boolean)
        begin
          if State then
            TInterlocked.Exchange(FLinked, 1)
          else
            TInterlocked.Exchange(FLinked, -1);
        end);
    end;
end;

procedure TFormFileClient.RefreshState;
var
  link, infoDone, pullDone, phys: Integer;
  batch: TStringList;
begin
  phys := TInterlocked.CompareExchange(FPhysReady, 0, 0);
  link := TInterlocked.CompareExchange(FLinked, 0, 0);
  { The async completion of TunnelLinkP is not delivered on this build (the same
    thing 1492 hit), so waiting for its callback alone leaves the panel stuck on
    "正在配对 ..." while the tunnel is in fact up. The client itself knows: once
    LinkOk flips, promote the state from the polling side. }
  if (link = 2) and FClient.LinkOk then
    begin
      TInterlocked.Exchange(FLinked, 1);
      link := 1;
    end;
  if link = 1 then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已配对　文件系统=%s　链路=%s',
        [BoolToStr(FClient.FileSystem, True), BoolToStr(FClient.LinkOk, True)]);
      FState.Font.Color := clOk;
      if not FLinkNote then
        begin
          FLinkNote := True;
          FLog.Post('配对完成：两条隧道已打通，文件通道可用');
        end;
    end
  else if link = 2 then
    begin
      FDot.Brush.Color := clWarn;
      FDot.Pen.Color := clWarn;
      FState.Caption := '正在配对 ...';
      FState.Font.Color := clWarn;
    end
  else if link < 0 then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '配对失败：一条链路被拒绝或握手超时';
      FState.Font.Color := clBad;
    end
  else if phys = 1 then
    begin
      FState.Caption := '物理链路已建立，等待配对';
      FState.Font.Color := clWarn;
    end
  else if phys < 0 then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1402 已启动文件服务';
      FState.Font.Color := clBad;
    end;

  FBtnInfo.Enabled := link = 1;
  FBtnPull.Enabled := link = 1;
  FBtnConn.Enabled := phys = 0;
  FBtnDisc.Enabled := phys <> 0;
  // While a tunnel pair is up its ports are in use; leaving the fields editable
  // only invites a change that cannot take effect until the next connect.
  FEdHost.Enabled := phys = 0;
  FEdRecv.Enabled := phys = 0;
  FEdSend.Enabled := phys = 0;

  infoDone := TInterlocked.CompareExchange(FInfoDone, 0, 0);
  if infoDone = 1 then
    begin
      if TInterlocked.CompareExchange(FInfoExisted, 0, 0) = 1 then
        begin
          FCapInfo.Caption := Format('信息：服务端确认存在，大小 %s',
            [FmtBytes(TInterlocked.CompareExchange(FInfoSize, 0, 0))]);
          FCapInfo.Font.Color := clOk;
        end
      else
        begin
          FCapInfo.Caption := '信息：服务端说不存在这个文件';
          FCapInfo.Font.Color := clBad;
        end;
    end;

  pullDone := TInterlocked.CompareExchange(FPullDone, 0, 0);
  if pullDone = 1 then
    begin
      if FPullMd5 = ExpectedMd5 then
        begin
          FCapPull.Caption := Format('下载：%s，md5 与本地重建一致（耗时 %d ms）',
            [FmtBytes(FPullSize), GetTickCount - FPullTick]);
          FCapPull.Font.Color := clOk;
        end
      else
        begin
          FCapPull.Caption := Format('下载：%s，md5 不一致（收到 %s）',
            [FmtBytes(FPullSize), FPullMd5]);
          FCapPull.Font.Color := clBad;
        end;
    end;

  batch := TStringList.Create;
  try
    FLock.Enter;
    try
      batch.Assign(FStatusLog);
    finally
      FLock.Leave;
    end;
    FCapStream.Caption := Format('最近 %d 条库状态（原样输出）', [batch.Count]);
    FMemoStatus.Lines.BeginUpdate;
    try
      FMemoStatus.Lines.Assign(batch);
    finally
      FMemoStatus.Lines.EndUpdate;
    end;
    if FMemoStatus.Lines.Count > 0 then
      FMemoStatus.Perform(EM_SCROLLCARET, 0, 0);
  finally
    batch.Free;
  end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormFileClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FClient <> nil then
    FClient.Progress;
  CheckThread;
  CheckSynchronize;
  FLog.Drain;
  MaybePair;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshState;
    end;
end;

procedure TFormFileClient.BtnConnClick(Sender: TObject);
var
  host: string;
  rp, sp: Integer;
begin
  if TInterlocked.CompareExchange(FPhysReady, 0, 0) <> 0 then
    Exit;
  host := Trim(FEdHost.Text);
  // Two tunnel ports: report which one is unreadable instead of falling back to
  // 9931/9930 behind the user's back.
  if not TryStrToInt(Trim(FEdRecv.Text), rp) then
    begin
      FState.Caption := '接收隧道端口要填数字';
      FState.Font.Color := clBad;
      FEdRecv.SetFocus;
      FEdRecv.SelectAll;
      Exit;
    end;
  if not TryStrToInt(Trim(FEdSend.Text), sp) then
    begin
      FState.Caption := '发送隧道端口要填数字';
      FState.Font.Color := clBad;
      FEdSend.SetFocus;
      FEdSend.SelectAll;
      Exit;
    end;
  if (rp <= 0) or (rp > 65535) or (sp <= 0) or (sp > 65535) then
    begin
      FState.Caption := '端口超出 1~65535';
      FState.Font.Color := clBad;
      Exit;
    end;
  if host = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  FEdHost.Text := host;
  FEdRecv.Text := IntToStr(rp);
  FEdSend.Text := IntToStr(sp);
  FState.Caption := '正在连接两条链路 ...';
  FState.Font.Color := clWarn;
  FLog.Post(Format('连接 %s：本端接收隧道 %d，本端发送隧道 %d', [host, rp, sp]));
  // AsyncConnectP takes the ports from this client's point of view: receive
  // tunnel first, send tunnel second.
  FClient.AsyncConnectP(host, Word(rp), Word(sp),
    procedure(const State: Boolean)
    begin
      if State then
        begin
          TInterlocked.Exchange(FPhysReady, 1);
          FLog.Post('两条链路连接成功');
        end
      else
        begin
          TInterlocked.Exchange(FPhysReady, -1);
          FLog.Post('两条链路连接失败');
        end;
    end);
end;

procedure TFormFileClient.BtnDiscClick(Sender: TObject);
begin
  if TInterlocked.CompareExchange(FPhysReady, 0, 0) = 0 then
    Exit;
  if FClient.Connected then
    FClient.Disconnect;
  TInterlocked.Exchange(FPhysReady, 0);
  TInterlocked.Exchange(FLinked, 0);
  TInterlocked.Exchange(FInfoDone, 0);
  TInterlocked.Exchange(FPullDone, 0);
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  FLog.Post('已断开双隧道');
end;

procedure TFormFileClient.BtnInfoClick(Sender: TObject);
begin
  if TInterlocked.CompareExchange(FLinked, 0, 0) <> 1 then
    Exit;
  TInterlocked.Exchange(FInfoDone, 0);
  FCapInfo.Caption := '信息：查询中 ...';
  FCapInfo.Font.Color := clWarn;
  FAskTick := GetTickCount;
  FLog.Post('查询文件信息：' + Trim(FEdFile.Text));
  FClient.GetFileInfoP(Trim(FEdFile.Text), nil, nil, OnFileInfo);
end;

procedure TFormFileClient.BtnPullClick(Sender: TObject);
begin
  if TInterlocked.CompareExchange(FLinked, 0, 0) <> 1 then
    Exit;
  TInterlocked.Exchange(FPullDone, 0);
  FPullSize := 0;
  FPullMd5 := '';
  FPullTick := GetTickCount;
  FCapPull.Caption := '下载：请求中 ...';
  FCapPull.Font.Color := clWarn;
  FLog.Post('开始下载：' + Trim(FEdFile.Text));
  // Empty save path: the bytes come back through the callback, so the demo does
  // not write anything next to the executable.
  FClient.GetFileP(Trim(FEdFile.Text), '', nil, nil, OnFileData);
end;

procedure TFormFileClient.OnFileInfo(const UserData: Pointer;
  const UserObject: TCore_Object; const fileName: string;
  const Existed: Boolean; const fSiz: Int64);
begin
  // Runs on a network thread: only atomic counters are touched here.
  TInterlocked.Exchange(FInfoExisted, Ord(Existed));
  TInterlocked.Exchange(FInfoSize, fSiz);
  TInterlocked.Exchange(FInfoDone, 1);
  FLog.Post(Format('信息回调：%s 存在=%s 大小=%s',
    [fileName, BoolToStr(Existed, True), FmtBytes(fSiz)]));
end;

procedure TFormFileClient.OnFileData(const UserData: Pointer;
  const UserObject: TCore_Object; stream: TCore_Stream; const fileName: string);
begin
  FPullSize := stream.Size;
  FPullMd5 := StreamMd5(stream);
  TInterlocked.Exchange(FPullDone, 1);
  FLog.Post(Format('下载回调：%s 收到 %s', [fileName, FmtBytes(stream.Size)]));
end;

end.
