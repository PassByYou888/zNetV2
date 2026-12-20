{$mode delphi}{$H+}
unit _1401_HelloClientForm;

{ 1401 - ZNet command bench, CLIENT side.

  The counterpart of the 1400 server. One row per command type, one button per
  row, so a presenter can fire each shape and watch the answer land without
  touching a console.

  Payload sizes are chosen on purpose: the big stream stays at 1.5 MB and the
  atomic block at 1 MB, the largest values proven to complete on this build.
  Pushing past that range wedges the transport, so the demo does not pretend
  it can.

  Port note (Lazarus/FPC): the Delphi original passed anonymous methods to the
  *_P overloads. FPC has no anonymous methods, and its "is nested" callback
  types would point at a dead stack frame once this method returned, because
  ZNet answers from its own IO thread. This port therefore uses the *_M
  overloads with real methods of the form (AsyncConnectM, SendConsoleCmdM,
  SendStreamCmdM), which stay valid for the whole life of the form.

  Threading note: handlers may fire on the IO thread, so nothing here touches a
  control from a handler. Row results are staged in a locked array and applied
  by the UI timer; log lines go through the Kit's TLogPump. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib, Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormHelloClient = class(TForm)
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
    FCardCmdBox: TPanel;
    FCardCmdAccent: TShape;
    FCardCmdTitle: TLabel;
    FCardCmdBody: TPanel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    // One row per command type. The six rows are declared in the .lfm so the
    // screen can be read from the form description, not reverse engineered
    // from a creation loop inside FormCreate.
    FCapName0: TLabel;
    FCapDesc0: TLabel;
    FBtnCmd0: TButton;
    FResText0: TLabel;
    FCapName1: TLabel;
    FCapDesc1: TLabel;
    FBtnCmd1: TButton;
    FResText1: TLabel;
    FCapName2: TLabel;
    FCapDesc2: TLabel;
    FBtnCmd2: TButton;
    FResText2: TLabel;
    FCapName3: TLabel;
    FCapDesc3: TLabel;
    FBtnCmd3: TButton;
    FResText3: TLabel;
    FCapName4: TLabel;
    FCapDesc4: TLabel;
    FBtnCmd4: TButton;
    FResText4: TLabel;
    FCapName5: TLabel;
    FCapDesc5: TLabel;
    FBtnCmd5: TButton;
    FResText5: TLabel;
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    // Referenced by the .lfm, therefore published: the streaming system looks the
    // handler up by name at load time and refuses a method it cannot see.
    procedure RowClick(Sender: TObject);
  private
    FUiReady: Boolean;
    // TPhysicsClient rather than the TPhysicsClient alias: the alias
    // points at the FPC CrossSocket backend, which cannot finish a ZNet
    // handshake on this build (see _PORT_STATUS.md, "transport backend").
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FSentCount: Integer;
    FLogPump: TLogPump;

    // connection attempt parameters, kept so the async answer can name them
    FConnHost: string;
    FConnPort: Integer;
    FStateDirty: Boolean;

    // start ticks for the two commands that time their round trip
    FEchoTick: Cardinal;
    FStreamTick: Cardinal;

    // staging area for row results produced on IO threads
    FRowLock: TCriticalSection;
    FRowText: array[0..5] of string;
    FRowColor: array[0..5] of TColor;
    FRowDirty: array[0..5] of Boolean;

    FCapName: array[0..5] of TLabel;
    FCapDesc: array[0..5] of TLabel;
    FBtnCmd: array[0..5] of TButton;
    FResText: array[0..5] of TLabel;

    procedure DoLayout;
    procedure AddLog(const S: string);
    procedure PostLog(const S: string);
    procedure SetRowResult(const AIndex: Integer; const AText: string;
      const AColor: TColor);
    procedure ApplyRowResult(const AIndex: Integer; const AText: string;
      const AColor: TColor);
    procedure FlushRowResults;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);

    // transport callbacks: methods, never closures (see unit header)
    procedure NetState(const State: Boolean);
    procedure EchoDone(Sender: TPeerIO; Result_: string);
    procedure StreamDone(Sender: TPeerIO; Result_: TDFE);

    procedure SendEcho;
    procedure SendNotice;
    procedure SendStream;
    procedure SendSnap;
    procedure SendBigStream;
    procedure SendBlock;
  public
  end;

