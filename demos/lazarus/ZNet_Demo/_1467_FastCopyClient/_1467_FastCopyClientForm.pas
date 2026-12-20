{$mode delphi}{$H+}
unit _1467_FastCopyClientForm;

{ 1467 - client side of the fast-copy pair.

  Three things on this screen are worth watching, in this order: how long the
  first upload takes, how long the second (same bytes, new name) takes, and what
  the server's numbers look like afterwards. The second upload should be a few
  milliseconds because no bytes cross the wire - the server copies the record it
  already holds. It is a copy, not a shared block, and the labels say so. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Generics.Defaults, Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS2, Z.UnicodeMixedLib, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormFastCopyClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEdPostName: TEdit;
    FEdPostKB: TEdit;
    FBtnPost: TButton;
    FBtnFast: TButton;
    FEdGetName: TEdit;
    FBtnGet: TButton;
    FEdLookName: TEdit;
    FBtnWho: TButton;
    FBtnRefPlus: TButton;
    FBtnRefZero: TButton;
    FBtnList: TButton;
    FBtnWipe: TButton;
    FEdDel: TEdit;
    FBtnDel: TButton;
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
    FCard1Ctl9: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FCard2Ctl1: TLabel;
    FCard2Ctl3: TLabel;
    FCard2Ctl7: TLabel;
    FCard2Ctl10: TLabel;
    FCard2Ctl11: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FShareListBox: TPaintBox;
    FCard3Ctl1: TLabel;
    FCard3Ctl6: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FListBox: TPaintBox;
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
    procedure BtnPostClick(Sender: TObject);
    procedure BtnFastClick(Sender: TObject);
    procedure BtnGetClick(Sender: TObject);
    procedure BtnWhoClick(Sender: TObject);
    procedure BtnRefPlusClick(Sender: TObject);
    procedure BtnRefZeroClick(Sender: TObject);
    procedure BtnListClick(Sender: TObject);
    procedure BtnWipeClick(Sender: TObject);
    procedure BtnDelClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS2_Client;
    FShown: Boolean;
    FClosing: Boolean;
    FTimer: TTimer;
    FLastUi: Cardinal;
    FLock: TCriticalSection;




    FShareList: TRowList;

    FList: TRowList;


    { Guarded by FLock: written on the network thread, read by the timer. }
    FFiles: TFS2_FileInfo_Array;
    FDirty: Boolean;
    FShared: TArray<string>;
    FSharedDirty: Boolean;
    FSharedTitle: string;

    FPostCount: Integer;
    FHitCount: Integer;
    FLastListCount: Integer;

    FBaselineMD5: string;
    FBaselineSize: Int64;
    FLastPostName: string;
    FPostTick: Cardinal;

    FFastName: string;
    FFastData: TMS64;
    FFastTick: Cardinal;
    FPendingPost: Boolean;
    FPendingName: string;

    FGetName: string;
    FGetTick: Cardinal;

    FArmed: Boolean;
    FArmedAt: Cardinal;
    FRefreshAt: Cardinal;
    FAutoSync: Cardinal;


    procedure OnPosted(Sender: TC40_FS2_Client; info_: U_String);
    procedure OnFastCheck(Sender: TC40_FS2_Client; State_: Boolean);
    procedure OnGot(Sender: TC40_FS2_Client; Stream: TMS64; info_: U_String; Successed: Boolean);
    procedure OnGotMD5(Sender: TC40_FS2_Client; State_: Boolean; info_: SystemString; MD5_: TMD5);
    procedure OnLook(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData, Result_: TDFE);
    procedure OnLookFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData: TDFE);
    procedure OnSearch(Sender: TC40_FS2_Client; arry: TFS2_FileInfo_Array);

    procedure AskList;
    procedure AskWho;
    procedure DisarmWipe;
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshView;
  end;

var
  FormFastCopyClient: TFormFastCopyClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10330;
  CMaxList = 200;

function GroupColor(idx: Integer): TColor;
begin
  case idx mod 4 of
    0: Result := clAccent;
    1: Result := clOk;
    2: Result := clWarn;
    else Result := clInkSoft;
  end;
end;

{ Same size and same bytes => same MD5, which is what makes the second upload a
  fast-copy candidate. The pattern is arbitrary but deterministic on purpose: the
  demo has to be able to say "this is the same file" without a file on disk. }
function MakeContent(sizeKB: Integer): TMS64;
var
  n, i: Integer;
  buff: TBytes;
