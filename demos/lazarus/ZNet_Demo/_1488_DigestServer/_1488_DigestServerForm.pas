{$mode delphi}{$H+}
unit _1488_DigestServerForm;

{ 1488 - digest station server.  Partner: 1489.

  What this program is for: a client walks a directory, hashes every file in
  parallel blocks and publishes the resulting manifest. From then on any
  machine can ask "is this tree still the same one?" and get an answer without
  shipping the bytes. The server holds the reference copy; it never hashes.

  Transport is c4-vm (TC40_NoAuth_VM_Service), one stream command 'Digest'.

  Contract with 1489 - request fields, in order:
      kind: Integer
          0 publish - name, root, host, block size, manifest text
          1 list    - (nothing)
          2 verify  - name, manifest text
          3 fetch   - name
          4 drop    - (nothing)
          5 stats   - (nothing)
      then: name, root, host: string; block size: Integer; manifest text: string

  Reply is always the same thirteen fields, in this order:
      code, msg, name, fingerprint, text, files, bytes, blocks,
      version, same, changed, added, removed
  A fixed shape is not cosmetic: in the previous round a client that read one
  field less than the server wrote treated an Integer as a string length and
  printed a garbage holder name for half an hour. }

interface

uses
  SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4.VM,
  Z.UnicodeMixedLib, Z.MemoryStream,
  LCLIntf, LCLType, SyncObjs, Math, Generics.Collections,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1488_DigestCore, _1400_Kit, _1440_Page;

const
  CDefault_Port = 10440;
  CStore_Sub    = '_1488_DigestServer_store';
  CIndex_File   = 'index.txt';

