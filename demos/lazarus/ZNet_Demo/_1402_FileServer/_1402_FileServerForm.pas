{$mode delphi}{$H+}
unit _1402_FileServerForm;

{ 1402 - file service over a double tunnel, SERVER side.

  Two listening sockets, one service. The receive tunnel carries the commands,
  the send tunnel carries the file bytes, so a download can never stall the
  control channel. That split is the whole reason this pair exists: every higher
  service in the stack (net disk, fs family, user database) is built on it.

  The shared folder lives next to the executable, never at an absolute path, so
  the whole pair can be copied to another machine and still serve. It is the
  folder - not the process directory - that holds the payload.

  The library reports handshake refusals only through its status stream, so that
  stream is shown verbatim on screen: it is the only place the reason exists.

  Port notes (Lazarus/FPC):
  - Transport is TPhysicsServer, not the TPhysicsServer alias; the FPC
    CrossSocket backend behind that alias cannot finish a ZNet handshake on this
    build (see _PORT_STATUS.md, "transport backend").
  - The status hook is AddDoStatusHookM with a form method: FPC has no anonymous
    methods, and the hook outlives the call that installs it. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.Net, Z.UnicodeMixedLib, Z.Status,
  Z.Net.DoubleTunnelIO.NoAuth, Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormFileServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardSrvBox: TPanel;
    FCardSrvAccent: TShape;
    FCardSrvTitle: TLabel;
    FCardSrvBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapRecv: TLabel;
    FEdRecv: TEdit;
    FCapSend: TLabel;
    FEdSend: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FCapShare: TLabel;
    FCapPayload: TLabel;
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
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FRecvSrv: TPhysicsServer;
    FSendSrv: TPhysicsServer;
    FService: TDTService_NoAuth;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FHooked: Boolean;
    FLastUiTick: Cardinal;

    FShareDir: string;
    FFileName: string;
    FSourceMd5: string;
    FSourceSize: Int64;

    FStatusLog: TStringList;
    FLock: TCriticalSection;

    FLog: TLogPump;

    procedure DoLayout;
    procedure PrepareShare;
    procedure RefreshCounters;

    procedure TimerTick(Sender: TObject);
    // Status hook from Z.Status: a method, so it survives this call and can run
    // on a worker thread.
    procedure SvcStatus(Text_: string; const ID: Integer);
  public
  end;

var
  FormFileServer: TFormFileServer;

implementation

{$R *.lfm}

// TEMP is handed to us in 8.3 form (ADMINI~1); show the readable path instead.
//
// FPC 3.2.2 ships no GetLongPathName wrapper (neither the A nor the W entry
// point is declared in the Windows unit), so this build cannot undo the short
// name. The path is still correct and usable - only the label is uglier - so the
// value is passed through unchanged rather than being guessed at.
function ReadablePath(const S: string): string;
begin
  Result := S;
end;

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CSrvH = 210;
  CStreamH = 200;
  CStatusH = 32;
  CDefaultRecvPort = 9930;
  CDefaultSendPort = 9931;
  CPayloadSize = 48 * 1024;
  // EM_SCROLLCARET. The Kit keeps its own private copy; this unit needs the
  // value too and the constant is not exported.
  CEM_SCROLLCARET = $00B7;

procedure TFormFileServer.FormCreate(Sender: TObject);
begin
  // Trailing delimiter is mandatory: the service combines this with its own
  // file names, and without it the payload lands beside the folder.
  //
  // The share directory must be a local drive path. umlCombineWinFileName in
  // Z.UnicodeMixedLib collapses every doubled backslash inside the result, so a
  // UNC share ("\\host\share\...") turns into "\host\share\..." and the library
  // then answers "filename invailed" for every request. Running this demo from a
  // mapped network drive therefore falls back to the local TEMP folder; that
  // keeps the demo copy-anywhere while staying on a real drive letter.
  FShareDir := ExtractFilePath(ParamStr(0)) + '_1402_FileServer_share';
  if Copy(FShareDir, 1, 2) = '\\' then
    FShareDir := GetEnvironmentVariable('TEMP') + '\ZNetDemo\_1402_FileServer_share';
  FShareDir := IncludeTrailingPathDelimiter(ReadablePath(FShareDir));
  FFileName := '_1402_FileServer_payload.bin';

  FLock := TCriticalSection.Create;
  FStatusLog := TStringList.Create;

  FRecvSrv := TPhysicsServer.Create;
  FSendSrv := TPhysicsServer.Create;
  FService := TDTService_NoAuth.Create(FRecvSrv, FSendSrv);
  FService.FileSystem := True;
  FService.FileShareDirectory := FShareDir;
  FService.RegisterCommand;

  AddDoStatusHookM(FService, SvcStatus);
  FHooked := True;

  // The pump has to exist before PrepareShare: that routine logs whether it
  // created the payload or reused it.
  FLog := TLogPump.Create(FMemo, 4096);
  PrepareShare;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog.Post('服务端已就绪，共享目录已准备。');
end;

procedure TFormFileServer.SvcStatus(Text_: string; const ID: Integer);
begin
  // Runs wherever the library emits the line, so only the guarded list is
  // touched here; RefreshCounters paints it on the UI tick.
  FLock.Enter;
  try
    FStatusLog.Add(Text_);
    while FStatusLog.Count > 40 do
      FStatusLog.Delete(0);
  finally
    FLock.Leave;
  end;
  // Mirror into the exit log, not into the on-screen log: the same library
  // lines are already painted in the status panel above, and printing them
  // twice on one page reads like a bug. EvidenceNote writes the run log, so
  // the file still records whether a client attached and how much it moved.
  // Called outside FLock: it touches the disk, and a slow share must not stall
  // the UI thread that also wants this lock.
  EvidenceNote(Text_);
end;

procedure TFormFileServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FHooked and (FService <> nil) then
    begin
      DeleteDoStatusHook(FService);
      FHooked := False;
    end;
  if FService <> nil then
    begin
      DisposeObject(FService);
      FService := nil;
    end;
  if FRecvSrv <> nil then
    begin
      FRecvSrv.StopService;
      DisposeObject(FRecvSrv);
      FRecvSrv := nil;
    end;
  if FSendSrv <> nil then
    begin
      FSendSrv.StopService;
      DisposeObject(FSendSrv);
      FSendSrv := nil;
    end;
  FreeAndNil(FStatusLog);
  FreeAndNil(FLock);
end;

procedure TFormFileServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

/// Create the shared folder and a deterministic payload inside it. The payload
/// is regenerated only when missing, so two runs serve the same bytes and the
/// file on disk stays as evidence.
procedure TFormFileServer.PrepareShare;
var
  path: string;
  fs: TFileStream;
  buf: TMemoryStream;
  p: PInt64;
  i: Int64;
begin
  ForceDirectories(FShareDir);
  path := FShareDir + FFileName;

  buf := TMemoryStream.Create;
  try
    buf.SetSize(CPayloadSize);
    p := buf.Memory;
    for i := 1 to CPayloadSize div SizeOf(Int64) do
      begin
        p^ := (i * 2654435761) xor Int64($5A5A5A5A);
        Inc(p);
      end;
    FSourceMd5 := umlMD5Char(PByte(buf.Memory), buf.Size).Text;
    FSourceSize := buf.Size;

    if not FileExists(path) then
      begin
        fs := TFileStream.Create(path, fmCreate);
        try
          buf.Position := 0;
          fs.CopyFrom(buf, buf.Size);
        finally
          fs.Free;
        end;
        FLog.Post('已生成载体文件：' + FFileName);
      end
    else
      FLog.Post('复用已有载体文件：' + FFileName);
  finally
    buf.Free;
  end;

  FCapShare.Caption := '共享目录（库只认本地盘路径）：' + FShareDir;
  FCapPayload.Caption := Format('载体文件 %s，%s，md5 %s',
    [FFileName, FmtBytes(FSourceSize), FSourceMd5]);
end;

procedure TFormFileServer.DoLayout;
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

  FCardSrvBox.SetBounds(CMargin, y, cw, CSrvH);
  FitCardPanel(FCardSrvBox, FCardSrvBody);
  FCapShare.Width := FCardSrvBody.ClientWidth;
  FCapPayload.Width := FCardSrvBody.ClientWidth;
  Inc(y, CSrvH + CGap);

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

procedure TFormFileServer.RefreshCounters;
var
  batch: TStringList;
begin
  batch := TStringList.Create;
  try
    FLock.Enter;
    try
      batch.Assign(FStatusLog);
    finally
      FLock.Leave;
    end;
    FCapStream.Caption := Format('最近 %d 条库状态（原样输出，未做任何改写）', [batch.Count]);
    FMemoStatus.Lines.BeginUpdate;
    try
      FMemoStatus.Lines.Assign(batch);
    finally
      FMemoStatus.Lines.EndUpdate;
    end;
    if FMemoStatus.Lines.Count > 0 then
      FMemoStatus.Perform(CEM_SCROLLCARET, 0, 0);
  finally
    batch.Free;
  end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormFileServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FService <> nil then
    FService.Progress;
  // Both queues: the Synapse transport reports connects and bytes through the
  // shared synchronize queue, not only through the Z queue.
  CheckThreadSynchronize(10);
  if FLog <> nil then
    FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshCounters;
    end;
end;

procedure TFormFileServer.BtnStartClick(Sender: TObject);
var
  rp, sp: Integer;
  host: string;
begin
  if FRunning then
    Exit;
  host := Trim(FEdHost.Text);
  rp := StrToIntDef(Trim(FEdRecv.Text), CDefaultRecvPort);
  sp := StrToIntDef(Trim(FEdSend.Text), CDefaultSendPort);
  if (rp <= 0) or (rp > 65535) or (sp <= 0) or (sp > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;
  if rp = sp then
    begin
      FState.Caption := '两个隧道的端口不能相同';
      FState.Font.Color := clBad;
      Exit;
    end;

  if not FRecvSrv.StartService(host, Word(rp)) then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('接收隧道监听失败，端口 %d 可能被占用', [rp]);
      FState.Font.Color := clBad;
      FLog.Post(Format('接收隧道监听失败：%d', [rp]));
      Exit;
    end;
  if not FSendSrv.StartService(host, Word(sp)) then
    begin
      FRecvSrv.StopService;
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('发送隧道监听失败，端口 %d 可能被占用', [sp]);
      FState.Font.Color := clBad;
      FLog.Post(Format('发送隧道监听失败：%d', [sp]));
      Exit;
    end;

  FRunning := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('文件服务运行中　接收 %d ／ 发送 %d', [rp, sp]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已启动：接收隧道 %s:%d，发送隧道 %s:%d', [host, rp, host, sp]));
  FLog.Post('共享目录：' + FShareDir);
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
end;

procedure TFormFileServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FRecvSrv.StopService;
  FSendSrv.StopService;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('文件服务已停止');
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
end;

end.
