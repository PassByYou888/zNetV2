{$mode delphi}{$H+}
unit _1465_TransitClientForm;

{ 1465 - client side of the transit pair.

  Three verbs, all official FS3 calls: drop a file in with a life attached, take
  it back out (whole, or the head of it), and remove one by id. The interesting
  part is what the client cannot do - keep a file alive. The clock belongs to
  1464, so every action here is followed by a fresh look at the list. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.UnicodeMixedLib, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormTransitClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEdName: TEdit;
    FEdKb: TEdit;
    FBtnPost: TButton;
    FBtnAgain: TButton;
    FEdTake: TEdit;
    FBtnTake: TButton;
    FBtnHead: TButton;
    FBtnPeek: TButton;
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
    FCard2Ctl5: TLabel;
    FCard2Ctl8: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard3Ctl5: TLabel;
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
    procedure BtnAgainClick(Sender: TObject);
    procedure BtnTakeClick(Sender: TObject);
    procedure BtnHeadClick(Sender: TObject);
    procedure BtnPeekClick(Sender: TObject);
    procedure BtnDelClick(Sender: TObject);
    procedure BtnWipeClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FShown: Boolean;
    FLastUi: Cardinal;


    FCbLife: TComboBox;


    FList: TRowList;


    FLock: TCriticalSection;
    FFiles: TC40_FS3_Client_File_List_Array;
    FDirty: Boolean;
    FLastListCount: Integer;
    FRefreshAt: Cardinal;
    FPostTick: Cardinal;
    FLastTake: string;
    FLastPostName: string;
    FLastPostMd5: TMD5;
    FLastPostSize: Int64;
    FTakeName: string;
    FTakeWhole: Boolean;
    FPosted: Integer;
    FTaken: Integer;
    FArmed: Boolean;
    FArmedAt: Cardinal;
    FAutoSync: Cardinal;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure OnPosted(Sender: TC40_FS3_Client; Bridge_: TC40_FS3_Client_Post_File_Bridge; Successed: Boolean);
    procedure OnGot(Sender: TC40_FS3_Client; Stream: TCore_Stream; MD5: TMD5; Successed: Boolean);
    procedure OnTransitList(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData, Result_: TDFE);
    procedure OnTransitListFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject; SendData: TDFE);
    procedure AskList;
    procedure PostFile(const name: string; kb: Integer);
    procedure TakeFile(const name: string; bPos, ePos: Int64; const what_: string);
    procedure RefreshView;
    procedure DisarmWipe;
  end;

var
  FormTransitClient: TFormTransitClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10320;
  CMaxList = 500;
  CLifeSecs: array[0..4] of Integer = (300, 3600, 86400, 0, 10);

function Md5Hex(const m: TMD5): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to 15 do
      Result := Result + IntToHex(m[i], 2);
end;

function Two(const v: Integer): string;
begin
  Result := IntToStr(v);
  if Length(Result) < 2 then
      Result := '0' + Result;
end;
function LifeText(lifeSec: Double): string;
begin
  if lifeSec <= 0 then
      Result := '不限时'
  else if lifeSec >= 3600 then
      Result := Format('%d:%s:%s', [Trunc(lifeSec / 3600), Two(Trunc(lifeSec / 60) mod 60), Two(Trunc(lifeSec) mod 60)])
  else
      Result := Format('%d:%s', [Trunc(lifeSec) div 60, Two(Trunc(lifeSec) mod 60)]);
end;

{ Same name plus same size produces the same bytes, on purpose: that is what makes
  the second post of it a content hit instead of a transfer. }
function BuildPayload(const name: string; kb: Integer): TMemoryStream;
var
  i: Integer;
  line_: string;
  bytes: TBytes;
begin
  Result := TMemoryStream.Create;
  if kb < 1 then
      kb := 1;
  i := 0;
  while Result.Size < Int64(kb) * 1024 do
    begin
      Inc(i);
      line_ := Format('中转样例 %s 第 %d 行：这份内容只为把文件撑到 %d KB，字节可复现。', [name, i, kb]) + #13#10;
      bytes := TEncoding.UTF8.GetBytes(line_);
      if Length(bytes) > 0 then
          Result.WriteBuffer(bytes[0], Length(bytes));
    end;
  Result.Position := 0;
end;

procedure TFormTransitClient.FormCreate(Sender: TObject);
var
  card: TCard;
