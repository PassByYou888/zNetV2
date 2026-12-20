{$mode delphi}{$H+}
unit _1476_LogHubServerForm;

{ 1476 - server side of the log-hub pair.

  Every other pair in this family moves files. This one moves *lines*: several
  programs push their log lines here, the hub keeps them in order under one
  running sequence number, and a viewer asks "everything after N that matches
  this level / source / word".

  Two things are worth watching on this side:

    * lines are appended in batches and every batch lands in the FS3 store as
      one block, so the hub survives a restart - on start it walks the store,
      reads the log blocks back in name order and rebuilds the sequence;
    * the answer to a query is a *window*, not a dump: the viewer says where it
      stopped, the hub answers with what came after, so a viewer that was away
      for a while catches up in one call instead of re-reading everything. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2, Z.ZDB2.Thread.LiteData, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TLogRec = record
    Seq: Int64;
    Time_: string;
    Level: string;
    Source: string;
    Msg: string;
  end;

  TFormLogHubServer = class(TForm)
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
    FBoardBox: TPaintBox;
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
    FStatCap5: TLabel;
    FStatVal5: TLabel;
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
    FBoard: TRowList;
    FLock: TCriticalSection;
    FLogs: TList<TLogRec>;
    FSeq: Int64;
    FBatch: TStringList;
    FBatchNo: Integer;
    FStoreBytes: Int64;
    FRestoring: Boolean;
    FQueryOnce: Boolean;
    FLastBoard: Cardinal;
    FShownSeq: Int64;
    FRecovered: Integer;
    FGetNames: TStringList;
    FGetBuf: TMS64;
    FGetOK: Boolean;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure cmd_LogHub(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoAppend(InData, OutData: TDFE);
    procedure DoQuery(InData, OutData: TDFE);
    procedure DoStats(InData, OutData: TDFE);
    procedure PushRec(const time_, level_, source_, msg_: string);
    procedure FlushBatch;
    procedure LoadFromStore;
    function RecoverBlock(const nm: string): Integer;
    procedure DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
      var Aborted: Boolean);
    procedure DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
      Fragment: TMS64; Data_Pos: Int64);
    procedure DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
    procedure RefreshBoard(force_: Boolean);
    procedure FormClose_(Sender: TObject; var Action: TCloseAction);
  end;

var
  FormLogHubServer: TFormLogHubServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10380;
  CRoot = '_1476_LogHubServer_store';
  CBatchLines = 200;
  CKeepInRam = 20000;

procedure TFormLogHubServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  FLogs := TList<TLogRec>.Create;
  FBatch := TStringList.Create;
  FLock := TCriticalSection.Create;
  FGetNames := TStringList.Create;
  FSeq := 0;
  FBatchNo := 0;
  FShownSeq := -1;
  OnClose := FormClose_;
  FLog := TLogPump.Create(FLogMemo);
  FBoard := TRowList.CreateOn(FBoardBox, '还没有日志：到 1477 灌一批进来', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);
end;

procedure TFormLogHubServer.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
  FreeAndNil(FGetBuf);
  FLock.Free;
  FLogs.Free;
  FBatch.Free;
end;


procedure TFormLogHubServer.BtnStartClick(Sender: TObject);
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

  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;

  if not FHost.Start(host, Word(port), 'FS3', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      Exit;
    end;

  FSvc := TC40_FS3_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但找不到 FS3 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS3 实例');
      Exit;
    end;

  if FSvc.DTNoAuthService = nil then
      FLog.Post('警告：DTNoAuthService 是空的，命令通道没开放')
  else
    begin
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('LogHub').OnExecute := cmd_LogHub;
      FLog.Post('命令通道已开放：LogHub（一条命令带三种请求，第二种命令名在这条隧道上不会应答）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d', [host, port]));
  FBadge.Caption := Format('运行中 %s:%d', [host, port]);
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS3 已实例化', [host, port]));
  FLog.Post('库根 ' + C40_RootPath);

  LoadFromStore;
  RefreshBoard(True);
end;

procedure TFormLogHubServer.FormClose_(Sender: TObject; var Action: TCloseAction);
begin
  { Closing the window is how most people stop this thing; make sure the part
    of the batch that has not reached a block yet still lands on disk. }
  if FHost.Running then
    begin
      FlushBatch;
      FHost.Stop;
      FSvc := nil;
    end;
end;

procedure TFormLogHubServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
      Exit;
  FlushBatch;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止，攒着的日志已经落盘');
  RefreshBoard(True);
end;

procedure TFormLogHubServer.HostLog(const S: string);
begin
  FLog.Post(S);
end;

{ ---- line handling ------------------------------------------------------ }

procedure TFormLogHubServer.PushRec(const time_, level_, source_, msg_: string);
var
  r: TLogRec;
