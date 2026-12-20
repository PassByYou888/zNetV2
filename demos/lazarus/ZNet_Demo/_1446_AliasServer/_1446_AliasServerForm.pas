{$mode delphi}{$H+}
unit _1446_AliasServerForm;

{ 1446 - server side of the name-book pair.

  OpsAlias is the official C4 Alias service: a flat table of short name -> long
  target, kept in a ZDB2 list so it survives a restart. The board reads that list
  directly, so what it shows is what any client will be answered with. }

interface

uses
  SysUtils, Classes, Types, Math, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Alias, Z.ZDB2.HS, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormAliasServer = class(TForm)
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
    FPoolBox: TPaintBox;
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
    FHost: TC4ServerHost;
    FSvc: TC40_Alias_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FNames: Integer;
    FTotalChars: Integer;
  { The Alias service registers SearchAlias itself, so the page cannot count
    lookups by overriding it; it wraps the stream command and keeps the stock
    callback here. }
    FLongest: Integer;
    HS: TZDB2_HashString;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    function FindAlias(const AName: string): TZDB2_HashString;
    procedure SeedPreset;
    procedure RefreshBoard;
  end;

var
  FormAliasServer: TFormAliasServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10220;

const
  CPreset: array[0..4, 0..1] of string = (
    ('prod-db',    '10.1.2.3:5432'),
    ('backup-db',  '10.1.2.9:5432'),
    ('render-01',  '192.168.5.21:9000'),
    ('render-02',  '192.168.5.22:9000'),
    ('ops-gate',   '10.0.0.7:22'));

procedure TFormAliasServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没有别名：启动服务后会自动放几条示例', 30);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormAliasServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


{ The table lives in a ZDB2 list, so a second run of this window finds the names
  the previous run left behind; only fill in what is missing. }
procedure TFormAliasServer.SeedPreset;
var
  i: Integer;
  added: Integer;
  HS: TZDB2_HashString;
begin
  added := 0;
  { Only seed a brand new book. Re-filling gaps would resurrect whatever the
    operator deleted, which is the one thing a stored table must not do. }
  if FSvc.Alias_DB.Count = 0 then
    for i := 0 to High(CPreset) do
      begin
        HS := FSvc.Alias_DB.NewData;
        HS.Data['Alias'] := CPreset[i, 0];
        HS.Data['Name'] := CPreset[i, 1];
        Inc(added);
      end;
  if added > 0 then
    FLog.Post(Format('新表，铺了 %d 条示例别名', [added]))
  else
    FLog.Post(Format('沿用上次落盘的那份，共 %d 条（删过的不会被补回来）', [Integer(FSvc.Alias_DB.Count)]));
end;

procedure TFormAliasServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'Alias', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '启动失败');
      Exit;
    end;

  FSvc := TC40_Alias_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 Alias 实例');
      PaintLamp(FLamp, FState, clBad, '没有 Alias 实例');
      Exit;
    end;

  SeedPreset;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 已发布 Alias', [host, port]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，Alias 已实例化', [host, port]));
  RefreshBoard;
end;

procedure TFormAliasServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
    Exit;
  { ZDB2 writes its space out when the handle is released, and a hard kill
    skips Destroy; flush here so 'stop' really means 'saved'. }
  if FSvc <> nil then
    FSvc.Alias_DB.Flush;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
end;

procedure TFormAliasServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

function TFormAliasServer.FindAlias(const AName: string): TZDB2_HashString;
var
  HS: TZDB2_HashString;
begin
  Result := nil;
  if (FSvc = nil) or (FSvc.Alias_DB = nil) then
    Exit;
  if FSvc.Alias_DB.Count <= 0 then
    Exit;
  with FSvc.Alias_DB.Repeat_ do
    repeat
      HS := Queue^.Data;
      if HS.Data.GetDefaultValue('Alias', '') = AName then
        begin
          Result := HS;
          Break;
        end;
    until not Next;
end;
procedure TFormAliasServer.RefreshBoard;
var
  HS: TZDB2_HashString;
  aName, aTarget: string;
  r: TRowItem;
begin
  if FSvc = nil then
    begin
      FPool.Clear;
      FStatVal1.Caption := '—';
      FStatVal2.Caption := '—';
      FStatVal3.Caption := '—';
      FStatVal4.Caption := '—';
      Exit;
    end;

  FRows := nil;
  FNames := 0;
  FLongest := 0;
  FTotalChars := 0;
  if (FSvc.Alias_DB <> nil) and (FSvc.Alias_DB.Count > 0) then
    with FSvc.Alias_DB.Repeat_ do
      repeat
        HS := Queue^.Data;
        aName := HS.Data.GetDefaultValue('Alias', '');
        aTarget := HS.Data.GetDefaultValue('Name', '');
        Inc(FNames);
        Inc(FTotalChars, Length(aName) + Length(aTarget));
        if Length(aTarget) > FLongest then
          FLongest := Length(aTarget);
        SetLength(FRows, Length(FRows) + 1);
        r.Text := Format('%s   →   %s', [aName, aTarget]);
        r.Color := clInk;
        r.Bold := False;
        FRows[High(FRows)] := r;
      until not Next;
  FPool.SetRows(FRows);

  FStatVal1.Caption := IntToStr(FHost.PeerCount);
  FStatVal2.Caption := IntToStr(FNames);
  FStatVal3.Caption := IntToStr(FTotalChars);
  FStatVal4.Caption := IntToStr(FLongest);
  FBadge.Caption := Format('在线 %d 个客户端', [FHost.PeerCount]);
  FStatusLeft.Caption := '别名是一张表：查是查这张表，改也是改这张表';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormAliasServer.TimerTick(Sender: TObject);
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