begin
  FLock := TCriticalSection.Create;
  FLastListCount := -1;
  FLink := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '清单是空的（或还没看过）：先「投一个」，再「看一眼中转站」', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FCbLife := TComboBox.Create(Self);
  FCbLife.Parent := FCard5Body;
  FCbLife.Left := 362;
  FCbLife.Top := 20;
  FCbLife.Width := 180;
  FCbLife.Style := csDropDownList;
  FCbLife.Items.Add('5 分钟');
  FCbLife.Items.Add('1 小时');
  FCbLife.Items.Add('1 天');
  FCbLife.Items.Add('不限时');
  FCbLife.Items.Add('10 秒（看它自己消失）');
  FCbLife.ItemIndex := 0;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshView;
end;

procedure TFormTransitClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FLink.Free;
  FLock.Free;
end;


procedure TFormTransitClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormTransitClient.BtnConnectClick(Sender: TObject);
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

  if not FLink.Connect(host, Word(port), 'FS3', HostLog) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '还没连上');
      Exit;
    end;
end;

procedure TFormTransitClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开；已经投进去的文件照样按它们的寿命到期');
end;

procedure TFormTransitClient.DisarmWipe;
begin
  FArmed := False;
  FBtnWipe.Caption := '清空中转站';
  FBtnWipe.Enabled := True;
end;

procedure TFormTransitClient.AskList;
var
  d: TDFE;
begin
  if FCli = nil then
    Exit;
  { Answered by our own command rather than the library's Get_File_List: that one
    is an HPC call and never comes back on a plain NoAuth service. }
  d := TDFE.Create;
  try
    FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('TransitList', d, nil, nil,
      OnTransitList, OnTransitListFail);
  finally
    DisposeObject(d);
  end;
end;

{ Our own list command, answered synchronously by 1464. Network thread: touch
  only the lock, let the timer draw it. }
procedure TFormTransitClient.OnTransitList(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData, Result_: TDFE);
var
  arry: TC40_FS3_Client_File_List_Array;
  i, n: Integer;
begin
  n := 0;
  SetLength(arry, 0);
  while Result_.R.NotEnd do
    begin
      SetLength(arry, n + 1);
      arry[n].File_Name := Result_.R.ReadString;
      arry[n].File_Size := Result_.R.ReadInt64;
      arry[n].File_Time := Result_.R.ReadDouble;
      arry[n].File_Life := Result_.R.ReadDouble;
      arry[n].File_ID := Result_.R.ReadInt64;
      Inc(n);
    end;

  FLock.Enter;
  try
    FFiles := arry;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  { Only speak when the count actually moves: the list is re-read on a beat and
    a line every two seconds would bury everything else. }
  if (not FClosing) and (n <> FLastListCount) then
    begin
      FLastListCount := n;
      FLog.Post(Format('清单回来了：%d 件', [n]));
    end;
end;

procedure TFormTransitClient.OnTransitListFail(Sender: TPeerIO; Param1: Pointer;
  Param2: TObject; SendData: TDFE);
begin
  if (not FClosing) then
      FLog.Post('要不到清单：清单通道没应答，看一眼 1464 是不是已经停了');
end;

procedure TFormTransitClient.PostFile(const name: string; kb: Integer);
var
  ms: TMemoryStream;
  life: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if name = '' then
    begin
      FLog.Post('先给文件起个名字');
      Exit;
    end;

  life := CLifeSecs[FCbLife.ItemIndex];
  ms := BuildPayload(name, kb);
  { Keep the digest of what we are about to send: the only way to prove a round
    trip later is to compare it with what comes back. }
  ms.Position := 0;
  FLastPostMd5 := umlStreamMD5(ms);
  FLastPostName := name;
  FLastPostSize := ms.Size;
  ms.Position := 0;
  FPostTick := GetTickCount;
  FLog.Post(Format('投「%s」%s，活 %s …', [name, FmtBytes(ms.Size),
    if_(life <= 0, '不限时', LifeText(life))]));
  FCli.Post_File_M(name, Now, life, ms, True, OnPosted);
end;

procedure TFormTransitClient.BtnPostClick(Sender: TObject);
begin
  PostFile(Trim(FEdName.Text), StrToIntDef(Trim(FEdKb.Text), 64));
end;

procedure TFormTransitClient.BtnAgainClick(Sender: TObject);
begin
  PostFile(Trim(FEdName.Text), StrToIntDef(Trim(FEdKb.Text), 64));
