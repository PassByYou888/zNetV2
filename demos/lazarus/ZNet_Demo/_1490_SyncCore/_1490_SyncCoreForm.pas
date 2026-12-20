unit _1490_SyncCoreForm;

{ 1490 - incremental patch bench, rebuilt as a window.

  Ported from: <source-root>\ZNet_Demo\_1490_SyncCore (an FPC console suite: _1490_PatchCoreTest
  plus _1490_JobProbe, no form at all). The console tests proved the patch core
  arithmetic; this page lets a reader watch the same arithmetic happen on real
  files, which is the only way to see what "incremental" actually means.

  What the window does, in the order the buttons ask for it:

    1. "造两棵树"   - builds a reference tree and a target tree beside the exe.
                      The target is a copy with one file edited, one file
                      missing and one stale file added, so a correct plan has
                      exactly one of each kind.
    2. "扫描并规划" - hashes both trees with the 1488 digest core and asks the
                      1490 patch core which blocks have to move.
    3. "应用补丁"   - runs the plan: fetch block from the reference tree, verify
                      its CRC, write it at the planned offset.
    4. "再校验一次" - re-hashes the target and requires an empty plan. That is
                      the only honest proof that the patch landed.

  Everything is written under <exe>\_work, so the exe can be copied anywhere,
  run, and inspected afterwards without a single absolute path.

  Click path (also printed into <exe>_run.log at startup):
    1. "造两棵树"   2. "扫描并规划"   3. "应用补丁"   4. "再校验一次"

  /auto=1 walks the same four steps, checks the expected counts, writes the
  evidence files and closes. }

{$mode delphi}{$H+}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib,
  _1400_Kit, _1488_DigestCore, _1490_PatchCore;