begin
  Result := TMS64.Create;
  n := sizeKB * 1024;
  if n <= 0 then
      Exit;
  SetLength(buff, n);
  for i := 0 to n - 1 do
      buff[i] := Byte((i * 37 + 11) and $FF);
  Result.WriteBuffer(buff[0], n);
  Result.Position := 0;
end;

procedure TFormFastCopyClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FLink := TC4ClientHost.Create;
  FClosing := False;
  FLastListCount := -1;
  FLog := TLogPump.Create(FLogMemo);
  FShareList := TRowList.CreateOn(FShareListBox, '先填一个名字，点「这份内容被谁用着」', 22);
  FList := TRowList.CreateOn(FListBox, '仓是空的（或还没看过）：先「投一份」，再「看一眼仓里」', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshView;

end;

procedure TFormFastCopyClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  FCli := nil;
  if FFastData <> nil then
      disposeObject(FFastData);
  FLink.Free;
  FLock.Free;
end;


procedure TFormFastCopyClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

procedure TFormFastCopyClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FLink.Linked then
      Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  FShown := False;
  FCli := nil;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');

  if not FLink.Connect(host, Word(port), 'FS2', HostLog) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '还没连上');
      Exit;
    end;
end;

procedure TFormFastCopyClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开；仓里的东西还在 1466 那边');
end;

procedure TFormFastCopyClient.BtnPostClick(Sender: TObject);
var
  data: TMS64;
  name: string;
  kb: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  name := Trim(FEdPostName.Text);
  if name = '' then
    begin
      FLog.Post('名字不能空');
      Exit;
    end;
  kb := StrToIntDef(Trim(FEdPostKB.Text), 64);
  if kb < 1 then
      kb := 1;
  if kb > 4096 then
      kb := 4096;

  data := MakeContent(kb);
  FBaselineMD5 := umlMD5ToStr(umlStreamMD5(data)).Text;
  FBaselineSize := data.Size;
  FLastPostName := name;
  FPostTick := GetTickCount;
  Inc(FPostCount);

  FLog.Post(Format('投「%s」%s，走线路 …', [name, FmtBytes(data.Size)]));
  FCli.FS2_PostFile_M(False, name, data, True, OnPosted);
end;

{ No bytes are sent here: the stream only exists so the client can compute the
  MD5 and the size that the server will look up. On a hit the server has already
  created the record by the time we hear back. }
procedure TFormFastCopyClient.BtnFastClick(Sender: TObject);
var
  name: string;
  kb: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  name := Trim(FEdPostName.Text);
  if name = '' then
    begin
      FLog.Post('名字不能空');
      Exit;
    end;
  kb := StrToIntDef(Trim(FEdPostKB.Text), 64);
  if kb < 1 then
      kb := 1;
  if kb > 4096 then
      kb := 4096;

  if FFastData <> nil then
      disposeObject(FFastData);
  FFastData := MakeContent(kb);
  FFastName := name;
  FFastTick := GetTickCount;
  FLog.Post(Format('拿「%s」%s 去问服务端：有没有一模一样的内容 …', [name, FmtBytes(FFastData.Size)]));
  FCli.FS2_CheckMD5AndFastCopyM(name, FFastData, OnFastCheck);
end;

procedure TFormFastCopyClient.BtnGetClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  name := Trim(FEdGetName.Text);
  if name = '' then
    begin
      FLog.Post('名字不能空');
      Exit;
    end;
  FGetName := name;
  FGetTick := GetTickCount;
  FLog.Post(Format('取「%s」…', [name]));
  FCli.FS2_GetFile_M(False, name, OnGot);
end;

procedure TFormFastCopyClient.BtnWhoClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  if Trim(FEdLookName.Text) = '' then
    begin
      FLog.Post('名字不能空');
      Exit;
    end;
  FLog.Post(Format('问「%s」的内容指纹，再反查同名内容 …', [Trim(FEdLookName.Text)]));
  AskWho;
end;

procedure TFormFastCopyClient.BtnRefPlusClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
      Exit;
  name := Trim(FEdLookName.Text);
  if name = '' then
      Exit;
  FCli.FS2_IncFileRef(name, 1);
  FLog.Post(Format('引用 +1 已发出：「%s」', [name]));
  FRefreshAt := GetTickCount + 500;
end;

procedure TFormFastCopyClient.BtnRefZeroClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
      Exit;
  name := Trim(FEdLookName.Text);
  if name = '' then
      Exit;
  FCli.FS2_UpdateFileRef(name, 0);
  FLog.Post(Format('引用写成 0 已发出：「%s」——它不会因此被删掉', [name]));
  FRefreshAt := GetTickCount + 500;