end;

procedure TFormTransitClient.OnPosted(Sender: TC40_FS3_Client;
  Bridge_: TC40_FS3_Client_Post_File_Bridge; Successed: Boolean);
var
  ms: Cardinal;
begin
  { Only our own bookkeeping is read here. The bridge is already past its work when
    this runs, so asking it for the stream or the name is asking a freed object. }
  ms := GetTickCount - FPostTick;
  try
    if (not FClosing) then
      begin
        if Successed then
          begin
            Inc(FPosted);
            FLog.Post(Format('投完了「%s」：%s，用时 %d ms', [FLastPostName, FmtBytes(FLastPostSize), ms]));
          end
        else
            FLog.Post(Format('投「%s」失败：服务端没收下', [FLastPostName]));
      end;
  except
    on e: Exception do
      FLog.Post('投递回调出错：' + e.ClassName + ' ' + e.Message);
  end;

  { The list is the only proof; ask again once the service has had a moment. }
  FRefreshAt := GetTickCount;
end;

procedure TFormTransitClient.TakeFile(const name: string; bPos, ePos: Int64; const what_: string);
var
  ms: TMemoryStream;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if name = '' then
    begin
      FLog.Post('先填文件名');
      Exit;
    end;

  ms := TMemoryStream.Create;
  FTakeName := name;
  FTakeWhole := (bPos = 0) and (ePos = 0);
  FPostTick := GetTickCount;
  FLog.Post(Format('取「%s」的%s …', [name, what_]));
  FCli.Get_File_M(name, bPos, ePos, ms, OnGot);
end;

procedure TFormTransitClient.BtnTakeClick(Sender: TObject);
begin
  TakeFile(Trim(FEdTake.Text), 0, 0, '全部');
end;

procedure TFormTransitClient.BtnHeadClick(Sender: TObject);
begin
  TakeFile(Trim(FEdTake.Text), 0, 1024, '头 1 KB');
end;

procedure TFormTransitClient.OnGot(Sender: TC40_FS3_Client; Stream: TCore_Stream;
  MD5: TMD5; Successed: Boolean);
var
  ms: Cardinal;
  got: Int64;
  hex: string;
begin
  ms := GetTickCount - FPostTick;
  got := 0;
  if Stream <> nil then
      got := Stream.Size;
  hex := Md5Hex(MD5);

  if Successed then
      Inc(FTaken);

  if (not FClosing) then
    begin
      if Successed then
        begin
          if FTakeWhole and (FTakeName = FLastPostName) and (FLastPostName <> '') then
            begin
              if hex = Md5Hex(FLastPostMd5) then
                  FLog.Post(Format('收回 %s，用时 %d ms，MD5 %s —— 与投出去的那份一致', [FmtBytes(got), ms, Copy(hex, 1, 16)]))
              else
                  FLog.Post(Format('收回 %s，MD5 %s —— 与投出去的对不上，得查', [FmtBytes(got), Copy(hex, 1, 16)]));
            end
          else
              FLog.Post(Format('收回 %s，用时 %d ms，MD5 %s', [FmtBytes(got), ms, Copy(hex, 1, 16)]));
        end
      else
          FLog.Post('没取到：服务端说没有这个文件（或者它已经到期了）');
    end;

  FLock.Enter;
  try
    if Successed then
        FLastTake := Format('上次取回 %s · MD5 %s', [FmtBytes(got), Copy(hex, 1, 16)])
    else
        FLastTake := '上次没取到';
    FDirty := True;
  finally
    FLock.Leave;
  end;

  { The stream is ours; the bridge drops its reference before it frees itself. }
  if Stream <> nil then
      Stream.Free;
end;

procedure TFormTransitClient.BtnPeekClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FLog.Post('向中转站要一份清单…');
  AskList;
end;

procedure TFormTransitClient.BtnDelClick(Sender: TObject);
var
  name: string;
  i, n: Integer;
  id: Int64;
  found: Boolean;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;

  name := Trim(FEdDel.Text);
  if name = '' then
    begin
      FLog.Post('先填要删的文件名');
      Exit;
    end;

  id := -1;
  found := False;
  FLock.Enter;
  try
    n := Length(FFiles);
    for i := 0 to n - 1 do
      if not found and (string(FFiles[i].File_Name) = name) then
        begin
          id := FFiles[i].File_ID;
          found := True;
        end;
  finally
    FLock.Leave;
  end;

  if not found then
    begin
      FLog.Post(Format('清单里没有「%s」：先点「看一眼中转站」，名字对不上就换 ID 也换不了', [name]));
      Exit;
    end;

  FCli.Remove_File(id);
  FLog.Post(Format('已发删除：「%s」的 ID 是 %d', [name, id]));
  FRefreshAt := GetTickCount;
