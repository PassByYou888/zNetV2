program _1488_DigestCoreTest;
{ *
  Console self-test for _1488_DigestCore.

  Why a separate program: the core is the part that has to be right, and it has
  to be right on machines without a Windows desktop. This test therefore uses
  nothing but System/Classes/Z.Core, builds its own scratch tree, and checks
  invariants that a UI cannot check:

    1. CRC32 matches the published check value for "123456789".
    2. One worker and eight workers produce byte-identical manifests - the
       parallel path may not change the answer.
    3. A one-byte change shows up as exactly one Changed file, named correctly.
    4. A delete plus an add shows up as one Removed and one Added.
    5. Text round-trip keeps the manifest fingerprint (wire + snapshot safety).
    6. A path containing '|' survives the round-trip.
    7. Cancel stops the workers and Busy turns False inside the timeout.

  Exit code 0 = every check passed. Anything else = at least one failed check,
  so a shell script can gate on it.

  Usage:  _1488_DigestCoreTest [--keep]
}
{$IFDEF FPC}
{$MODE DELPHI}
{$ENDIF FPC}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, DateUtils,
  Z.Core,
  _1488_DigestCore;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GKeep: Boolean = False;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string);
begin
  if AOk then
    begin
      Inc(GPass);
      WriteLn('PASS  ', AName);
    end
  else
    begin
      Inc(GFail);
      WriteLn('FAIL  ', AName, '  <', ADetail, '>');
    end;
  Flush(Output);
end;

function Temp_Root: string;
begin
  Result := IncludeTrailingPathDelimiter(GetTempDir) +
    '_1488_digest_test_' + IntToStr(GetProcessID);
end;

procedure Force_Dir(const ADir: string);
begin
  if not DirectoryExists(ADir) then
      ForceDirectories(ADir);
end;

procedure Write_Pattern(const APath: string; ASize: Int64; ASeed: Integer);
var
  fs: TFileStream;
  buf: array [0 .. 8191] of Byte;
  i, n: Integer;
  left: Int64;
  v: Cardinal;
begin
  Force_Dir(ExtractFileDir(APath));
  fs := TFileStream.Create(APath, fmCreate);
  try
    left := ASize;
    v := Cardinal(ASeed) * 2654435761;
    while left > 0 do
      begin
        if left > SizeOf(buf) then
            n := SizeOf(buf)
        else
            n := Integer(left);
        for i := 0 to n - 1 do
          begin
            v := v xor (v shl 13);
            v := v xor (v shr 17);
            v := v xor (v shl 5);
            buf[i] := Byte(v);
          end;
        fs.WriteBuffer(buf[0], n);
        Dec(left, n);
      end;
  finally
    fs.Free;
  end;
end;

procedure Delete_Tree(const ADir: string);

  procedure Walk(const ADir_: string);
  var
    sr: TSearchRec;
    full: string;
  begin
    if FindFirst(IncludeTrailingPathDelimiter(ADir_) + '*', faAnyFile, sr) <> 0 then
        Exit;
    try
      repeat
        if (sr.Name = '.') or (sr.Name = '..') then
            Continue;
        full := IncludeTrailingPathDelimiter(ADir_) + sr.Name;
        if (sr.Attr and faDirectory) <> 0 then
            Walk(full)
        else
            DeleteFile(full);
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
  end;

begin
  if not DirectoryExists(ADir) then
      Exit;
  Walk(ADir);
  RemoveDir(ADir);
end;

{ * Deep copy of a manifest through the text form. Keeps the test independent of
    any ownership trickery: whatever survives the wire format is exactly what a
    client would see on the other machine. }
function Clone_Manifest(AManifest: TDigest_Manifest): TDigest_Manifest;
begin
  Result := Manifest_From_Text(Manifest_To_Text(AManifest));
end;

function Digest_Once(const ARoot: string; ABlock, AWorkers: Integer): TDigest_Manifest;
var
  job: TDigest_Job;
begin
  job := TDigest_Job.Create;
  try
    job.Start(ARoot, ABlock, AWorkers);
    if not job.Wait_For(120000) then
        WriteLn('  note: digest did not finish in time');
    Result := Clone_Manifest(job.Manifest);
  finally
    job.Free;
  end;
