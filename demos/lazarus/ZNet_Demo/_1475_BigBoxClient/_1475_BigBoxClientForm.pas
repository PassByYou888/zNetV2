{$mode delphi}{$H+}
unit _1475_BigBoxClientForm;

{ 1475 - client side of the big-box pair.

  The box stores fragments; the screen is built to make that visible without
  lying about it.

  What actually happens when you hand this client a 12 MB file:

    1. it is cut here, in the client, into pieces of Body_Fragment_Size (1 MB)
       and each piece is posted as its own entry ("包.bin@000" ... "@011");
    2. the server cuts nothing - each entry becomes one fragment, so twelve
       entries are twelve fragments and the board's count stays honest;
    3. posting the same file again under a second name hits every fragment's
       MD5, so nothing travels; only twelve link tables are written;
    4. pulling it back walks the twelve entries in order and appends them to one
       local file - and "resume" is that walk starting at the first piece the
       local file is missing.

  Why the client cuts instead of the library: FS3's Post_File hands anything
  bigger than one fragment to a cloned P2P tunnel and waits for its Begin_Post
  answer. On this service that answer does not arrive - a 12 MB post hangs with
  the library stuck at one fragment (observed twice). Cutting at the client and
  posting one fragment at a time is the path that works, and it is also what a
  real upload widget does. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TBoxItem = record
    Name: string;
    Size: Int64;
    ID: Int64;
    Frags: Int64;
  end;

  TFormBigBoxClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FBtnRefresh: TButton;
    FEdDel: TEdit;
    FBtnDel: TButton;
    FListState: TLabel;
    FEdFile: TEdit;
    FBtnSample: TButton;
    FBtnPost: TButton;
    FBtnPostCopy: TButton;
    FPostState: TLabel;
    FEdTake: TEdit;
    FEdFrom: TEdit;
    FEdLen: TEdit;
    FBtnTakeAll: TButton;
    FBtnTakeRange: TButton;
    FBtnResume: TButton;
    FTakeState: TLabel;
    FHeader: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FScroll: TScrollBox;
    FCard1: TPanel;
    FCard1Accent: TShape;
    FCard1Title: TLabel;
    FCard1Body: TPanel;
    FCard1Ctl1: TLabel;
    FCard1Ctl3: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FListBox: TPaintBox;
    FCard2Ctl2: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard3Ctl7: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FCard4Ctl1: TLabel;
    FCard4Ctl3: TLabel;
    FCard4Ctl5: TLabel;
    FCard4Ctl11: TLabel;
    FCard4Ctl12: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnRefreshClick(Sender: TObject);
    procedure BtnDelClick(Sender: TObject);
    procedure BtnSampleClick(Sender: TObject);
    procedure BtnPostClick(Sender: TObject);
    procedure BtnPostCopyClick(Sender: TObject);
    procedure BtnTakeAllClick(Sender: TObject);
    procedure BtnTakeRangeClick(Sender: TObject);
    procedure BtnResumeClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FShown: Boolean;
    FClosing: Boolean;
    FTimer: TTimer;
    FLastUi: Cardinal;


    FList: TRowList;




    FLock: TCriticalSection;
    FFiles: TArray<TBoxItem>;
    FDirty: Boolean;
    FAskAt: Cardinal;
    FLinkDownAt: Cardinal;

    { upload: one piece in flight, next one only after the list shows it }
    FParts: TStringList;
    FSentIdx: Integer;
    FPostActive: Boolean;
    FPendName: string;
    FPendAt: Cardinal;
    FPendTries: Integer;
    FWaitAt: Cardinal;
    FPostPostedOK: Boolean;
    FLogList: Boolean;
    FAskName: string;
    FAskPending: Boolean;
    FAskOK: Boolean;
    FAskDoneAt: Cardinal;
    FCheckPrefix: string;
    FPartName: string;
    FPartTotal: Int64;
    FPartStart: Cardinal;
    FPartCountAll: Integer;
    FPostDone: Integer;
    FPostMissed: Integer;

    { download queue: pieces of one logical file, appended in order }
    FTakeQueue: TStringList;
    FTakeIdx: Integer;
    FTakeLogical: string;
    FTakeOut: string;
    FTakeAppend: Boolean;
    FTakeChunkSize: Int64;

    { single-entry download }
    FTakeStream: TCore_Stream;
    FTakeName: string;
    FTakeFrom: Int64;
    FTakeAt: Cardinal;
    FTakePending: Boolean;
    FTakeOK: Boolean;
    FTakeSize: Int64;
    FTakeErr: string;
    FPieceAsk: Boolean;
    FBusy: Boolean;
    FPieceWanted: Boolean;
    FPendPieceName: string;
    FPendPieceB: Int64;
    FPendPieceE: Int64;
    FBusyAt: Cardinal;
    FTakeMD5: string;
    FTakeLabel: string;
    FTaken: Integer;

    FWantInfo: Boolean;
    FInfoAt: Cardinal;


    procedure OnGot(Sender: TC40_FS3_Client; Stream: TCore_Stream; MD5: TMD5;
      Successed: Boolean);
    procedure OnPosted(Sender: TC40_FS3_Client;
      Bridge_: TC40_FS3_Client_Post_File_Bridge; Successed: Boolean);
    procedure OnBoxList(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnBoxListFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);

    procedure AskBoxGet(const nm: string; bPos, ePos: Int64);
    procedure SendPieceNow;
    procedure OnBoxGet(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure HandlePiece(Result_: TDFE);
    procedure OnBoxGetFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
    procedure AskList;
    procedure AskExists(const name_: string);
    procedure OnExists(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnExistsFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
    function ChunkSize: Int64;
    function PieceName(const logical: string; idx: Integer): string;
    procedure QueueParts(const logical, path: string);
    procedure SendOne;
    procedure CollectPieces(const logical: string; out names: TArray<string>;
      out total_: Int64);
    procedure StartPieceTake(const logical: string; resume: Boolean);
    procedure NextPieceTake;
    procedure TakeFile(bPos, ePos: Int64; const what_: string);
    procedure SaveTaken;
    procedure PaintList;
    procedure PaintStats;
    procedure PostText(const S: string);
    procedure TimerTick(Sender: TObject);
  end;

var
  FormBigBoxClient: TFormBigBoxClient;

implementation

{ FPC has no IOUtils unit, so the three TFile helpers this form used are given
  local equivalents. They only look at the path given, never at a fixed
  directory: the exe stays relocatable. }
function LocalSize(const FileName: string): Int64;
var
  fs: TFileStream;
begin
  Result := 0;
  try
    fs := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
    try
      Result := fs.Size;
    finally
      fs.Free;
    end;
  except
    Result := 0;
  end;
end;

function LocalExists(const FileName: string): Boolean;
begin
  Result := FileExists(FileName);
end;

function LocalDelete(const FileName: string): Boolean;
begin
  Result := DeleteFile(FileName);
end;

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10370;
  CMaxPiece = 200;

function LocalRoot: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) + '_1475_BigBoxClient_store\';
end;

function SampleDir: string;
begin
  Result := LocalRoot + '待投\';
end;

function TakeDir: string;
begin
  Result := LocalRoot + '取回\';
end;

function Md5Hex(const m: TMD5): string;
begin
  Result := LowerCase(string(umlMD5ToStr(m).Text));
end;

{ 12 MB of xorshift bytes: every 64 KB block differs, so the pieces are
  genuinely distinct and the dedup demo has something to compare against (a
  repeating pattern would collapse all 48 pieces into one fragment). }
procedure MakeSample(const path: string);
const
  CNeed = Int64(12) * 1024 * 1024;
  CChunk = 65536;
var
  fs: TCore_FileStream;
  buf: TMS64;
  chunk: TBytes;
  i, n: Integer;
  x: UInt64;
begin
  ForceDirectories(ExtractFilePath(path));
  SetLength(chunk, CChunk);
  x := UInt64(8817264546332525);
  buf := TMS64.Create;
  try
    for n := 0 to (CNeed div CChunk) - 1 do
      begin
        for i := 0 to CChunk - 1 do
          begin
            x := x xor (x shl 13);
            x := x xor (x shr 7);
            x := x xor (x shl 17);
            chunk[i] := Byte(x);
          end;
        buf.Write(chunk[0], CChunk);
      end;
    buf.Position := 0;
    fs := TCore_FileStream.Create(path, fmCreate);
    try
      fs.CopyFrom(buf, buf.Size);
    finally
      DisposeObject(fs);
    end;
  finally
    DisposeObject(buf);
  end;
end;

{ ------------------------------------------------------ TFormBigBoxClient }

procedure TFormBigBoxClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FFiles := nil;
  FDirty := False;
  FShown := False;
  FClosing := False;
  FLinkDownAt := 0;
  FTakeStream := nil;
  FTaken := 0;
  FTakeQueue := TStringList.Create;
  FParts := TStringList.Create;
  FParts.NameValueSeparator := #9;
  FPostActive := False;
  FWantInfo := False;
  FLink := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '箱子是空的：先在下面「投递」投一个文件进来', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  PaintStats;
  FEdFile.Text := SampleDir + '样例包.bin';
end;

procedure TFormBigBoxClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FLink <> nil then
      FLink.Close;
  FreeAndNil(FLink);
  if FTakeStream <> nil then
      DisposeObject(FTakeStream);
  FreeAndNil(FTakeQueue);
  FreeAndNil(FParts);
  FreeAndNil(FLock);
end;


procedure TFormBigBoxClient.PostText(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

procedure TFormBigBoxClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FShown then
      Exit;
  { A live tunnel whose client the screen lost track of: pick it back up instead
    of opening a second one. }
  if FLink.Linked then
    begin
      FCli := TC40_FS3_Client(FLink.Client);
      FShown := True;
      FBtnConnect.Enabled := False;
      FBtnClose.Enabled := True;
      PaintLamp(FLamp, FState, clOk, '已连上 · 分片 ' + FmtBytes(FCli.Body_Fragment_Size));
      FAskAt := 0;
      Exit;
    end;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;
  FCli := nil;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');
  if not FLink.Connect(host, Word(port), 'FS3', PostText) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '还没连上');
    end;
end;

procedure TFormBigBoxClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FPostActive := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  FLock.Enter;
  try
    SetLength(FFiles, 0);
    FDirty := True;
  finally
    FLock.Leave;
  end;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  PostText('已断开；箱子在 1474 那边，条目不会跟着消失');
end;

{ One byte range, straight over the command tunnel: bool, length, bytes. The
  library's own Get_File goes through a cloned P2P tunnel and on this service
  that tunnel never answers, so the demo reads with its own command. }
procedure TFormBigBoxClient.AskBoxGet(const nm: string; bPos, ePos: Int64);
begin
  if not ((FCli <> nil) and FLink.Linked) then
    begin
      PostText('还没连上，先连接。');
      Exit;
    end;
  { Queue it: the tunnel takes one question at a time, so the send happens on a
    later tick when nothing else is in flight. }
  FPendPieceName := nm;
  FPendPieceB := bPos;
  FPendPieceE := ePos;
  FPieceWanted := True;
  SendPieceNow;
end;

procedure TFormBigBoxClient.SendPieceNow;
var
  d: TDFE;
begin
  if (not FPieceWanted) or FBusy then
      Exit;
  FPieceWanted := False;
  d := TDFE.Create;
  try
    d.WriteString(FPendPieceName);
    d.WriteInt64(FPendPieceB);
    d.WriteInt64(FPendPieceE);
    FPieceAsk := True;
    FBusy := True;
    FBusyAt := GetTickCount;
    FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('BoxList', d, nil, nil,
      OnBoxList, OnBoxListFail);
  finally
    DisposeObject(d);
  end;
end;
procedure TFormBigBoxClient.HandlePiece(Result_: TDFE);
var
  ok: Boolean;
  sz: Int64;
  ps: TPascalString;
  tb: TBytes;
begin
  ok := False;
  sz := 0;
  FTakeErr := '';
  try
    if Result_.R.ReadBool then
      begin
        ps := Result_.R.ReadString;
        tb := nil;
        if ps.Len > 0 then
            umlBase64DecodeBytes(ps, tb);
        sz := Length(tb);
        if (FTakeStream <> nil) and (sz > 0) then
          begin
            FTakeStream.Position := FTakeStream.Size;
            FTakeStream.Write(tb[0], sz);
            ok := True;
          end;
      end
    else
        FTakeErr := '服务端说这个名字不在箱子里';
  except
    on E: Exception do
      begin
        ok := False;
        FTakeErr := E.ClassName + ': ' + E.Message;
      end;
  end;
  FLock.Enter;
  try
    FTakePending := True;
    FTakeOK := ok;
    if FTakeStream <> nil then
        FTakeSize := FTakeStream.Size;
    FTakeMD5 := '';
  finally
    FLock.Leave;
  end;
end;

procedure TFormBigBoxClient.OnBoxGet(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData, Result_: TDFE);
begin
  HandlePiece(Result_);
end;
procedure TFormBigBoxClient.OnBoxGetFail(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData: TDFE);
begin
  FLock.Enter;
  try
    FTakePending := True;
    FTakeOK := False;
    FTakeSize := 0;
  finally
    FLock.Leave;
  end;
end;
procedure TFormBigBoxClient.AskList;
var
  d: TDFE;
begin
  if FCli = nil then
      Exit;
  { One question at a time on this tunnel: a second SendStreamCmdM while one
    answer is still owed replaces the handler, and the first answer is lost. }
  if FBusy then
      Exit;
  FBusy := True;
  FBusyAt := GetTickCount;
  d := TDFE.Create;
  try
    FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('BoxList', d, nil, nil,
      OnBoxList, OnBoxListFail);
  finally
    DisposeObject(d);
  end;
end;

procedure TFormBigBoxClient.OnBoxList(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  arry: TArray<TBoxItem>;
  n: Integer;
  frag: Int64;
  totalSum: Int64;
  hit: Integer;
  j: Integer;
begin
  FBusy := False;
  if FPieceAsk then
    begin
      FPieceAsk := False;
      HandlePiece(Result_);
      Exit;
    end;
  n := 0;
  SetLength(arry, 0);
  frag := 0;
  totalSum := 0;
  if FCli <> nil then
      frag := FCli.Body_Fragment_Size;
  while Result_.R.NotEnd do
    begin
      SetLength(arry, n + 1);
      arry[n].Name := Result_.R.ReadString;
      arry[n].Size := Result_.R.ReadInt64;
      { Time_ sits between size and sequence id; skipping it shifted every
        following field, so a 48-row list parsed as 64 garbage rows. }
      Result_.R.ReadDouble;
      arry[n].ID := Result_.R.ReadInt64;
      if frag > 0 then
          arry[n].Frags := (arry[n].Size + frag - 1) div frag
      else
          arry[n].Frags := 0;
      Inc(totalSum, arry[n].Size);
      Inc(n);
    end;
  FLock.Enter;
  try
    FFiles := arry;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  if FLogList then
    begin
      FLogList := False;
      PostText(Format('清单回来了：%d 件，合计 %s', [Length(arry), FmtBytes(totalSum)]));
    end;
  if FCheckPrefix <> '' then
    begin
      hit := 0;
      for j := 0 to High(arry) do
        if Copy(arry[j].Name, 1, Length(FCheckPrefix)) = FCheckPrefix then
            Inc(hit);
      PostText(Format('清单核对：服务端实际收到 %d 块（这次发了 %d 块）', [hit, FPartCountAll]));
      FCheckPrefix := '';
    end;
end;

procedure TFormBigBoxClient.OnBoxListFail(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData: TDFE);
begin
  FBusy := False;
  FPieceAsk := False;
  PostText('要不到清单：BoxList 没应答，看一眼 1474 是不是已经停了');
end;

procedure TFormBigBoxClient.AskExists(const name_: string);
var
  d: TDFE;
begin
  if FCli = nil then
      Exit;
  d := TDFE.Create;
  try
    d.WriteString(name_);
    FAskName := name_;
    FAskPending := True;
    FAskAt := GetTickCount;
    FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('BoxExists', d, nil, nil, OnExists,
      OnExistsFail);
  finally
    DisposeObject(d);
  end;
end;

procedure TFormBigBoxClient.OnExists(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  ok: Boolean;
  sz: Int64;
begin
  ok := False;
  sz := 0;
  if Result_.R.NotEnd then
    begin
      ok := Result_.R.ReadBool;
      if ok and Result_.R.NotEnd then
          sz := Result_.R.ReadInt64;
    end;
  FLock.Enter;
  try
    FAskPending := False;
    FAskOK := ok;
  finally
    FLock.Leave;
  end;
end;

procedure TFormBigBoxClient.OnExistsFail(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData: TDFE);
begin
  FLock.Enter;
  try
    FAskPending := False;
    FAskOK := False;
  finally
    FLock.Leave;
  end;
end;

procedure TFormBigBoxClient.BtnRefreshClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      PostText('还没连上');
      Exit;
    end;
  FLogList := True;
  AskList;
  FCli.Update_Lite_Info;
  FAskAt := GetTickCount;
end;

procedure TFormBigBoxClient.BtnDelClick(Sender: TObject);
var
  name_: string;
  i, id: Integer;
  found: Boolean;
begin
  if FCli = nil then
    begin
      PostText('还没连上');
      Exit;
    end;
  name_ := Trim(FEdDel.Text);
  if name_ = '' then
    begin
      PostText('先填要删的名字');
      Exit;
    end;
  id := -1;
  found := False;
  FLock.Enter;
  try
    for i := 0 to High(FFiles) do
      if FFiles[i].Name = name_ then
        begin
          id := FFiles[i].ID;
          found := True;
          Break;
        end;
  finally
    FLock.Leave;
  end;
  if not found then
    begin
      PostText(Format('箱子里没有「%s」——先点「刷新清单」看看现在有什么', [name_]));
      Exit;
    end;
  FCli.Remove_File(id);
  PostText(Format('已请求删掉「%s」（#%d）：删的是引用，字节要等没人指向它才回收', [name_, id]));
  FAskAt := 0;
end;

procedure TFormBigBoxClient.BtnSampleClick(Sender: TObject);
var
  path: string;
begin
  path := Trim(FEdFile.Text);
  if path = '' then
      path := SampleDir + '样例包.bin';
  MakeSample(path);
  FEdFile.Text := path;
  PostText(Format('样例包已生成：%s（%s，按 %s 一块大约 %d 块）',
    [path, FmtBytes(LocalSize(path)), FmtBytes(ChunkSize),
     (LocalSize(path) + ChunkSize - 1) div ChunkSize]));
  FPostState.Caption := '样例就位：' + FmtBytes(LocalSize(path));
end;

function TFormBigBoxClient.ChunkSize: Int64;
const
  { A piece is smaller than a fragment on purpose: a 1 MB single packet is what
    the link drops here (a 12 MB one closes it outright), while 256 KB packets
    land every time. The fragment size is still the ceiling. }
  CWant = Int64(256) * 1024;
begin
  if (FCli <> nil) and (FCli.Body_Fragment_Size > 0) then
      Result := Min(CWant, FCli.Body_Fragment_Size)
  else
      Result := CWant;
end;

function TFormBigBoxClient.PieceName(const logical: string; idx: Integer): string;
begin
  Result := logical + '@' + Format('%.3d', [idx]);
end;

procedure TFormBigBoxClient.QueueParts(const logical, path: string);
var
  size_, chunk, off: Int64;
  idx: Integer;
begin
  if FCli = nil then
    begin
      PostText('还没连上，先点「连接」');
      Exit;
    end;
  if (path = '') or (not LocalExists(path)) then
    begin
      PostText('本地文件不存在：' + path);
      PostText('点「造一个 12 MB 的样例包」会把它建出来');
      Exit;
    end;
  if FPostActive then
    begin
      PostText('上一批还没投完');
      Exit;
    end;

  size_ := LocalSize(path);
  chunk := ChunkSize;
  idx := (size_ + chunk - 1) div chunk;
  if idx > CMaxPiece then
    begin
      PostText(Format('这个文件要切成 %d 块，超过 %d 块的上限——换个小点的文件', [idx, CMaxPiece]));
      Exit;
    end;

  FParts.Clear;
  FPartName := logical;
  FPartTotal := size_;
  off := 0;
  while off < size_ do
    begin
      idx := FParts.Count;
      FParts.Add(PieceName(logical, idx) + #9 + IntToStr(off) + '|' +
        IntToStr(Min(chunk, size_ - off)));
      Inc(off, chunk);
    end;
  if FParts.Count = 0 then
      FParts.Add(PieceName(logical, 0) + #9'0|0');

  FPostActive := True;
  FPartCountAll := FParts.Count;
  FSentIdx := 0;
  FPostDone := 0;
  FPostMissed := 0;
  FPendName := '';
  FPendTries := 0;
  FWaitAt := 0;
  FPartStart := GetTickCount;
  PostText(Format('开始投「%s」%s：切成 %d 块，每块 %s——一块确认入库了才发下一块', [logical,
    FmtBytes(size_), FParts.Count, FmtBytes(chunk)]));
  FPostState.Caption := Format('正在投 %s（%d 块）…', [logical, FParts.Count]);
  SendOne;
end;

{ One piece at a time, and the next one only after BoxList shows this one. The
  service takes a Fast_Post packet and writes it synchronously; posting the next
  before that write finishes is what loses packets here (a 48-piece run landed
  16, a 12-piece run landed 4). Waiting costs about a second per piece and every
  piece lands. }
procedure TFormBigBoxClient.SendOne;
var
  name_, range: string;
  off, len: Int64;
  ms: TMS64;
  fs: TCore_FileStream;
begin
  if (not FPostActive) or (FCli = nil) then
      Exit;
  if FSentIdx >= FParts.Count then
    begin
      FPostActive := False;
      FPendName := '';
      PostText(Format('「%s」%d 块都发出去了，用时 %d ms；下面用清单核对真实入库数', [FPartName,
        FPartCountAll, GetTickCount - FPartStart]));
      FPostState.Caption := Format('最近一次投递：%s · %d 块 · %s', [FPartName, FPartCountAll,
        FmtBytes(FPartTotal)]);
      FPostDone := 0;
      FPostMissed := 0;
      FAskAt := 0;
      FCheckPrefix := FPartName + '@';
      FCli.Update_Lite_Info;
      FWantInfo := True;
      FInfoAt := GetTickCount + 800;
      Exit;
    end;

  name_ := FParts.Names[FSentIdx];
  range := FParts.ValueFromIndex[FSentIdx];
  off := StrToInt64Def(umlGetFirstStr(range, '|'), 0);
  len := StrToInt64Def(umlDeleteFirstStr(range, '|'), 0);

  ms := TMS64.Create;
  try
    if len > 0 then
      begin
        fs := TCore_FileStream.Create(Trim(FEdFile.Text), fmOpenRead or fmShareDenyNone);
        try
          fs.Position := off;
          ms.CopyFrom(fs, len);
        finally
          DisposeObject(fs);
        end;
      end;
    ms.Position := 0;
  except
    on e: Exception do
      begin
        DisposeObject(ms);
        PostText('读块失败：' + e.Message);
        FPostActive := False;
        Exit;
      end;
  end;

  { Post_File_M, not Fast_Post_File: it walks Create_File_From_MD5 first (a
    repeat posts no bytes at all) and then posts over its own cloned tunnel -
    the path 1465 uses. Fast_Post_File on the main tunnel silently loses about
    one packet in six here, and a retry of the same name does not fix it. }
  FPostPostedOK := False;
  FCli.Post_File_M(name_, Now, 0, ms, True, OnPosted);
  FPendName := name_;
  FPendAt := GetTickCount + 1600;
  FWaitAt := 0;
end;procedure TFormBigBoxClient.BtnPostClick(Sender: TObject);
begin
  QueueParts(ExtractFileName(Trim(FEdFile.Text)), Trim(FEdFile.Text));
end;

procedure TFormBigBoxClient.BtnPostCopyClick(Sender: TObject);
var
  base: string;
begin
  base := ExtractFileName(Trim(FEdFile.Text));
  if base = '' then
    begin
      PostText('先填本地文件');
      Exit;
    end;
  QueueParts(ChangeFileExt(base, '') + '-副本' + ExtractFileExt(base), Trim(FEdFile.Text));
end;

procedure TFormBigBoxClient.CollectPieces(const logical: string; out names: TArray<string>;
  out total_: Int64);
var
  i, n: Integer;
  prefix: string;
  byIdx: TStringList;
begin
  names := nil;
  total_ := 0;
  if logical = '' then
      Exit;
  prefix := logical + '@';
  byIdx := TStringList.Create;
  try
    FLock.Enter;
    try
      for i := 0 to High(FFiles) do
        if Copy(FFiles[i].Name, 1, Length(prefix)) = prefix then
            byIdx.Add(FFiles[i].Name);
    finally
      FLock.Leave;
    end;
    byIdx.Sort;
    SetLength(names, byIdx.Count);
    n := 0;
    for i := 0 to byIdx.Count - 1 do
      begin
        names[n] := byIdx.Strings[i];
        Inc(n);
      end;
    SetLength(names, n);
    total_ := n * ChunkSize;
  finally
    byIdx.Free;
  end;
end;

procedure TFormBigBoxClient.BtnTakeAllClick(Sender: TObject);
begin
  StartPieceTake(Trim(FEdTake.Text), False);
end;

procedure TFormBigBoxClient.StartPieceTake(const logical: string; resume: Boolean);
var
  names: TArray<string>;
  total_: Int64;
  have: Int64;
  local: string;
  skip, i: Integer;
begin
  if FCli = nil then
    begin
      PostText('还没连上，先点「连接」');
      Exit;
    end;
  if logical = '' then
    begin
      PostText('先填要取的名字');
      Exit;
    end;
  if FTakeStream <> nil then
    begin
      PostText('上一次取回还没落盘，等一秒再点');
      Exit;
    end;
  if FTakeQueue.Count > 0 then
    begin
      PostText('上一份还在拼，等它拼完');
      Exit;
    end;

  CollectPieces(logical, names, total_);
  if Length(names) = 0 then
    begin
      PostText(Format('箱子里没有「%s」的块——先「刷新清单」看看名字', [logical]));
      Exit;
    end;
  { A piece missing from the middle would shift every byte after it, so refuse
    rather than write a file that looks fine and is not. }
  for i := 0 to High(names) do
    if Copy(names[i], Length(logical) + 2, 3) <> Format('%.3d', [i]) then
      begin
        PostText(Format('块不连续：第 %d 块的位置上是「%s」——先重投一次', [i, names[i]]));
        FTakeState.Caption := '块不连续，没有取';
        Exit;
      end;

  local := TakeDir + logical;
  ForceDirectories(TakeDir);
  if resume and LocalExists(local) then
      have := LocalSize(local)
  else
      have := 0;

  FTakeQueue.Clear;
  FTakeLogical := logical;
  FTakeOut := local;
  FTakeChunkSize := ChunkSize;
  FTakeAppend := resume and (have > 0);
  skip := 0;
  if resume and (have > 0) then
    begin
      skip := have div FTakeChunkSize;
      if skip > Length(names) then
          skip := Length(names);
      PostText(Format('续传「%s」：本地已有 %s（约 %d 块），从第 %d 块开始要', [logical,
        FmtBytes(have), skip, skip + 1]));
    end
  else
    begin
      if LocalExists(local) then
          LocalDelete(local);
      PostText(Format('取整份「%s」：%d 块，目标 %s', [logical, Length(names), local]));
    end;

  for i := skip to High(names) do
      FTakeQueue.Add(names[i]);
  FTakeIdx := 0;
  if FTakeQueue.Count = 0 then
    begin
      PostText('本地已经整份齐了，不需要再取');
      FTakeState.Caption := '本地已完整：' + logical;
      Exit;
    end;
  NextPieceTake;
end;

procedure TFormBigBoxClient.NextPieceTake;
var
  name_: string;
  ms: TMS64;
begin
  if (FTakeQueue.Count = 0) or (FCli = nil) then
      Exit;
  if FTakeIdx >= FTakeQueue.Count then
    begin
      PostText(Format('「%s」拼好了：%s', [FTakeLogical, FTakeOut]));
      FTakeState.Caption := Format('已拼好：%s · %s', [ExtractFileName(FTakeOut),
        FmtBytes(LocalSize(FTakeOut))]);
      FTakeQueue.Clear;
      Inc(FTaken);
      PaintStats;
      Exit;
    end;

  name_ := FTakeQueue[FTakeIdx];
  ms := TMS64.Create;
  FTakeStream := ms;
  FTakeName := name_;
  FTakeFrom := 0;
  FTakeAt := GetTickCount;
  FTakePending := False;
  FTakeSize := 0;
  FTakeLabel := Format('第 %d / %d 块', [FTakeIdx + 1, FTakeQueue.Count]);
  FTakeState.Caption := Format('正在取 %s（%s）…', [name_, FTakeLabel]);
  AskBoxGet(name_, 0, 0);
end;

procedure TFormBigBoxClient.BtnTakeRangeClick(Sender: TObject);
var
  from_, len: Int64;
begin
  from_ := StrToInt64Def(Trim(FEdFrom.Text), 0);
  len := StrToInt64Def(Trim(FEdLen.Text), 1024 * 1024);
  if from_ < 0 then
      from_ := 0;
  if len <= 0 then
      len := 1024 * 1024;
  TakeFile(from_, from_ + len, Format('第 %s 起 %s', [FmtBytes(from_), FmtBytes(len)]));
end;

procedure TFormBigBoxClient.BtnResumeClick(Sender: TObject);
begin
  StartPieceTake(Trim(FEdTake.Text), True);
end;

procedure TFormBigBoxClient.TakeFile(bPos, ePos: Int64; const what_: string);
var
  ms: TMS64;
begin
  if FCli = nil then
    begin
      PostText('还没连上，先点「连接」');
      Exit;
    end;
  if Trim(FEdTake.Text) = '' then
    begin
      PostText('先填要取的名字');
      Exit;
    end;
  if FTakeStream <> nil then
    begin
      PostText('上一次取回还没落盘，等一秒再点');
      Exit;
    end;
  ms := TMS64.Create;
  FTakeStream := ms;
  FTakeName := Trim(FEdTake.Text);
  FTakeFrom := bPos;
  FTakeAt := GetTickCount;
  FTakePending := False;
  FTakeSize := 0;
  FTakeLabel := what_;
  FTakeQueue.Clear;
  FTakeLogical := '';
  FTakeOut := '';
  PostText('取「' + FTakeName + '」的' + what_ + '（从 ' + FmtBytes(bPos) + ' 起）…');
  FTakeState.Caption := Format('正在取 %s …', [what_]);
  { Output stays ours: FS3's Get_File does not free it. }
  AskBoxGet(FTakeName, bPos, ePos);
end;

procedure TFormBigBoxClient.OnGot(Sender: TC40_FS3_Client; Stream: TCore_Stream;
  MD5: TMD5; Successed: Boolean);
var
  got: Int64;
begin
  got := 0;
  if Stream <> nil then
      got := Stream.Size;
  FLock.Enter;
  try
    FTakePending := True;
    FTakeOK := Successed;
    FTakeSize := got;
    FTakeMD5 := Copy(Md5Hex(MD5), 1, 16);
  finally
    FLock.Leave;
  end;
end;

{ The post bridge reports here on the network thread. It only says the piece
  left (or that its MD5 was already known); the list is still what proves it
  landed. }
procedure TFormBigBoxClient.OnPosted(Sender: TC40_FS3_Client;
  Bridge_: TC40_FS3_Client_Post_File_Bridge; Successed: Boolean);
begin
  FLock.Enter;
  try
    FPostPostedOK := Successed;
  finally
    FLock.Leave;
  end;
end;

procedure TFormBigBoxClient.SaveTaken;
var
  fs: TCore_FileStream;
  appending: Boolean;
begin
  if FTakeStream = nil then
      Exit;
  ForceDirectories(TakeDir);
  if FTakeOut = '' then
      FTakeOut := TakeDir + FTakeName;
  appending := FTakeAppend or ((FTakeQueue.Count > 0) and LocalExists(FTakeOut));

  try
    if appending then
      begin
        fs := TCore_FileStream.Create(FTakeOut, fmOpenReadWrite or fmShareDenyNone);
        fs.Position := fs.Size;
      end
    else
        fs := TCore_FileStream.Create(FTakeOut, fmCreate);
    try
      FTakeStream.Position := 0;
      if FTakeStream.Size > 0 then
          fs.CopyFrom(FTakeStream, FTakeStream.Size);
    finally
      DisposeObject(fs);
    end;
    PostText('落盘 ' + FmtBytes(FTakeStream.Size) + ' → ' + FTakeOut + '（现在共 ' +
      FmtBytes(LocalSize(FTakeOut)) + '）');
  except
    on e: Exception do
      begin
        PostText('落盘失败：' + e.Message);
        FTakeState.Caption := '落盘失败：' + e.Message;
      end;
  end;
  DisposeObject(FTakeStream);
  FTakeStream := nil;
end;

procedure TFormBigBoxClient.PaintList;
var
  rows: TArray<TRowItem>;
  r: TRowItem;
  i, n: Integer;
  items: TArray<TBoxItem>;
begin
  FLock.Enter;
  try
    items := Copy(FFiles, 0, Length(FFiles));
  finally
    FLock.Leave;
  end;
  n := Length(items);
  if n > 60 then
      n := 60;
  SetLength(rows, n);
  for i := 0 to n - 1 do
    begin
      r.Text := Format('%-30s %10s   %d 片   #%d', [items[i].Name, FmtBytes(items[i].Size),
        items[i].Frags, items[i].ID]);
      if items[i].Size >= ChunkSize then
          r.Color := clAccent
      else
          r.Color := clInk;
      r.Bold := False;
      rows[i] := r;
    end;
  FList.SetRows(rows);
  FListState.Caption := Format('箱子里 %d 件', [n]);
end;

procedure TFormBigBoxClient.PaintStats;
var
  n: Integer;
begin
  if FStatVals = nil then
      Exit;
  FLock.Enter;
  try
    n := Length(FFiles);
  finally
    FLock.Leave;
  end;
  if FCli = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
    end
  else
    begin
      FStatVals[0].Caption := FmtBytes(ChunkSize);
      FStatVals[1].Caption := FmtBytes(FCli.Database_Size);
      FStatVals[2].Caption := IntToStr(n);
    end;
  FStatVals[3].Caption := IntToStr(FTaken);
end;

procedure TFormBigBoxClient.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  takePending: Boolean;
  dirty: Boolean;
  i: Integer;
  found: Boolean;
begin
  takePending := False;
  dirty := False;
  nowTick := GetTickCount;
  { The answer is written by the network thread; take it on the clock thread. }
  FLock.Enter;
  try
    takePending := FTakePending;
    if takePending then
        FTakePending := False;
    dirty := FDirty;
    FDirty := False;
  finally
    FLock.Leave;
  end;
  case FLink.Poll of
    lsLinked:
      if not FShown then
        begin
          FShown := True;
          FCli := TC40_FS3_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连上 · 分片 ' + FmtBytes(FCli.Body_Fragment_Size));
          PostText('已连上 1474：分片 ' + FmtBytes(FCli.Body_Fragment_Size) +
            '，大文件就在客户端按这个大小切块');
          FBadge.Caption := '已连上 ' + FEdHost.Text + ':' + FEdPort.Text;
          FCli.Update_Lite_Info;
          FAskAt := 0;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          PaintLamp(FLamp, FState, clBad, '连不上 · 服务端起了吗');
        end;
  end;

  { One bad poll is not a lost link: the pool hands the client over a beat before
    it reports Connected. Three seconds of silence is a lost link. }
  if FShown and (FCli <> nil) and (not FLink.Linked) then
    begin
      if FLinkDownAt = 0 then
          FLinkDownAt := nowTick;
      if nowTick - FLinkDownAt >= 3000 then
        begin
          FLinkDownAt := 0;
          FShown := False;
          FCli := nil;
          FPostActive := False;
          FBusy := False;
          FPieceAsk := False;
          FPieceWanted := False;
          FTakePending := False;
          FTakeQueue.Clear;
          if FTakeStream <> nil then
            begin
              DisposeObject(FTakeStream);
              FTakeStream := nil;
            end;
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clIdle, '连接断了');
          FBadge.Caption := '未连接';
          PostText('连接断了：点「连接」重来，箱子里已有的东西不受影响');
        end;
    end
  else
      FLinkDownAt := 0;

  { The clock asks for the list every three seconds, but the tunnel carries one
    stream command at a time: a list question issued while a byte range is in
    flight replaces the pending answer handler, and the range never comes back.
    So stay quiet while a take is running. }

  if FPieceWanted and (not FBusy) and (FCli <> nil) and FLink.Linked then
      SendPieceNow;
  if FBusy and (nowTick - FBusyAt > 15000) then
      FBusy := False;
  if (FCli <> nil) and (not FBusy) and (not FPieceAsk) and (FTakeQueue.Count = 0)
    and (nowTick - FAskAt >= 3000) then
    begin
      FAskAt := nowTick;
      AskList;
    end;

  { One piece at a time, 1.5 s apart. The service writes each Fast_Post
    synchronously and does not answer a second question while it writes, so the
    client paces itself and checks the result once at the end instead of
    badgering the box after every piece. }
  if FPostActive and (FPendName = '') then
      SendOne
  else if (FPendName <> '') and (GetTickCount >= FPendAt) then
    begin
      Inc(FPostDone);
      PostText(Format('  %d / %d 块已发出：%s', [FPostDone, FPartCountAll, FPendName]));
      FPendName := '';
      Inc(FSentIdx);
      FPendTries := 0;
    end;
  { Nothing on this tunnel can hang the panel: if a range answer never lands,
    give up on the round instead of blocking every later click. }
  if (FTakeQueue.Count > 0) and (not takePending) and (nowTick - FTakeAt > 8000) then
    begin
      PostText('取回超时：8 秒没有应答，放弃这一轮（箱子里的字节本身没坏）');
      FTakeState.Caption := '取回超时';
      FBusy := False;
      FTakeQueue.Clear;
      if FTakeStream <> nil then
        begin
          DisposeObject(FTakeStream);
          FTakeStream := nil;
        end;
    end;
  if takePending then
    begin
      if FTakeOK then
        begin
          PostText(Format('取回「%s」%s，用时 %d ms', [FTakeName, FmtBytes(FTakeSize),
            nowTick - FTakeAt]));
          SaveTaken;
          if FTakeQueue.Count > 0 then
            begin
              Inc(FTakeIdx);
              NextPieceTake;
            end;
        end
      else
        begin
          PostText(Format('取「%s」失败：%s', [FTakeName, FTakeErr]));
          FTakeState.Caption := '取回失败：' + FTakeName;
          if FTakeStream <> nil then
            begin
              DisposeObject(FTakeStream);
              FTakeStream := nil;
            end;
          FTakeQueue.Clear;
        end;
    end;

  if FWantInfo and (nowTick >= FInfoAt) and (FCli <> nil) then
    begin
      FWantInfo := False;
      PostText(Format('服务端库现在 %s（两个名字指向同一份字节时，这里不会翻倍）',
        [FmtBytes(FCli.Database_Size)]));
    end;

  if dirty then
    begin
      PaintList;
      PaintStats;
    end;

  FLog.Drain;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      try
        if FCli <> nil then
            FStatusLeft.Caption := Format('分片 %s · 库 %s', [
              FmtBytes(FCli.Body_Fragment_Size), FmtBytes(FCli.Database_Size)])
        else
            FStatusLeft.Caption := '先起 1474，再点「连接」';
        FStatusRight.Caption := FmtClock;
        PaintStats;
      except
        on e: Exception do
            PostText('刷新异常：' + e.ClassName + ' ' + e.Message);
      end;
    end;
end;

initialization

end.