end;

procedure TFormFastCopyClient.BtnListClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  FLog.Post('向共享仓要一份清单…');
  AskList;
end;

procedure TFormFastCopyClient.DisarmWipe;
begin
  FArmed := False;
  FBtnWipe.Caption := '清空共享仓';
  FBtnWipe.Enabled := True;
end;

procedure TFormFastCopyClient.BtnWipeClick(Sender: TObject);
var
  arry: U_StringArray;
  i, n: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;

  if not FArmed then
    begin
      FArmed := True;
      FArmedAt := GetTickCount;
      FBtnWipe.Caption := '真的清空？再点一次';
      FLog.Post('「清空」要点两次：第一次只是上膛，5 秒内再点才真删');
      Exit;
    end;

  DisarmWipe;

  FLock.Enter;
  try
    n := Length(FFiles);
    SetLength(arry, n);
    for i := 0 to n - 1 do
        arry[i] := FFiles[i].FileName;
  finally
    FLock.Leave;
  end;

  if n = 0 then
    begin
      FLog.Post('清单是空的，没什么可清');
      Exit;
    end;

  FCli.FS2_RemoveFile(arry);
  FLog.Post(Format('已发清空：%d 个名字一起删', [n]));
  FRefreshAt := GetTickCount + 500;
end;

procedure TFormFastCopyClient.BtnDelClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上');
      Exit;
    end;
  name := Trim(FEdDel.Text);
  if name = '' then
    begin
      FLog.Post('要删哪个？名字先填上');
      Exit;
    end;
  FCli.FS2_RemoveFile(name);
  FLog.Post(Format('已发删除：「%s」', [name]));
  FRefreshAt := GetTickCount + 500;
end;

{ Network-thread callbacks: they only touch guarded fields and the log queue. }

procedure TFormFastCopyClient.OnPosted(Sender: TC40_FS2_Client; info_: U_String);
var
  ms: Cardinal;
begin
  ms := GetTickCount - FPostTick;
  if (not FClosing) then
      FLog.Post(Format('投完了「%s」：%s，用时 %d ms', [FLastPostName, FmtBytes(FBaselineSize), ms]));
  FDirty := True;
  FRefreshAt := GetTickCount + 300;
end;

procedure TFormFastCopyClient.OnFastCheck(Sender: TC40_FS2_Client; State_: Boolean);
var
  ms: Cardinal;
begin
  ms := GetTickCount - FFastTick;
  if State_ then
    begin
      Inc(FHitCount);
      if FFastData <> nil then
        begin
          disposeObject(FFastData);
          FFastData := nil;
        end;
      if (not FClosing) then
          FLog.Post(Format('命中：「%s」一个字节都没上传，服务端照着已有的那份复制了一条新记录，用时 %d ms',
            [FFastName, ms]));
      FRefreshAt := GetTickCount + 300;
    end
  else
    begin
      if (not FClosing) then
          FLog.Post('没命中：服务端没有同样内容，这一份只能走线路，马上补传');
      FPendingName := FFastName;
      FPendingPost := True;
    end;
end;

procedure TFormFastCopyClient.OnGot(Sender: TC40_FS2_Client; Stream: TMS64; info_: U_String; Successed: Boolean);
var
  ms: Cardinal;
  md5: string;
  sz: Int64;
begin
  ms := GetTickCount - FGetTick;
  if not Successed then
    begin
      if (not FClosing) then
          FLog.Post(Format('没取回来「%s」：%s', [FGetName, string(info_)]));
      Exit;
    end;
  if Stream = nil then
    begin
      if (not FClosing) then
          FLog.Post(Format('取回了「%s」但流是空的', [FGetName]));
      Exit;
    end;

  sz := Stream.Size;
  Stream.Position := 0;
  md5 := umlMD5ToStr(umlStreamMD5(Stream)).Text;

  if (not FClosing) then
    begin
      if (FBaselineMD5 <> '') and SameText(md5, FBaselineMD5) then
          FLog.Post(Format('收回 %s，用时 %d ms，MD5 %s —— 与投出去的那份一致', [FmtBytes(sz), ms, md5]))
      else if FBaselineMD5 = '' then
          FLog.Post(Format('收回 %s，用时 %d ms，MD5 %s（这次没投过，没有可比的基线）', [FmtBytes(sz), ms, md5]))
      else
          FLog.Post(Format('收回 %s，用时 %d ms，MD5 %s —— 与基线 %s 不同', [FmtBytes(sz), ms, md5, FBaselineMD5]));
    end;
