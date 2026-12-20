{ _1490_PatchCoreTest - console self-test for the incremental patch core.

  No sockets, no UI: two real directory trees on disk, a block provider that
  reads from the source tree, and a set of mutations that a sync must survive.
  Every check prints PASS/FAIL with the numbers it saw, so a failure names the
  fact rather than "something went wrong".

  Exit code 0 only when every check passed. }

program _1490_PatchCoreTest;

{$IFDEF FPC}
{$mode ObjFPC}{$H+}
{$ENDIF}

uses
  SysUtils, Classes, DateUtils,
  _1488_DigestCore, _1490_PatchCore;

const
  CWorkers = 3;

  { The block size is a parameter now, not a constant: the acceptance runs use
    64 KB while the original self-test only ever proved 4 KB. build_test.ps1
    runs both sizes, and the fixture sizes below scale with it so that
    "multi-block" really means multi-block at either size. }
var
  Block_Size: Integer = 4 * 1024;

type
  TSource_Fetcher = class
  public
    Root: string;
    Lie: Boolean;          // when True, hand back zeros to test the CRC guard
    Calls: Integer;
    function Fetch(const ARel_Path: string; ABlock_Index: Integer;
      AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
  end;

var
  Total: Integer = 0;
  Failed: Integer = 0;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string);
begin
  Inc(Total);
  if AOk then
      WriteLn(Format('PASS %-46s %s', [AName, ADetail]))
  else
    begin
      Inc(Failed);
      WriteLn(Format('FAIL %-46s %s', [AName, ADetail]));
    end;
end;


