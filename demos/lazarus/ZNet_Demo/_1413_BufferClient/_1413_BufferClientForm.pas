{$mode delphi}{$H+}
unit _1413_BufferClientForm;

{ 1413 - complete-buffer bench, CLIENT side.

  Three payload sizes, one button each. The client builds the block, writes its
  own md5 into the first 32 bytes, hands the whole thing to SendCompleteBuffer
  and then waits for the server's notification - the send call itself returns
  nothing, which is the whole point of this channel.

  Port notes (Lazarus/FPC):
  - The twelve row controls were NewLabel/NewButton calls in FormCreate; they are
    FCapName0..2 / FCapDesc0..2 / FBtnSend0..2 / FCapRes0..2 in the .lfm now.
  - TPhysicsClient instead of the CrossSocket class, AsyncConnectP becomes
    AsyncConnectM, CheckThread plus CheckSynchronize become
    CheckThreadSynchronize.
  - The Delphi string helper `InData.Split(['|'])` does not exist in the FPC RTL,
    so the three part reply is cut by ScanToPart below.
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.MemoryStream, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormBufferClient = class(TForm)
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
    FCardLoadBox: TPanel;
    FCardLoadAccent: TShape;
    FCardLoadTitle: TLabel;
    FCardLoadBody: TPanel;
    FCapName0: TLabel;
    FCapDesc0: TLabel;
    FBtnSend0: TButton;
    FCapRes0: TLabel;
    FCapName1: TLabel;
    FCapDesc1: TLabel;
    FBtnSend1: TButton;
    FCapRes1: TLabel;
    FCapName2: TLabel;
    FCapDesc2: TLabel;
    FBtnSend2: TButton;
    FCapRes2: TLabel;
    FCardSumBox: TPanel;
    FCardSumAccent: TShape;
    FCardSumTitle: TLabel;
    FCardSumBody: TPanel;
    FCapSum1: TLabel;
    FValSum1: TLabel;
    FCapSum2: TLabel;
    FValSum2: TLabel;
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
    procedure BtnSendClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FSentBlocks: Integer;
    FSentBytes: Int64;
    FSentMd5: array[0..2] of string;
    FSentTick: array[0..2] of Cardinal;
    FAcked: array[0..2] of Boolean;

    /// Handles onto the three rows the .lfm declares.
    FCapName: array[0..2] of TLabel;
    FCapDesc: array[0..2] of TLabel;
    FBtnSend: array[0..2] of TButton;
    FCapRes: array[0..2] of TLabel;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure ConnState(const State: Boolean);

    procedure OnAck(Sender: TPeerIO; InData: string);
    procedure SendBlock(const Slot: Integer);
  public
  end;

var
  FormBufferClient: TFormBufferClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CLoadH = 214;
  CSumH = 112;
  CStatusH = 32;
  CDefaultPort = 10010;
  CMd5Len = 32;
  CSize: array[0..2] of Int64 = (64 * 1024, 512 * 1024, 2 * 1024 * 1024);
  CSizeName: array[0..2] of string = ('64 KB', '512 KB', '2 MB');
  CSizeShort: array[0..2] of string = ('64 KB', '512 KB', '2 MB');
  CBtnText: array[0..2] of string = ('发送 64 KB', '发送 512 KB', '发送 2 MB');

/// Cut a string into at most three parts on '|'. Positional result keeps it
/// obvious: an empty middle field is a real field, not a skipped one.
procedure Split3(const S: string; out a, b, c: string);
var
  p1, p2: Integer;
begin
  p1 := Pos('|', S);
  if p1 = 0 then
    begin
      a := S;
      b := '';
      c := '';
      Exit;
    end;
  a := Copy(S, 1, p1 - 1);
  p2 := Pos('|', Copy(S, p1 + 1, MaxInt));
  if p2 = 0 then
    begin
      b := Copy(S, p1 + 1, MaxInt);
      c := '';
      Exit;
    end;
  b := Copy(S, p1 + 1, p2 - 1);
  c := Copy(S, p1 + p2 + 1, MaxInt);
end;

procedure TFormBufferClient.FormCreate(Sender: TObject);
begin
  Caption := 'ZNet 完整缓冲台 · 客户端（1413）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 720;

  FCapName[0] := FCapName0; FCapName[1] := FCapName1; FCapName[2] := FCapName2;
  FCapDesc[0] := FCapDesc0; FCapDesc[1] := FCapDesc1; FCapDesc[2] := FCapDesc2;
  FBtnSend[0] := FBtnSend0; FBtnSend[1] := FBtnSend1; FBtnSend[2] := FBtnSend2;
  FCapRes[0] := FCapRes0; FCapRes[1] := FCapRes1; FCapRes[2] := FCapRes2;

  Randomize;

  FCli := TPhysicsClient.Create;
  FCli.RegisterConsoleNotify('demo/cbuf/ack').OnExecute := OnAck;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1412 服务端。');
end;

procedure TFormBufferClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FCli <> nil then
    begin
      if FCli.Connected then
        FCli.Disconnect;
      { not disposed on purpose: DisposeObject on the client hangs the process on exit }
      FCli := nil;
    end;
end;

procedure TFormBufferClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormBufferClient.DoLayout;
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
  FHint.Width := FCardConnBody.ClientWidth - FHint.Left - 4;
  Inc(y, CConnH + CGap);

  FCardLoadBox.SetBounds(CMargin, y, cw, CLoadH);
  FitCardPanel(FCardLoadBox, FCardLoadBody);
  for i := 0 to 2 do
    FCapRes[i].Width := FCardLoadBody.ClientWidth - 706;
  Inc(y, CLoadH + CGap);

  FCardSumBox.SetBounds(CMargin, y, cw, CSumH);
  FitCardPanel(FCardSumBox, FCardSumBody);
  Inc(y, CSumH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormBufferClient.RefreshState;
var
  i: Integer;
begin
  FBtnConn.Enabled := not FLinked;
  FBtnDisc.Enabled := FLinked;
  for i := 0 to 2 do
    FBtnSend[i].Enabled := FLinked;
  FValSum1.Caption := IntToStr(FSentBlocks);
  FValSum2.Caption := FmtBytes(FSentBytes);
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormBufferClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      { Both queues: the ack notification arrives through synchronize. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshState;
    end;
end;

procedure TFormBufferClient.ConnState(const State: Boolean);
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
      FState.Caption := Format('已连接 %s:%d', [host, port]);
      FState.Font.Color := clOk;
      FLog.Post(Format('连接成功 %s:%d', [host, port]));
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1412 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormBufferClient.BtnConnClick(Sender: TObject);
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
  FCli.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormBufferClient.BtnDiscClick(Sender: TObject);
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

procedure TFormBufferClient.SendBlock(const Slot: Integer);
var
  ms: TMS64;
  p: PByte;
  total, i: Int64;
  digest: string;
  digestRaw: AnsiString;
begin
  if not FLinked then
    Exit;
  if (Slot < 0) or (Slot > 2) then
    Exit;

  total := CMd5Len + CSize[Slot];
  ms := TMS64.Create;
  ms.SetSize(total);
  p := PByte(ms.Memory);
  // Fixed formula so the server can be checked against a rebuild on any machine.
  Inc(p, CMd5Len);
  for i := 0 to CSize[Slot] - 1 do
    p[i] := Byte((i * 37 + 11) and $FF);

  digest := umlMD5Char(p, CSize[Slot]).Text;
  FSentMd5[Slot] := digest;
  FSentTick[Slot] := GetTickCount;
  FAcked[Slot] := False;
  // The digest travels as 32 plain bytes, not as UTF-16 characters.
  digestRaw := AnsiString(digest);
  Move(digestRaw[1], ms.Memory^, CMd5Len);

  Inc(FSentBlocks);
  Inc(FSentBytes, total);
  FCapRes[Slot].Caption := '已提交，等待服务端回执 ...';
  FCapRes[Slot].Font.Color := clWarn;

  // DoneAutoFree: the transport owns the stream from here on.
  FCli.SendCompleteBuffer('demo/cbuf', ms, True);

  FLog.Post(Format('已提交整块 %s（含摘要 %s），md5=%s',
    [FmtBytes(total), FmtBytes(CSize[Slot]), Copy(digest, 1, 8)]));
  RefreshState;
end;

procedure TFormBufferClient.BtnSendClick(Sender: TObject);
begin
  SendBlock(TButton(Sender).Tag);
end;

procedure TFormBufferClient.OnAck(Sender: TPeerIO; InData: string);
var
  pFlag, pSize, pMd5: string;
  slot, i: Integer;
  pass: Boolean;
  size_: Int64;
  srvMd5: string;
begin
  Split3(InData, pFlag, pSize, pMd5);
  if pMd5 = '' then
    begin
      FLog.Post('回执格式无法识别：' + InData);
      Exit;
    end;
  pass := pFlag = 'OK';
  size_ := StrToInt64Def(pSize, 0);
  srvMd5 := pMd5;

  // Match the reply to the row by digest: replies can arrive in any order when
  // the user clicks three buttons quickly.
  slot := -1;
  for i := 0 to 2 do
    if SameText(FSentMd5[i], srvMd5) then
      slot := i;
  if slot < 0 then
    begin
      FLog.Post(Format('回执 md5 %s 与本次任何一块都对不上', [Copy(srvMd5, 1, 8)]));
      Exit;
    end;

  FAcked[slot] := True;
  if pass then
    begin
      FCapRes[slot].Caption := Format('回执 %s，md5 一致（%d ms）',
        [FmtBytes(size_), GetTickCount - FSentTick[slot]]);
      FCapRes[slot].Font.Color := clOk;
      FLog.Post(Format('%s 校验通过，数据 %s', [CSizeName[slot], FmtBytes(size_)]));
    end
  else
    begin
      FCapRes[slot].Caption := Format('回执 %s，md5 不一致', [FmtBytes(size_)]);
      FCapRes[slot].Font.Color := clBad;
      FLog.Post(Format('%s 校验失败', [CSizeName[slot]]));
    end;
end;

end.

