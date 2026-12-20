unit _1490_PatchCore;

{ 1490 - incremental patch core.

  Why this unit exists: the 1488/1489 pair can already tell you which file
  changed, but knowing is not repairing. A sync client needs one more piece of
  arithmetic - "given the manifest I want and the manifest I have, which 64 KB
  blocks do I have to pull, and where do they go?". That decision is pure logic
  and must be testable without a socket, so it lives here, in a unit that only
  touches System/Classes plus the digest core.

  Contract, in one line: a reference manifest (what the source tree is), a
  current manifest (what my tree is), a provider that can hand back one block's
  bytes -> a target tree that hashes exactly like the source.

  Why Apply_File_Blocks is separate from Apply_Patch_Plan: a UI client cannot
  block inside a block provider while a socket reply is pending on the same
  thread. It fetches a batch of blocks first, then hands the file to the writer.
  The writer is the only code that touches a target file, so there is exactly
  one implementation of "write at offset, verify, fix the length".

  Deliberate limits:
  - No rolling-match (rsync-style) alignment. Block boundaries come from the
    source manifest, which is correct because both sides hash with the same
    block size; a file shifted by one byte shows every block as changed and we
    transfer the whole file. Honest trade-off for a demo: never a false "same",
    at the cost of bandwidth on shifted content.
  - Only regular files. The scanner already skips symlinks and special files,
    so they can never appear in a plan.
  - Nothing is ever deleted. Files that exist only on the target are counted
    and named, never removed; deleting on a sync is the one operation a user
    never forgives. }