type
  { * One published manifest. Text is kept verbatim so a verify compares against
      exactly what the publisher saw, not against a re-serialised approximation. }
  TDigest_Rec = class
    Name: string;
    Root: string;
    Host: string;
    Fingerprint: string;
    Text: string;
    Block_Size: Integer;
    Files: Int64;
    Bytes: Int64;
    Blocks: Int64;
    Version: Integer;
    Stamp: TDateTime;
  end;

  TFormDigestServer = class(TForm)
    FEd_Host: TEdit;
    FEd_Port: TEdit;
    FBtn_Start: TButton;
    FBtn_Stop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FBtn_Drop: TButton;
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
    FCard1Ctl10: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FStore_ViewBox: TPaintBox;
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure Btn_Start_Click(Sender: TObject);
    procedure Btn_Stop_Click(Sender: TObject);
    procedure Btn_Drop_Click(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FStore_View: TRowList;
    FLog_Path: string;
    FStore_Dir: string;

    FVM: TC40_NoAuth_VM_Service;
    FRunning: Boolean;
    FStarted_At: TDateTime;

    FLock: TCriticalSection;
    FStore: TObjectDictionary<string, TDigest_Rec>;

    FPublishes: Integer;
    FVerifies: Integer;
    FMatches: Integer;
    FMismatches: Integer;
    FRejects: Integer;
    FShown_Sig: string;
    FLast_Refresh: TDateTime;
    { Unattended acceptance run: start the service by itself, screenshot itself
      once the clients had time to publish, then close. No human at the mouse. }
    FAuto: Boolean;
    FAuto_Start_At: TDateTime;
    FAuto_Shot: string;
    FAuto_Shot_At: TDateTime;
    FAuto_Quit: Boolean;
    FShot_Done: Boolean;
    FLog_File: string;

    procedure Post(const S: string);
    procedure Post_To_File(const S: string);
    function Safe_Name(const S: string): string;
    function Store_Path(const AName: string): string;
    procedure Save_Index;
    procedure Load_Index;
    procedure Reply(OutData: TDFE; ACode: Integer; const AMsg, AName, AFP, AText: string;
      AFiles, ABytes, ABlocks: Int64; AVersion, ASame, AChanged, AAdded, ARemoved: Integer);
    procedure cmd_Digest(Sender: TPeerIO; InData, OutData: TDFE);
    procedure Do_Publish(InData: TDFE; OutData: TDFE);
    procedure Do_Verify(InData: TDFE; OutData: TDFE);
    procedure Do_List(OutData: TDFE);
    procedure Do_Fetch(InData: TDFE; OutData: TDFE);
    procedure Do_Drop(OutData: TDFE);
    procedure Do_Stats(OutData: TDFE);
    procedure Refresh_Board(AForce: Boolean);
    procedure Timer_Tick(Sender: TObject);
    function Get_Switch(const Key: string): string;
    procedure Take_Shot(const APath: string);
    procedure Auto_Shot_And_Quit;
  public
    property Store_Dir: string read FStore_Dir;
  end;

var
  FormDigestServer: TFormDigestServer;

implementation

{ FPC has no System.IOUtils and no string helpers: these four routines are the
  whole substitute. Everything stays UTF-8 so a manifest written here is still
  readable by the Delphi side of the same demo. }
procedure AppendLineUtf8(const Fn, S: string);
var
  fs: TFileStream;
  buf: TBytes;
begin
  if FileExists(Fn) then
      fs := TFileStream.Create(Fn, fmOpenReadWrite or fmShareDenyNone)
  else
      fs := TFileStream.Create(Fn, fmCreate);
  try
    fs.Seek(0, soEnd);
    buf := TEncoding.UTF8.GetBytes(S + sLineBreak);
    if Length(buf) > 0 then
        fs.WriteBuffer(buf[0], Length(buf));
  finally
    FreeAndNil(fs);
  end;
end;

procedure WriteAllTextU8(const Fn, S: string);
var
  fs: TFileStream;
  buf: TBytes;
begin
  buf := TEncoding.UTF8.GetBytes(S);
  fs := TFileStream.Create(Fn, fmCreate);
  try
    if Length(buf) > 0 then
        fs.WriteBuffer(buf[0], Length(buf));
  finally
    FreeAndNil(fs);
  end;
end;

function ReadAllTextU8(const Fn: string): string;
var
  fs: TFileStream;
  buf: TBytes;
begin
  Result := '';
  if not FileExists(Fn) then
      Exit;
  fs := TFileStream.Create(Fn, fmOpenRead or fmShareDenyNone);
  try
    SetLength(buf, fs.Size);
    if Length(buf) > 0 then
        fs.ReadBuffer(buf[0], Length(buf));
  finally
    FreeAndNil(fs);
  end;
  Result := TEncoding.UTF8.GetString(buf);
end;

{ One separator, no quoting: the index lines are written by this demo and never
  contain the separator inside a field. }
function SplitStr(const S: string; Sep: Char): TArray<string>;
var
  i, n: Integer;
  cur: string;
begin
  SetLength(Result, 0);
  cur := '';
  for i := 1 to Length(S) do
    if S[i] = Sep then
      begin
        n := Length(Result);
        SetLength(Result, n + 1);
        Result[n] := cur;
        cur := '';
      end
    else
      cur := cur + S[i];
  n := Length(Result);
  SetLength(Result, n + 1);
  Result[n] := cur;
end;
{$R *.lfm}

{ ------------------------------------------------------------------ helpers }

procedure TFormDigestServer.Post(const S: string);
begin
  FLog.Post(S);
  Post_To_File(S);
end;

procedure TFormDigestServer.Post_To_File(const S: string);
var
  fn: string;
begin
  try
    fn := FLog_Path;
    if fn = '' then
        fn := ExeSideFile('_log.txt');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S + sLineBreak);
  except
    { Logging must never take the service down. }
  end;
end;

