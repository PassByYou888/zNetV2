{$mode delphi}{$H+}
unit _1448_KVServerForm;

{ 1448 - server side of the small data store pair.

  OpsKV is the official C4 TEKeyValue service: named tables of section -> key ->
  value, kept in a ZDB2 text-engine list so they survive a restart. The board
  reads that store, so the numbers are the store's own.

  Layout note: every control below is declared in _1448_KVServerForm.dfm. This
  unit carries state and behaviour only - no SetBounds, no DoLayout, no
  coordinate arithmetic, which is the rule for the whole family. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.TextDataEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_TEKeyValue, Z.ZDB2.TE, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormKVServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    FScroll: TScrollBox;
    FCardEnd: TPanel;
    FCardEndAccent: TShape;
    FCardEndTitle: TLabel;
    FCardEndBody: TPanel;
    FLblHost: TLabel;
    FEdHost: TEdit;
    FLblPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardTables: TPanel;
    FCardTablesAccent: TShape;
    FCardTablesTitle: TLabel;
    FCardTablesBody: TPanel;
    FPoolBox: TPaintBox;
    FCardStat: TPanel;
    FCardStatAccent: TShape;
    FCardStatTitle: TLabel;
    FCardStatBody: TPanel;
    FStatGrid: TPanel;
    FStatCap1: TLabel;
    FStatVal1: TLabel;
    FStatCap2: TLabel;
    FStatVal2: TLabel;
    FStatCap3: TLabel;
    FStatVal3: TLabel;
    FStatCap4: TLabel;
    FStatVal4: TLabel;
    FCardLog: TPanel;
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
    FSvc: TC40_TEKeyValue_Service;
    FLog: TLogPump;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FTables: Integer;
    FKeys: Integer;
    FSections: Integer;

    procedure HostLog(const S: string);
    procedure SeedPreset;
    procedure RefreshBoard;
  end;

var
  FormKVServer: TFormKVServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10230;

procedure TFormKVServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox,
    '还没有表：启动服务后会自动铺一张设备台账', 30);

  FLog.Post('[boot] 页面就绪');
  FLog.Post(Format('[boot] 默认端口 %d', [CDefaultPort]));

  RefreshBoard;
end;

procedure TFormKVServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FPool.Free;
  FLog.Free;
  FHost.Free;
end;

{ One table with two sections, only written when the table is still empty so a
  restart never overwrites what a client has just changed. }
procedure TFormKVServer.SeedPreset;
var
  te: TZDB2_HashTextEngine;
begin
  te := FSvc.GetOrCreateTE('设备台账');
  if not te.Data.Exists('一号机') then
    begin
      te.Data.SetDefaultText('一号机', '型号', 'R740');
      te.Data.SetDefaultText('一号机', '位置', '机房 A 排 3 柜');
      te.Data.SetDefaultText('一号机', '状态', '在用');
      te.Data.SetDefaultText('二号机', '型号', 'R750');
      te.Data.SetDefaultText('二号机', '位置', '机房 A 排 4 柜');
      te.Data.SetDefaultText('二号机', '状态', '待验');
      FLog.Post('铺了「设备台账」：2 节 6 项');
    end
  else
    FLog.Post('「设备台账」已经有数据，直接沿用上次落盘的那份');
end;

procedure TFormKVServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'TEKeyValue', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_TEKeyValue_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 TEKeyValue 实例');
      PaintLamp(FLamp, FState, clBad, '没有 TEKeyValue 实例');
      Exit;
    end;

  SeedPreset;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 TEKeyValue', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，TEKeyValue 已实例化', [host, port]));
  RefreshBoard;
end;

procedure TFormKVServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  if FSvc <> nil then
    FSvc.TEKeyValue_DB.Flush;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormKVServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormKVServer.RefreshBoard;
var
  te: TZDB2_HashTextEngine;
  r: TRowItem;
  nm: string;
  keyCnt, secCnt: Integer;
begin
  FRows := nil;
  FTables := 0;
  FKeys := 0;
  FSections := 0;

  if FSvc = nil then
    begin
      FPool.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      Exit;
    end;

  if (FSvc.TEKeyValue_DB <> nil) and (FSvc.TEKeyValue_DB.Count > 0) then
    with FSvc.TEKeyValue_DB.Repeat_ do
      repeat
        te := Queue^.Data;
        if te <> nil then
          begin
            nm := FSvc.GetTEName(te);
            keyCnt := te.Data.Count;
            secCnt := Length(te.Data.GetSectionNameArry);
            Inc(FTables);
            Inc(FKeys, keyCnt);
            Inc(FSections, secCnt);

            SetLength(FRows, Length(FRows) + 1);
            r.Text := Format('%s   %d 节   %d 项', [nm, secCnt, keyCnt]);
            r.Color := clInk;
            r.Bold := True;
            FRows[High(FRows)] := r;
          end;
      until not Next;
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FHost.PeerCount);
  FStatVal2.Caption := IntToStr(FTables);
  FStatVal3.Caption := IntToStr(FSections);
  FStatVal4.Caption := IntToStr(FKeys);
  FBadge.Caption := Format('在线 %d 个客户端', [FHost.PeerCount]);
  FStatusLeft.Caption := '表在服务端落盘，客户端拿到的是整张表的副本';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormKVServer.TimerTick(Sender: TObject);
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