end;

procedure TFormFastCopyClient.OnGotMD5(Sender: TC40_FS2_Client; State_: Boolean; info_: SystemString; MD5_: TMD5);
var
  d: TDFE;
begin
  if not State_ then
    begin
      { The name is gone: drop the stale answer too, otherwise the box keeps
        showing names that no longer exist. }
      FLock.Enter;
      try
        FShared := nil;
        FSharedDirty := True;
      finally
        FLock.Leave;
      end;
      if (not FClosing) then
          FLog.Post(Format('仓里没有这个名字：%s', [string(info_)]));
      Exit;
    end;

  { Not the library's GetMD5Files: that reads MD5Pool, and a record made by a
    fast copy is never written into that pool, so the second name would be
    missing from its answer. Ask the service on our own command instead; it
    compares the MD5 of every name it holds. }
  d := TDFE.Create;
  try
    d.WriteString(info_);
    FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('ShareLook', d, nil, nil, OnLook, OnLookFail);
  finally
    DisposeObject(d);
  end;
end;

{ Network thread: fill the list under the lock, the timer draws it. }
procedure TFormFastCopyClient.OnLook(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  tmp: TArray<string>;
  n: Integer;
  sz: Int64;
  rf: Integer;
begin
  n := 0;
  tmp := nil;
  while Result_.R.NotEnd do
    begin
      SetLength(tmp, n + 1);
      tmp[n] := Format('%s   %s   引用 %d',
        [string(Result_.R.ReadString), FmtBytes(Result_.R.ReadInt64), Result_.R.ReadInteger]);
      Inc(n);
    end;

  if n = 0 then
      tmp := nil;

  FLock.Enter;
  try
    FShared := tmp;
    FSharedDirty := True;
  finally
    FLock.Leave;
  end;
  if (not FClosing) then
    begin
      if n = 0 then
          FLog.Post('反查没有结果：这个名字刚被别人删了')
      else if n = 1 then
          FLog.Post('同一份内容只被 1 个名字用着')
      else
          FLog.Post(Format('同一份内容被 %d 个名字用着', [n]));
    end;
end;

procedure TFormFastCopyClient.OnLookFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData: TDFE);
begin
  if (not FClosing) then
      FLog.Post('反查没有应答，服务端可能刚停下');
end;

procedure TFormFastCopyClient.OnSearch(Sender: TC40_FS2_Client; arry: TFS2_FileInfo_Array);
var
  n: Integer;
begin
  n := Length(arry);
  FLock.Enter;
  try
    FFiles := arry;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  if (not FClosing) and (n <> FLastListCount) then
    begin
      FLastListCount := n;
      FLog.Post(Format('清单回来了：%d 个名字', [n]));
    end;
end;

procedure TFormFastCopyClient.AskList;
begin
  if FCli = nil then
      Exit;
  { FS2_Search is answered on the spot by the service, unlike FS3's HPC list. }
  FCli.FS2_SearchM('', CMaxList, OnSearch);
end;

{ Sends the reverse lookup for whatever name is in the box. Silent: used both by
  the button and by the refresh ticker, so it must not spam the log. }
procedure TFormFastCopyClient.AskWho;
var
  name: string;
begin
  if FCli = nil then
      Exit;
  name := Trim(FEdLookName.Text);
  if name = '' then
      Exit;
  FCli.FS2_GetFileMD5M(name, OnGotMD5);
end;

procedure TFormFastCopyClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
  data: TMS64;
  nm: string;
  hasShare: Boolean;
begin
  if FClosing then
      Exit;
  st := FLink.Poll;
  FLog.Drain;

  case st of
    lsLinked:
      if not FShown then
        begin
          FShown := True;
          FCli := TC40_FS2_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连接');
          FLog.Post('FS2 通道已就绪');
          AskList;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clBad, '依赖没建成');
          FLog.Post('连不上：先确认 1466 已经点过「启动服务」，端口一致');
        end;
  end;

  { A miss on the fast copy has to be finished off with a real upload, but doing
    it inside the callback would mean sending a command from inside a command. }
  if FPendingPost and (FCli <> nil) then
    begin
      FPendingPost := False;
      nm := FPendingName;
      data := FFastData;
      FFastData := nil;
      if data <> nil then
        begin
          FBaselineMD5 := umlMD5ToStr(umlStreamMD5(data)).Text;
          FBaselineSize := data.Size;
          FLastPostName := nm;
          FPostTick := GetTickCount;
          Inc(FPostCount);
          FLog.Post(Format('补传「%s」%s，走线路 …', [nm, FmtBytes(data.Size)]));
          FCli.FS2_PostFile_M(False, nm, data, True, OnPosted);
        end;
    end;

  if FArmed then
    if GetTickCount - FArmedAt > 5000 then
      begin
        DisarmWipe;
        FLog.Post('上膛超时，已收枪；要清空就再点两次');
      end;

  if (FRefreshAt > 0) and (GetTickCount - FRefreshAt > 0) then
    begin
      FRefreshAt := 0;
      AskList;
      { A ref change is a one-way notify, so the panel would otherwise keep
        showing the old number in the reverse list.}
      FLock.Enter;
      try
        hasShare := Length(FShared) > 0;
      finally
        FLock.Leave;
      end;
      if hasShare then
          AskWho;
    end;

  if (FCli <> nil) and (GetTickCount - FAutoSync > 3000) then
    begin
      FAutoSync := GetTickCount;
      AskList;
    end;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      if FDirty or FSharedDirty then
        begin
          try
            RefreshView;
          except
            on e: Exception do
                FLog.Post('刷新异常：' + e.ClassName + ' ' + e.Message);
          end;
        end;
    end;
