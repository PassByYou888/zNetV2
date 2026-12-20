{$mode delphi}{$H+}
unit _1461_SweepClientForm;

{ 1461 - client side of the chest-sweep pair.

  1456/1457 proved a file survives a round trip. This one asks the question that
  follows: the chest is full, what do I delete? List, size, remove one, remove
  all - every action is an official FS call, so the chest that answers is the
  same one 1460 is showing. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS, Z.UnicodeMixedLib, Z.ZDB2, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormSweepClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FBtnList: TButton;
    FBtnSeed: TButton;
    FEdName: TEdit;
    FBtnDel: TButton;
    FBtnAll: TButton;
    FHintDel: TLabel;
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
    FListBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FCard3Ctl1: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnListClick(Sender: TObject);
    procedure BtnSeedClick(Sender: TObject);
    procedure BtnDelClick(Sender: TObject);
    procedure BtnAllClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FShown: Boolean;
    FLastUi: Cardinal;


    FList: TRowList;

    FArmed: Boolean;
    FArmedAt: Cardinal;

    FLock: TCriticalSection;
    FFiles: TFS_FileInfo_Array;
    FDirty: Boolean;
    FBytes: Int64;
    FRemoved: Integer;
    FFreed: Int64;
    FPrevBytes: Int64;
    FPrevCount: Integer;

    procedure OnPosted(Sender: TC40_FS_Client; info_: U_String);
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure OnSearchDone(Sender: TC40_FS_Client; arry: TFS_FileInfo_Array);
    procedure RefreshView;
    procedure AskList;
    procedure DisarmDelete;
  end;

var
  FormSweepClient: TFormSweepClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10300;
  CMaxList = 500;

procedure TFormSweepClient.FormCreate(Sender: TObject);
begin
  FLock := TCriticalSection.Create;
  FLink := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '柜子是空的（或还没列过）：点「塞两个样例」放两个进去，再「列出柜子」', 28);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshView;

end;

procedure TFormSweepClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FLink.Free;
  FLock.Free;
end;


procedure TFormSweepClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormSweepClient.BtnConnectClick(Sender: TObject);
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

  if not FLink.Connect(host, Word(port), 'FS', HostLog) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '还没连上');
      Exit;
    end;
end;

procedure TFormSweepClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FLog.Post('已断开');
end;

procedure TFormSweepClient.DisarmDelete;
begin
  FArmed := False;
  FBtnAll.Caption := '清空整个柜子';
  FBtnAll.Enabled := True;
end;

procedure TFormSweepClient.AskList;
begin
  if FCli = nil then
    Exit;
  FCli.FS_SearchM('', CMaxList, OnSearchDone);
end;

procedure TFormSweepClient.OnSearchDone(Sender: TC40_FS_Client;
  arry: TFS_FileInfo_Array);
begin
  { The callback runs on the network thread; the board is drawn on the UI one. }
  FLock.Enter;
  try
    FFiles := arry;
    FDirty := True;
  finally
    FLock.Leave;
  end;
end;

procedure TFormSweepClient.BtnListClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  FLog.Post('向柜子要一份清单…');
  AskList;
end;

procedure TFormSweepClient.OnPosted(Sender: TC40_FS_Client; info_: U_String);
begin
  if (not FClosing) then
    FLog.Post('柜子回话：' + string(info_));
end;

{ A sweep demo that needs 1457 to be running first is not a demo. Two sample
  files are posted here, so the whole story - put in, look, delete, wipe - fits
  in this one window. }
