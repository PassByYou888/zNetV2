{$mode delphi}{$H+}
unit _1457_ChestClientForm;

{ 1457 - client side of the file-chest pair.

  Three things a person actually wants from a file store, and nothing else:
  put one in, take one out, find one by name. The bytes travel on a one-shot
  tunnel that FS opens per transfer, so the main connection stays quiet no
  matter how big the file is. }

interface

uses
  SysUtils, Classes, Types, Math,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2, Z.ZDB2.MS64, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormChestClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdName: TEdit;
    FBody: TMemo;
    FBtnPost: TButton;
    FBtnPostBig: TButton;
    FEdGetName: TEdit;
    FBtnGet: TButton;
    FGot: TMemo;
    FEdFilter: TEdit;
    FBtnSearch: TButton;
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
    FCard2Ctl1: TLabel;
    FCard2Ctl5: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FSearchBox: TPaintBox;
    FCard4Ctl1: TLabel;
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
    procedure BtnPostBigClick(Sender: TObject);
    procedure BtnGetClick(Sender: TObject);
    procedure BtnSearchClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FShown: Boolean;
    FLastUi: Cardinal;
    FSearch: TRowList;
    FSearchRows: TArray<TRowItem>;
    FLock: TCriticalSection;
    FParseErr: string;
    FPosted: Integer;
    FGotten: Integer;
    FSearched: Integer;
    FGotBytes: Int64;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure OnPostDone(Sender: TC40_FS_Client; info_: U_String);
    procedure OnGetDone(Sender: TC40_FS_Client; Stream: TMS64; info_: U_String;
      Successed: Boolean);
    procedure OnSearchDone(Sender: TC40_FS_Client; arry: TFS_FileInfo_Array);
    procedure DoPostText(const FileName, Text: string);
    procedure RefreshCounters;
  end;

var
  FormChestClient: TFormChestClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultHost = '127.0.0.1';
  CDefaultPort = 10280;
  CMaxShow = 4000;

procedure TFormChestClient.FormCreate(Sender: TObject);
begin
  FLink := TC4ClientHost.Create;
  FLock := TCriticalSection.Create;
  FLog := TLogPump.Create(FLogMemo);
  FSearch := TRowList.CreateOn(FSearchBox, '还没搜过：点「搜索」列出柜子里所有文件', 28);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FSearchBox.Top := 50;
  // The search list owns the rest of the card: sizing it from the card body is
  // what keeps its last row on screen instead of 50px below the panel edge.
  FSearchBox.Height := FCard4Body.ClientHeight - FSearchBox.Top - 6;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshCounters;
end;

procedure TFormChestClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FLink.Free;
  FLock.Free;
end;


procedure TFormChestClient.BtnConnectClick(Sender: TObject);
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

  if not FLink.Connect(host, Word(port), 'FS', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '连不上（本端没有 FS 客户端登记）');
      Exit;
    end;

  { FLink.Client only exists once the dependency handshake is done, so the FS
    instance is picked up in TimerTick on lsLinked, not here. }
  FCli := nil;
  FShown := False;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');
  FLog.Post(Format('正在连 %s:%d 的 FS', [host, port]));
end;

procedure TFormChestClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开');
end;

{ Text goes out as UTF-8 bytes, not as a string field: the store is byte-shaped,
  and a Chinese sentence must come back with the same characters it went in
  with. }
procedure TFormChestClient.DoPostText(const FileName, Text: string);
var
  ms: TMemoryStream;
  buf: TBytes;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  if Trim(FileName) = '' then
    begin
      FLog.Post('文件名不能空');
      Exit;
    end;

  buf := TEncoding.UTF8.GetBytes(Text);
  ms := TMemoryStream.Create;
  if Length(buf) > 0 then
    ms.WriteBuffer(buf[0], Length(buf));
  ms.Position := 0;

  try
    FCli.FS_PostFile_M(FileName, ms, True, OnPostDone);
    FLog.Post(Format('发送「%s」%s', [FileName, FmtBytes(Length(buf))]));
  except
    on e: Exception do
      begin
        ms.Free;
        FLog.Post('发送异常：' + e.ClassName + ' ' + e.Message);
      end;
  end;
end;

{ A bare click has to store something. With an empty memo the client posts zero
  bytes, the store drops the entry, and the next "取" or "搜索" reports nothing -
  which reads as a broken demo to whoever clicks the button first. So seed a
  short readable body (and a name) instead of silently sending nothing; the memo
  is updated too, so the window shows exactly what went out. }
procedure TFormChestClient.BtnPostClick(Sender: TObject);
var
  name, body: string;
begin
  name := Trim(FEdName.Text);
  if name = '' then
      name := '值班记录.txt';

  body := FBody.Text;
  if Trim(body) = '' then
    begin
      body := '2026-12-08 夜班交接：机柜温度 23.6 度，UPS 正常，链路无丢包。';
      FBody.Text := body;
    end;

  DoPostText(name, body);
end;

{ 120KB of repetitive text is enough to prove the point without making the
  window feel broken: it moves on its own tunnel, and the result is one line. }
procedure TFormChestClient.BtnPostBigClick(Sender: TObject);
var
  i: Integer;
  sb: TStringBuilder;
