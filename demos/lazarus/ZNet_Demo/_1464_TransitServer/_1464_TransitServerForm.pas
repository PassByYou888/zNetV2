{$mode delphi}{$H+}
unit _1464_TransitServerForm;

{ 1464 - server side of the transit pair.

  C4 FS3 keeps a file *and* a clock: every entry carries a life in seconds, and
  the service subtracts from it on every Progress pass, deleting the entry when
  the clock reaches zero. 1460 swept a chest by hand; this is the chest that
  empties itself, so the board has to show the clock, not just the rows. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.ZDB2, Z.ZDB2.Thread.LiteData, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormTransitServer = class(TForm)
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
    FListBox: TPaintBox;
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
    FSvc: TC40_FS3_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;
    FCount: Integer;
    FBytes: Int64;

    procedure cmd_TransitList(Sender: TPeerIO; InData, OutData: TDFE);
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshBoard;
  end;

var
  FormTransitServer: TFormTransitServer;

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

procedure TFormTransitServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '中转站是空的：到 1465 投一个带寿命的文件进来', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
end;

procedure TFormTransitServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormTransitServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'FS3', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      Exit;
    end;

  FSvc := TC40_FS3_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 FS3 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS3 实例');
      Exit;
    end;

  { The library's own Get_File_List is an HPC command: it hands the work to the
    thread pool and answers later. On a plain NoAuth service that answer never
    comes back, so the list is served here instead - a stream command answered on
    the spot, straight out of the same pool the board is drawn from. }
  if FSvc.DTNoAuthService = nil then
      FLog.Post('警告：DTNoAuthService 是空的，清单通道没开放')
  else
    begin
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('TransitList').OnExecute := cmd_TransitList;
      FLog.Post('清单通道已开放：TransitList（这一侧当场作答，不等线程池）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 分片 %s', [host, port,
    FmtBytes(FSvc.FS3_Lite.Body_Fragment_Size)]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS3 已实例化', [host, port]));
  FLog.Post(Format('分片 %s，库 %s：文件按内容去重，同一份内容第二次投是秒传',
    [FmtBytes(FSvc.FS3_Lite.Body_Fragment_Size), FmtBytes(FSvc.FS3_Lite.Database_Size)]));
  FLog.Post('寿命由这一侧的 Progress 每秒扣一次，客户端关了也照样到期');
  RefreshBoard;
end;

procedure TFormTransitServer.BtnStopClick(Sender: TObject);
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
  RefreshBoard;
end;

procedure TFormTransitServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

{ Answers the list on the spot. Runs on the network thread, so it takes the same
  lock the board does and never touches a control. }
procedure TFormTransitServer.cmd_TransitList(Sender: TPeerIO; InData, OutData: TDFE);
var
  fi: TZDB2_FS3_FileInfo;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
  try
    if FSvc.FS3_Lite.FileInfo_Pool.Num > 0 then
      with FSvc.FS3_Lite.FileInfo_Pool.Invert_Repeat_ do
        repeat
          fi := Queue^.Data^.Data.Second;
          if fi <> nil then
            begin
              OutData.WriteString(fi.File_Name);
              OutData.WriteInt64(fi.FileSize);
              OutData.WriteDouble(fi.Time_);
              OutData.WriteDouble(fi.Life);
              OutData.WriteInt64(fi.Sequence_ID);
            end;
        until not Prev;
  finally
    FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
  end;
end;

{ Insertion by remaining life instead of by name: on a board whose whole point is
  that files disappear, the row about to go is the one worth reading first.
  A file with no life is sorted behind everything else. }
procedure TFormTransitServer.RefreshBoard;
var
  fi: TZDB2_FS3_FileInfo;
  r: TRowItem;
  rows: TArray<TRowItem>;
  keys: TArray<Double>;
  i: Integer;
  key: Double;
begin
  rows := nil;
  keys := nil;
  FCount := 0;
  FBytes := 0;

  if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
    begin
      FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
      try
        if FSvc.FS3_Lite.FileInfo_Pool.Num > 0 then
          with FSvc.FS3_Lite.FileInfo_Pool.Invert_Repeat_ do
            repeat
              fi := Queue^.Data^.Data.Second;
              if fi <> nil then
                begin
                  Inc(FCount);
                  Inc(FBytes, fi.FileSize);

                  key := fi.Life;
                  if key <= 0 then
                      key := 1E18;

                  if fi.Life <= 0 then
                    begin
                      r.Color := clInkSoft;
                      r.Text := Format('%s   %s   不限时', [fi.File_Name.Text, FmtBytes(fi.FileSize)]);
                    end
                  else
                    begin
                      if fi.Life <= 30 then
                          r.Color := clBad
                      else if fi.Life <= 120 then
                          r.Color := clWarn
                      else
                          r.Color := clInk;
                      r.Text := Format('%s   %s   还剩 %s   到期 %s',
                        [fi.File_Name.Text, FmtBytes(fi.FileSize), LifeText(fi.Life),
                         FormatDateTime('hh:nn:ss', IncSecond(Now, Trunc(fi.Life)))]);
                    end;
                  r.Bold := (fi.Life > 0) and (fi.Life <= 30);

                  i := Length(rows);
                  SetLength(rows, i + 1);
                  SetLength(keys, i + 1);
                  while (i > 0) and (keys[i - 1] > key) do
                    begin
                      rows[i] := rows[i - 1];
                      keys[i] := keys[i - 1];
                      Dec(i);
                    end;
                  rows[i] := r;
                  keys[i] := key;
                end;
            until not Prev;
      finally
        FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
      end;
    end;

  FList.SetRows(rows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      FBadge.Caption := '未启动';
      FStatusLeft.Caption := '中转站还没开门：点「启动服务」';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(FCount);
  FStatVals[2].Caption := FmtBytes(FBytes);
  FStatVals[3].Caption := FmtBytes(FSvc.FS3_Lite.Body_Fragment_Size);

  if FCount = 0 then
      FBadge.Caption := '中转站是空的'
  else
      FBadge.Caption := Format('%d 件 · %s', [FCount, FmtBytes(FBytes)]);
  FStatusLeft.Caption := Format('库 %s · 寿命在这里扣，客户端关掉也照样到期', [FmtBytes(FSvc.FS3_Lite.Database_Size)]);
  FStatusRight.Caption := FmtClock;
end;

procedure TFormTransitServer.TimerTick(Sender: TObject);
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
