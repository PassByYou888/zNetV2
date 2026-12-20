{$mode delphi}{$H+}
unit _1451_LogClientForm;

{ 1451 - client side of the log pool pair.

  Post one line, or five, then pull them back with a time window and a keyword.
  Nothing is kept locally: what the list shows is the server's answer. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_Log_DB, Z.UnicodeMixedLib, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormLogClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdText: TEdit;
    FEdFilter: TEdit;
    FBtnPost: TButton;
    FBtnBurst: TButton;
    FBtnQuery: TButton;
    FBtnQueryFilter: TButton;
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
    FCard3Ctl1: TLabel;
    FCard3Ctl5: TLabel;
    FHint2: TLabel;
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
    procedure BtnPostClick(Sender: TObject);
    procedure BtnBurstClick(Sender: TObject);
    procedure BtnQueryClick(Sender: TObject);
    procedure BtnQueryFilterClick(Sender: TObject);
  private
    FHost: TC4ClientHost;
    FCli: TC40_Log_DB_Client;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FLastState: TC4LinkState;
    FLoggedLinked: Boolean;
    FPool: TRowList;
    FRows: TArray<TRowItem>;
    FPosted: Integer;
    FGot: Integer;
    FQueries: Integer;
    FSerial: Integer;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure SetConnectedUi(const AOn: Boolean);
    procedure OnLogs(Sender: TC40_Log_DB_Client; LogDB: SystemString;
      arry: TArrayLogData);
    procedure RefreshBoard;
  end;

var
  FormLogClient: TFormLogClient;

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
  CLogBase = '运维日志';

procedure TFormLogClient.FormCreate(Sender: TObject);
begin
  FHost := TC4ClientHost.Create;
  FLog := TLogPump.Create(FLogMemo);
  FPool := TRowList.CreateOn(FPoolBox, '还没查过：投几行之后点「查最近一小时」', 28);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormLogClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FCli := nil;
  FHost.Free;
end;


procedure TFormLogClient.SetConnectedUi(const AOn: Boolean);
begin
  FBtnConnect.Enabled := not AOn;
  FBtnClose.Enabled := AOn;
  FBtnPost.Enabled := AOn;
  FBtnBurst.Enabled := AOn;
  FBtnQuery.Enabled := AOn;
  FBtnQueryFilter.Enabled := AOn;
  FEdHost.Enabled := not AOn;
  FEdPort.Enabled := not AOn;
  if AOn then
    PaintLamp(FLamp, FState, clOk, '已连接 · 依赖 Log 就绪')
  else
    PaintLamp(FLamp, FState, clIdle, '未连接');
end;

procedure TFormLogClient.BtnConnectClick(Sender: TObject);
var
  host: string;
  port: Integer;
begin
  if FHost.Tunnel <> nil then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '正在建立依赖连接…');
  FHost.Connect(host, Word(port), 'Log', HostLog);
end;

procedure TFormLogClient.BtnCloseClick(Sender: TObject);
begin
  if FHost.Tunnel = nil then
    Exit;
  FCli := nil;
  FHost.Close;
  FLastState := lsIdle;
  FLoggedLinked := False;
  SetConnectedUi(False);
  FLog.Post('C4 隧道已断开');
  FPool.Clear;
  RefreshBoard;
end;

procedure TFormLogClient.BtnPostClick(Sender: TObject);
var
  s: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  s := Trim(FEdText.Text);
  if s = '' then
    begin
      FLog.Post('这一行是空的');
      Exit;
    end;
  FCli.PostLog(CLogBase, Format('[%d] %s', [FSerial, s]), '');
  Inc(FSerial);
  Inc(FPosted);
  FLog.Post('投了一行：' + s);
end;

procedure TFormLogClient.BtnBurstClick(Sender: TObject);
var
  i: Integer;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  for i := 1 to 5 do
    begin
      FCli.PostLog(CLogBase, Format('[%d] 第 %d 条批量心跳，值=%d',
        [FSerial, i, 40 + i]), '');
      Inc(FSerial);
      Inc(FPosted);
    end;
  FLog.Post('连投 5 行');
end;

