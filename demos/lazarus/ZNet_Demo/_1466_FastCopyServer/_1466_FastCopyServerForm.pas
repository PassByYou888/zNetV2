{$mode delphi}{$H+}
unit _1466_FastCopyServerForm;

{ 1466 - server side of the fast-copy pair.

  C4 FS2 is the second generation of the file service. Its selling point is the
  hash pool: the service remembers which names belong to the same MD5, so a
  second upload of identical content can be answered without moving a single
  byte over the wire. What it does *not* do is share the bytes on disk - the
  server copies the record it already has. That difference is the whole point of
  this board, so the numbers here are names vs contents vs bytes, never a
  flattering "one copy on disk". }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Generics.Defaults, Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS2, Z.UnicodeMixedLib, Z.ZDB2, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TFormFastCopyServer = class(TForm)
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
    procedure FormCloseNow(Sender: TObject; var Action: TCloseAction);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FHost: TC4ServerHost;
    FSvc: TC40_FS2_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;
    FNames: Integer;
    FContents: Integer;
    FBytes: Int64;
    FMostShared: Integer;

    procedure cmd_ShareLook(Sender: TPeerIO; InData, OutData: TDFE);
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshBoard;
  end;

var
  FormFastCopyServer: TFormFastCopyServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10330;

type
  TRowRec = record
    Name: string;
    Size: Int64;
    Ref: Integer;
    MD5: string;
    Color: TColor;
  end;

{ Four colours, handed out in the order MD5s are first seen: two names that share
  a colour are the same content, which is the one thing a flat list of names
  cannot show by itself. }
function GroupColor(idx: Integer): TColor;
begin
  case idx mod 4 of
    0: Result := clAccent;
    1: Result := clOk;
    2: Result := clWarn;
    else Result := clInkSoft;
  end;
end;

