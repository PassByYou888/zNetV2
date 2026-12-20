{$mode delphi}{$H+}
unit _1450_LogServerForm;

{ 1450 - server side of the log pool pair.

  OpsLog is the official C4 Log service: clients post lines into a named log base,
  the service appends them into a ZDB2 list per base and answers time/keyword
  queries. The board shows the bases and how many lines each one holds.

  The window lives in _1450_LogServerForm.dfm. Cards stack inside the scroll box
  by Align, each card body follows its card through Anchors, and the stat cells
  are a TGridPanel of percentage columns - so there is no layout code here at all,
  only behaviour. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Log_DB, Z.ZDB2.HS, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormLogServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FScroll: TScrollBox;
    FCardEndBox: TPanel;
    FCardEndAccent: TShape;
    FCardEndTitle: TLabel;
    FCardEndBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardPoolBox: TPanel;
    FCardPoolAccent: TShape;
    FCardPoolTitle: TLabel;
    FCardPoolBody: TPanel;
    FPoolBox: TPaintBox;
    FCardStatBox: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatCap2: TLabel;
    FStatCap3: TLabel;
    FStatCap4: TLabel;
    FStatVal1: TLabel;
    FStatVal2: TLabel;
    FStatVal3: TLabel;
    FStatVal4: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FLogMemo: TMemo;
    FTimer: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure TimerTick(Sender: TObject);
  private
    FHost: TC4ServerHost;
    FSvc: TC40_Log_DB_Service;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLog: TLogPump;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FBases: Integer;
    FLines: Integer;
    FCurName: string;
    FCurCount: Integer;

    procedure HostLog(const S: string);
    procedure DoBase(const Name_: PSystemString; Obj_: TC40_Log_DB_ZDB2_HashString);
    procedure RefreshBoard;
  end;

var
  FormLogServer: TFormLogServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10240;

procedure TFormLogServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);

  // The list keeps painting its own content; it only borrows the box that the
  // .dfm already placed, so nothing here positions a control.
  FPool := TRowList.CreateOn(FPoolBox, '还没有日志库：等 1451 投第一行进来', 30);

  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormLogServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FreeAndNil(FLog);
  FreeAndNil(FPool);
  FreeAndNil(FHost);
end;

procedure TFormLogServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'Log', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_Log_DB_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 Log 实例');
      PaintLamp(FLamp, FState, clBad, '没有 Log 实例');
      Exit;
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 Log', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，Log 已实例化', [host, port]));
  RefreshBoard;
end;

procedure TFormLogServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormLogServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormLogServer.DoBase(const Name_: PSystemString;
  Obj_: TC40_Log_DB_ZDB2_HashString);
var
  r: TRowItem;
begin
  if Obj_ = nil then
    Exit;
  FCurName := Name_^;
  FCurCount := Integer(Obj_.Count);
  Inc(FBases);
  Inc(FLines, FCurCount);

  SetLength(FRows, Length(FRows) + 1);
  r.Text := Format('%s   %d 行', [FCurName, FCurCount]);
  r.Color := clInk;
  r.Bold := True;
  FRows[High(FRows)] := r;
end;

procedure TFormLogServer.RefreshBoard;
begin
  FRows := nil;
  FBases := 0;
  FLines := 0;
  FCurCount := 0;
  FCurName := '';

  if FSvc = nil then
    begin
      FPool.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      Exit;
    end;

  if (FSvc.DB_Pool <> nil) and (FSvc.DB_Pool.Count > 0) then
    FSvc.DB_Pool.ProgressM(DoBase);
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FHost.PeerCount);
  FStatVal2.Caption := IntToStr(FBases);
  FStatVal3.Caption := IntToStr(FLines);
  FStatVal4.Caption := IntToStr(FCurCount);
  FBadge.Caption := Format('在线 %d 个客户端', [FHost.PeerCount]);
  FStatusLeft.Caption := '日志落在服务端，客户端只负责投和查';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormLogServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  FHost.Pump;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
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
