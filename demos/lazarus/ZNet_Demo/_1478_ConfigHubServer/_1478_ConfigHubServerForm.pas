{$mode delphi}{$H+}
unit _1478_ConfigHubServerForm;

{ 1478 - server side of the config-hub pair.

  Every pair before this one moved *content*: files, chunks, log lines. This one
  moves a *state*: a set of key/value pairs that the whole fleet is supposed to
  read. The interesting part is not the transfer, it is the fact that every
  publish is kept as a full snapshot block, so "put it back the way it was" is
  a first-class operation and a restart lands on the last published state - not
  on whatever half-edited table happened to be in memory.

  Contract with 1479 (one command, five request kinds, first field is the kind):

    0 get       - current version, note, time, all pairs
    1 publish   - note + the whole table; answers the new version
    2 history   - every snapshot: version, time, note, key count, bytes
    3 rollback  - version to restore; writes a NEW version whose content is the
                  old one (history is never rewritten - that is how real config
                  centres behave)
    4 ping      - version only, for the viewer's cheap subscription poll }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2, Z.ZDB2.Thread.LiteData, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TCfgVer = record
    Ver: Integer;
    Time_: string;
    Note: string;
    Keys: Integer;
    Bytes: Int64;
  end;

  TFormConfigHubServer = class(TForm)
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
    FHistViewBox: TPaintBox;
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
    FStatCap5: TLabel;
    FStatVal5: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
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
    FHistView: TRowList;
    FLock: TCriticalSection;
    FKv: TStringList;
    FHistList: TList<TCfgVer>;
    FVer: Integer;
    FPublishN: Integer;
    FStoreBytes: Int64;
    FCurNote: string;
    FCurTime: string;
    FLastBoard: Cardinal;
    FShownVer: Integer;
    FGetNames: TStringList;
    FGetBuf: TMS64;
    FGetOK: Boolean;

    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure cmd_CfgHub(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoGet(OutData: TDFE);
    procedure DoPublishCmd(InData, OutData: TDFE);
    procedure DoHistory(OutData: TDFE);
    procedure DoRollback(InData, OutData: TDFE);
    procedure DoPing(OutData: TDFE);
    function BuildBody(const note_: string; ver_: Integer; src: TStringList): string;
    function Publish(const note_: string; src: TStringList): Integer;
    function ReadBlock(const nm: string; dst: TStringList; out note_, time_: string;
      out ver_: Integer): Boolean;
    procedure LoadFromStore;
    procedure DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
      var Aborted: Boolean);
    procedure DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
      Fragment: TMS64; Data_Pos: Int64);
    procedure DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
    procedure RefreshBoard(force_: Boolean);
    procedure FormClose_(Sender: TObject; var Action: TCloseAction);
    function BlockName(ver_: Integer): string;
  end;

var
  FormConfigHubServer: TFormConfigHubServer;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10390;
  CRoot = '_1478_ConfigHubServer_store';
  CMaxPairs = 500;

{ ---- small helpers ------------------------------------------------------ }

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