function TSource_Fetcher.Fetch(const ARel_Path: string; ABlock_Index: Integer;
  AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
var
  fs: TFileStream;
  path: string;
begin
  Inc(Calls);
  Result := False;
  if Lie then
    begin
      { Pretend success with the wrong bytes: the patch must refuse to write. }
      FillChar(ABuf^, ASize, 0);
      Exit(True);
    end;
  path := Patch_Local_Path(Root, ARel_Path);
  if not FileExists(path) then
      Exit;
  fs := TFileStream.Create(path, fmOpenRead or fmShareDenyNone);
  try
    if AOffset + ASize > fs.Size then
        Exit;
    fs.Position := AOffset;
    Result := fs.Read(ABuf^, ASize) = ASize;
  finally
    fs.Free;
  end;
end;

procedure Delete_Tree(const APath: string);
var
  sr: TSearchRec;
  p: string;
begin
  { Scratch trees must be removable on every platform without pulling in
    FileUtil, so the walk is done by hand. }
  if not DirectoryExists(APath) then
      Exit;
  if FindFirst(IncludeTrailingPathDelimiter(APath) + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if (sr.Name = '.') or (sr.Name = '..') then
            Continue;
        p := IncludeTrailingPathDelimiter(APath) + sr.Name;
        if (sr.Attr and faDirectory) <> 0 then
            Delete_Tree(p)
        else
            SysUtils.DeleteFile(p);
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
  SysUtils.RemoveDir(APath);
end;
procedure Make_Dir(const APath: string);
begin
  if not DirectoryExists(APath) then
      ForceDirectories(APath);
end;

procedure Write_Bytes(const APath: string; ASeed, ACount: Integer);
var
  fs: TFileStream;
  b: array of Byte;
  i: Integer;
begin
  Make_Dir(ExtractFileDir(APath));
  SetLength(b, ACount);
  for i := 0 to ACount - 1 do
      b[i] := Byte((ASeed * 31 + i * 7) and $FF);
  fs := TFileStream.Create(APath, fmCreate);
  try
    if ACount > 0 then
        fs.WriteBuffer(b[0], ACount);
  finally
    fs.Free;
  end;
end;

function Scan_Tree(const ARoot: string): TDigest_Manifest;
var
  job: TDigest_Job;
begin
  job := TDigest_Job.Create;
  try
    if not job.Start(ARoot, Block_Size, CWorkers) then
      begin
        WriteLn('scan refused: ', job.Last_Error);
        Halt(2);
      end;
    if not job.Wait_For(20000) then
      begin
        WriteLn('scan timed out');
        Halt(2);
      end;
    { Hand the manifest over; the job frees only its own copy. }
    Result := Manifest_From_Text(Manifest_To_Text(job.Manifest));
  finally
    job.Free;
  end;
end;

procedure Mutate_Byte(const APath: string; APosition: Int64);
var
  fs: TFileStream;
  v: Byte;
begin
  fs := TFileStream.Create(APath, fmOpenReadWrite);
  try
    fs.Position := APosition;
    fs.ReadBuffer(v, 1);
    v := v xor $FF;
    fs.Position := APosition;
    fs.WriteBuffer(v, 1);
  finally
    fs.Free;
  end;
end;

procedure Append_Bytes(const APath: string; ACount: Integer);
var
  fs: TFileStream;
  b: array of Byte;
  i: Integer;
begin
  SetLength(b, ACount);
  for i := 0 to ACount - 1 do
      b[i] := Byte(i);
  fs := TFileStream.Create(APath, fmOpenReadWrite);
  try
    fs.Seek(0, soEnd);
    fs.WriteBuffer(b[0], ACount);
  finally
    fs.Free;
  end;
end;

procedure Truncate_File(const APath: string; ANewSize: Int64);
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(APath, fmOpenReadWrite);
  try
    fs.Size := ANewSize;
  finally
    fs.Free;
  end;
end;

function Same_Fingerprint(A, B: TDigest_Manifest): Boolean;
begin
  Result := A.Fingerprint = B.Fingerprint;
end;

var
  src, dst, work: string;
  ref_man, cur_man, after_man: TDigest_Manifest;
  plan: TPatch_Plan;
  fetcher: TSource_Fetcher;
  err: string;
  blk_w, byte_w: Int64;
  ok, verified: Boolean;
  s_mapped, s_expect: string;

begin
  if ParamCount >= 1 then
      Block_Size := StrToIntDef(ParamStr(1), 0);
  if Block_Size < 512 then
    begin
      WriteLn('usage: _1490_PatchCoreTest [block size >= 512]');
      Halt(2);
    end;

  WriteLn('_1490_PatchCoreTest - incremental patch core');
  WriteLn(Format('block=%d workers=%d', [Block_Size, CWorkers]));

  work := IncludeTrailingPathDelimiter(GetTempDir) + 'patchcore1490';
  if DirectoryExists(work) then
    begin
      { A fresh scratch tree every run: a stale file here would make the test
        lie about what it proved. }
      Delete_Tree(work);
    end;
  src := IncludeTrailingPathDelimiter(work) + 'src';
  dst := IncludeTrailingPathDelimiter(work) + 'dst';
  Make_Dir(src);
  Make_Dir(dst);

  { Source tree: nested dirs, a multi-block file, a single-block file, an empty
    file - the four shapes a sync actually meets. }
  Write_Bytes(IncludeTrailingPathDelimiter(src) + 'big.bin', 1, Block_Size * 10 + 123);
  Write_Bytes(IncludeTrailingPathDelimiter(src) + 'small.txt', 2, 900);
  Write_Bytes(IncludeTrailingPathDelimiter(src) + 'sub' + PathDelim + 'mid.dat', 3,
    Block_Size * 2 + 100);
  Write_Bytes(IncludeTrailingPathDelimiter(src) + 'sub' + PathDelim + 'deep' +
    PathDelim + 'leaf.dat', 4, Block_Size div 2 + 12);
  Write_Bytes(IncludeTrailingPathDelimiter(src) + 'empty.bin', 5, 0);

  fetcher := TSource_Fetcher.Create;
  fetcher.Root := src;

  ref_man := Scan_Tree(src);
  WriteLn(Format('source: %d files, %d bytes, %d blocks, fp %s',
    [ref_man.Count, ref_man.Total_Bytes, ref_man.Total_Blocks, ref_man.Fingerprint]));

  { --- 1: empty target, plan must ask for everything ---------------------- }
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('empty target: every file is new', plan.New_Files = 5,
      Format('new=%d changed=%d same=%d', [plan.New_Files, plan.Changed_Files, plan.Same_Files]));
    Check('empty target: every block needed',
      plan.Total_Blocks = ref_man.Total_Blocks,
      Format('plan=%d ref=%d', [plan.Total_Blocks, ref_man.Total_Blocks]));

    ok := True;
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
    Check('apply on empty target', ok and verified and (err = ''),
      Format('blocks=%d bytes=%d err=%s', [blk_w, byte_w, err]));
  finally
    plan.Free;
    cur_man.Free;
  end;

  after_man := Scan_Tree(dst);
  try
    Check('target now hashes like source', Same_Fingerprint(ref_man, after_man),
      'fp ' + after_man.Fingerprint);
  finally
    after_man.Free;
  end;

  { --- 2: idempotent, a second plan must be empty ------------------------- }
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('second plan is empty', plan.Empty and (plan.Same_Files = 5),
      Format('same=%d plan files=%d', [plan.Same_Files, plan.Count]));
  finally
    plan.Free;
    cur_man.Free;
  end;

  { --- 3: one byte changed deep inside the big file ------------------------ }
  { Deep inside block 7, so the repair has to be exactly one block wide. }
  Mutate_Byte(IncludeTrailingPathDelimiter(dst) + 'big.bin', Block_Size * 7 + 11);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('one flipped byte: exactly one file to fix',
      (plan.Changed_Files = 1) and (plan.Count = 1),
      Format('changed=%d files=%d', [plan.Changed_Files, plan.Count]));
    Check('one flipped byte: exactly one block to pull',
      (plan.Total_Blocks = 1) and (plan.Total_Bytes <= Block_Size),
      Format('blocks=%d bytes=%d', [plan.Total_Blocks, plan.Total_Bytes]));
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('single-block repair restores the tree', Same_Fingerprint(ref_man, after_man),
      'fp ' + after_man.Fingerprint);
  finally
    after_man.Free;
  end;

  { --- 4: same size, different content (the case size checks miss) -------- }
  Mutate_Byte(IncludeTrailingPathDelimiter(dst) + 'small.txt', 10);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('same-size edit is detected', (plan.Count = 1) and (plan.Total_Blocks = 1),
      Format('files=%d blocks=%d', [plan.Count, plan.Total_Blocks]));
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('same-size edit repaired', Same_Fingerprint(ref_man, after_man), 'ok');
  finally
    after_man.Free;
  end;

  { --- 5: target file grew by 1000 bytes --------------------------------- }
  Append_Bytes(IncludeTrailingPathDelimiter(dst) + 'sub' + PathDelim + 'mid.dat', 1000);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('grown file: plan keeps the file', (plan.Count = 1) and (plan.Changed_Files = 1),
      Format('files=%d blocks=%d', [plan.Count, plan.Total_Blocks]));
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('grown file truncated back', Same_Fingerprint(ref_man, after_man),
      'fp ' + after_man.Fingerprint);
  finally
    after_man.Free;
  end;

  { --- 6: target file lost its tail --------------------------------------- }
  Truncate_File(IncludeTrailingPathDelimiter(dst) + 'sub' + PathDelim + 'deep' +
    PathDelim + 'leaf.dat', Block_Size div 4);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
    Check('truncated file repaired', verified and (err = ''), 'err=' + err);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('truncated file hashes again', Same_Fingerprint(ref_man, after_man), 'ok');
  finally
    after_man.Free;
  end;

  { --- 7: a file deleted on the target ------------------------------------ }
  SysUtils.DeleteFile(IncludeTrailingPathDelimiter(dst) + 'sub' + PathDelim + 'mid.dat');
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('deleted file shows up as new', (plan.New_Files = 1) and (plan.Count = 1),
      Format('new=%d files=%d', [plan.New_Files, plan.Count]));
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('deleted file restored from blocks', Same_Fingerprint(ref_man, after_man), 'ok');
  finally
    after_man.Free;
  end;

  { --- 8: extra file on the target is reported, never deleted ------------- }
  Write_Bytes(IncludeTrailingPathDelimiter(dst) + 'stray.bin', 9, 333);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Check('stray file counted as removed', plan.Removed_Files = 1,
      Format('removed=%d plan files=%d', [plan.Removed_Files, plan.Count]));
    Check('stray file does not enter the plan', plan.Empty, 'ok');
  finally
    plan.Free;
    cur_man.Free;
  end;
  Check('stray file still on disk',
    FileExists(IncludeTrailingPathDelimiter(dst) + 'stray.bin'), 'kept');
  { Delete it again: the next checks compare whole-tree fingerprints, and a
    file the source does not have would make them differ for a reason that has
    nothing to do with patching. }
  SysUtils.DeleteFile(IncludeTrailingPathDelimiter(dst) + 'stray.bin');

  { --- 9: provider that lies must be caught before the disk is touched ---- }
  Mutate_Byte(IncludeTrailingPathDelimiter(dst) + 'big.bin', 5);
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  fetcher.Lie := True;
  try
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
    Check('lying provider is refused', (not verified) and (Pos('crc mismatch', err) > 0),
      'err=' + err);
    Check('lying provider writes nothing', blk_w = 0, Format('blocks=%d', [blk_w]));
  finally
    fetcher.Lie := False;
    plan.Free;
    cur_man.Free;
  end;

  { --- 10: real fetch after the lie heals the file ------------------------ }
  cur_man := Scan_Tree(dst);
  plan := Build_Patch_Plan(ref_man, cur_man);
  try
    Apply_Patch_Plan(plan, dst, @fetcher.Fetch, err, blk_w, byte_w, verified);
  finally
    plan.Free;
    cur_man.Free;
  end;
  after_man := Scan_Tree(dst);
  try
    Check('healed after a failed attempt', Same_Fingerprint(ref_man, after_man),
    'fp ' + after_man.Fingerprint);
  finally
    after_man.Free;
  end;

  { --- 11: path mapping keeps subdirectories ------------------------------ }
  Check('path mapping uses the platform separator',
    Patch_Local_Path('C:\r', 'a/b/c.dat') =
      'C:\r' + PathDelim + 'a' + PathDelim + 'b' + PathDelim + 'c.dat',
    Patch_Local_Path('C:\r', 'a/b/c.dat'));

  WriteLn(Format('RESULT pass=%d fail=%d', [Total - Failed, Failed]));
  fetcher.Free;
  ref_man.Free;

  { The test tree is scratch: leave nothing behind. }
  try
    Delete_Tree(work);
  except
  end;

  if Failed = 0 then
      Halt(0)
  else
      Halt(1);
end.