procedure TFormLogClient.BtnQueryClick(Sender: TObject);
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  Inc(FQueries);
  FCli.QueryLogM(CLogBase, IncHour(Now, -1), IncHour(Now, 1), '', '', OnLogs);
  FLog.Post('查：最近一小时，全部');
end;

procedure TFormLogClient.BtnQueryFilterClick(Sender: TObject);
var
  kw: string;
begin
  if FCli = nil then
    begin
      FLog.Post('还没连上，先点「连接」');
      Exit;
    end;
  kw := Trim(FEdFilter.Text);
  Inc(FQueries);
  { The service matches the filter as a wildcard pattern, not as a substring,
    so a bare word has to be wrapped before it can be found anywhere in the line. }
  if kw <> '' then
    kw := '*' + kw + '*';
  FCli.QueryLogM(CLogBase, IncHour(Now, -1), IncHour(Now, 1), kw, '', OnLogs);
  FLog.Post('查：最近一小时，关键字「' + kw + '」');
end;

procedure TFormLogClient.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
    FLog.Post(S);
end;

procedure TFormLogClient.OnLogs(Sender: TC40_Log_DB_Client; LogDB: SystemString;
  arry: TArrayLogData);
var
  i, j: Integer;
  r: TRowItem;
  body: string;
  tmp: TLogData__;
begin
  FRows := nil;
  FGot := Length(arry);

  { The store hands rows back in insertion order, which is not time order once
    two clients post at once; sort so the newest is at the bottom. }
  for i := 1 to High(arry) do
    begin
      tmp := arry[i];
      j := i - 1;
      while (j >= 0) and ((arry[j].LogTime > tmp.LogTime) or
      ((arry[j].LogTime = tmp.LogTime) and (arry[j].Index > tmp.Index))) do
        begin
          arry[j + 1] := arry[j];
          Dec(j);
        end;
      arry[j + 1] := tmp;
    end;
  for i := 0 to High(arry) do
    begin
      body := Trim(arry[i].Log1 + ' ' + arry[i].Log2);
      SetLength(FRows, Length(FRows) + 1);
      r.Text := Format('%s   %s', [FormatDateTime('hh:nn:ss', arry[i].LogTime), body]);
      r.Color := clInk;
      r.Bold := False;
      FRows[High(FRows)] := r;
    end;
  FPool.SetRows(FRows);
  FLog.Post(Format('查回 %d 行（库：%s）', [FGot, LogDB]));
  RefreshBoard;
end;

procedure TFormLogClient.RefreshBoard;
var
  kw: string;
begin
  kw := Trim(FEdFilter.Text);
  FStatVal1.Caption := IntToStr(FPosted);
  FStatVal2.Caption := IntToStr(FGot);
  FStatVal3.Caption := IntToStr(FQueries);
  FStatVal4.Caption := kw;
  if FCli = nil then
    FBadge.Caption := '未连接'
  else
    FBadge.Caption := Format('最近查到 %d 行', [FGot]);
  FStatusLeft.Caption := '这些行是服务端按时间窗捞出来的，不是本地攒的';
  FStatusRight.Caption := FmtClock;
end;

procedure TFormLogClient.TimerTick(Sender: TObject);
var
  st: TC4LinkState;
  nowTick: Cardinal;
begin
  FLog.Drain;

  st := FHost.Poll;
  if st <> FLastState then
    begin
      FLastState := st;
      case st of
        lsLinked:
          begin
            FCli := nil;
            if FHost.Client <> nil then
              FCli := TC40_Log_DB_Client(FHost.Client);
            if FCli <> nil then
              begin
                SetConnectedUi(True);
                if not FLoggedLinked then
                  begin
                    FLoggedLinked := True;
                    FLog.Post('依赖网络已建成：Log 的双隧道通了');
                  end;
              end
            else
              begin
                PaintLamp(FLamp, FState, clBad, '依赖建成但没找到 Log 客户端');
                FLog.Post('依赖建成但没找到客户端实例，检查 1450 是否发布了 Log');
              end;
          end;
        lsFailed:
          begin
            FLog.Post('依赖网络建立失败：确认 1450 已「启动服务」');
            FHost.Close;
            SetConnectedUi(False);
          end;
      end;
    end;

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
