{$mode delphi}{$H+}
unit _1460_SweepServerForm;

{ 1460 - server side of the chest-sweep pair.

  The chest from 1456 only ever grew. This board is the same chest seen from the
  other side: what is in it, how much it takes, and what is safe to delete. The
  deleting itself happens on 1461, through the official FS_RemoveFile call, so
  both sides look at one pool - there is no index to drift. }

interface

uses
  SysUtils, Classes, Types, Math, Variants, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS, Z.UnicodeMixedLib, Z.ZDB2, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormSweepServer = class(TForm)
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
    FBoxBox: TPaintBox;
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
    FBox: TRowList;
    FRows: TArray<TRowItem>;
    FBytes: Int64;
    FSwept: Int64;
    FSweptNum: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure CollectFile(const Name_: PSystemString; Obj_: TFS_Service_File_Data);
    procedure RefreshBoard;
  end;

var
  FormSweepServer: TFormSweepServer;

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

procedure TFormSweepServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FBox := TRowList.CreateOn(FBoxBox, '柜子是空的：用 1461 存几个，这里立刻出现', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormSweepServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  { ZDB2 writes its space out only when asked. }
  if FSvc <> nil then
    try
      if FSvc.FileDatabase <> nil then
        FSvc.FileDatabase.Flush;
    except
    end;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormSweepServer.BtnStartClick(Sender: TObject);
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
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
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
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 柜子已开门', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS 已实例化', [host, port]));
  FLog.Post('删文件也走这条通道：客户端说删，柜子当场少一行，这里跟着变');
  RefreshBoard;
end;

procedure TFormSweepServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  if FSvc <> nil then
    try
      FSvc.FileDatabase.Flush;
      FLog.Post('库已刷盘');
    except
      on e: Exception do
        FLog.Post('刷盘失败：' + e.ClassName + ' ' + e.Message);
    end;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormSweepServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ The pool hands entries over in hash order. Names are put in order here, because
  a person reading a chest looks for a name, not for a bucket. }
procedure TFormSweepServer.CollectFile(const Name_: PSystemString;
  Obj_: TFS_Service_File_Data);
var
  r: TRowItem;
  i: Integer;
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

procedure TFormSweepServer.RefreshBoard;
var
  dbCount: Integer;
  n: Integer;
begin
  FRows := nil;
  FBytes := 0;
  dbCount := 0;
  n := 0;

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

  n := Length(FRows);
  FBox.SetRows(FRows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      FBadge.Caption := '未启动';
      FStatusLeft.Caption := '柜子还没开门：点「启动服务」';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(n);
  FStatVals[2].Caption := FmtBytes(FBytes);
  FStatVals[3].Caption := IntToStr(dbCount);

  FBadge.Caption := Format('%d 个文件 · %s', [n, FmtBytes(FBytes)]);
  if FSweptNum > 0 then
    FStatusLeft.Caption := Format('本次已清掉 %d 件，腾出 %s', [FSweptNum, FmtBytes(FSwept)])
  else
    FStatusLeft.Caption := '柜子只认名字：同名就是同一个文件，没有目录层级';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormSweepServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
  last_: Int64;
begin
  FHost.Pump;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      try
        last_ := FBytes;
        RefreshBoard;
        { Whatever disappeared between two frames was deleted from the other side. }
        if (FSvc <> nil) and (last_ > FBytes) and (FSweptNum >= 0) then
          begin
            Inc(FSweptNum);
            Inc(FSwept, last_ - FBytes);
          end;
      except
        on e: Exception do
          FLog.Post('刷新异常：' + e.ClassName + ' ' + e.Message);
      end;
    end;
end;

end.