{$IFDEF FPC}
{$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  _1488_DigestCore;

type
  { * One block to fetch: where it comes from in the source, where it lands in
      the target, and what it must hash to. CRC travels with the task so a
      provider returning zeros cannot pass as success. }
  TPatch_Block = record
    Index: Integer;
    Offset: Int64;
    Size: Integer;
    CRC: Cardinal;
  end;

  TPatch_File = class(TObject)
  public
    Rel_Path: string;          // '/' separated, relative to the sync root
    Size: Int64;               // final size the target file must have
    Is_New: Boolean;           // absent on the target: every block is needed
    Blocks: array of TPatch_Block;
    function Block_Count: Integer;
    function Bytes: Int64;
  end;

  TPatch_Plan = class(TObject)
  private
    FFiles: TList;             // owns TPatch_File
    function Get_File(Index: Integer): TPatch_File;
  public
    Same_Files: Integer;       // already identical, nothing to do
    New_Files: Integer;        // whole files to create
    Changed_Files: Integer;    // existing files with at least one bad block
    Removed_Files: Integer;    // on the target but not in the reference
    constructor Create;
    destructor Destroy; override;
    function Count: Integer;
    property Files[Index: Integer]: TPatch_File read Get_File; default;
    function Total_Blocks: Int64;
    function Total_Bytes: Int64;
    { * True when the two trees already agree; the caller can skip the transfer
        step entirely and answer "nothing to do" without opening a socket. }
    function Empty: Boolean;
  end;

  { * Hands back the bytes of one block. False means "the source could not give
      me this block"; the patch stops there and names the file, because writing
      a half-patched file and calling it done is how backups rot quietly. }
  TBlock_Fetcher = function(const ARel_Path: string; ABlock_Index: Integer;
    AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean of object;

{ * Compares two manifests file by file and block by block. Same_Files is counted
    here too, so a UI can print "3 new, 2 changed, 40 identical" without a second
    pass over the trees. }
function Build_Patch_Plan(AReference, ACurrent: TDigest_Manifest): TPatch_Plan;

{ * Writes one planned file: every fetched block is CRC-checked before it touches
    the disk, and the length is fixed last, so a shrunken file actually shrinks
    instead of keeping a stale tail. Returns False on the first problem and
    leaves AError naming it; the file length is not changed when a block failed,
    so a partial transfer never truncates bytes it did not replace. }
function Apply_File_Blocks(AFile: TPatch_File; const ATarget_Root: string;
  AFetcher: TBlock_Fetcher; out AError: string; out ABlocks_Written: Int64;
  out ABytes_Written: Int64): Boolean;

{ * Loops Apply_File_Blocks over a whole plan and stops at the first failure. }
procedure Apply_Patch_Plan(APlan: TPatch_Plan; const ATarget_Root: string;
  AFetcher: TBlock_Fetcher; out AError: string; out ABlocks_Written: Int64;
  out ABytes_Written: Int64; out AVerified: Boolean);

{ * Maps a manifest path ('a/b/c.dat') onto the local filesystem. One place
    decides the separator, so the rest of the unit never thinks about it. }
function Patch_Local_Path(const ARoot, ARel_Path: string): string;

implementation

function TPatch_File.Block_Count: Integer;
begin
  Result := Length(Blocks);
end;

function TPatch_File.Bytes: Int64;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to Length(Blocks) - 1 do
      Inc(Result, Blocks[i].Size);
end;

function TPatch_Plan.Get_File(Index: Integer): TPatch_File;
begin
  Result := TPatch_File(FFiles[Index]);
end;

constructor TPatch_Plan.Create;
begin
  inherited Create;
  FFiles := TList.Create;
end;

destructor TPatch_Plan.Destroy;
var
  i: Integer;
begin
  for i := 0 to FFiles.Count - 1 do
      TPatch_File(FFiles[i]).Free;
  FFiles.Free;
  inherited Destroy;
end;

function TPatch_Plan.Count: Integer;
begin
  Result := FFiles.Count;
end;

function TPatch_Plan.Total_Blocks: Int64;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FFiles.Count - 1 do
      Inc(Result, TPatch_File(FFiles[i]).Block_Count);
end;

function TPatch_Plan.Total_Bytes: Int64;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FFiles.Count - 1 do
      Inc(Result, TPatch_File(FFiles[i]).Bytes);
end;

function TPatch_Plan.Empty: Boolean;
begin
  Result := FFiles.Count = 0;
end;

function Patch_Local_Path(const ARoot, ARel_Path: string): string;
var
  s: string;
begin
  { Manifests always use '/': they can be produced on Linux and read on Windows.
    Converting here keeps every other function free of separator handling. }
  s := StringReplace(ARel_Path, '/', PathDelim, [rfReplaceAll]);
  Result := IncludeTrailingPathDelimiter(ARoot) + s;
end;

function Build_Patch_Plan(AReference, ACurrent: TDigest_Manifest): TPatch_Plan;
var
  i, k, need, pos: Integer;
  ref, cur: TFile_Digest;
  pf: TPatch_File;
  cur_map, ref_map: TStringList;
  have_crc: Cardinal;
  has_block: Boolean;
  blk: TPatch_Block;
begin
  Result := TPatch_Plan.Create;
  cur_map := TStringList.Create;
  ref_map := TStringList.Create;
  try
    cur_map.Sorted := True;
    cur_map.Duplicates := dupIgnore;
    ref_map.Sorted := True;
    ref_map.Duplicates := dupIgnore;

    for i := 0 to ACurrent.Count - 1 do
        cur_map.AddObject(ACurrent[i].Rel_Path, ACurrent[i]);
    for i := 0 to AReference.Count - 1 do
        ref_map.Add(AReference[i].Rel_Path);

    for i := 0 to AReference.Count - 1 do
      begin
        ref := AReference[i];
        pos := cur_map.IndexOf(ref.Rel_Path);
        if pos < 0 then
            cur := nil
        else
            cur := TFile_Digest(cur_map.Objects[pos]);

        { Fast path: same size, same file CRC, same block count. File_CRC is
          itself derived from the block CRCs, so this cannot hide a same-size
          edit. }
        if (cur <> nil) and (cur.Size = ref.Size) and (cur.File_CRC = ref.File_CRC)
          and (cur.Block_Count = ref.Block_Count) then
          begin
            Inc(Result.Same_Files);
            Continue;
          end;

        pf := TPatch_File.Create;
        pf.Rel_Path := ref.Rel_Path;
        pf.Size := ref.Size;
        pf.Is_New := cur = nil;

        need := 0;
        for k := 0 to ref.Block_Count - 1 do
          begin
            { Missing local block = must fetch. A file that failed to read has
              fewer blocks than the reference, so "index out of range" has to
              mean "need it", never "skip it". }
            has_block := (cur <> nil) and (k < cur.Block_Count);
            if has_block then
                have_crc := cur.Blocks[k].CRC
            else
                have_crc := 0;
            if has_block and (have_crc = ref.Blocks[k].CRC) then
                Continue;

            SetLength(pf.Blocks, need + 1);
            blk.Index := k;
            blk.Offset := ref.Blocks[k].Offset;
            blk.Size := ref.Blocks[k].Size;
            blk.CRC := ref.Blocks[k].CRC;
            pf.Blocks[need] := blk;
            Inc(need);
          end;

        if pf.Is_New then
            Inc(Result.New_Files)
        else
            Inc(Result.Changed_Files);
        Result.FFiles.Add(pf);
      end;

    for i := 0 to cur_map.Count - 1 do
      if ref_map.IndexOf(cur_map[i]) < 0 then
          Inc(Result.Removed_Files);
  finally
    cur_map.Free;
    ref_map.Free;
  end;
end;

function Apply_File_Blocks(AFile: TPatch_File; const ATarget_Root: string;
  AFetcher: TBlock_Fetcher; out AError: string; out ABlocks_Written: Int64;
  out ABytes_Written: Int64): Boolean;
var
  k, buf_size: Integer;
  path: string;
  fs: TFileStream;
  buf: PByte;
  final_size: Int64;
  failed: Boolean;

  procedure Fail(const AMsg: string);
  begin
    if AError = '' then
        AError := AMsg;
    failed := True;
  end;

begin
  AError := '';
  ABlocks_Written := 0;
  ABytes_Written := 0;
  failed := False;
  path := Patch_Local_Path(ATarget_Root, AFile.Rel_Path);
  ForceDirectories(ExtractFileDir(path));

  try
    if FileExists(path) then
        fs := TFileStream.Create(path, fmOpenReadWrite or fmShareDenyWrite)
    else
        fs := TFileStream.Create(path, fmCreate);
  except
    on e: Exception do
      begin
        AError := 'open failed: ' + AFile.Rel_Path + ': ' + e.Message;
        Exit(False);
      end;
  end;

  buf := nil;
  buf_size := 0;
  try
    for k := 0 to AFile.Block_Count - 1 do
      begin
        if AFile.Blocks[k].Size > buf_size then
          begin
            { Buffer per file, grown to the biggest block in it: the plan is
              ordered, so this allocates a handful of times at most. }
            if buf <> nil then
                FreeMem(buf);
            buf_size := AFile.Blocks[k].Size;
            GetMem(buf, buf_size);
          end;
        FillChar(buf^, AFile.Blocks[k].Size, 0);

        if not Assigned(AFetcher) then
          begin
            Fail('no block provider');
            Break;
          end;

        if not AFetcher(AFile.Rel_Path, AFile.Blocks[k].Index, AFile.Blocks[k].Offset,
          AFile.Blocks[k].Size, buf) then
          begin
            Fail('fetch failed: ' + AFile.Rel_Path + ' block ' +
              IntToStr(AFile.Blocks[k].Index));
            Break;
          end;

        { Check before writing: a provider that returns the wrong bytes must
          never reach the disk. }
        if Digest_CRC(buf^, AFile.Blocks[k].Size) <> AFile.Blocks[k].CRC then
          begin
            Fail('crc mismatch after fetch: ' + AFile.Rel_Path + ' block ' +
              IntToStr(AFile.Blocks[k].Index));
            Break;
          end;

        fs.Position := AFile.Blocks[k].Offset;
        fs.WriteBuffer(buf^, AFile.Blocks[k].Size);
        Inc(ABlocks_Written);
        Inc(ABytes_Written, AFile.Blocks[k].Size);
      end;

    { Length last: a shrink drops the old tail, a grow leaves real zeros behind
      the last written block. Skipped on failure, so a partial transfer never
      truncates bytes it did not replace - the next sync recomputes CRCs from
      what is actually on disk and heals it. }
    final_size := fs.Size;
    if (not failed) and (final_size <> AFile.Size) then
      try
        fs.Size := AFile.Size;
        final_size := AFile.Size;
      except
        on e: Exception do
            Fail('resize failed: ' + AFile.Rel_Path + ': ' + e.Message);
      end;
  finally
    if buf <> nil then
        FreeMem(buf);
    fs.Free;
  end;

  if (not failed) and (final_size <> AFile.Size) then
      Fail('final size wrong: ' + AFile.Rel_Path);

  Result := not failed;
end;

procedure Apply_Patch_Plan(APlan: TPatch_Plan; const ATarget_Root: string;
  AFetcher: TBlock_Fetcher; out AError: string; out ABlocks_Written: Int64;
  out ABytes_Written: Int64; out AVerified: Boolean);
var
  i: Integer;
  blk, byt: Int64;
  err: string;
begin
  AError := '';
  ABlocks_Written := 0;
  ABytes_Written := 0;
  AVerified := True;

  for i := 0 to APlan.Count - 1 do
    begin
      if not Apply_File_Blocks(APlan[i], ATarget_Root, AFetcher, err, blk, byt) then
        begin
          { Stop at the first failure: continuing would make the caller believe
            later files were written on top of a state that is not fine. }
          AVerified := False;
          AError := err;
          Break;
        end;
      Inc(ABlocks_Written, blk);
      Inc(ABytes_Written, byt);
    end;
end;

end.