function TBytesOf(const s: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(s);
end;

function TFormConfigHubServer.BlockName(ver_: Integer): string;
begin
  Result := Format('cfg-v%.4d', [ver_]);
end;

{ ---- life --------------------------------------------------------------- }

procedure TFormConfigHubServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  FKv := TStringList.Create;
  FKv.NameValueSeparator := '=';
  FHistList := TList<TCfgVer>.Create;
  FLock := TCriticalSection.Create;
  FGetNames := TStringList.Create;
  FVer := 0;
  FPublishN := 0;
  FShownVer := -1;
  FCurNote := '还没有发布过';
  FCurTime := '';
  OnClose := FormClose_;
  FLog := TLogPump.Create(FLogMemo);
  FBoard := TRowList.CreateOn(FBoardBox, '还没有配置：等 1479 发布第一版', 26);
  FHistView := TRowList.CreateOn(FHistViewBox, '还没有历史版本', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);
end;

procedure TFormConfigHubServer.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
  FreeAndNil(FGetBuf);
  FLock.Free;
  FHistList.Free;
  FKv.Free;
  FGetNames.Free;
end;


procedure TFormConfigHubServer.BtnStartClick(Sender: TObject);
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
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('CfgHub').OnExecute := cmd_CfgHub;
      FLog.Post('命令通道已开放：CfgHub（kind 0 取配置 / 1 发布 / 2 历史 / 3 回滚 / 4 探版本）');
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

procedure TFormConfigHubServer.FormClose_(Sender: TObject; var Action: TCloseAction);
begin
  { Each publish already wrote and flushed its own block, so closing the window
    has nothing to save - but stopping the host is still the polite thing. }
  if FHost.Running then
    begin
      FHost.Stop;
      FSvc := nil;
    end;
end;

procedure TFormConfigHubServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
      Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止；已发布的版本都在库里');
  RefreshBoard(True);
end;

procedure TFormConfigHubServer.HostLog(const S: string);
begin
  FLog.Post(S);
end;

{ ---- store -------------------------------------------------------------- }

{ A snapshot block is plain UTF-8 text:

    note=<what the publisher said>
    ver=<n>
    key=value
    key=value

  The note may contain '=', so it is parsed by prefix, not by splitting. Keys
  may not contain '='; values may. }
function TFormConfigHubServer.BuildBody(const note_: string; ver_: Integer;
  src: TStringList): string;
var
  i: Integer;
begin
  Result := 'note=' + note_ + #13#10 + 'ver=' + IntToStr(ver_) + #13#10;
  for i := 0 to src.Count - 1 do
      Result := Result + src[i] + #13#10;
end;

function TFormConfigHubServer.Publish(const note_: string; src: TStringList): Integer;
var
  body: string;
  b8: TBytes;
  ms: TMS64;
  nm: string;
  v: TCfgVer;
  i: Integer;
  newNode: TCfgVer;
begin
  Result := 0;
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
    begin
      FLog.Post('发布失败：FS3_Lite 是空的');
      Exit;
    end;

  FLock.Enter;
  try
    Inc(FVer);
    Result := FVer;
    FKv.Assign(src);
    FCurNote := note_;
    FCurTime := FormatDateTime('hh:nn:ss.zzz', Now);

    body := BuildBody(note_, FVer, FKv);
    nm := BlockName(FVer);

    newNode.Ver := FVer;
    newNode.Time_ := FCurTime;
    newNode.Note := note_;
    newNode.Keys := FKv.Count;
    newNode.Bytes := Length(TEncoding.UTF8.GetBytes(body));

    ms := TMS64.Create;
    try
      b8 := TBytesOf(body);
      if Length(b8) > 0 then
          ms.Write(b8[0], Length(b8));
      try
        FSvc.FS3_Lite.Sync_Post_Data(ms, False, nm, Now, 0);
        { Same lesson as 1476: a block still in the ZDB2 write-back cache is
          gone with the process, and this pair promises a restart keeps state. }
        FSvc.FS3_Lite.Flush;
        FStoreBytes := FSvc.FS3_Lite.Database_Size;
        FHistList.Add(newNode);
        Inc(FPublishN);
        FLog.Post(Format('发布 %s：%d 个键，%d 字节（%s）',
          [nm, newNode.Keys, newNode.Bytes, note_]));
      except
        on E: Exception do
          begin
            Dec(FVer);
            FLog.Post('发布失败 ' + nm + '：' + E.ClassName + ' ' + E.Message);
            Result := 0;
          end;
      end;
    finally
      DisposeObject(ms);
    end;
  finally
    FLock.Leave;
  end;
  RefreshBoard(True);
end;

procedure TFormConfigHubServer.DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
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
  { 'cfg-v' is five characters; asking for six never matches and the hub
    comes up empty on a store that is full of versions. }
  if Copy(nm, 1, 5) = 'cfg-v' then
      FGetNames.Add(nm);
end;

procedure TFormConfigHubServer.DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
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
  if Data_Pos + Fragment.Size > FGetBuf.Size then
      FGetBuf.Size := Data_Pos + Fragment.Size;
  FGetBuf.Position := Data_Pos;
  Fragment.Position := 0;
  FGetBuf.CopyFrom(Fragment, Fragment.Size);
end;

procedure TFormConfigHubServer.DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
begin
  if not Successed then
      FGetOK := False;
end;

{ Read one snapshot back. The first two lines are the header, the rest are
  key=value pairs; the split is done by hand for the same reason as in 1476
  (TStringList.Text treats a bare CR as a break on this RTL). }
function TFormConfigHubServer.ReadBlock(const nm: string; dst: TStringList;
  out note_, time_: string; out ver_: Integer): Boolean;
var
  fi: TZDB2_FS3_FileInfo;
  raw: string;
  b8: TBytes;
  i, start: Integer;
  ln, rest: string;
  keys: Integer;
begin
  Result := False;
  note_ := '';
  time_ := '';
  ver_ := 0;
  dst.Clear;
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
      Exit;
  if FGetBuf.Size <= 0 then
      Exit;
  SetLength(b8, FGetBuf.Size);
  FGetBuf.Position := 0;
  FGetBuf.Read(b8[0], FGetBuf.Size);
  raw := TEncoding.UTF8.GetString(b8);

  keys := 0;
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
                  if Copy(ln, 1, 5) = 'note=' then
                      note_ := Copy(ln, 6, MaxInt)
                  else if Copy(ln, 1, 4) = 'ver=' then
                      ver_ := StrToIntDef(Copy(ln, 5, MaxInt), 0)
                  else if Pos('=', ln) > 1 then
                    begin
                      rest := ln;
                      dst.Add(rest);
                      Inc(keys);
                    end;
                end;
            end;
        end;
      Inc(i);
    end;
  if ver_ = 0 then
      ver_ := StrToIntDef(Copy(nm, 6, MaxInt), 0);
  time_ := FormatDateTime('hh:nn:ss', fi.Time_);
  Result := True;
end;

{ On start: list every cfg-v block, read each one back and rebuild both the
  history list and the live table from the highest version. }
procedure TFormConfigHubServer.LoadFromStore;
var
  i, v, k: Integer;
  nm, note_, time_: string;
  tmp: TStringList;
  rec: TCfgVer;
  last: Integer;
  lastNote: string;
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
      FLog.Post('库里还没有配置版本，从 v0 开始');
      Exit;
    end;

  tmp := TStringList.Create;
  tmp.NameValueSeparator := '=';
  last := 0;
  lastNote := '';
  try
    for i := 0 to FGetNames.Count - 1 do
      begin
        nm := FGetNames[i];
        if not ReadBlock(nm, tmp, note_, time_, v) then
            Continue;
        rec.Ver := v;
        rec.Time_ := time_;
        rec.Note := note_;
        rec.Keys := tmp.Count;
        rec.Bytes := Length(TEncoding.UTF8.GetBytes(BuildBody(note_, v, tmp)));
        FHistList.Add(rec);
        FLog.Post(Format('恢复 %s：%d 个键（%s）', [nm, tmp.Count, note_]));
        if v > last then
          begin
            last := v;
            lastNote := note_;
            FKv.Assign(tmp);
          end;
      end;
  finally
    tmp.Free;
  end;

  FVer := last;
  FCurNote := lastNote;
  FCurTime := '';
  FStoreBytes := FSvc.FS3_Lite.Database_Size;
  FLog.Post(Format('从库里恢复 %d 个版本，当前是 v%d（%d 个键）',
    [FHistList.Count, FVer, FKv.Count]));
  RefreshBoard(True);
end;

{ ---- clock -------------------------------------------------------------- }

procedure TFormConfigHubServer.TimerTick(Sender: TObject);
begin
  FLog.Drain;
  if not FHost.Running then
      Exit;
  FHost.Pump;
  if GetTickCount - FLastBoard >= 500 then
      RefreshBoard(False);
end;

procedure TFormConfigHubServer.RefreshBoard(force_: Boolean);
var
  rows: TArray<TRowItem>;
  hrows: TArray<TRowItem>;
  i, n: Integer;
  v: TCfgVer;
  kvCopy: TStringList;
begin
  FLastBoard := GetTickCount;
  FLock.Enter;
  try
    n := FVer;
  finally
    FLock.Leave;
  end;
  if (not force_) and (n = FShownVer) then
      Exit;
  FShownVer := n;

  kvCopy := TStringList.Create;
  kvCopy.NameValueSeparator := '=';
  FLock.Enter;
  try
    kvCopy.Assign(FKv);
    SetLength(hrows, FHistList.Count);
    for i := 0 to FHistList.Count - 1 do
      begin
        v := FHistList[FHistList.Count - 1 - i];
        hrows[i].Text := Format('v%d  %s  %s  %d 键  %d 字节',
          [v.Ver, v.Time_, v.Note, v.Keys, v.Bytes]);
        if i = 0 then
            hrows[i].Bold := True;
        hrows[i].Color := clInk;
      end;
  finally
    FLock.Leave;
  end;

  SetLength(rows, kvCopy.Count);
  for i := 0 to kvCopy.Count - 1 do
    begin
      rows[i].Text := kvCopy[i];
      rows[i].Color := clInk;
    end;
  kvCopy.Free;

  if FBoard <> nil then
      FBoard.SetRows(rows);
  if FHistView <> nil then
      FHistView.SetRows(hrows);

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := 'v' + IntToStr(FVer);
      FStatVals[1].Caption := IntToStr(FKv.Count);
      FStatVals[2].Caption := IntToStr(FHistList.Count);
      FStatVals[3].Caption := IntToStr(FPublishN);
      FStatVals[4].Caption := FmtBytes(FStoreBytes);
    end;
  FBadge.Caption := Format('v%d · %d 个键 · %d 版', [FVer, FKv.Count, FHistList.Count]);
end;

{ ---- commands ----------------------------------------------------------- }

procedure TFormConfigHubServer.cmd_CfgHub(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoGet(OutData);
    1: DoPublishCmd(InData, OutData);
    2: DoHistory(OutData);
    3: DoRollback(InData, OutData);
    4: DoPing(OutData);
  end;
end;

procedure TFormConfigHubServer.DoGet(OutData: TDFE);
var
  i: Integer;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FVer);
    OutData.WriteString(FCurNote);
    OutData.WriteString(FCurTime);
    OutData.WriteInteger(FKv.Count);
    for i := 0 to FKv.Count - 1 do
      begin
        OutData.WriteString(FKv.Names[i]);
        OutData.WriteString(FKv.ValueFromIndex[i]);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormConfigHubServer.DoPublishCmd(InData, OutData: TDFE);
var
  note_: string;
  cnt, i, newVer: Integer;
  src: TStringList;
  k_, v_: string;
begin
  if InData = nil then
      Exit;
  note_ := string(InData.R.ReadString);
  cnt := InData.R.ReadInteger;
  if cnt < 0 then
      cnt := 0;
  if cnt > CMaxPairs then
      cnt := CMaxPairs;
  src := TStringList.Create;
  src.NameValueSeparator := '=';
  try
    for i := 0 to cnt - 1 do
      begin
        if not InData.R.NotEnd then
            Break;
        k_ := string(InData.R.ReadString);
        v_ := string(InData.R.ReadString);
        if (k_ <> '') and (Pos('=', k_) = 0) and (Pos(#9, k_) = 0) and (Pos(#13, k_) = 0)
          and (Pos(#10, k_) = 0) then
            src.Values[k_] := v_;
      end;
    newVer := Publish(note_, src);
    OutData.WriteInteger(newVer);
    OutData.WriteInteger(src.Count);
  finally
    src.Free;
  end;
end;

procedure TFormConfigHubServer.DoHistory(OutData: TDFE);
var
  i: Integer;
  v: TCfgVer;
  cnt: Integer;
begin
  FLock.Enter;
  try
    cnt := FHistList.Count;
    OutData.WriteInteger(cnt);
    for i := 0 to cnt - 1 do
      begin
        v := FHistList[cnt - 1 - i];
        OutData.WriteInteger(v.Ver);
        OutData.WriteString(v.Time_);
        OutData.WriteString(v.Note);
        OutData.WriteInteger(v.Keys);
        OutData.WriteInt64(v.Bytes);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormConfigHubServer.DoRollback(InData, OutData: TDFE);
var
  want, newVer: Integer;
  nm, note_, time_: string;
  src: TStringList;
begin
  if InData = nil then
      Exit;
  want := InData.R.ReadInteger;
  nm := BlockName(want);
  src := TStringList.Create;
  src.NameValueSeparator := '=';
  try
    if not ReadBlock(nm, src, note_, time_, want) then
      begin
        FLog.Post(Format('回滚失败：库里的 %s 读不回来', [nm]));
        OutData.WriteInteger(-1);
        OutData.WriteInteger(0);
        Exit;
      end;
    { A rollback is a publish of the old content under a new version number.
      Nothing is deleted or rewritten - v3 stays in the list after rolling back
      to v1, which is what people expect from a config centre. }
    newVer := Publish(Format('回滚到 v%d', [want]), src);
    OutData.WriteInteger(newVer);
    OutData.WriteInteger(src.Count);
    FLog.Post(Format('回滚到 v%d：已发布为 v%d（%d 个键）', [want, newVer, src.Count]));
  finally
    src.Free;
  end;
end;

procedure TFormConfigHubServer.DoPing(OutData: TDFE);
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FVer);
  finally
    FLock.Leave;
  end;
end;

end.