end;

procedure TFormFastCopyClient.RefreshView;
var
  files: TFS2_FileInfo_Array;
  shared: TArray<string>;
  rows: TArray<TRowItem>;
  r: TRowItem;
  i, n, k: Integer;
  md5Order: TDictionary<string, Integer>;
  colores: TArray<TColor>;
  md5s: string;
  contents: Integer;
  fswap: TFS2_FileInfo;
begin
  FLock.Enter;
  try
    files := Copy(FFiles, 0, Length(FFiles));
    shared := Copy(FShared, 0, Length(FShared));
    FDirty := False;
    FSharedDirty := False;
  finally
    FLock.Leave;
  end;

  md5Order := TDictionary<string, Integer>.Create;
  try
    SetLength(rows, Length(files));
    SetLength(colores, Length(files));
    contents := 0;
    for i := 0 to High(files) do
      begin
        md5s := umlMD5ToStr(files[i].MD5).Text;
        if not md5Order.TryGetValue(md5s, k) then
          begin
            k := md5Order.Count;
            md5Order.Add(md5s, k);
            Inc(contents);
          end;
        colores[i] := GroupColor(k);
      end;

    { names first, so the two names of one content end up next to each other }
    for i := 1 to High(files) do
      begin
        n := i;
        while (n > 0) and (CompareText(string(files[n - 1].FileName), string(files[n].FileName)) > 0) do
          begin
            fswap := files[n - 1];
            files[n - 1] := files[n];
            files[n] := fswap;
            Dec(n);
          end;
      end;

    for i := 0 to High(files) do
      begin
        md5s := umlMD5ToStr(files[i].MD5).Text;
        k := md5Order[md5s];
        r.Text := Format('%s   %s   引用 %d   内容 %s',
          [string(files[i].FileName), FmtBytes(files[i].Size), files[i].FileRef, Copy(md5s, 1, 8)]);
        r.Color := colores[i];
        r.Bold := False;
        rows[i] := r;
      end;
  finally
    md5Order.Free;
  end;

  FList.SetRows(rows);

  { The reverse lookup list: every name that points at the same content. }
  SetLength(rows, Length(shared));
  for i := 0 to High(shared) do
    begin
      r.Text := shared[i];
      r.Color := clInk;
      r.Bold := False;
      rows[i] := r;
    end;
  FShareList.SetRows(rows);


  FStatVals[0].Caption := IntToStr(FPostCount);
  FStatVals[1].Caption := IntToStr(FHitCount);
  FStatVals[2].Caption := IntToStr(Length(files));
  FStatVals[3].Caption := IntToStr(contents);

  if FCli = nil then
    begin
      FBadge.Caption := '未连接';
      FStatusLeft.Caption := Format('名字 %d · 内容 %d · 秒传省的是线路，不是硬盘', [Length(files), contents]);
    end
  else
    begin
      if Length(files) = 0 then
          FBadge.Caption := '仓是空的'
      else
          FBadge.Caption := Format('%d 个名字 · %d 份内容', [Length(files), contents]);
      FStatusLeft.Caption := Format('名字 %d · 内容 %d · 秒传省的是线路，不是硬盘', [Length(files), contents]);
    end;
  FStatusRight.Caption := FmtClock;
end;

end.