var
  FormHelloClient: TFormHelloClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 116;
  CRowH = 44;
  CCmdRows = 6;
  // 42 for the title strip, 16 for the body bottom inset the Kit card adds:
  // any less and the last button row touches the card border.
  CCmdH = 42 + CRowH * CCmdRows + 16;
  CStatusH = 32;
  CDefaultPort = 9820;
  CBigSize = 1536 * 1024;
  CBlockSize = 1024 * 1024;

procedure TFormHelloClient.FormCreate(Sender: TObject);
begin
  // The six rows live in the .lfm; bind them to the arrays the layout code
  // walks, so DoLayout stays a single loop instead of six hand-written blocks.
  FCapName[0] := FCapName0; FCapDesc[0] := FCapDesc0;
  FBtnCmd[0] := FBtnCmd0;   FResText[0] := FResText0;
  FCapName[1] := FCapName1; FCapDesc[1] := FCapDesc1;
  FBtnCmd[1] := FBtnCmd1;   FResText[1] := FResText1;
  FCapName[2] := FCapName2; FCapDesc[2] := FCapDesc2;
  FBtnCmd[2] := FBtnCmd2;   FResText[2] := FResText2;
  FCapName[3] := FCapName3; FCapDesc[3] := FCapDesc3;
  FBtnCmd[3] := FBtnCmd3;   FResText[3] := FResText3;
  FCapName[4] := FCapName4; FCapDesc[4] := FCapDesc4;
  FBtnCmd[4] := FBtnCmd4;   FResText[4] := FResText4;
  FCapName[5] := FCapName5; FCapDesc[5] := FCapDesc5;
  FBtnCmd[5] := FBtnCmd5;   FResText[5] := FResText5;

  FRowLock := TCriticalSection.Create;
  FLogPump := TLogPump.Create(FMemo, 4096);

  FCli := TPhysicsClient.Create;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  AddLog('客户端已就绪，请先启动 1400 服务端。');
end;

procedure TFormHelloClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      DisposeObject(FCli);
      FCli := nil;
    end;
  FreeAndNil(FRowLock);
  FreeAndNil(FLogPump);
end;

procedure TFormHelloClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormHelloClient.DoLayout;
var
  W, H, y, cw, i: Integer;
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
  FCardCmdBox.SetBounds(CMargin, y, cw, CCmdH);
  FitCardPanel(FCardCmdBox, FCardCmdBody);
  // The result column takes whatever width is left of the button column, so a
  // wider window does not clip a long answer.
  for i := 0 to CCmdRows - 1 do
    if FResText[i] <> nil then
      FResText[i].Width := FCardCmdBody.ClientWidth - 604;
  Inc(y, CCmdH + CGap);
  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormHelloClient.AddLog(const S: string);
begin
  if FClosing or (FMemo = nil) then
    Exit;
  LogLine(FMemo, FmtClock + '  ' + S);
end;

procedure TFormHelloClient.PostLog(const S: string);
begin
  if FClosing or (FLogPump = nil) then
    Exit;
  FLogPump.Post(S);
end;

procedure TFormHelloClient.SetRowResult(const AIndex: Integer; const AText: string;
  const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex >= CCmdRows) then
    Exit;
  if GetCurrentThreadId = MainThreadID then
    begin
      ApplyRowResult(AIndex, AText, AColor);
      Exit;
    end;
  // IO thread: stage it and let the UI timer paint, so a handler never blocks
  // on the main thread and never touches a control handle.
  FRowLock.Enter;
  try
    FRowText[AIndex] := AText;
    FRowColor[AIndex] := AColor;
    FRowDirty[AIndex] := True;
  finally
    FRowLock.Leave;
  end;
end;