end;

procedure TFormTransitClient.BtnWipeClick(Sender: TObject);
var
  i, n: Integer;
  ids: TArray<Int64>;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;

  if not FArmed then
    begin
      FArmed := True;
      FArmedAt := GetTickCount;
      FBtnWipe.Caption := '真的全删？再点一次';
      FLog.Post('「清空」要点两次：第一次只是上膛，5 秒内再点才真删');
      Exit;
    end;

  DisarmWipe;

  FLock.Enter;
  try
    n := Length(FFiles);
    SetLength(ids, n);
    for i := 0 to n - 1 do
        ids[i] := FFiles[i].File_ID;
  finally
    FLock.Leave;
  end;

  if n = 0 then
    begin
      FLog.Post('清单是空的：先点「看一眼中转站」');
      Exit;
    end;

  for i := 0 to n - 1 do
      FCli.Remove_File(ids[i]);
  FLog.Post(Format('已发清空：%d 件一起删', [n]));
  FRefreshAt := GetTickCount;
end;

procedure TFormTransitClient.RefreshView;
var
  i, n: Integer;
  rows: TArray<TRowItem>;
  r: TRowItem;
  life: string;
begin
  FLock.Enter;
  try
    n := Length(FFiles);
    SetLength(rows, n);
    for i := 0 to n - 1 do
      begin
        life := LifeText(FFiles[i].File_Life);
        r.Text := Format('#%d   %s   %s   还剩 %s', [FFiles[i].File_ID,
          string(FFiles[i].File_Name), FmtBytes(FFiles[i].File_Size), life]);
        if FFiles[i].File_Life <= 0 then
            r.Color := clInkSoft
        else if FFiles[i].File_Life <= 30 then
            r.Color := clBad
        else if FFiles[i].File_Life <= 120 then
            r.Color := clWarn
        else
            r.Color := clInk;
        r.Bold := (FFiles[i].File_Life > 0) and (FFiles[i].File_Life <= 30);
        rows[i] := r;
      end;
    FDirty := False;
  finally
    FLock.Leave;
  end;

  FList.SetRows(rows);
  FStatVals[0].Caption := IntToStr(FPosted);
  FStatVals[1].Caption := IntToStr(FTaken);
  FStatVals[2].Caption := IntToStr(n);
  FStatVals[3].Caption := if_(FCli = nil, '未连', '在岗');

  if FCli = nil then
      FBadge.Caption := '未连接'
  else if n = 0 then
      FBadge.Caption := '清单是空的'
  else
      FBadge.Caption := Format('%d 件在站', [n]);

  if FLastTake <> '' then
      FStatusLeft.Caption := FLastTake
  else
      FStatusLeft.Caption := '寿命不归客户端管：投进去之后，删不删由 1464 的钟决定';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormTransitClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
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
          FCli := TC40_FS3_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, Format('已连接 · 分片 %s', [FmtBytes(FCli.Body_Fragment_Size)]));
          FLog.Post(Format('FS3 通道已就绪：分片 %s', [FmtBytes(FCli.Body_Fragment_Size)]));
          AskList;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clBad, '依赖没建成');
          FLog.Post('连不上：先确认 1464 已经点过「启动服务」，端口一致');
        end;
  end;

  if FArmed then
    if GetTickCount - FArmedAt > 5000 then
      begin
        DisarmWipe;
        FLog.Post('上膛超时，已收枪；要清空就再点两次');
      end;

  { After a post or a delete, look again - the clock keeps moving on its own,
    so the list is refreshed on a beat anyway. }
  if (FRefreshAt > 0) and (GetTickCount - FRefreshAt > 600) then
    begin
      FRefreshAt := 0;
      AskList;
    end;

  { Ask again on a slow beat: a file can leave the station without anyone
    pressing anything, so the list has to be re-read to stay honest. }
  if GetTickCount - FAutoSync > 2500 then
    begin
      FAutoSync := GetTickCount;
      AskList;
    end;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      if FDirty then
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

end.