begin
  sb := TStringBuilder.Create;
  try
    for i := 1 to 1450 do
      sb.Append(Format('%04d 巡检记录：机柜温度 23.6 度，风扇转速正常，链路无丢包。'#13#10, [i]));
    DoPostText('巡检大件.txt', sb.ToString);
  finally
    sb.Free;
  end;
end;

procedure TFormChestClient.BtnGetClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  name := Trim(FEdGetName.Text);
  if name = '' then
    begin
      FLog.Post('要取哪个文件？先填名字');
      Exit;
    end;
  try
    FCli.FS_GetFile_M(True, name, OnGetDone);
    FLog.Post('取「' + name + '」…');
  except
    on e: Exception do
      FLog.Post('取文件异常：' + e.ClassName + ' ' + e.Message);
  end;
end;

procedure TFormChestClient.BtnSearchClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  try
    FCli.FS_SearchM(Trim(FEdFilter.Text), 200, OnSearchDone);
    FLog.Post('搜索「' + Trim(FEdFilter.Text) + '」…');
  except
    on e: Exception do
      FLog.Post('搜索异常：' + e.ClassName + ' ' + e.Message);
  end;
end;

{ Callbacks arrive on the network thread, so they only stash results; the timer
  puts them on screen. Nothing in here touches a VCL control. }
procedure TFormChestClient.OnPostDone(Sender: TC40_FS_Client; info_: U_String);
begin
  FLock.Enter;
  try
    Inc(FPosted);
  finally
    FLock.Leave;
  end;
  FLog.Post('已存进柜子："' + info_ + '"');
end;

procedure TFormChestClient.OnGetDone(Sender: TC40_FS_Client; Stream: TMS64;
  info_: U_String; Successed: Boolean);
var
  s: string;
  n: Int64;
  take: Int64;
  buf: TBytes;
  shown: string;
begin
  if (not Successed) or (Stream = nil) then
    begin
      FLock.Enter;
      try
        FParseErr := '取「' + info_ + '」失败：柜子里没有这个名字';
      finally
        FLock.Leave;
      end;
      Exit;
    end;

  n := Stream.Size;
  try
    take := n;
    if take > CMaxShow then
      take := CMaxShow;
    SetLength(buf, Integer(take));
    if take > 0 then
      begin
        Stream.Position := 0;
        Stream.ReadBuffer(buf[0], Integer(take));
        { Only a cut at CMaxShow can split a UTF-8 sequence; a full read must be
          decoded as it is, or the last character loses its lead byte. }
        if take < n then
          while (take > 0) and ((buf[take - 1] and $C0) = $80) do
            Dec(take);
        s := TEncoding.UTF8.GetString(buf, 0, Integer(take));
      end
    else
      s := '';
  except
    on e: Exception do
      s := Format('（取回 %s，解码出错：%s %s）',
        [FmtBytes(n), e.ClassName, e.Message]);
  end;

  if n > CMaxShow then
    shown := s + #13#10 + Format('……（共 %s，只显示前 %d 字节）',
      [FmtBytes(n), CMaxShow])
  else
    shown := s;

  FLock.Enter;
  try
    Inc(FGotten);
    Inc(FGotBytes, n);
    FParseErr := #1 + info_ + #1 + shown;
  finally
    FLock.Leave;
  end;
end;

procedure TFormChestClient.OnSearchDone(Sender: TC40_FS_Client;
  arry: TFS_FileInfo_Array);
var
  i: Integer;
  rows: TArray<TRowItem>;
  r: TRowItem;
begin
  rows := nil;
  for i := 0 to Length(arry) - 1 do
    begin
      r.Text := Format('%s   %s   %s', [arry[i].FileName,
        FmtBytes(arry[i].Size), FormatDateTime('mm-dd hh:nn', arry[i].FileTime)]);
      r.Color := clInk;
      r.Bold := False;
      SetLength(rows, Length(rows) + 1);
      rows[High(rows)] := r;
    end;

  FLock.Enter;
  try
    Inc(FSearched);
    FSearchRows := rows;
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('搜到 %d 个文件', [Length(arry)]));
end;

procedure TFormChestClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormChestClient.RefreshCounters;
begin
  FLock.Enter;
  try
    FStatVals[0].Caption := IntToStr(FPosted);
    FStatVals[1].Caption := IntToStr(FGotten);
    FStatVals[2].Caption := IntToStr(FSearched);
    FStatVals[3].Caption := FmtBytes(FGotBytes);

    if FParseErr <> '' then
      begin
        if FParseErr[1] = #1 then
          begin
            FGot.Text := TrimLeft(StringReplace(FParseErr, #1, #13#10, [rfReplaceAll]));
            FParseErr := '';
          end
        else
          begin
            FGot.Text := FParseErr;
            FParseErr := '';
          end;
      end;

    if FSearchRows <> nil then
      begin
        FSearch.SetRows(FSearchRows);
        FSearchRows := nil;
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormChestClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
begin
  if not FClosing then
    begin
      st := FLink.Poll;
      case st of
        lsLinked:
          begin
            { The connect button is disabled before the handshake ends, so it can
              never mark "arrived". A flag does. }
            if not FShown then
              begin
                FShown := True;
                FCli := TC40_FS_Client(FLink.Client);
                FBtnConnect.Enabled := False;
                FBtnClose.Enabled := True;
                PaintLamp(FLamp, FState, clOk, '已连上');
                FLog.Post('FS 通道已就绪，可以存取了');
              end;
          end;
        lsWaiting:
          ;
        lsFailed:
          begin
            if FBtnConnect.Enabled = False then
              begin
                FBtnConnect.Enabled := True;
                FBtnClose.Enabled := False;
                PaintLamp(FLamp, FState, clBad, '连接失败');
                FLog.Post('连接失败：检查 1456 是否已启动');
              end;
          end;
      end;
    end;

  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      RefreshCounters;
      FBadge.Caption := Format('存 %d · 取 %d · 搜 %d', [FPosted, FGotten, FSearched]);
      FStatusLeft.Caption := '柜子在服务端：这里关掉窗口，文件也还在';
      FStatusRight.Caption := FmtClock;
    end;
end;

end.
