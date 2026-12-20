{$mode delphi}{$H+}
unit _1456_ChestServerForm;

{ 1456 - server side of the file-chest pair.

  FS is the official C4 file store. A client does not get a directory listing
  over the command channel: the bytes are handed over a one-shot tunnel, and
  what the server keeps is a name -> blob map plus a ZDB2 space behind it. This
  board shows what is actually in the store right now, read from the server's
  own pool rather than from anything the client reported. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS, Z.UnicodeMixedLib, Z.ZDB2, Z.ZDB2.MS64, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormChestServer = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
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
    FChestBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FHost: TC4ServerHost;
    FSvc: TC40_FS_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FChest: TRowList;
    FRows: TArray<TRowItem>;
    FBytes: Int64;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure CollectFile(const Name_: PSystemString; Obj_: TFS_Service_File_Data);
    procedure RefreshBoard;
  end;

var
  FormChestServer: TFormChestServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10280;

procedure TFormChestServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FChest := TRowList.CreateOn(FChestBox, '柜子是空的：用 1457 存一个文件进来，这里立刻多一行', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormChestServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  { ZDB2 only writes its space out when asked. Killing the window without this
    would leave the last postings in memory only. }
  if FSvc <> nil then
    begin
      try
        FSvc.FileDatabase.Flush;
      except
        on e: Exception do
          ;
      end;
    end;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormChestServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FHost.Running then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  if not FHost.Start(host, Word(port), 'FS', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_FS_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 FS 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS 实例');
      Exit;
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 FS', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS 已实例化', [host, port]));
  FLog.Post('文件走一次性隧道搬运：大文件不会把主通道堵住');
  RefreshBoard;
end;

procedure TFormChestServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  if FSvc <> nil then
    try
      FSvc.FileDatabase.Flush;
      FLog.Post('库已刷盘');
    except
      on e: Exception do
        FLog.Post('刷盘异常：' + e.Message);
    end;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormChestServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ The pool hands entries over one by one, in hash order, so the rows are sorted
  before they reach the board: a person reading a chest wants names in order. }
procedure TFormChestServer.CollectFile(const Name_: PSystemString;
  Obj_: TFS_Service_File_Data);
var
  r: TRowItem;
  i, j: Integer;
  tmp: TRowItem;
begin
  if Obj_ = nil then
    Exit;
  Inc(FBytes, Obj_.FileSize);
  r.Text := Format('%s   %s   %s',
    [Name_^, FmtBytes(Obj_.FileSize), FormatDateTime('mm-dd hh:nn', Obj_.FileTime)]);
  r.Color := clInk;
  r.Bold := False;
  SetLength(FRows, Length(FRows) + 1);
  FRows[High(FRows)] := r;

  i := High(FRows);
  while i > 0 do
    begin
      if CompareText(FRows[i - 1].Text, FRows[i].Text) <= 0 then
        Break;
      tmp := FRows[i - 1];
      FRows[i - 1] := FRows[i];
      FRows[i] := tmp;
      Dec(i);
    end;
end;

procedure TFormChestServer.RefreshBoard;
var
  dbCount: Integer;
begin
  FRows := nil;
  FBytes := 0;
  dbCount := 0;

  if FSvc <> nil then
    begin
      try
        if FSvc.FileHashPool <> nil then
          FSvc.FileHashPool.ProgressM(CollectFile);
      except
        on e: Exception do
          FLog.Post('读柜子异常：' + e.ClassName + ' ' + e.Message);
      end;
      if FSvc.FileDatabase <> nil then
        dbCount := FSvc.FileDatabase.Count;
    end;

  FChest.SetRows(FRows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(Length(FRows));
  FStatVals[2].Caption := FmtBytes(FBytes);
  FStatVals[3].Caption := IntToStr(dbCount);

  FBadge.Caption := Format('柜内 %d 个文件 · 在线 %d 个客户端',
    [Length(FRows), FHost.PeerCount]);
  FStatusLeft.Caption := '同名再存一次就是覆盖：柜子按名字认文件，不按版本';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormChestServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  FHost.Pump;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 400 then
    begin
      FLastUi := nowTick;
      try
        RefreshBoard;
      except
        on e: Exception do
          FLog.Post('刷新异常：' + e.ClassName + ' ' + e.Message);
      end;
    end;
end;

end.
