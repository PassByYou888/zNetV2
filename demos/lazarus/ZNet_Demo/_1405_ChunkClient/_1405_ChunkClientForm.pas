{$mode delphi}{$H+}
unit _1405_ChunkClientForm;

{ 1405 - big-stream sending bench, CLIENT side.

  Three payload sizes, one button each. The button only proves the payload was
  handed to the transport: SendBigStream is asynchronous, so this side cannot
  know when the last byte lands. The honest place to watch the transfer is the
  1404 window, whose bar and fragment counter are driven by the real callbacks.
  The row text below says exactly that instead of inventing a completion.

  1.5 MB is the largest payload proven to complete on this build; the sizes
  offered here stay at or below it on purpose.

  The .lfm owns the whole window: header, four cards, status bar, every label,
  edit and button. The three payload rows are also in the .lfm (FCapSD1..3,
  FBtnS1..3, FResS1..3); the arrays below just give the code one indexable
  handle, they do not build them.

  Port notes (Lazarus/FPC):
  - TPhysicsClient instead of the CrossSocket class: the FPC CrossSocket
    backend cannot complete a ZNet handshake on this build (see
    _PORT_STATUS.md, "transport backend").
  - AsyncConnectP (anonymous method) becomes AsyncConnectM with a form method:
    FPC has no anonymous methods and the connect answer arrives later.
  - The Delphi original puts the two counter pairs in a TGridPanel. LCL 4.8 has
    no TGridPanel at all (it is VCL only), so the same two columns are plain
    labels on FCardSumBody at fixed offsets - same look, one designer layer less.
  - umlMD5String does not exist in the FPC build of Z.UnicodeMixedLib; the
    hash goes through umlMD5Char with an explicit PByte cast. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormChunkClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;

    FCardConn: TPanel;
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

    FCardSend: TPanel;
    FCardSendAccent: TShape;
    FCardSendTitle: TLabel;
    FCardSendBody: TPanel;
    FCapS1: TLabel;
    FCapS2: TLabel;
    FCapS3: TLabel;
    FCapSD1: TLabel;
    FCapSD2: TLabel;
    FCapSD3: TLabel;
    FBtnS1: TButton;
    FBtnS2: TButton;
    FBtnS3: TButton;
    FResS1: TLabel;
    FResS2: TLabel;
    FResS3: TLabel;

    FCardSum: TPanel;
    FCardSumAccent: TShape;
    FCardSumTitle: TLabel;
    FCardSumBody: TPanel;
    FCapSum1: TLabel;
    FValSum1: TLabel;
    FCapSum2: TLabel;
    FValSum2: TLabel;

    FCardLog: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;

    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    { Streamed from the .lfm, so these three must be published: the form loader
      resolves OnClick by name and a private method raises
      EReadError ... Invalid property value at start-up, not at compile time. }
    procedure BtnConnClick(Sender: TObject);
    procedure BtnDiscClick(Sender: TObject);
    procedure SendClick(Sender: TObject);
  private
    FCli: TPhysicsClient;
    FTimer: TTimer;
    FLinked: Boolean;
    FClosing: Boolean;
    FSentBatches: Integer;
    FSentBytes: Int64;

    /// Indexable handles onto the three rows the .lfm declares.
    FCapSD: array[0..2] of TLabel;
    FBtnS: array[0..2] of TButton;
    FResS: array[0..2] of TLabel;

    FLog: TLogPump;

    procedure SetRow(const AIndex: Integer; const AText: string; const AColor: TColor);
    procedure RefreshState;

    procedure TimerTick(Sender: TObject);
    procedure SendSized(const ASize: Integer; const AIndex: Integer);

    { Connect answer. Runs on the synchronize queue (pumped by TimerTick), so it
      must only touch state the UI will repaint. }
    procedure ConnState(const State: Boolean);
  public
  end;

var
  FormChunkClient: TFormChunkClient;

implementation

{$R *.lfm}

const
  CDefaultPort = 9940;
  CSizes: array[0..2] of Integer = (256 * 1024, 768 * 1024, 1536 * 1024);

procedure TFormChunkClient.FormCreate(Sender: TObject);
begin
  FCapSD[0] := FCapSD1;
  FCapSD[1] := FCapSD2;
  FCapSD[2] := FCapSD3;
  FBtnS[0] := FBtnS1;
  FBtnS[1] := FBtnS2;
  FBtnS[2] := FBtnS3;
  FResS[0] := FResS1;
  FResS[1] := FResS2;
  FResS[2] := FResS3;

  FCli := TPhysicsClient.Create;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪，请先启动 1404 服务端。');
end;

procedure TFormChunkClient.FormDestroy(Sender: TObject);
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
end;

procedure TFormChunkClient.SetRow(const AIndex: Integer; const AText: string;
  const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex > 2) or (FResS[AIndex] = nil) then
    Exit;
  // Every caller here is a button click, so the main thread check is a guard
  // rather than a marshalling path: writing the caption straight is safe.
  FResS[AIndex].Caption := AText;
  FResS[AIndex].Font.Color := AColor;
end;

procedure TFormChunkClient.RefreshState;
var
  i: Integer;
begin
  for i := 0 to 2 do
    FBtnS[i].Enabled := FLinked;
  FBtnDisc.Enabled := FLinked;
  FBtnConn.Enabled := not FLinked;
  FValSum1.Caption := IntToStr(FSentBatches);
  FValSum2.Caption := FmtBytes(FSentBytes);
  // The clock sits in a right-anchored label: the .lfm carries the anchor, so
  // there is nothing to reposition here.
  FStatusRight.Caption := FmtClock;
end;

procedure TFormChunkClient.ConnState(const State: Boolean);
begin
  FLinked := State;
  if State then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Caption := Format('已连接 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]);
      FState.Font.Color := clOk;
      FLog.Post(Format('连接成功 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]));
    end
  else
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := '连接失败，请确认 1404 已开始监听';
      FState.Font.Color := clBad;
      FLog.Post('连接失败');
    end;
  RefreshState;
end;

procedure TFormChunkClient.BtnConnClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLinked then
    Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  host := Trim(FEdHost.Text);
  FState.Caption := '正在连接 ...';
  FState.Font.Color := clWarn;
  { 1404 listens on a single socket. The three argument overload is the one for
    a plain client; the five argument overload takes the extra tunnel ports of a
    double-tunnel peer. }
  FCli.AsyncConnectM(host, Word(port), ConnState);
end;

procedure TFormChunkClient.BtnDiscClick(Sender: TObject);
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

procedure TFormChunkClient.TimerTick(Sender: TObject);
begin
  if FCli <> nil then
    begin
      FCli.Progress;
      { Both queues: the transport posts through the shared synchronize queue,
        and the connect answer itself arrives that way. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  RefreshState;
end;

procedure TFormChunkClient.SendClick(Sender: TObject);
var
  i: Integer;
begin
  if not FLinked then
    Exit;
  i := TButton(Sender).Tag;
  SendSized(CSizes[i], i);
end;

procedure TFormChunkClient.SendSized(const ASize: Integer; const AIndex: Integer);
var
  ms: TMemoryStream;
  p: PInt64;
  i, n: Integer;
  t0: Cardinal;
  digest: string;
begin
  ms := TMemoryStream.Create;
  ms.SetSize(ASize);
  p := ms.Memory;
  n := ASize div SizeOf(Int64);
  for i := 1 to n do
    begin
      p^ := Random(MaxInt);
      Inc(p);
    end;
  Inc(FSentBatches);
  Inc(FSentBytes, ASize);

  // Hash before the handover: after SendBigStream the transport owns the
  // stream and may free it, so reading Memory afterwards is a use after free.
  digest := umlMD5Char(PByte(ms.Memory), ASize).Text;
  t0 := GetTickCount;
  // DoneAutoFree = True: the transport owns the stream from this call on.
  FCli.SendBigStream('demo/chunk', ms, True);
  // SendBigStream only enqueues: it returns before a single byte leaves, so the
  // number below is time spent queueing locally, never transfer time. Printing
  // it as "调用耗时" made a 1.5 MB upload look instantaneous.
  SetRow(AIndex, Format('%s 已交给传输层（本地排队 %d ms，传输进度看 1404）', [
    FmtBytes(ASize), GetTickCount - t0]), clOk);
  FLog.Post(Format('已提交大流 %s，md5=%s', [FmtBytes(ASize), digest]));
end;

end.