procedure TFormHelloClient.ApplyRowResult(const AIndex: Integer;
  const AText: string; const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex >= CCmdRows) or (FResText[AIndex] = nil) then
    Exit;
  FResText[AIndex].Caption := AText;
  FResText[AIndex].Font.Color := AColor;
end;

procedure TFormHelloClient.FlushRowResults;
var
  i: Integer;
  s: string;
  c: TColor;
begin
  for i := 0 to CCmdRows - 1 do
    begin
      FRowLock.Enter;
      try
        if FRowDirty[i] then
          begin
            s := FRowText[i];
            c := FRowColor[i];
            FRowDirty[i] := False;
          end
        else
          Continue;
      finally
        FRowLock.Leave;
      end;
      ApplyRowResult(i, s, c);
    end;
end;

procedure TFormHelloClient.RefreshState;
var
  i: Integer;
begin
  if FStateDirty then
    begin
      FStateDirty := False;
      if FLinked then
        begin
          FDot.Brush.Color := clOk;
          FDot.Pen.Color := clOk;
          FState.Caption := Format('已连接 %s:%d', [FConnHost, FConnPort]);
          FState.Font.Color := clOk;
          // Rows that were never pressed still show their design-time hint;
          // once the link is up they say what they are waiting for instead of
          // the misleading "待连接".
          if (FResText[4] <> nil) and (FResText[4].Caption = '待连接') then
            ApplyRowResult(4, '就绪，点按钮上传', clInkFaint);
          if (FResText[5] <> nil) and (FResText[5].Caption = '待连接') then
            ApplyRowResult(5, '就绪，点按钮上传', clInkFaint);
        end
      else
        begin
          FDot.Brush.Color := clBad;
          FDot.Pen.Color := clBad;
          FState.Caption := '连接失败，请确认服务端已开始监听';
          FState.Font.Color := clBad;
        end;
    end;

  for i := 0 to CCmdRows - 1 do
    FBtnCmd[i].Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := not FLinked;
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormHelloClient.BtnConnClick(Sender: TObject);
begin
  if FLinked then
    Exit;
  FConnPort := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FConnHost := Trim(FEdHost.Text);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  PostLog(Format('正在连接 %s:%d ...', [FConnHost, FConnPort]));
  FCli.AsyncConnectM(FConnHost, Word(FConnPort), NetState);
end;

procedure TFormHelloClient.NetState(const State: Boolean);
begin
  // May run on the IO thread: record the fact, let the timer repaint.
  FLinked := State;
  FStateDirty := True;
  if State then
    PostLog(Format('连接成功 %s:%d', [FConnHost, FConnPort]))
  else
    PostLog('连接失败');
end;

procedure TFormHelloClient.BtnDiscClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  FCli.Disconnect;
  FLinked := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已断开';
  FState.Font.Color := clInkSoft;
  PostLog('已断开连接');
  RefreshState;
end;

procedure TFormHelloClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      // Both queues matter: Synapse returns the connect result and every received
      // buffer through the shared synchronize queue, so the combined pump is what
      // moves the handshake and the replies forward.
      CheckThreadSynchronize(10);
    end;
  FlushRowResults;
  RefreshState;
  if FLogPump <> nil then
    FLogPump.Drain;
end;

procedure TFormHelloClient.RowClick(Sender: TObject);
begin
  if not FLinked then
    Exit;
  case TButton(Sender).Tag of
    0: SendEcho;
    1: SendNotice;
    2: SendStream;
    3: SendSnap;
    4: SendBigStream;
    5: SendBlock;
  end;
end;

{ ------------------------------------------------------------- the six }

procedure TFormHelloClient.SendEcho;
var
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('第 %d 次问候', [FSentCount]);
  FEchoTick := GetTickCount;
  SetRowResult(0, '等待服务端回复 ...', clWarn);
  FCli.SendConsoleCmdM('demo/echo', payload, EchoDone);
  PostLog('普通应答已发送：' + payload);
end;