procedure TFormSweepClient.BtnSeedClick(Sender: TObject);
var
  txt: string;
  bytes: TBytes;
  ms: TMemoryStream;
  i: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;

  txt := '清理样例·甲' + #13#10 + '这是一份很小的工作记录，用来试「删掉这一个」。';
  bytes := TEncoding.UTF8.GetBytes(txt);
  ms := TMemoryStream.Create;
  if Length(bytes) > 0 then
    ms.WriteBuffer(bytes[0], Length(bytes));
  ms.Position := 0;
  FCli.FS_PostFile_M('清理样例-甲.txt', ms, True, OnPosted);

  txt := '清理样例·乙' + #13#10;
  for i := 1 to 120 do
    txt := txt + Format('第 %d 行巡检记录：柜温 21.5，风扇正常，链路无抖动。' + #13#10, [i]);
  bytes := TEncoding.UTF8.GetBytes(txt);
  ms := TMemoryStream.Create;
  if Length(bytes) > 0 then
    ms.WriteBuffer(bytes[0], Length(bytes));
  ms.Position := 0;
  FCli.FS_PostFile_M('清理样例-乙.txt', ms, True, OnPosted);

  FLog.Post('已塞两个样例：甲很小，乙 100 多行');
  Sleep(600);
  AskList;
end;

procedure TFormSweepClient.BtnDelClick(Sender: TObject);
var
  name: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  name := Trim(FEdName.Text);
  if name = '' then
    begin
      FLog.Post('先填一个文件名；不知道叫什么就点「列出柜子」看一眼');
      Exit;
    end;

  FCli.FS_RemoveFile(name);
  FLog.Post(Format('已发删除：%s（柜子那边收到就少一行）', [name]));
  RefreshView;

  { Give the service a moment to act, then ask for the list again. }
  Sleep(400);
  AskList;
end;

procedure TFormSweepClient.BtnAllClick(Sender: TObject);
var
  arr: U_StringArray;
  i, n: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;

  if not FArmed then
    begin
      { Wiping a chest is not a mis-click to be forgiven; ask for a second one. }
      FArmed := True;
      FArmedAt := GetTickCount;
      FBtnAll.Caption := '真的清空？再点一次';
      FLog.Post('「清空」要点两次：第一次只是上膛，5 秒内再点才真删');
      Exit;
    end;

  DisarmDelete;

  FLock.Enter;
  try
    n := Length(FFiles);
    SetLength(arr, n);
    for i := 0 to n - 1 do
      arr[i] := FFiles[i].FileName;
  finally
    FLock.Leave;
  end;

  if n = 0 then
    begin
      FLog.Post('清单是空的：先点「列出柜子」');
      Exit;
    end;

  FCli.FS_RemoveFile(arr);
  FLog.Post(Format('已发清空：%d 个文件一起删', [n]));
  RefreshView;

  Sleep(500);
  AskList;
end;

procedure TFormSweepClient.RefreshView;
var
  i, n: Integer;
  rows: TArray<TRowItem>;
  r: TRowItem;
begin
  FLock.Enter;
  try
    n := Length(FFiles);
    SetLength(rows, n);
    FBytes := 0;
    for i := 0 to n - 1 do
      begin
        Inc(FBytes, FFiles[i].Size);
        r.Text := Format('%s   %s   %s', [string(FFiles[i].FileName),
          FmtBytes(FFiles[i].Size), FormatDateTime('mm-dd hh:nn', FFiles[i].FileTime)]);
        r.Color := clInk;
        r.Bold := False;
        rows[i] := r;
      end;
  finally
    FLock.Leave;
  end;

  { Only what really left the chest is counted: the list is the truth, the button
    press is only a request. }
  if (FPrevCount > 0) and (n < FPrevCount) then
    begin
      Inc(FRemoved, FPrevCount - n);
      Inc(FFreed, FPrevBytes - FBytes);
    end;
  FPrevCount := n;
  FPrevBytes := FBytes;

  FList.SetRows(rows);  FStatVals[0].Caption := IntToStr(n);
  FStatVals[1].Caption := FmtBytes(FBytes);
  FStatVals[2].Caption := IntToStr(FRemoved);
  FStatVals[3].Caption := FmtBytes(FFreed);

  if n = 0 then
    FBadge.Caption := if_(FCli = nil, '未连接', '柜子是空的')
  else
    FBadge.Caption := Format('%d 个文件 · %s', [n, FmtBytes(FBytes)]);

  FStatusLeft.Caption := '同名即同文件：柜子没有目录，名字就是路径';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormSweepClient.TimerTick(Sender: TObject);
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
          FCli := TC40_FS_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连接');
          FLog.Post('FS 通道已就绪：可以列清单、删文件了');
          AskList;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clBad, '依赖没建成');
          FLog.Post('连不上：先确认 1460 已经点过「启动服务」，端口一致');
        end;
  end;

  if FArmed then
    if GetTickCount - FArmedAt > 5000 then
      begin
        DisarmDelete;
        FLog.Post('上膛超时，已收枪；要清空就再点两次');
      end;

  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      if FDirty then
        begin
          FDirty := False;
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