begin
  r.Seq := FSeq + 1;
  r.Time_ := time_;
  r.Level := level_;
  r.Source := source_;
  r.Msg := msg_;
  Inc(FSeq);
  FLogs.Add(r);
  if not FRestoring then
      FBatch.Add(r.Time_ + #9 + r.Level + #9 + r.Source + #9 + r.Msg);
  while FLogs.Count > CKeepInRam do
      FLogs.Delete(0);
end;

{ One batch = one block in the store, named so that name order is time order. }
procedure TFormLogHubServer.FlushBatch;
var
  ms: TMS64;
  body: string;
  nm: string;
  i, take: Integer;
  b8: TBytes;
begin
  if FBatch.Count = 0 then
      Exit;
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
    begin
      FLog.Post('写块跳过：FS3_Lite 还是空的');
      Exit;
    end;
  { One block per 200 lines, not one block per call: a batch can arrive as 600
    lines in one go and still has to land as three blocks named in order. }
  while FBatch.Count > 0 do
    begin
      take := CBatchLines;
      if take > FBatch.Count then
          take := FBatch.Count;
      body := '';
      for i := 0 to take - 1 do
          body := body + FBatch[i] + #13#10;
      for i := 0 to take - 1 do
          FBatch.Delete(0);
      Inc(FBatchNo);
      nm := Format('log-%.6d', [FBatchNo]);
      ms := TMS64.Create;
      try
        { Length() of a UnicodeString counts characters, not bytes; writing that
          many bytes from body[1] stores half the text as UTF-16 debris and the
          block reads back as garbage. Convert first, always. }
        b8 := TEncoding.UTF8.GetBytes(body);
        if Length(b8) > 0 then
            ms.Write(b8[0], Length(b8));
        try
          FSvc.FS3_Lite.Sync_Post_Data(ms, False, nm, Now, 0);
          { A block that only lives in the ZDB2 write-back cache is lost with the
            process; this pair's whole promise is that a restart keeps the log. }
          FSvc.FS3_Lite.Flush;
          FStoreBytes := FSvc.FS3_Lite.Database_Size;
          FLog.Post(Format('写块 %s：%d 条，%d 字节', [nm, take, ms.Size]));
        except
          on E: Exception do
              FLog.Post('写块失败 ' + nm + '：' + E.ClassName + ' ' + E.Message);
        end;
      finally
        DisposeObject(ms);
      end;
    end;
end;
procedure TFormLogHubServer.DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
  var Aborted: Boolean);
var
  fi: TZDB2_FS3_FileInfo;
  nm: string;
begin
  if p = nil then
      Exit;
  fi := p^.Data.Second;
  if fi = nil then
      Exit;
  nm := string(p^.Data.Primary);
  if Copy(nm, 1, 4) = 'log-' then
      FGetNames.Add(nm);
end;

procedure TFormLogHubServer.DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
  Fragment: TMS64; Data_Pos: Int64);