function TFormDigestServer.Safe_Name(const S: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
    begin
      c := S[i];
      if CharInSet(c, ['a' .. 'z', 'A' .. 'Z', '0' .. '9', '_', '-']) then
          Result := Result + c
      else
          Result := Result + '_';
    end;
  if Result = '' then
      Result := '_noname';
end;

function TFormDigestServer.Store_Path(const AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(FStore_Dir) + Safe_Name(AName) + '.man';
end;

procedure TFormDigestServer.Save_Index;
var
  sl: TStringList;
  rec: TDigest_Rec;
  fn, tmp: string;
begin
  sl := TStringList.Create;
  try
    sl.Add('# 1488 digest store index, one record per line');
    FLock.Enter;
    try
      for rec in FStore.Values do
          sl.Add(Format('%s|%s|%s|%d|%d|%d|%d|%s|%.6f|%d',
            [rec.Name, rec.Root, rec.Host, rec.Block_Size, rec.Files, rec.Bytes, rec.Blocks,
            rec.Fingerprint, rec.Stamp, rec.Version]));
    finally
      FLock.Leave;
    end;
    fn := IncludeTrailingPathDelimiter(FStore_Dir) + CIndex_File;
    tmp := fn + '.tmp';
    WriteAllTextU8(tmp, sl.Text);
    { Write-then-rename: a crash in the middle leaves the old index intact. }
    if FileExists(fn) then
        DeleteFile(fn);
    RenameFile(tmp, fn);
  finally
    sl.Free;
  end;
end;

procedure TFormDigestServer.Load_Index;
var
  sl: TStringList;
  fn: string;
  i: Integer;
  f: TArray<string>;
  rec: TDigest_Rec;
  man: string;
begin
  fn := IncludeTrailingPathDelimiter(FStore_Dir) + CIndex_File;
  if not FileExists(fn) then
      Exit;
  sl := TStringList.Create;
  try
    sl.Text := ReadAllTextU8(fn);
    for i := 0 to sl.Count - 1 do
      begin
        if (Trim(sl[i]) = '') or (Copy(Trim(sl[i]), 1, 1) = '#') then
            Continue;
        f := SplitStr(Trim(sl[i]), '|');
        if Length(f) < 10 then
            Continue;
        rec := TDigest_Rec.Create;
        rec.Name := f[0];
        rec.Root := f[1];
        rec.Host := f[2];
        rec.Block_Size := StrToIntDef(f[3], 65536);
        rec.Files := StrToInt64Def(f[4], 0);
        rec.Bytes := StrToInt64Def(f[5], 0);
        rec.Blocks := StrToInt64Def(f[6], 0);
        rec.Fingerprint := f[7];
        rec.Stamp := StrToFloatDef(f[8], Now);
        rec.Version := StrToIntDef(f[9], 1);
        man := Store_Path(rec.Name);
        if FileExists(man) then
            rec.Text := ReadAllTextU8(man);
        FStore.AddOrSetValue(rec.Name, rec);
      end;
  finally
    sl.Free;
  end;
  if FStore.Count > 0 then
      Post(Format('restored %d manifest(s) from %s', [FStore.Count, FStore_Dir]));
end;

{ ------------------------------------------------------------------- reply }

procedure TFormDigestServer.Reply(OutData: TDFE; ACode: Integer;
  const AMsg, AName, AFP, AText: string;
  AFiles, ABytes, ABlocks: Int64; AVersion, ASame, AChanged, AAdded, ARemoved: Integer);
begin
  OutData.WriteInteger(ACode);
  OutData.WriteString(AMsg);
  OutData.WriteString(AName);
  OutData.WriteString(AFP);
  OutData.WriteString(AText);
  OutData.WriteInt64(AFiles);
  OutData.WriteInt64(ABytes);
  OutData.WriteInt64(ABlocks);
  OutData.WriteInteger(AVersion);
  OutData.WriteInteger(ASame);
  OutData.WriteInteger(AChanged);
  OutData.WriteInteger(AAdded);
  OutData.WriteInteger(ARemoved);
end;

procedure TFormDigestServer.cmd_Digest(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  try
    case kind of
      0: Do_Publish(InData, OutData);
      1: Do_List(OutData);
      2: Do_Verify(InData, OutData);
      3: Do_Fetch(InData, OutData);
      4: Do_Drop(OutData);
      5: Do_Stats(OutData);
    else
      Inc(FRejects);
      Reply(OutData, 9, 'unknown kind ' + IntToStr(kind), '', '', '', 0, 0, 0, 0, 0, 0, 0, 0);
      Post(Format('rejected request: unknown kind %d', [kind]));
    end;
  except
    on e: Exception do
      begin
        Inc(FRejects);
        Reply(OutData, 9, 'server error: ' + e.Message, '', '', '', 0, 0, 0, 0, 0, 0, 0, 0);
        Post('handler error: ' + e.Message);
      end;
  end;
end;

procedure TFormDigestServer.Do_Publish(InData: TDFE; OutData: TDFE);
var
  nm, root, host, text: string;
  block: Integer;
  rec: TDigest_Rec;
  man: TDigest_Manifest;
  ver: Integer;
begin
  nm := InData.R.ReadString;
  root := InData.R.ReadString;
  host := InData.R.ReadString;
  block := InData.R.ReadInteger;
  text := InData.R.ReadString;

  if (Trim(nm) = '') or (Trim(text) = '') then
    begin
      Inc(FRejects);
      Reply(OutData, 2, 'name and manifest are required', nm, '', '', 0, 0, 0, 0, 0, 0, 0, 0);
      Post('publish refused: empty name or empty manifest');
      Exit;
    end;

  man := Manifest_From_Text(text);
  try
    FLock.Enter;
    try
      if FStore.TryGetValue(nm, rec) then
          { Republishing replaces the reference deliberately: the newest full
            scan is what "now" means, and the version records how often it
            moved. doOwnsValues frees the previous record for us. }
          ver := rec.Version + 1
      else
          ver := 1;

      rec := TDigest_Rec.Create;
      rec.Name := nm;
      rec.Root := root;
      rec.Host := host;
      rec.Block_Size := block;
      rec.Text := text;
      rec.Fingerprint := man.Fingerprint;
      rec.Files := man.Count;
      rec.Bytes := man.Total_Bytes;
      rec.Blocks := man.Total_Blocks;
      rec.Stamp := Now;
      rec.Version := ver;
      FStore.AddOrSetValue(nm, rec);
      Inc(FPublishes);
    finally
      FLock.Leave;
    end;

    try
      WriteAllTextU8(Store_Path(nm), text);
      Save_Index;
    except
      on e: Exception do
          Post('store write failed: ' + e.Message);
    end;

    Reply(OutData, 1, Format('stored v%d: %d files, %d blocks, %s',
      [ver, man.Count, man.Total_Blocks, man.Fingerprint]), nm, man.Fingerprint, '',
      man.Count, man.Total_Bytes, man.Total_Blocks, ver, 0, 0, 0, 0);
    Post(Format('publish "%s" from %s: %d files, %d bytes, %d blocks, fp %s (v%d)',
      [nm, host, man.Count, man.Total_Bytes, man.Total_Blocks, man.Fingerprint, ver]));
  finally
    man.Free;
  end;
end;

procedure TFormDigestServer.Do_Verify(InData: TDFE; OutData: TDFE);
var
  nm, text, stored, fp: string;
  rec: TDigest_Rec;
  ref_man, cur_man: TDigest_Manifest;
  diff: TDiff_Report;
  ver: Integer;
begin
  { Verify carries the same five fields as publish, in the same order. Reading
    only (name, text) made the "text" the root path, so the compare saw an
    empty manifest and reported every file as removed. }
  nm := InData.R.ReadString;
  InData.R.ReadString;          // root, unused on verify
  InData.R.ReadString;          // host, unused on verify
  InData.R.ReadInteger;         // block size, unused on verify
  text := InData.R.ReadString;

  FLock.Enter;
  try
    if not FStore.TryGetValue(nm, rec) then
      begin
        Inc(FRejects);
        Reply(OutData, 3, 'no such manifest: ' + nm, nm, '', '', 0, 0, 0, 0, 0, 0, 0, 0);
        Post(Format('verify "%s" refused: not published yet', [nm]));
        Exit;
      end;
    { Copy the fields out inside the lock: the record may be replaced by a new
      publish while this compare is running. }
    stored := rec.Text;
    fp := rec.Fingerprint;
    ver := rec.Version;
  finally
    FLock.Leave;
  end;

  ref_man := Manifest_From_Text(stored);
  try
    cur_man := Manifest_From_Text(text);
    try
      diff := Compare_Manifests(ref_man, cur_man);
      Inc(FVerifies);
      if (diff.Changed + diff.Added + diff.Removed) = 0 then
        begin
          Inc(FMatches);
          Reply(OutData, 1, Format('identical: %d files all match', [diff.Same]),
            nm, fp, '', diff.Same, 0, 0, ver, diff.Same, 0, 0, 0);
          Post(Format('verify "%s": identical, %d files', [nm, diff.Same]));
        end
      else
        begin
          Inc(FMismatches);
          Reply(OutData, 4, Format('drift: same %d, changed %d, added %d, removed %d',
            [diff.Same, diff.Changed, diff.Added, diff.Removed]),
            nm, fp, '', diff.Same, 0, 0, ver,
            diff.Same, diff.Changed, diff.Added, diff.Removed);
          Post(Format('verify "%s": same %d, changed %d, added %d, removed %d, first change "%s"',
            [nm, diff.Same, diff.Changed, diff.Added, diff.Removed, diff.First_Changed]));
        end;
    finally
      cur_man.Free;
    end;
  finally
    ref_man.Free;
  end;
end;

procedure TFormDigestServer.Do_List(OutData: TDFE);
var
  sl: TStringList;
  rec: TDigest_Rec;
  n: Integer;
begin
  sl := TStringList.Create;
  try
    FLock.Enter;
    try
      n := FStore.Count;
      for rec in FStore.Values do
          sl.Add(Format('%s|%d|%d|%d|%s|v%d',
            [rec.Name, rec.Files, rec.Bytes, rec.Blocks, rec.Fingerprint, rec.Version]));
    finally
      FLock.Leave;
    end;
    sl.Sort;
    Reply(OutData, 1, sl.Text, '', '', '', n, 0, 0, 0, 0, 0, 0, 0);
  finally
    sl.Free;
  end;
end;

procedure TFormDigestServer.Do_Fetch(InData: TDFE; OutData: TDFE);
var
  nm: string;
  rec: TDigest_Rec;
begin
  nm := InData.R.ReadString;
  FLock.Enter;
  try
    if not FStore.TryGetValue(nm, rec) then
      begin
        Inc(FRejects);
        Reply(OutData, 3, 'no such manifest: ' + nm, nm, '', '', 0, 0, 0, 0, 0, 0, 0, 0);
        Exit;
      end;
    Reply(OutData, 1, 'ok', nm, rec.Fingerprint, rec.Text,
      rec.Files, rec.Bytes, rec.Blocks, rec.Version, 0, 0, 0, 0);
  finally
    FLock.Leave;
  end;
end;

procedure TFormDigestServer.Do_Drop(OutData: TDFE);
var
  n: Integer;
  rec: TDigest_Rec;
begin
  FLock.Enter;
  try
    n := FStore.Count;
    for rec in FStore.Values do
        DeleteFile(Store_Path(rec.Name));
    FStore.Clear;
    Save_Index;
  finally
    FLock.Leave;
  end;
  Reply(OutData, 1, Format('dropped %d', [n]), '', '', '', 0, 0, 0, 0, 0, 0, 0, 0);
  Post(Format('dropped %d manifest(s)', [n]));
end;

procedure TFormDigestServer.Do_Stats(OutData: TDFE);
var
  up, n: Int64;
begin
  up := SecondsBetween(Now, FStarted_At);
  n := FStore.Count;
  Reply(OutData, 1, Format('publish %d, verify %d, match %d, drift %d, reject %d, stored %d, up %ds',
    [FPublishes, FVerifies, FMatches, FMismatches, FRejects, n, up]),
    '', '', '', n, 0, 0, 0, 0, 0, 0, 0);
end;

{ ---------------------------------------------------------------------- ui }

procedure TFormDigestServer.FormCreate(Sender: TObject);
var
  timer: TTimer;
  s: string;
  after_s: Integer;
begin
  FStore_Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CStore_Sub;
  ForceDirectories(FStore_Dir);
  FLog_Path := ExeSideFile('_log.txt');
  FLock := TCriticalSection.Create;
  FStore := TObjectDictionary<string, TDigest_Rec>.Create([doOwnsValues]);
  FLog := TLogPump.Create(FLogMemo);
  FStore_View := TRowList.CreateOn(FStore_ViewBox, '还没有客户端发布过清单', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  Load_Index;
  Refresh_Board(True);
  timer := TTimer.Create(Self);
  timer.Interval := 200;
  timer.OnTimer := Timer_Tick;
  timer.Enabled := True;
  Post('ready: press 启动服务, then point 1489 at this port');
  { Unattended switches last, after every control exists. }
  s := Get_Switch('host');
  if s <> '' then
      FEd_Host.Text := s;
  s := Get_Switch('port');
  if s <> '' then
      FEd_Port.Text := s;
  FAuto_Shot := Get_Switch('shot');
  FAuto_Quit := Get_Switch('quit') = '1';
  if (Get_Switch('auto') = '1') or (FAuto_Shot <> '') then
    begin
      FAuto := True;
  after_s := StrToIntDef(Get_Switch('after'), 14);
  FAuto_Start_At := IncMilliSecond(Now, 800);
  FAuto_Shot_At := IncSecond(Now, after_s);
  FLog_File := ExeSideFile('_auto.log');
  Post(Format('unattended: start in 0.8 s, screenshot in %d s', [after_s]));
  end;

end;

procedure TFormDigestServer.FormDestroy(Sender: TObject);
begin
  if FRunning then
      Btn_Stop_Click(nil);
  Save_Index;
  FStore.Free;
  FLock.Free;
end;


procedure TFormDigestServer.Btn_Start_Click(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
      Exit;
  port := StrToIntDef(Trim(FEd_Port.Text), CDefault_Port);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  FVM := TC40_NoAuth_VM_Service.Create('');
  FVM.DTNoAuth.RecvTunnel.RegisterStream('Digest').OnExecute := cmd_Digest;
  FVM.DTNoAuth.RecvTunnel.SyncOnResult := True;
  FVM.DTNoAuth.SendTunnel.SyncOnResult := True;

  try
    FVM.StartService(Trim(FEd_Host.Text), IntToStr(port), '');
  except
    on e: Exception do
      begin
        FState.Caption := '启动失败：' + e.Message;
        FState.Font.Color := clBad;
        Post('start failed: ' + e.Message);
        DisposeObject(FVM);
        FVM := nil;
        Exit;
      end;
  end;

  FRunning := True;
  FStarted_At := Now;
  FBtn_Start.Enabled := False;
  FBtn_Stop.Enabled := True;
  FLamp.Brush.Color := clOk;
  FLamp.Pen.Color := clOk;
  FState.Caption := Format('运行中 %s:%d', [Trim(FEd_Host.Text), port]);
  FState.Font.Color := clOk;
  Post(Format('VM service up on %s:%d, command "Digest" registered',
    [Trim(FEd_Host.Text), port]));
end;

procedure TFormDigestServer.Btn_Stop_Click(Sender: TObject);
begin
  if not FRunning then
      Exit;
  Save_Index;
  if FVM <> nil then
    begin
      FVM.StopService;
      DisposeObject(FVM);
      FVM := nil;
    end;
  FRunning := False;
  FBtn_Start.Enabled := True;
  FBtn_Stop.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  Post('service stopped, index saved');
end;

procedure TFormDigestServer.Btn_Drop_Click(Sender: TObject);
var
  n: Integer;
  rec: TDigest_Rec;
begin
  FLock.Enter;
  try
    n := FStore.Count;
    for rec in FStore.Values do
        DeleteFile(Store_Path(rec.Name));
    FStore.Clear;
    Save_Index;
  finally
    FLock.Leave;
  end;
  Post(Format('cleared %d manifest(s) from the store', [n]));
  Refresh_Board(True);
end;

procedure TFormDigestServer.Refresh_Board(AForce: Boolean);
var
  sig, s, nm: string;
  rows: TArray<TRowItem>;
  i: Integer;
  rec: TDigest_Rec;
  names: TStringList;
begin
  names := TStringList.Create;
  sig := '';
  FLock.Enter;
  try
    for rec in FStore.Values do
      begin
        names.AddObject(rec.Name, rec);
        sig := sig + rec.Name + '#' + IntToStr(rec.Version) + '#' + rec.Fingerprint + ';';
      end;
  finally
    FLock.Leave;
  end;
  try
    if (not AForce) and (sig = FShown_Sig) then
      begin
        { Counters must still move when the stored rows do not: two verifies in
          a row leave Name#Version#Fingerprint untouched, and the board used to
          freeze at whatever the last publish left behind. }
        FStatVals[0].Caption := IntToStr(FPublishes);
        FStatVals[1].Caption := IntToStr(FVerifies);
        FStatVals[2].Caption := IntToStr(FMatches);
        FStatVals[3].Caption := IntToStr(FMismatches);
        if FRunning then
            FStatVals[4].Caption := Format('%d 秒', [SecondsBetween(Now, FStarted_At)]);
        Exit;
      end;
    FShown_Sig := sig;

    names.Sort;
    SetLength(rows, names.Count);
    for i := 0 to names.Count - 1 do
      begin
        nm := names[i];
        rec := TDigest_Rec(names.Objects[i]);
        s := nm;
        while Length(s) < 14 do
            s := s + ' ';
        s := s + Format('  %5d 文件  %12d 字节  块 %6d  fp %s  v%d  %s',
          [rec.Files, rec.Bytes, rec.Blocks, rec.Fingerprint, rec.Version, rec.Host]);
        rows[i].Text := s;
        rows[i].Color := clInk;
        rows[i].Bold := False;
      end;
    if Length(rows) = 0 then
      begin
        SetLength(rows, 1);
        rows[0].Text := '还没有客户端发布过清单';
        rows[0].Color := clInkFaint;
        rows[0].Bold := False;
      end;
    FStore_View.SetRows(rows);

    FStatVals[0].Caption := IntToStr(FPublishes);
    FStatVals[1].Caption := IntToStr(FVerifies);
    FStatVals[2].Caption := IntToStr(FMatches);
    FStatVals[3].Caption := IntToStr(FMismatches);
    if FRunning then
        FStatVals[4].Caption := Format('%d 秒', [SecondsBetween(Now, FStarted_At)])
    else
        FStatVals[4].Caption := '－';
  finally
    names.Free;
  end;
end;

procedure TFormDigestServer.Timer_Tick(Sender: TObject);
begin
  if (FVM <> nil) and FRunning then
      FVM.Progress;
  FLog.Drain;
  if MilliSecondsBetween(Now, FLast_Refresh) > 400 then
    begin
      FLast_Refresh := Now;
      Refresh_Board(False);
      if FRunning then
          FBadge.Caption := '服务在 0.0.0.0:' + FEd_Port.Text
      else
          FBadge.Caption := '未启动';
    end;

  if not FAuto then
      Exit;
  if (not FRunning) and (Now >= FAuto_Start_At) then
    begin
      Btn_Start_Click(nil);
      Post('unattended mode: service started on its own');
    end;
  if (FAuto_Shot <> '') and (not FShot_Done) and (Now >= FAuto_Shot_At) then
    begin
      FShot_Done := True;
      Auto_Shot_And_Quit;
    end;
end;

{ ------------------------------------------------------------------ switches }

function TFormDigestServer.Get_Switch(const Key: string): string;
var
  i: Integer;
  s, head: string;
begin
  Result := '';
  head := '/' + LowerCase(Key) + '=';
  for i := 1 to ParamCount do
    begin
      s := ParamStr(i);
      if LowerCase(Copy(s, 1, Length(head))) = head then
          Exit(Copy(s, Length(head) + 1, MaxInt));
    end;
end;

procedure TFormDigestServer.Take_Shot(const APath: string);
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(Width, Height);
    BitBlt(bmp.Canvas.Handle, 0, 0, Width, Height, Canvas.Handle, 0, 0, SRCCOPY);
    ForceDirectories(ExtractFileDir(APath));
    bmp.SaveToFile(APath);
    Post('screenshot saved: ' + APath);
  finally
    bmp.Free;
  end;
end;

procedure TFormDigestServer.Auto_Shot_And_Quit;
begin
  if FAuto_Shot <> '' then
    begin
      try
        Take_Shot(FAuto_Shot);
      except
        on e: Exception do
            Post('screenshot failed: ' + e.Message);
      end;
    end;
  if FAuto_Quit then
    begin
      { Flush the manifest index before the process disappears, otherwise a
        restart would silently come back with an empty reference library. }
      Save_Index;
      Post('unattended run finished, closing');
      Application.Terminate;
    end;
end;

end.