procedure TFormHelloClient.EchoDone(Sender: TPeerIO; Result_: string);
begin
  SetRowResult(0, Format('%d ms · 回复：%s', [GetTickCount - FEchoTick, Result_]), clOk);
  PostLog('普通应答回复：' + Result_);
end;

procedure TFormHelloClient.SendNotice;
var
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('第 %d 次通知', [FSentCount]);
  FCli.SendConsoleNotifyCmd('demo/notify', payload);
  SetRowResult(1, '已发送，按设计不回复', clInkSoft);
  PostLog('单向通知已发送：' + payload);
end;

procedure TFormHelloClient.SendStream;
var
  de: TDFE;
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('流数据 %d', [FSentCount]);
  FStreamTick := GetTickCount;
  de := TDFE.Create;
  de.WriteString(payload);
  de.WriteInt64(Int64(FStreamTick));
  SetRowResult(2, '等待数据流回复 ...', clWarn);
  // Ownership: SendStreamCmdM consumes the frame even if the peer never answers.
  FCli.SendStreamCmdM('demo/stream', de, StreamDone);
  PostLog('数据流已发送：' + payload);
end;

procedure TFormHelloClient.StreamDone(Sender: TPeerIO; Result_: TDFE);
var
  s: string;
  stamp: Int64;
begin
  s := '';
  stamp := 0;
  if Result_.Count > 0 then
    s := Result_.Reader.ReadString;
  if Result_.Count > 0 then
    stamp := Result_.Reader.ReadInt64;
  SetRowResult(2, Format('往返 %d ms · %s', [GetTickCount - FStreamTick, s]), clOk);
  PostLog(Format('数据流回复：%s（时间戳 %d）', [s, stamp]));
end;

procedure TFormHelloClient.SendSnap;
var
  de: TDFE;
  payload: string;
begin
  Inc(FSentCount);
  payload := Format('快照 %d', [FSentCount]);
  de := TDFE.Create;
  de.WriteString(payload);
  FCli.SendStreamNotifyCmd('demo/snap', de);
  SetRowResult(3, '已发送，按设计不回复', clInkSoft);
  PostLog('快照流已发送：' + payload);
end;

procedure TFormHelloClient.SendBigStream;
var
  ms: TMemoryStream;
  p: PInt64;
  i: Integer;
begin
  ms := TMemoryStream.Create;
  ms.SetSize(CBigSize);
  p := ms.Memory;
  for i := 1 to CBigSize div SizeOf(Int64) do
    begin
      p^ := Random(MaxInt);
      Inc(p);
    end;
  SetRowResult(4, Format('正在上传 %s ...', [FmtBytes(CBigSize)]), clWarn);
  PostLog(Format('大流上传开始：%s，md5=%s',
    [FmtBytes(CBigSize), umlMD5Char(PByte(ms.Memory), ms.Size).Text]));
  // DoneAutoFree = True: the transport owns the stream from here on.
  FCli.SendBigStream('demo/big', ms, True);
  SetRowResult(4, Format('%s 已交给传输层，服务端分片接收', [FmtBytes(CBigSize)]), clOk);
end;

procedure TFormHelloClient.SendBlock;
var
  buff: PByte;
  p: PInt64;
  i: Integer;
begin
  buff := GetMemory(CBlockSize);
  try
    p := PInt64(buff);
    for i := 1 to CBlockSize div SizeOf(Int64) do
      begin
        p^ := Random(MaxInt);
        Inc(p);
      end;
    SetRowResult(5, Format('正在上传 %s ...', [FmtBytes(CBlockSize)]), clWarn);
    PostLog(Format('原子块上传开始：%s，md5=%s',
      [FmtBytes(CBlockSize), umlMD5String(buff, CBlockSize).Text]));
    // FreeMemory becomes the transport's job after the send.
    FCli.SendCompleteBuffer('demo/block', buff, CBlockSize, True);
    buff := nil;
    SetRowResult(5, Format('%s 已整块提交', [FmtBytes(CBlockSize)]), clOk);
  finally
    if buff <> nil then
      FreeMemory(buff);
  end;
end;

end.