{ The name pool walks itself through ProgressP with one entry per call. FPC has
  no anonymous methods, so the reply target and the wanted MD5 travel in
  file-scope variables and the callback is a plain procedure - the same shape the
  library's own FS2 service uses in its FPC branch. }
var
  GLookWant: string = '';
  GLookOut: TDFE = nil;
  GLookHits: Integer = 0;

procedure ShareLookStep(const Name_: PSystemString; Obj_: TC40_FS2_Service_File_Data);
var
  md5: string;
begin
  if (Obj_ = nil) or (GLookOut = nil) then
      Exit;
  { FPC cannot take a property of a function result inside a nested call, so the
    MD5 is pulled into a local first. }
  md5 := umlMD5ToStr(Obj_.FileMD5).Text;
  if SameText(md5, GLookWant) then
    begin
      GLookOut.WriteString(Obj_.FileName);
      GLookOut.WriteInt64(Obj_.FileSize);
      GLookOut.WriteInteger(Obj_.FileRef);
      Inc(GLookHits);
    end;
end;

{ RefreshBoard samples the pool the same way: one entry per callback. The locals
  it needs cannot be captured (no anonymous methods on FPC), so they are staged in
  file-scope variables for the duration of the walk and taken back afterwards. }
var
  GScanMD5Order: TDictionary<string, Integer> = nil;
  GScanShareCount: TDictionary<string, Integer> = nil;
  GScanRecs: TArray<TRowRec>;

procedure ScanPoolStep(const Name_: PSystemString; Obj_: TC40_FS2_Service_File_Data);
var
  k: Integer;
  rec: TRowRec;
  md5s: string;
begin
  if (Obj_ = nil) or (GScanMD5Order = nil) then
      Exit;
  md5s := umlMD5ToStr(Obj_.FileMD5).Text;
  if not GScanMD5Order.TryGetValue(md5s, k) then
    begin
      k := GScanMD5Order.Count;
      GScanMD5Order.Add(md5s, k);
      GScanShareCount.Add(md5s, 1);
    end
  else
      GScanShareCount[md5s] := GScanShareCount[md5s] + 1;

  rec.Name := Obj_.FileName.Text;
  rec.Size := Obj_.FileSize;
  rec.Ref := Obj_.FileRef;
  rec.MD5 := Copy(md5s, 1, 8);
  rec.Color := GroupColor(k);

  SetLength(GScanRecs, Length(GScanRecs) + 1);
  GScanRecs[High(GScanRecs)] := rec;
end;

procedure TFormFastCopyServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  FClosing := False;
  FLog := TLogPump.Create(FLogMemo);
  FList := TRowList.CreateOn(FListBox, '仓是空的：到 1467 投一份进来', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;
  OnClose := FormCloseNow;
end;

procedure TFormFastCopyServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;

  { The host stops the listener and leaves the physics object to the process
    teardown; disposing it here is what used to leave a windowless process
    spinning on one core. }
  FreeAndNil(FHost);
end;

{ Closing the window with the service still running used to leave the process
  behind, burning a core while it waited for its own IO thread. Stop the service
  explicitly here and give the pools one last pump, then let the form go. }
procedure TFormFastCopyServer.FormCloseNow(Sender: TObject; var Action: TCloseAction);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FHost <> nil then
    begin
      try
        FHost.Stop;
        C40Progress(0);
      except
      end;
    end;
  Action := caFree;
end;


procedure TFormFastCopyServer.BtnStartClick(Sender: TObject);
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

  if not FHost.Start(host, Word(port), 'FS2', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      Exit;
    end;

  FSvc := TC40_FS2_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 FS2 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS2 实例');
      Exit;
    end;

  { The library's GetMD5Files reads MD5Pool, and the fast-copy handler never
    writes into that pool - so a name created by a fast copy is invisible to it,
    even though the bytes and the record are both there. This command answers
    from the name pool instead, comparing the MD5 on every entry. It is a
    workaround for the library, and it is labelled as one. }
  if FSvc.DTNoAuthService = nil then
      FLog.Post('警告：DTNoAuthService 是空的，反查通道没开放')
  else
    begin
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('ShareLook').OnExecute := cmd_ShareLook;
      FLog.Post('反查通道已开放：ShareLook（按内容逐条比对，不信官方的 MD5Pool）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 块 %s', [host, port,
    FmtBytes(FSvc.ZDB2BlockSize)]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS2 已实例化', [host, port]));
  FLog.Post(Format('块 %s：这里按名字存，同一份内容换名再投走的是秒传——复制已有的那份，不重传字节',
    [FmtBytes(FSvc.ZDB2BlockSize)]));
  FLog.Post('引用数只是随文件存的一个整数，服务端不据它删档；要不要按它来删，是上层的事');
  RefreshBoard;
end;

procedure TFormFastCopyServer.BtnStopClick(Sender: TObject);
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

procedure TFormFastCopyServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ Answers "which names hold the content behind this name" by walking the name
  pool and comparing MD5, instead of trusting MD5Pool. Runs on the network
  thread; reads the pool, writes only to OutData. Two passes so the target's
  MD5 is known before anything is written. }
procedure TFormFastCopyServer.cmd_ShareLook(Sender: TPeerIO; InData, OutData: TDFE);
var
  name: SystemString;
  want: string;
  fd: TC40_FS2_Service_File_Data;
begin
  name := InData.R.ReadString;
  want := '';
  if (FSvc = nil) or (FSvc.FileHashPool = nil) then
      Exit;

  fd := FSvc.FileHashPool.Find(name);
  if fd = nil then
    begin
      FLog.Post(Format('反查「%s」：池里 %d 条，没找到这个名字', [string(name), FSvc.FileHashPool.Count]));
      Exit;
    end;
  want := umlMD5ToStr(fd.FileMD5).Text;

  fd := nil;
  GLookWant := want;
  GLookOut := OutData;
  GLookHits := 0;
  try
    FSvc.FileHashPool.ProgressP(ShareLookStep);
  finally
    GLookOut := nil;
  end;
end;

{ Reads the name pool straight out of the service. ProgressP hands us one entry
  at a time; nothing here writes, so the board is a snapshot, not a cache. }
procedure TFormFastCopyServer.RefreshBoard;
var
  recs: TArray<TRowRec>;
  md5Order: TDictionary<string, Integer>;
  rows: TArray<TRowItem>;
  r: TRowItem;
  i, n, gi: Integer;
  t: TRowRec;
  md5s: string;
  shareCount: TDictionary<string, Integer>;
  kv: TPair<string, Integer>;
begin
  recs := nil;
  rows := nil;
  FNames := 0;
  FContents := 0;
  FBytes := 0;
  FMostShared := 0;
  md5Order := TDictionary<string, Integer>.Create;
  shareCount := TDictionary<string, Integer>.Create;
  try
    if (FSvc <> nil) and (FSvc.FileHashPool <> nil) then
      begin
        GScanMD5Order := md5Order;
        GScanShareCount := shareCount;
        GScanRecs := nil;
        try
          FSvc.FileHashPool.ProgressP(ScanPoolStep);
          recs := GScanRecs;
        finally
          GScanMD5Order := nil;
          GScanShareCount := nil;
          GScanRecs := nil;
        end;
      end;

    FNames := Length(recs);
    FContents := md5Order.Count;

    for i := 0 to High(recs) do
        Inc(FBytes, recs[i].Size);

    for kv in shareCount do
        if kv.Value > FMostShared then
            FMostShared := kv.Value;
  finally
    md5Order.Free;
    shareCount.Free;
  end;

  { Sorted by name: with colour carrying the content identity, order is only
    about finding a row again by eye. }
  SetLength(rows, Length(recs));
  for i := 0 to High(recs) do
    begin
      for n := i downto 1 do
        begin
          if CompareText(recs[n - 1].Name, recs[n].Name) <= 0 then
              Break;
          t := recs[n - 1];
          recs[n - 1] := recs[n];
          recs[n] := t;
        end;
    end;

  for i := 0 to High(recs) do
    begin
      r.Text := Format('%s   %s   引用 %d   内容 %s',
        [recs[i].Name, FmtBytes(recs[i].Size), recs[i].Ref, recs[i].MD5]);
      r.Color := recs[i].Color;
      r.Bold := False;
      rows[i] := r;
    end;

  FList.SetRows(rows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      FBadge.Caption := '未启动';
      FStatusLeft.Caption := '仓还没开门：点「启动服务」';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FNames);
  FStatVals[1].Caption := IntToStr(FContents);
  FStatVals[2].Caption := FmtBytes(FBytes);
  if FContents > 0 then
      FStatVals[3].Caption := Format('%.1f×', [FNames / FContents])
  else
      FStatVals[3].Caption := '—';

  if FNames = 0 then
      FBadge.Caption := '仓是空的'
  else if FNames > FContents then
      FBadge.Caption := Format('%d 个名字 · %d 份内容', [FNames, FContents])
  else
      FBadge.Caption := Format('%d 个名字 · %s', [FNames, FmtBytes(FBytes)]);

  if FMostShared > 1 then
      FStatusLeft.Caption := Format('名字 %d · 内容 %d · 有一份被 %d 个名字用着 · 秒传省的是线路，不是硬盘',
        [FNames, FContents, FMostShared])
  else
      FStatusLeft.Caption := Format('名字 %d · 内容 %d · 秒传省的是线路，不是硬盘', [FNames, FContents]);
  FStatusRight.Caption := FmtClock;
end;

procedure TFormFastCopyServer.TimerTick(Sender: TObject);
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