begin
  if not Successed then
    begin
      FGetOK := False;
      Exit;
    end;
  if (Fragment = nil) or (FGetBuf = nil) or (Fragment.Size <= 0) then
      Exit;
  if Data_Pos < 0 then
      Data_Pos := 0;
  { Place the fragment where the store says it belongs. Appending blindly works
    only while fragments arrive in order and the buffer's Size means "written
    so far"; anchoring on Data_Pos is what 1474 settled on. }
  if Data_Pos + Fragment.Size > FGetBuf.Size then
      FGetBuf.Size := Data_Pos + Fragment.Size;
  FGetBuf.Position := Data_Pos;
  Fragment.Position := 0;
  FGetBuf.CopyFrom(Fragment, Fragment.Size);
end;

procedure TFormLogHubServer.DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
begin
  if not Successed then
      FGetOK := False;
end;
{ Read one block back and feed its lines into the sequence. Nothing is queued
  for a re-write: these lines came out of the store. }
function CutTabField(var S_: string): string;
var
  p: Integer;
begin
  p := Pos(#9, S_);
  if p > 0 then
    begin
      Result := Copy(S_, 1, p - 1);
      S_ := Copy(S_, p + 1, MaxInt);
    end
  else
    begin
      Result := S_;
      S_ := '';
    end;
end;

{ Read one block back and feed its lines into the sequence. Nothing is queued
  for a re-write: these lines came out of the store.

  The split is done by hand, not through TStringList.Text: that property treats
  a bare CR as a line break on this RTL, so a stored "line + CRLF" came back as
  two rows - a 200-line block recovered as 100. Scanning for LF and trimming one
  CR is what the writer actually emitted. }
function TFormLogHubServer.RecoverBlock(const nm: string): Integer;
var
  fi: TZDB2_FS3_FileInfo;
  raw: string;
  i, start: Integer;
  ln, rest, f1, f2, f3, f4: string;
  b8: TBytes;
begin
  Result := 0;
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
  if fi = nil then
      Exit;
  if FGetBuf = nil then
      FGetBuf := TMS64.Create
  else
      FGetBuf.Clear;
  FGetOK := True;
  try
    FSvc.FS3_Lite.Sync_Get_Data_M(fi.Sequence_ID, 0, 0, DoGotFragment, DoGotDone);
  except
    on E: Exception do
      begin
        FLog.Post('读块失败 ' + nm + '：' + E.Message);
        Exit;
      end;
  end;
  if not FGetOK then
    begin
      FLog.Post('读块不稳，跳过 ' + nm);
      Exit;
    end;
  if FGetBuf.Size <= 0 then
      Exit;
  SetLength(b8, FGetBuf.Size);
  FGetBuf.Position := 0;
  FGetBuf.Read(b8[0], FGetBuf.Size);
  raw := TEncoding.UTF8.GetString(b8);

  FRestoring := True;
  try
    start := 1;
    i := 1;
    while i <= Length(raw) + 1 do
      begin
        if (i > Length(raw)) or (raw[i] = #10) then
          begin
            ln := Copy(raw, start, i - start);
            start := i + 1;
            if ln <> '' then
              begin
                if ln[Length(ln)] = #13 then
                    SetLength(ln, Length(ln) - 1);
                if ln <> '' then
                  begin
                    rest := ln;
                    f1 := CutTabField(rest);
                    f2 := CutTabField(rest);
                    f3 := CutTabField(rest);
                    f4 := rest;
                    PushRec(f1, f2, f3, f4);
                    Inc(Result);
                  end;
              end;
          end;
        Inc(i);
      end;
  finally
    FRestoring := False;
  end;
  FRecovered := FRecovered + Result;
  FLog.Post(Format('恢复 %s：%d 字节，%d 行', [nm, FGetBuf.Size, Result]));
end;
{ On start, read every log block back. The names carry the batch order, so the
  sequence numbers come out the same as they went in. }
procedure TFormLogHubServer.LoadFromStore;
var
  i: Integer;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  FGetNames.Clear;
  FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
  try
    FSvc.FS3_Lite.FileInfo_Pool.For_M(DoIterPair);
  finally
    FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
  end;
  FGetNames.Sort;
  if FGetNames.Count = 0 then
    begin
      FLog.Post('库里还没有日志块，从 0 开始记');
      Exit;
    end;

  FRecovered := 0;
  for i := 0 to FGetNames.Count - 1 do
      RecoverBlock(FGetNames[i]);
  FBatchNo := FGetNames.Count;
  FStoreBytes := FSvc.FS3_Lite.Database_Size;
  FLog.Post(Format('从库里恢复 %d 条日志（%d 个块），下一个序号 %d',
    [FRecovered, FGetNames.Count, FSeq + 1]));
  RefreshBoard(True);
end;

procedure TFormLogHubServer.TimerTick(Sender: TObject);
begin
  FLog.Drain;
  if not FHost.Running then
      Exit;
  FHost.Pump;
  if GetTickCount - FLastBoard >= 400 then
      RefreshBoard(False);
end;

procedure TFormLogHubServer.RefreshBoard(force_: Boolean);
var
  i: Integer;
  n: Integer;
  rows: TArray<TRowItem>;
  r: TLogRec;
  errs, warns: Integer;
  lastSeq: Int64;
begin
  FLastBoard := GetTickCount;
  errs := 0;
  warns := 0;
  n := 0;
  lastSeq := 0;
  FLock.Enter;
  try
    n := FLogs.Count;
    for i := 0 to n - 1 do
      begin
        if FLogs[i].Level = '错误' then
            Inc(errs)
        else if FLogs[i].Level = '警告' then
            Inc(warns);
      end;
    if n > 0 then
        lastSeq := FLogs[n - 1].Seq;
  finally
    FLock.Leave;
  end;

  if (not force_) and (lastSeq = FShownSeq) then
      Exit;
  FShownSeq := lastSeq;

  SetLength(rows, 0);
  FLock.Enter;
  try
    n := FLogs.Count;
    if n > 40 then
        n := 40;
    SetLength(rows, n);
    for i := 0 to n - 1 do
      begin
        r := FLogs[FLogs.Count - 1 - i];
        rows[i].Text := Format('#%d  %s  %s  %s  %s',
          [r.Seq, r.Time_, r.Level, r.Source, r.Msg]);
        if r.Level = '错误' then
            rows[i].Color := clBad
        else if r.Level = '警告' then
            rows[i].Color := clWarn
        else
            rows[i].Color := clInk;
        rows[i].Bold := (r.Level = '错误');
      end;
  finally
    FLock.Leave;
  end;
  if FBoard <> nil then
      FBoard.SetRows(rows);

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := IntToStr(FSeq);
      FStatVals[1].Caption := IntToStr(errs);
      FStatVals[2].Caption := IntToStr(warns);
      FStatVals[3].Caption := IntToStr(FBatchNo);
      FStatVals[4].Caption := FmtBytes(FStoreBytes);
    end;
  FBadge.Caption := Format('%d 条 · %d 个块', [FSeq, FBatchNo]);
end;

{ ---- commands ------------------------------------------------------------ }

procedure TFormLogHubServer.cmd_LogHub(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoAppend(InData, OutData);
    1: DoQuery(InData, OutData);
    2: DoStats(InData, OutData);
  end;
end;

procedure TFormLogHubServer.DoAppend(InData, OutData: TDFE);
var
  cnt: Integer;
  i: Integer;
  t_, l_, s_, m_: string;
  got: Integer;
begin
  got := 0;
  if InData = nil then
      Exit;
  cnt := InData.R.ReadInteger;
  if cnt < 0 then
      cnt := 0;
  if cnt > 5000 then
      cnt := 5000;
  FLock.Enter;
  try
    for i := 0 to cnt - 1 do
      begin
        if not InData.R.NotEnd then
            Break;
        t_ := string(InData.R.ReadString);
        l_ := string(InData.R.ReadString);
        s_ := string(InData.R.ReadString);
        m_ := string(InData.R.ReadString);
        PushRec(t_, l_, s_, m_);
        Inc(got);
      end;
    OutData.WriteInt64(FSeq);
    OutData.WriteInteger(got);
  finally
    FLock.Leave;
  end;
  { the write itself stays outside the lock: a batch can take a moment }
  if got > 0 then
      FLog.Post(Format('收到 %d 条，序号到 %d，待写 %d 条', [got, FSeq, FBatch.Count]));
  if FBatch.Count >= CBatchLines then
      FlushBatch;
end;

procedure TFormLogHubServer.DoQuery(InData, OutData: TDFE);
var
  since: Int64;
  maxn: Integer;
  lv, src, kw: string;
  i: Integer;
  r: TLogRec;
  total: Int64;
  list: TList<TLogRec>;
begin
  since := 0;
  maxn := 300;
  lv := '';
  src := '';
  kw := '';
  if InData <> nil then
    begin
      if InData.R.NotEnd then since := InData.R.ReadInt64;
      if InData.R.NotEnd then maxn := InData.R.ReadInteger;
      if InData.R.NotEnd then lv := string(InData.R.ReadString);
      if InData.R.NotEnd then src := string(InData.R.ReadString);
      if InData.R.NotEnd then kw := string(InData.R.ReadString);
    end;
  if not FQueryOnce then
    begin
      FQueryOnce := True;
      FLog.Post(Format('首次 LogQuery：游标 %d，最多 %d 条', [since, maxn]));
    end;
  if maxn <= 0 then
      maxn := 300;
  if maxn > 1000 then
      maxn := 1000;

  list := TList<TLogRec>.Create;
  total := 0;
  FLock.Enter;
  try
    total := FSeq;
    for i := 0 to FLogs.Count - 1 do
      begin
        r := FLogs[i];
        if r.Seq <= since then
            Continue;
        if (lv <> '') and (lv <> '全部') and (r.Level <> lv) then
            Continue;
        if (src <> '') and (Pos(src, r.Source) = 0) then
            Continue;
        if (kw <> '') and (Pos(kw, r.Msg) = 0) then
            Continue;
        list.Add(r);
        if list.Count >= maxn then
            Break;
      end;
  finally
    FLock.Leave;
  end;

  OutData.WriteInt64(total);
  OutData.WriteInteger(list.Count);
  for i := 0 to list.Count - 1 do
    begin
      r := list[i];
      OutData.WriteInt64(r.Seq);
      OutData.WriteString(r.Time_);
      OutData.WriteString(r.Level);
      OutData.WriteString(r.Source);
      OutData.WriteString(r.Msg);
    end;
  list.Free;
end;

procedure TFormLogHubServer.DoStats(InData, OutData: TDFE);
var
  errs, warns: Integer;
  i: Integer;
begin
  errs := 0;
  warns := 0;
  FLock.Enter;
  try
    for i := 0 to FLogs.Count - 1 do
      begin
        if FLogs[i].Level = '错误' then
            Inc(errs)
        else if FLogs[i].Level = '警告' then
            Inc(warns);
      end;
    OutData.WriteInt64(FSeq);
    OutData.WriteInteger(errs);
    OutData.WriteInteger(warns);
    OutData.WriteInteger(FBatchNo);
  finally
    FLock.Leave;
  end;
end;

end.