end;

procedure Test_CRC_Vector;
var
  s: AnsiString;
  c: Cardinal;
begin
  s := '123456789';
  c := Digest_CRC(PAnsiChar(s)^, Length(s));
  Check('crc32 check value', c = $CBF43926, IntToHex(c, 8));
end;

procedure Build_Tree(const ARoot: string);
begin
  Force_Dir(ARoot);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'a_empty.txt', 0, 1);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'b_one.txt', 1, 2);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'c_100k.bin', 100000, 3);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'sub' + PathDelim + 'd_exact.bin',
    65536, 4);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'sub' + PathDelim + 'e_plus1.bin',
    65537, 5);
end;

procedure Test_Parallel_Equals_Serial(const ARoot: string);
var
  m1, m8, clone: TDigest_Manifest;
  t1, t8: string;
  f: TFile_Digest;
  i: Integer;
  blocks_ok: Boolean;
begin
  m1 := Digest_Once(ARoot, 65536, 1);
  m8 := Digest_Once(ARoot, 65536, 8);
  try
    t1 := Manifest_To_Text(m1);
    t8 := Manifest_To_Text(m8);
    Check('1 worker == 8 workers', t1 = t8,
      'len ' + IntToStr(Length(t1)) + ' vs ' + IntToStr(Length(t8)));
    Check('file count', m1.Count = 5, IntToStr(m1.Count));

    blocks_ok := True;
    for i := 0 to m1.Count - 1 do
      begin
        f := m1[i];
        if (f.Rel_Path = 'c_100k.bin') and (f.Block_Count <> 2) then
            blocks_ok := False;
        if (f.Rel_Path = 'sub/d_exact.bin') and (f.Block_Count <> 1) then
            blocks_ok := False;
        if (f.Rel_Path = 'sub/e_plus1.bin') and (f.Block_Count <> 2) then
            blocks_ok := False;
        if (f.Rel_Path = 'a_empty.txt') and (f.Block_Count <> 0) then
            blocks_ok := False;
        if f.Error <> '' then
            blocks_ok := False;
      end;
    Check('block geometry', blocks_ok, 'see c_100k/d_exact/e_plus1');

    clone := Manifest_From_Text(t1);
    try
      Check('text round-trip fingerprint',
        clone.Fingerprint = m1.Fingerprint,
        clone.Fingerprint + ' vs ' + m1.Fingerprint);
      Check('text round-trip file count', clone.Count = m1.Count, IntToStr(clone.Count));
    finally
      clone.Free;
    end;
  finally
    m1.Free;
    m8.Free;
  end;
end;

procedure Test_Change_Detection(const ARoot: string);
var
  ref, cur: TDigest_Manifest;
  diff: TDiff_Report;
  path: string;
  fs: TFileStream;
  b: Byte;
begin
  ref := Digest_Once(ARoot, 65536, 4);
  try
    path := IncludeTrailingPathDelimiter(ARoot) + 'c_100k.bin';
    { Append one byte: size changes, block count changes, CRC changes. }
    fs := TFileStream.Create(path, fmOpenReadWrite);
    try
      fs.Seek(0, soEnd);
      b := $5A;
      fs.WriteBuffer(b, 1);
    finally
      fs.Free;
    end;

    cur := Digest_Once(ARoot, 65536, 4);
    try
      diff := Compare_Manifests(ref, cur);
      Check('one byte appended -> one changed',
        (diff.Changed = 1) and (diff.Same = 4) and (diff.Added = 0) and (diff.Removed = 0),
        Format('same=%d changed=%d added=%d removed=%d',
          [diff.Same, diff.Changed, diff.Added, diff.Removed]));
      Check('changed file named', diff.First_Changed = 'c_100k.bin', diff.First_Changed);

      { Same content, same size, different name: one removed, one added. }
      DeleteFile(IncludeTrailingPathDelimiter(ARoot) + 'b_one.txt');
      Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'b_renamed.txt', 1, 2);
      cur.Free;
      cur := Digest_Once(ARoot, 65536, 4);
      diff := Compare_Manifests(ref, cur);
      Check('rename -> one removed + one added',
        (diff.Removed = 1) and (diff.Added = 1),
        Format('added=%d removed=%d', [diff.Added, diff.Removed]));
    finally
      cur.Free;
    end;
  finally
    ref.Free;
  end;