type
  TFormSyncCore = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FBody: TPanel;
    FLeft: TPanel;
    FLeftTitle: TLabel;
    FLeftHint: TLabel;
    FRefCap: TLabel;
    FRefEdit: TEdit;
    FDstCap: TLabel;
    FDstEdit: TEdit;
    FBlockCap: TLabel;
    FBlockEdit: TEdit;
    FWorkersCap: TLabel;
    FWorkersEdit: TEdit;
    FBtnMake: TButton;
    FBtnPlan: TButton;
    FBtnApply: TButton;
    FBtnVerify: TButton;
    FState: TLabel;
    FWhere: TLabel;
    FRight: TPanel;
    FPlanCard: TPanel;
    FPlanTitle: TLabel;
    FSumSame: TLabel;
    FSumNew: TLabel;
    FSumChanged: TLabel;
    FSumRemoved: TLabel;
    FSumTraffic: TLabel;
    FPlanMemo: TMemo;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnMakeClick(Sender: TObject);
    procedure BtnPlanClick(Sender: TObject);
    procedure BtnApplyClick(Sender: TObject);
    procedure BtnVerifyClick(Sender: TObject);
    procedure TickTimer(Sender: TObject);
  private
    FLog: TLogPump;
    FPlan: TPatch_Plan;
    FRefRoot: string;
    FDstRoot: string;
    FBlockSize: Integer;
    FWorkers: Integer;
    FAuto: Boolean;
    FAutoStage: Integer;
    FLastOk: Boolean;
    FFocusFixed: Boolean;
    procedure Log(const S: string);
    function ResolveRoot(const ARel: string): string;
    function ReadParams: Boolean;
    procedure MakeTrees;
    function ScanTree(const ARoot: string; out AManifest: TDigest_Manifest): Boolean;
    function PlanNow: Boolean;
    procedure ShowPlan;
    procedure ApplyNow;
    function VerifyNow: Boolean;
    function FetchBlock(const ARel_Path: string; ABlock_Index: Integer;
      AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
    procedure AutoTick;
    procedure SetState(const S: string; AColor: TColor);
  public
  end;

var
  FormSyncCore: TFormSyncCore;

implementation

{$R *.lfm}

const
  CFileA = 'a.dat';         // 200000 bytes on the reference side
  CFileB = 'sub\b.txt';     // text, CRLF, identical on both sides
  CFileC = 'c.bin';         // reference only, so the target must create it
  CFileStale = 'stale.dat'; // target only, never deleted by a patch

function PerfTick: Int64; inline;
begin
  QueryPerformanceCounter(Result);
end;

var
  { QPC frequency, read once in FormCreate. FPC has no TStopwatch, and assuming
    10 MHz is only right by accident on some machines. }
  GPerfFreq: Int64 = 0;

{ Recursive delete. Z has helpers for this, but they take a mask plus a working
  directory and are easy to call wrongly from a demo; a dozen lines here are
  cheaper to trust than one wrong call in the middle of somebody's disk. }
procedure DeleteTree(const ARoot: string);

  procedure Walk(const APath: string);
  var
    rec: TSearchRec;
    p: string;
  begin
    if FindFirst(IncludeTrailingPathDelimiter(APath) + '*', faAnyFile, rec) = 0 then
      try
        repeat
          if (rec.Name = '.') or (rec.Name = '..') then
            Continue;
          p := IncludeTrailingPathDelimiter(APath) + rec.Name;
          { FPC names the attribute field "Attr", Delphi names it "Attrs". }
          if (rec.Attr and faDirectory) <> 0 then
            Walk(p)
          else
            DeleteFile(p);
        until FindNext(rec) <> 0;
      finally
        FindClose(rec);
      end;
    RemoveDir(APath);
  end;

begin
  if DirectoryExists(ARoot) then
    Walk(ExcludeTrailingPathDelimiter(ARoot));
end;

procedure EnsureDir(const APath: string);
begin
  if not DirectoryExists(APath) then
    ForceDirectories(APath);
end;

{ Deterministic byte pattern: the same seed always gives the same file, so a
  second run of the demo produces the same plan and the same numbers. }
procedure WritePattern(const AFile: string; ASize: Integer; ASeed: Cardinal);
var
  fs: TFileStream;
  buf: array[0..8191] of Byte;
  left, n, i: Integer;
  s: Cardinal;
begin
  EnsureDir(ExtractFileDir(AFile));
  fs := TFileStream.Create(AFile, fmCreate);
  try
    s := ASeed;
    left := ASize;
    while left > 0 do
      begin
        n := SizeOf(buf);
        if n > left then
          n := left;
        for i := 0 to n - 1 do
          begin
            s := s * 1103515245 + 12345;
            buf[i] := Byte(s shr 16);
          end;
        fs.WriteBuffer(buf, n);
        Dec(left, n);
      end;
  finally
    fs.Free;
  end;
end;

procedure WriteTextFile(const AFile: string; const AText: string);
var
  fs: TFileStream;
  u: UTF8String;
begin
  EnsureDir(ExtractFileDir(AFile));
  fs := TFileStream.Create(AFile, fmCreate);
  try
    u := UTF8String(AText);
    if Length(u) > 0 then
      fs.WriteBuffer(u[1], Length(u));
  finally
    fs.Free;
  end;
end;

{ Flip one byte at each offset, in place. The offsets sit in different 64 KB
  blocks, so the plan has to name more than one block for the same file. }
procedure PatchBytesInPlace(const AFile: string; const AOffsets: array of Int64);
var
  fs: TFileStream;
  b: Byte;
  i: Integer;
begin
  fs := TFileStream.Create(AFile, fmOpenReadWrite or fmShareDenyNone);
  try
    for i := Low(AOffsets) to High(AOffsets) do
      begin
        if AOffsets[i] + 64 > fs.Size then
          Continue;
        fs.Position := AOffsets[i];
        fs.ReadBuffer(b, 1);
        b := b xor $FF;
        fs.Position := AOffsets[i];
        fs.WriteBuffer(b, 1);
      end;
  finally
    fs.Free;
  end;
end;

procedure CopyFileRaw(const ASrc, ADst: string);
var
  s, d: TFileStream;
begin
  EnsureDir(ExtractFileDir(ADst));
  s := TFileStream.Create(ASrc, fmOpenRead or fmShareDenyNone);
  try
    d := TFileStream.Create(ADst, fmCreate);
    try
      d.CopyFrom(s, 0);
    finally
      d.Free;
    end;
  finally
    s.Free;
  end;
end;

{ ---------------------------------------------------------------- lifecycle }

procedure TFormSyncCore.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  QueryPerformanceFrequency(GPerfFreq);
  FLog := TLogPump.Create(FLogMemo);
  Log('1490 incremental patch bench ready');
  Log('click path: 1) build trees  2) plan  3) apply  4) verify');

  { The digest core takes the block size and the worker count from the caller;
    these are the same defaults the console probe used. }
  FBlockSize := Clamp_Block_Size(65536);
  FWorkers := Clamp_Workers(4);
  FBlockEdit.Text := IntToStr(FBlockSize);
  FWorkersEdit.Text := IntToStr(FWorkers);

  FRefRoot := ResolveRoot(FRefEdit.Text);
  FDstRoot := ResolveRoot(FDstEdit.Text);
  SetState('未开始', 11842740);

  for i := 1 to ParamCount do
    if Pos('/auto', ParamStr(i)) = 1 then
      begin
        FAuto := True;
        FAutoStage := 1;
      end;

  FTick.Enabled := True;
end;

procedure TFormSyncCore.FormDestroy(Sender: TObject);
begin
  FTick.Enabled := False;
  FreeAndNil(FPlan);
  FreeAndNil(FLog);
end;

procedure TFormSyncCore.Log(const S: string);
begin
  if FLog <> nil then
    FLog.Post(S);
end;

procedure TFormSyncCore.SetState(const S: string; AColor: TColor);
begin
  FState.Caption := S;
  FState.Font.Color := AColor;
  FBadge.Caption := S + ' · 1490';
end;

{ A relative root in the edit box is resolved against the exe directory, so the
  pair of trees always lands next to the binary and nowhere else. }
function TFormSyncCore.ResolveRoot(const ARel: string): string;
var
  s: string;
begin
  s := Trim(ARel);
  if s = '' then
    s := '_work';
  if (Length(s) > 1) and (s[2] = ':') then
    Result := ExcludeTrailingPathDelimiter(s)
  else
    Result := ExcludeTrailingPathDelimiter(ExeFolder + s);
end;

function TFormSyncCore.ReadParams: Boolean;
var
  b, w: Integer;
begin
  Result := False;
  b := StrToIntDef(Trim(FBlockEdit.Text), FBlockSize);
  w := StrToIntDef(Trim(FWorkersEdit.Text), FWorkers);
  FBlockSize := Clamp_Block_Size(b);
  FWorkers := Clamp_Workers(w);
  if (FBlockSize <> b) or (FWorkers <> w) then
    Log(Format('parameters clamped to block=%d workers=%d', [FBlockSize, FWorkers]));
  FBlockEdit.Text := IntToStr(FBlockSize);
  FWorkersEdit.Text := IntToStr(FWorkers);
  FRefRoot := ResolveRoot(FRefEdit.Text);
  FDstRoot := ResolveRoot(FDstEdit.Text);
  if FRefRoot = FDstRoot then
    begin
      Log('reference and target roots are the same directory; nothing to compare.');
      Exit;
    end;
  Result := True;
end;

{ ------------------------------------------------------------- step 1 of 4 }

procedure TFormSyncCore.MakeTrees;
var
  lines: TStringList;
  i: Integer;
begin
  if not ReadParams then
    Exit;

  SetState('正在造树 ...', 11842740);
  Log('rebuilding: ' + FRefRoot);
  DeleteTree(FRefRoot);
  Log('rebuilding: ' + FDstRoot);
  DeleteTree(FDstRoot);
  EnsureDir(FRefRoot);
  EnsureDir(FDstRoot);

  { Reference tree: the answer key. }
  WritePattern(IncludeTrailingPathDelimiter(FRefRoot) + CFileA, 200000, 7);
  lines := TStringList.Create;
  try
    for i := 1 to 120 do
      lines.Add(Format('line %d of the reference text', [i]));
    { CRLF on purpose: the demo compares bytes, so the text file must not drift
      with the line ending of whoever ran it. }
    WriteTextFile(IncludeTrailingPathDelimiter(FRefRoot) + CFileB,
      StringReplace(lines.Text, #10, #13#10, [rfReplaceAll]));
  finally
    lines.Free;
  end;
  WritePattern(IncludeTrailingPathDelimiter(FRefRoot) + CFileC, 4096, 99);

  { Target tree: a copy with three deliberate differences. }
  CopyFileRaw(IncludeTrailingPathDelimiter(FRefRoot) + CFileA,
    IncludeTrailingPathDelimiter(FDstRoot) + CFileA);
  CopyFileRaw(IncludeTrailingPathDelimiter(FRefRoot) + CFileB,
    IncludeTrailingPathDelimiter(FDstRoot) + CFileB);
  PatchBytesInPlace(IncludeTrailingPathDelimiter(FDstRoot) + CFileA,
    [1000, 70000, 150000]);
  WritePattern(IncludeTrailingPathDelimiter(FDstRoot) + CFileStale, 512, 5);

  Log('reference: ' + CFileA + ' 200000B, ' + CFileB + ' text, ' + CFileC + ' 4096B');
  Log('target: ' + CFileA + ' 3 bytes flipped, ' + CFileC + ' missing, ' +
    CFileStale + ' extra');
  SetState('两棵树已就绪', 39270);

  { A fresh pair of trees invalidates any plan drawn from the previous pair. }
  FreeAndNil(FPlan);
  FSumSame.Caption := '相同 0';
  FSumNew.Caption := '新增 0';
  FSumChanged.Caption := '改动 0';
  FSumRemoved.Caption := '多余 0';
  FSumTraffic.Caption := '需搬 0 块 / 0 B';
  FPlanMemo.Lines.Text := '两棵树已重建，点「扫描并规划」。';
end;

{ ------------------------------------------------------------- step 2 of 4 }

{ One scan, cloned out of the job so the job can be freed. The clone goes
  through the wire text form on purpose: it is the same encoding the 1488/1489
  pair sends over a socket, so this demo would break the moment that format
  did. }
function TFormSyncCore.ScanTree(const ARoot: string;
  out AManifest: TDigest_Manifest): Boolean;
var
  job: TDigest_Job;
  text: string;
begin
  Result := False;
  AManifest := nil;
  if not DirectoryExists(ARoot) then
    begin
      Log('not a directory: ' + ARoot);
      Exit;
    end;

  job := TDigest_Job.Create;
  try
    if not job.Start(ARoot, FBlockSize, FWorkers) then
      begin
        Log('scan could not start: ' + ARoot);
        Exit;
      end;
    if not job.Wait_For(60000) then
      begin
        Log('scan timed out: ' + ARoot);
        job.Cancel;
        Exit;
      end;
    if job.Last_Error <> '' then
      begin
        Log('scan error: ' + job.Last_Error);
        Exit;
      end;
    Log(Format('scanned %s: %d files / %d blocks / %s in %d ms, peak %d',
      [ExtractFileName(ARoot), job.Manifest.Count, job.Manifest.Total_Blocks,
       FmtBytes(job.Manifest.Total_Bytes), job.Elapsed_Ms, job.Peak_Workers]));
    text := Manifest_To_Text(job.Manifest);
    AManifest := Manifest_From_Text(text);
    Result := AManifest <> nil;
  finally
    job.Free;
  end;
end;

function TFormSyncCore.PlanNow: Boolean;
var
  refM, dstM: TDigest_Manifest;
  diff: TDiff_Report;
begin
  Result := False;
  if not ReadParams then
    Exit;
  if FPlan <> nil then
    FreeAndNil(FPlan);

  SetState('正在扫描 ...', 11842740);
  refM := nil;
  dstM := nil;
  try
    if not ScanTree(FRefRoot, refM) then
      begin
        SetState('参照树扫描失败', 11842740);
        Exit;
      end;
    if not ScanTree(FDstRoot, dstM) then
      begin
        SetState('目标树扫描失败', 11842740);
        Exit;
      end;

    FPlan := Build_Patch_Plan(refM, dstM);
    diff := Compare_Manifests(refM, dstM);
    Log(Format('manifest diff: same %d, changed %d, added %d, removed %d',
      [diff.Same, diff.Changed, diff.Added, diff.Removed]));
    Log(Format('patch plan: %d files to touch, %d blocks, %s',
      [FPlan.Count, FPlan.Total_Blocks, FmtBytes(FPlan.Total_Bytes)]));

    ShowPlan;
    if FPlan.Empty then
      SetState('两棵树已经一致', 39270)
    else
      SetState('计划已就绪', 32896);
    Result := True;
  finally
    refM.Free;
    dstM.Free;
  end;
end;

procedure TFormSyncCore.ShowPlan;
var
  i, k: Integer;
  f: TPatch_File;
  head: string;
begin
  if FPlan = nil then
    Exit;

  FSumSame.Caption := Format('相同 %d', [FPlan.Same_Files]);
  FSumNew.Caption := Format('新增 %d', [FPlan.New_Files]);
  FSumChanged.Caption := Format('改动 %d', [FPlan.Changed_Files]);
  FSumRemoved.Caption := Format('多余 %d', [FPlan.Removed_Files]);
  FSumTraffic.Caption := Format('需搬 %d 块 / %s',
    [FPlan.Total_Blocks, FmtBytes(FPlan.Total_Bytes)]);

  FPlanMemo.Lines.BeginUpdate;
  try
    FPlanMemo.Lines.Clear;
    FPlanMemo.Lines.Add(Format('计划 %d 个文件；相同 %d，多余 %d（不删）',
      [FPlan.Count, FPlan.Same_Files, FPlan.Removed_Files]));
    FPlanMemo.Lines.Add('');
    for i := 0 to FPlan.Count - 1 do
      begin
        f := FPlan[i];
        if f.Is_New then
          head := 'NEW  '
        else
          head := 'CHG  ';
        FPlanMemo.Lines.Add(Format('%s%-24s %8d B  %d 块', [head, f.Rel_Path,
          f.Size, f.Block_Count]));
        for k := 0 to f.Block_Count - 1 do
          FPlanMemo.Lines.Add(Format('      block %d  offset %d  size %d  crc %x',
            [f.Blocks[k].Index, f.Blocks[k].Offset, f.Blocks[k].Size,
             f.Blocks[k].CRC]));
      end;
  finally
    FPlanMemo.Lines.EndUpdate;
  end;
end;

{ ------------------------------------------------------------- step 3 of 4 }

{ The provider. It reads one block out of the reference tree; the patch core
  checks the CRC before the byte reaches the target file, so a wrong answer here
  is caught there rather than silently written. }
function TFormSyncCore.FetchBlock(const ARel_Path: string; ABlock_Index: Integer;
  AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
var
  path: string;
  fs: TFileStream;
begin
  Result := False;
  path := Patch_Local_Path(FRefRoot, ARel_Path);
  if not FileExists(path) then
    begin
      Log('fetch failed, reference tree has no ' + ARel_Path);
      Exit;
    end;
  fs := TFileStream.Create(path, fmOpenRead or fmShareDenyNone);
  try
    { A block past EOF means the two manifests disagree about the file, which is
      a provider bug, not a network hiccup. Say so instead of reading short. }
    if AOffset + ASize > fs.Size then
      begin
        Log(Format('fetch out of range: %s offset %d size %d file %d',
          [ARel_Path, AOffset, ASize, fs.Size]));
        Exit;
      end;
    fs.Position := AOffset;
    Result := fs.Read(ABuf^, ASize) = ASize;
  finally
    fs.Free;
  end;
end;

procedure TFormSyncCore.ApplyNow;
var
  err: string;
  blocks, bytes: Int64;
  verified: Boolean;
  fetcher: TBlock_Fetcher;
  t0: Int64;
  ms: Double;
begin
  if FPlan = nil then
    begin
      Log('no plan yet: run "扫描并规划" first.');
      Exit;
    end;
  if FPlan.Empty then
    begin
      Log('the plan is empty, nothing to transfer.');
      SetState('无需应用', 39270);
      Exit;
    end;
  if not DirectoryExists(FDstRoot) then
    begin
      Log('target tree is missing: ' + FDstRoot);
      Exit;
    end;

  SetState('正在应用补丁 ...', 11842740);
  t0 := PerfTick;
  { The provider is bound to a local of the exact method-pointer type first:
    FPC refuses the @-form directly inside a parameter list, and the local also
    documents what the patch core is calling back into. }
  fetcher := FetchBlock;
  Apply_Patch_Plan(FPlan, FDstRoot, fetcher, err, blocks, bytes, verified);
  ms := (PerfTick - t0) * 1000 / GPerfFreq;
  if err <> '' then
    begin
      Log('apply failed: ' + err);
      SetState('应用失败', 11842740);
      Exit;
    end;

  Log(Format('applied %d blocks / %s in %.1f ms, per-block CRC %s',
    [blocks, FmtBytes(bytes), ms, BoolToStr(verified, 'all passed', 'failed')]));
  FLastOk := verified;
  if verified then
    SetState('补丁已落盘，待校验', 39270)
  else
    SetState('落盘了但校验未过', 11842740);
end;

{ ------------------------------------------------------------- step 4 of 4 }

function TFormSyncCore.VerifyNow: Boolean;
var
  refM, dstM: TDigest_Manifest;
  after: TPatch_Plan;
begin
  Result := False;
  refM := nil;
  dstM := nil;
  after := nil;
  try
    if not ScanTree(FRefRoot, refM) then
      Exit;
    if not ScanTree(FDstRoot, dstM) then
      Exit;
    after := Build_Patch_Plan(refM, dstM);
    try
      Result := after.Empty;
      if Result then
        begin
          Log('verify: target tree now matches the reference block for block.');
          SetState('校验通过', 39270);
        end
      else
        begin
          Log(Format('verify: %d files still differ (new %d, changed %d)',
            [after.Count, after.New_Files, after.Changed_Files]));
          SetState('校验未过', 11842740);
        end;
    finally
      after.Free;
    end;
  finally
    refM.Free;
    dstM.Free;
  end;
end;

{ ------------------------------------------------------------ button wiring }

procedure TFormSyncCore.BtnMakeClick(Sender: TObject);
begin
  MakeTrees;
end;

procedure TFormSyncCore.BtnPlanClick(Sender: TObject);
begin
  PlanNow;
end;

procedure TFormSyncCore.BtnApplyClick(Sender: TObject);
begin
  ApplyNow;
end;

procedure TFormSyncCore.BtnVerifyClick(Sender: TObject);
begin
  VerifyNow;
end;

procedure TFormSyncCore.TickTimer(Sender: TObject);
begin
  FLog.Drain;
  { The first edit gets the focus when the window is shown and a TEdit selects
    its whole text on focus. A path painted in selection blue reads like an
    error, so the selection is dropped once the window is actually up. }
  if not FFocusFixed then
    begin
      FFocusFixed := True;
      FRefEdit.SelStart := 0;
      FRefEdit.SelLength := 0;
    end;
  if FAuto then
    AutoTick;
end;

{ ---------------------------------------------------------- self-driven run }

procedure TFormSyncCore.AutoTick;
begin
  case FAutoStage of
    1:
      begin
        Log('auto: build trees');
        MakeTrees;
        FAutoStage := 2;
      end;
    2:
      begin
        Log('auto: scan and plan');
        if not PlanNow then
          begin
            Log('auto: FAIL plan step');
            FAutoStage := 90;
            Exit;
          end;
        { The sample pair is fixed, so the plan must be exactly 1/1/1/1. }
        if (FPlan.Same_Files = 1) and (FPlan.New_Files = 1) and
          (FPlan.Changed_Files = 1) and (FPlan.Removed_Files = 1) then
          Log(Format('auto: PASS plan same1 new1 changed1 removed1, %d blocks',
            [FPlan.Total_Blocks]))
        else
          begin
            Log(Format('auto: FAIL plan same%d new%d changed%d removed%d',
              [FPlan.Same_Files, FPlan.New_Files, FPlan.Changed_Files,
               FPlan.Removed_Files]));
            FAutoStage := 90;
            Exit;
          end;
        FAutoStage := 3;
      end;
    3:
      begin
        Log('auto: apply');
        ApplyNow;
        if not FLastOk then
          begin
            Log('auto: FAIL apply');
            FAutoStage := 90;
            Exit;
          end;
        FAutoStage := 4;
      end;
    4:
      begin
        Log('auto: verify');
        if VerifyNow then
          Log('auto: PASS verify, target equals reference')
        else
          Log('auto: FAIL verify');
        FAutoStage := 5;
      end;
    5:
      begin
        Log('auto: done, closing');
        FAutoStage := 0;
        { Closing ourselves bypasses the WM_CLOSE hook, so the screenshot has to
          be requested while the widgets still show the final state. }
        EvidenceFinish;
        Close;
      end;
    90:
      begin
        Log('auto: aborting');
        FAutoStage := 0;
        EvidenceFinish;
        Close;
      end;
  end;
end;

end.