end;

procedure Test_Weird_Path;
var
  m, back: TDigest_Manifest;
  f: TFile_Digest;
  found: Boolean;
  i: Integer;
begin
  { Windows refuses '|' in a real file name, so this check stays at the wire
    layer: build the manifest by hand and make sure the escaping survives. The
    same escape runs for real paths on FreeBSD/Linux, where '|' is legal. }
  m := TDigest_Manifest.Create;
  try
    f := m.Add_File('we%ird|name.txt', 10);
    SetLength(f.Blocks, 1);
    f.Blocks[0].Offset := 0;
    f.Blocks[0].Size := 10;
    f.Blocks[0].CRC := $DEADBEEF;
    f.File_CRC := $12345678;

    back := Manifest_From_Text(Manifest_To_Text(m));
    try
      found := False;
      for i := 0 to back.Count - 1 do
        if back[i].Rel_Path = 'we%ird|name.txt' then
            found := True;
      Check('pipes and percent survive the wire', found,
        'path not found after round-trip');
      Check('escaped file keeps its checksum',
        (back.Count = 1) and (back[0].File_CRC = $12345678) and
        (back[0].Block_Count = 1) and (back[0].Blocks[0].CRC = $DEADBEEF),
        'crc changed in transit');
    finally
      back.Free;
    end;
  finally
    m.Free;
  end;
end;

procedure Test_Parallel_Peak(const ARoot: string);
var
  big: string;
  job: TDigest_Job;
begin
  { "One worker equals eight workers" only proves the answer is stable. This
    check proves the pool actually handed blocks to more than one worker while
    the job was running, which is the whole point of using TCompute here. }
  big := IncludeTrailingPathDelimiter(ARoot) + 'big_peak.bin';
  Write_Pattern(big, 8 * 1024 * 1024, 31);
  job := TDigest_Job.Create;
  try
    job.Start(ARoot, 4096, 4);
    job.Wait_For(60000);
    Check('four workers overlap', job.Peak_Workers >= 2,
      'peak = ' + IntToStr(job.Peak_Workers));
  finally
    job.Free;
  end;
  DeleteFile(big);
end;

procedure Test_Cancel(const ARoot: string);
var
  big: string;
  job: TDigest_Job;
  mark: UInt64;
  stopped: Boolean;
begin
  big := IncludeTrailingPathDelimiter(ARoot) + 'big_cancel.bin';
  Write_Pattern(big, 48 * 1024 * 1024, 77);

  job := TDigest_Job.Create;
  try
    job.Start(ARoot, 4096, 1);   // 4 KB blocks: 12k tasks, plenty to interrupt
    Sleep(15);
    mark := GetTickCount64;
    job.Cancel;
    stopped := job.Wait_For(5000);
    Check('cancel drains the worker', stopped,
      'still busy after ' + IntToStr(GetTickCount64 - mark) + ' ms');
    Check('cancel leaves Busy false', not job.Busy, 'busy');
  finally
    job.Free;
  end;
  DeleteFile(big);
end;

var
  root: string;
  i: Integer;
begin
  for i := 1 to ParamCount do
    if ParamStr(i) = '--keep' then
        GKeep := True;

  root := Temp_Root;
  WriteLn('digest core self-test, root = ', root);
  try
    Force_Dir(root);
    Build_Tree(root);

    Test_CRC_Vector;
    Test_Parallel_Equals_Serial(root);
    Test_Change_Detection(root);
    Test_Weird_Path;
    Test_Parallel_Peak(root);
    Test_Cancel(root);
  finally
    if GKeep then
        WriteLn('kept: ', root)
    else
        Delete_Tree(root);
  end;

  WriteLn;
  WriteLn(Format('RESULT pass=%d fail=%d', [GPass, GFail]));
  Flush(Output);
  if GFail > 0 then
      Halt(1);
  Halt(0);
end.
