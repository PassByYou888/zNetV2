unit _1488_DigestCore;
{ *
  Parallel file-digest engine for the C4 digest station (1488 server / 1489
  client).

  Why this unit exists separately: the same code has to run inside the VCL demo
  on Windows *and* inside a console test on FreeBSD / Debian / macOS. So it may
  only depend on System / Classes plus Z.Core - no VCL, no LCL, no Windows API,
  no RTL unit that FPC does not ship.

  Threading: Z.Core's TCompute pool. The engine never creates TThread
  descendants of its own; it publishes a fixed number of worker tasks into the
  Z pool and every worker pulls whole blocks from one atomic cursor. Two
  reasons:
    * one task per 64 KB block would pay a dispatcher round-trip per block and
      swamp the queue on a large tree;
    * a fixed worker count keeps the per-worker file handle useful, which buys
      more than perfect load balance on a tree of ordinary files.

  Determinism: the manifest is built from a sorted path list, and a file's
  fingerprint is a CRC over its block-CRC array in block order - not over the
  raw bytes. "Same file" therefore means "same size, same block size, same
  block checksums", which is exactly what a re-scan on another machine can
  prove without shipping the bytes.
}
{$IFDEF FPC}
{$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  {$IFNDEF FPC}
  Winapi.Windows,   // GetTickCount64; FPC keeps it in SysUtils
  {$ENDIF FPC}
  SysUtils, Classes, Z.Core;

type
  { * Own alias instead of TStringArray: the RTL name moved between Delphi
      versions, and this unit must compile on every compiler in the matrix. }
  TStr_Array = array of string;

const
  CDigest_Block_Size  = 64 * 1024;   // 64 KB: fits L2, keeps CRC calls cheap
  CDigest_Min_Block   = 1 * 1024;
  CDigest_Max_Block   = 4 * 1024 * 1024;
  CDigest_Max_Files   = 20000;       // a demo, not a backup product
  CDigest_Max_Workers = 32;
  { * Reparse point on Windows, symlink bit on Unix. Spelled as a literal
      because faSymLink is flagged "platform specific" by both compilers even
      though the value is the same everywhere. }
  CAttr_Link = $00000400;

type
  { * One block of one file. Offset is absolute inside the file, so a worker
      can seek without knowing anything about the blocks before it. }
  TBlock_Digest = record
    Offset: Int64;
    Size: Integer;
    CRC: Cardinal;
  end;

  TFile_Digest = class(TObject)
  public
    Rel_Path: string;          // path relative to the scan root, '/' separated
    Size: Int64;
    File_CRC: Cardinal;        // CRC over the block-CRC array, not over bytes
    Blocks: array of TBlock_Digest;
    Error: string;             // read failure text, empty when fully read
    constructor Create;
    function Block_Count: Integer;
  end;

  TDigest_Manifest = class(TObject)
  private
    FFiles: TList;             // owns TFile_Digest
    function Get_File(Index: Integer): TFile_Digest;
  public
    Root: string;
    Block_Size: Integer;
    Host_Name: string;
    Stamp: TDateTime;
    constructor Create;
    destructor Destroy; override;
    function Add_File(const ARel_Path: string; ASize: Int64): TFile_Digest;
    procedure Clear;
    function Count: Integer;
    property Files[Index: Integer]: TFile_Digest read Get_File; default;
    function Total_Blocks: Int64;
    function Total_Bytes: Int64;
    { * Stable short id of the whole manifest: an order-sensitive CRC over
        "relpath|size|fileCRC" lines. A rename, a resize and a single flipped
        byte all change it. }
    function Fingerprint: string;
  end;

  { * Difference between a reference manifest and a freshly computed one. }
  TDiff_Report = record
    Same: Integer;
    Changed: Integer;
    Added: Integer;
    Removed: Integer;
    First_Changed: string;
    First_Added: string;
    First_Removed: string;
  end;

  TDigest_Progress = record
    Files_Total: Integer;
    Blocks_Done: Int64;
    Blocks_Total: Int64;
    Bytes_Done: Int64;
    Bytes_Total: Int64;
  end;

  { * Per-worker scratch. One open handle at a time: tasks are ordered by file,
      so a worker re-opens only when it crosses a file boundary. }
  TWorker_Slot = record
    Buf: PByte;
    Buf_Size: Integer;
    Cur_File: Integer;
    Stream: TFileStream;
  end;

  TDigest_Job = class(TObject)
  private
    FRoot: string;
    FBlock_Size: Integer;
    FWorkers: Integer;
    FManifest: TDigest_Manifest;
    FPaths: TStringList;              // sorted; Objects[] keeps the file size
    FTasks: array of TBlock_Digest;   // CRC() filled in by the workers
    FTask_File: array of Integer;     // task -> file index
    FTask_Block: array of Integer;    // task -> block index inside that file
    FNext_Task: Integer;
    FDone_Blocks: Int64;
    FDone_Bytes: Int64;
    FTotal_Blocks: Int64;
    FTotal_Bytes: Int64;
    FActive: Integer;
    FDone_Workers: Integer;           // workers that reached Finish_Worker
    FConcurrent: Integer;             // slices running right now
    FPeak_Workers: Integer;           // high-water mark, diagnostics only
    FStop: Integer;                   // 0/1; written by Cancel, read by workers
    FStarted: Boolean;
    FLast_Error: string;
    FElapsed_Ms: Int64;
    FStarted_Tick: UInt64;
    procedure Scan;
    procedure Build_Tasks;
    function Open_Stream(AFile: Integer): TFileStream;
    procedure Run_Slice;
    procedure Finish_Worker;
    procedure Finalize_File_CRCs;
    procedure Worker_Run(Th: TCompute);
  public
    constructor Create;
    destructor Destroy; override;
    { * Scans ARoot and starts the workers. Returns False when the root is not
        a directory. The manifest stays valid - empty - in that case, so the
        caller can still show it. }
    function Start(const ARoot: string; ABlock_Size, AWorkers: Integer): Boolean;
    procedure Cancel;
    function Busy: Boolean;
    { * Blocks the caller. Console tests use it; the UI polls Busy instead. }
    function Wait_For(ATimeout_Ms: Integer): Boolean;
    function Progress: TDigest_Progress;
    property Manifest: TDigest_Manifest read FManifest;
    property Last_Error: string read FLast_Error;
    property Elapsed_Ms: Int64 read FElapsed_Ms;
    { * Highest number of slices that were inside a read at the same time.
      The UI shows it so a user can tell "the pool really ran in parallel"
      from "everything happened to queue up on one worker". }
    property Peak_Workers: Integer read FPeak_Workers;
  end;

{ * Plain CRC32 over a buffer, exposed so a test can pin a known vector. }
function Digest_CRC(const ABuf; ASize: NativeInt): Cardinal;

{ * Wire format and server snapshot share one text form:
      D|relpath|size|blockSize|fileCRC|blockCRC1,blockCRC2,...
    '|', '%' and newlines inside a path are percent-encoded so the split stays
    unambiguous on every platform. }
function Manifest_To_Text(AManifest: TDigest_Manifest): string;
function Manifest_From_Text(const AText: string): TDigest_Manifest;

function Compare_Manifests(AReference, ACurrent: TDigest_Manifest): TDiff_Report;

function Clamp_Block_Size(AValue: Integer): Integer;
function Clamp_Workers(AValue: Integer): Integer;

implementation

function Digest_CRC(const ABuf; ASize: NativeInt): Cardinal;
begin
  if ASize <= 0 then
      Result := 0
  else
      Result := Cardinal(Get_CRC32(PByte(@ABuf), ASize));
end;

function Clamp_Block_Size(AValue: Integer): Integer;
begin
  Result := AValue;
  if Result < CDigest_Min_Block then
      Result := CDigest_Block_Size;
  if Result > CDigest_Max_Block then
      Result := CDigest_Max_Block;
end;

function Clamp_Workers(AValue: Integer): Integer;
begin
  Result := AValue;
  if Result < 1 then
      Result := 1;
  if Result > CDigest_Max_Workers then
      Result := CDigest_Max_Workers;
end;

{ ---------------------------------------------------------------- TFile_Digest }

constructor TFile_Digest.Create;
begin
  inherited Create;
  SetLength(Blocks, 0);
end;

function TFile_Digest.Block_Count: Integer;
begin
  Result := Length(Blocks);
end;

{ ------------------------------------------------------------ TDigest_Manifest }

constructor TDigest_Manifest.Create;
begin
  inherited Create;
  FFiles := TList.Create;
  Block_Size := CDigest_Block_Size;
  Stamp := Now;
end;

destructor TDigest_Manifest.Destroy;
begin
  Clear;
  FFiles.Free;
  inherited Destroy;
end;

function TDigest_Manifest.Get_File(Index: Integer): TFile_Digest;
begin
  Result := TFile_Digest(FFiles[Index]);
end;

function TDigest_Manifest.Add_File(const ARel_Path: string; ASize: Int64): TFile_Digest;
begin
  Result := TFile_Digest.Create;
  Result.Rel_Path := ARel_Path;
  Result.Size := ASize;
  FFiles.Add(Result);
end;

procedure TDigest_Manifest.Clear;
var
  i: Integer;
begin
  for i := 0 to FFiles.Count - 1 do
      TFile_Digest(FFiles[i]).Free;
  FFiles.Clear;
end;

function TDigest_Manifest.Count: Integer;
begin
  Result := FFiles.Count;
end;

function TDigest_Manifest.Total_Blocks: Int64;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FFiles.Count - 1 do
      Inc(Result, TFile_Digest(FFiles[i]).Block_Count);
end;

function TDigest_Manifest.Total_Bytes: Int64;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FFiles.Count - 1 do
      Inc(Result, TFile_Digest(FFiles[i]).Size);
end;

function TDigest_Manifest.Fingerprint: string;
var
  i: Integer;
  f: TFile_Digest;
  line: AnsiString;
  tmp: Cardinal;
  acc: Cardinal;
begin
  acc := 0;
  for i := 0 to FFiles.Count - 1 do
    begin
      f := TFile_Digest(FFiles[i]);
      line := AnsiString(f.Rel_Path + '|' + IntToStr(f.Size) + '|' +
        IntToHex(f.File_CRC, 8) + #10);
      tmp := Cardinal(Get_CRC32(PByte(PAnsiChar(line)), Length(line)));
      acc := acc xor tmp;
      { Order-sensitive mix: a plain xor would ignore permutation, and two trees
        holding the same files in a different order must not collide. }
      acc := (acc shl 1) or (acc shr 31);
    end;
  Result := IntToHex(acc, 8);
end;

{ ------------------------------------------------------------------ TDigest_Job }

constructor TDigest_Job.Create;
begin
  inherited Create;
  FManifest := TDigest_Manifest.Create;
  FPaths := TStringList.Create;
  FPaths.Sorted := True;
  FPaths.Duplicates := dupIgnore;
  FBlock_Size := CDigest_Block_Size;
  FWorkers := 4;
end;

destructor TDigest_Job.Destroy;
begin
  Cancel;
  { The caller must have observed Busy = False before destroying the job; the
    workers hold a raw pointer to us, so freeing early is a use-after-free. }
  FPaths.Free;
  FManifest.Free;
  inherited Destroy;
end;

function TDigest_Job.Open_Stream(AFile: Integer): TFileStream;
var
  full: string;
begin
  full := IncludeTrailingPathDelimiter(FRoot) +
    StringReplace(FPaths[AFile], '/', PathDelim, [rfReplaceAll]);
  Result := TFileStream.Create(full, fmOpenRead or fmShareDenyNone);
end;

procedure TDigest_Job.Scan;

  procedure Walk(const ADir, ARel: string);
  var
    sr: TSearchRec;
    rel: string;
  begin
    if FPaths.Count >= CDigest_Max_Files then
        Exit;
    if FindFirst(IncludeTrailingPathDelimiter(ADir) + '*', faAnyFile, sr) <> 0 then
        Exit;
    try
      repeat
        if (sr.Name = '.') or (sr.Name = '..') then
            Continue;
        { Directories are entered, symlinked directories are not: a link that
          points at its own parent would make the scan unbounded, and a digest
          tool that quietly walked in circles is worse than one that skips it. }
        if (sr.Attr and faDirectory) <> 0 then
          begin
            if (sr.Attr and CAttr_Link) = 0 then
                Walk(IncludeTrailingPathDelimiter(ADir) + sr.Name,
                  ARel + sr.Name + '/');
          end
        else
          begin
            rel := ARel + sr.Name;
            if FPaths.IndexOf(rel) < 0 then
                FPaths.AddObject(rel, TObject(Pointer(NativeInt(sr.Size))));
          end;
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
  end;

begin
  FPaths.Clear;
  if not DirectoryExists(FRoot) then
    begin
      FLast_Error := 'root is not a directory: ' + FRoot;
      Exit;
    end;
  Walk(FRoot, '');
end;

procedure TDigest_Job.Build_Tasks;
var
  i, b, blocks, n: Integer;
  f: TFile_Digest;
  sz: Int64;
  off: Int64;
  left: Int64;
begin
  { Files are appended in sorted order, so manifest index == file index and the
    task table needs no second lookup. }
  FManifest.Clear;
  FManifest.Root := FRoot;
  FManifest.Block_Size := FBlock_Size;
  FManifest.Stamp := Now;

  FTotal_Blocks := 0;
  FTotal_Bytes := 0;
  n := 0;
  for i := 0 to FPaths.Count - 1 do
    begin
      sz := Int64(NativeInt(Pointer(FPaths.Objects[i])));
      f := FManifest.Add_File(FPaths[i], sz);
      if sz > 0 then
          blocks := Integer((sz + FBlock_Size - 1) div FBlock_Size)
      else
          blocks := 0;
      SetLength(f.Blocks, blocks);
      off := 0;
      left := sz;
      for b := 0 to blocks - 1 do
        begin
          f.Blocks[b].Offset := off;
          if left > FBlock_Size then
              f.Blocks[b].Size := FBlock_Size
          else
              f.Blocks[b].Size := Integer(left);
          f.Blocks[b].CRC := 0;
          Inc(off, f.Blocks[b].Size);
          Dec(left, f.Blocks[b].Size);
        end;
      Inc(FTotal_Blocks, blocks);
      Inc(FTotal_Bytes, sz);
    end;

  SetLength(FTasks, Integer(FTotal_Blocks));
  SetLength(FTask_File, Integer(FTotal_Blocks));
  SetLength(FTask_Block, Integer(FTotal_Blocks));
  n := 0;
  for i := 0 to FManifest.Count - 1 do
    begin
      f := FManifest[i];
      for b := 0 to f.Block_Count - 1 do
        begin
          FTasks[n] := f.Blocks[b];
          FTask_File[n] := i;
          FTask_Block[n] := b;
          Inc(n);
        end;
    end;
end;

function TDigest_Job.Start(const ARoot: string; ABlock_Size, AWorkers: Integer): Boolean;
var
  i: Integer;
begin
  if Busy then
      raise Exception.Create('digest job is already running');
  FRoot := ExcludeTrailingPathDelimiter(ARoot);
  FBlock_Size := Clamp_Block_Size(ABlock_Size);
  FWorkers := Clamp_Workers(AWorkers);

  FLast_Error := '';
  FNext_Task := 0;
  FDone_Blocks := 0;
  FDone_Bytes := 0;
  FActive := 0;
  FDone_Workers := 0;
  FConcurrent := 0;
  FPeak_Workers := 0;
  FStop := 0;
  FStarted_Tick := GetTickCount64;
  FElapsed_Ms := 0;
  FStarted := False;

  Scan;
  Build_Tasks;

  if FTotal_Blocks = 0 then
    begin
      { An empty tree still produces a valid, empty manifest. }
      FElapsed_Ms := Int64(GetTickCount64 - FStarted_Tick);
      FStarted := True;
      Result := FLast_Error = '';
      Exit;
    end;

  FActive := FWorkers;
  for i := 1 to FWorkers do
    { Data carries the job because the worker itself has to release the counter
      that belongs to this object; Obj stays nil so the pool never touches our
      lifetime. No OnDone is passed on purpose - see Worker_Run. }
    TCompute.RunM(Pointer(Self), nil, Worker_Run);

  FStarted := True;
  Result := True;
end;

procedure TDigest_Job.Worker_Run(Th: TCompute);
begin
  { Why the counter is released here and not in an OnDone callback: TCompute
    delivers OnDone through the main thread's soft-synchronisation queue
    (Z.Core.ComputeThread.inc: "SyncM(Self, Done_Sync)"). A host that does not
    pump that queue - a console probe, or a form whose timer only calls its own
    transport progress - would then never see the job finish: every block lands
    (Progress shows done = total) while Busy stays True forever. The 1490 server
    hit exactly that: "scan started" with no "scan finished" for 44 s.

    Releasing the job from the worker itself makes Busy independent of who
    pumps what. The try/finally guarantees it even if Run_Slice raises. }
  try
    Run_Slice;
  finally
    Finish_Worker;
  end;
end;

procedure TDigest_Job.Run_Slice;
var
  slot: TWorker_Slot;
  idx: Integer;
  f: TFile_Digest;
  n: Integer;
  crc: Cardinal;
  c: Integer;
begin
  FillChar(slot, SizeOf(slot), 0);
  slot.Buf_Size := FBlock_Size;
  GetMem(slot.Buf, slot.Buf_Size);
  slot.Cur_File := -1;
  { Diagnostic only: a benign race on FPeak_Workers is fine, the value is read
    by the UI after Busy turns False. }
  c := AtomInc(FConcurrent);
  if c > FPeak_Workers then
      FPeak_Workers := c;
  try
    while FStop = 0 do
      begin
        idx := AtomInc(FNext_Task) - 1;
        if idx >= Length(FTasks) then
            Break;

        if FTask_File[idx] <> slot.Cur_File then
          begin
            FreeAndNil(slot.Stream);
            slot.Cur_File := FTask_File[idx];
            try
              slot.Stream := Open_Stream(FTask_File[idx]);
            except
              on e: Exception do
                begin
                  { One unreadable file must not kill the run; the manifest
                    keeps the reason and the UI shows it. }
                  f := FManifest[FTask_File[idx]];
                  f.Error := e.Message;
                  slot.Cur_File := -1;
                  Continue;
                end;
            end;
          end;

        try
          slot.Stream.Position := FTasks[idx].Offset;
          n := slot.Stream.Read(slot.Buf^, FTasks[idx].Size);
          if n < 0 then
              n := 0;
          crc := Digest_CRC(slot.Buf^, n);
          { Each task slot is written by exactly one worker, so no lock is
            needed here; the counters below are the only shared state. }
          FTasks[idx].CRC := crc;
          f := FManifest[FTask_File[idx]];
          f.Blocks[FTask_Block[idx]].CRC := crc;
          { A short read means the file shrank while we were hashing it. Keep
            the partial CRC and flag the file instead of pretending it is fine. }
          if n <> FTasks[idx].Size then
              f.Error := 'short read: wanted ' + IntToStr(FTasks[idx].Size) +
                ' bytes, got ' + IntToStr(n);
          AtomInc(FDone_Blocks);
          AtomInc(FDone_Bytes, n);
        except
          on e: Exception do
            begin
              f := FManifest[FTask_File[idx]];
              f.Error := e.Message;
            end;
        end;
      end;
  finally
    AtomDec(FConcurrent);
    FreeAndNil(slot.Stream);
    if slot.Buf <> nil then
        FreeMem(slot.Buf);
  end;
end;

procedure TDigest_Job.Finish_Worker;
begin
  { Order matters. Busy is derived from FActive, so the counter must reach 0
    only after the per-file CRCs are folded: otherwise a reader polling Busy
    could observe "finished" while Finalize_File_CRCs is still writing. The
    completed-worker count identifies the last one in (it works for a single
    worker too), that worker finalises, and only then does FActive drop to 0.
    One plain int store is enough for the publish: every other write happened
    before it, and a reader only looks once Busy is False. }
  if AtomInc(FDone_Workers) = FWorkers then
    begin
      Finalize_File_CRCs;
      FActive := 0;
    end;
end;

procedure TDigest_Job.Finalize_File_CRCs;
var
  i, b, n: Integer;
  f: TFile_Digest;
  buf: array of Cardinal;
  line: AnsiString;
begin
  for i := 0 to FManifest.Count - 1 do
    begin
      f := FManifest[i];
      n := f.Block_Count;
      if n = 0 then
        begin
          f.File_CRC := 0;
          Continue;
        end;
      SetLength(buf, n);
      for b := 0 to n - 1 do
          buf[b] := f.Blocks[b].CRC;
      f.File_CRC := Cardinal(Get_CRC32(PByte(@buf[0]), n * SizeOf(Cardinal)));
      SetLength(buf, 0);
      line := AnsiString(f.Rel_Path);
    end;
  FElapsed_Ms := Int64(GetTickCount64 - FStarted_Tick);
end;

function TDigest_Job.Busy: Boolean;
begin
  Result := FActive > 0;
end;

procedure TDigest_Job.Cancel;
begin
  FStop := 1;
end;

function TDigest_Job.Wait_For(ATimeout_Ms: Integer): Boolean;
var
  mark: UInt64;
begin
  mark := GetTickCount64;
  while Busy do
    begin
      if (ATimeout_Ms > 0) and (Int64(GetTickCount64 - mark) > Cardinal(ATimeout_Ms)) then
          Exit(False);
      Check_Soft_Thread_Synchronize(5);
    end;
  Result := True;
end;

function TDigest_Job.Progress: TDigest_Progress;
begin
  Result.Files_Total := FManifest.Count;
  Result.Blocks_Done := FDone_Blocks;
  Result.Blocks_Total := FTotal_Blocks;
  Result.Bytes_Done := FDone_Bytes;
  Result.Bytes_Total := FTotal_Bytes;
end;

{ --------------------------------------------------------------- serialisation }

function Escape_Path(const S: string): string;
begin
  Result := StringReplace(S, '%', '%25', [rfReplaceAll]);
  Result := StringReplace(Result, '|', '%7C', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '%0A', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '%0D', [rfReplaceAll]);
end;

function Unescape_Path(const S: string): string;
begin
  Result := StringReplace(S, '%0D', #13, [rfReplaceAll]);
  Result := StringReplace(Result, '%0A', #10, [rfReplaceAll]);
  Result := StringReplace(Result, '%7C', '|', [rfReplaceAll]);
  Result := StringReplace(Result, '%25', '%', [rfReplaceAll]);
end;

function Manifest_To_Text(AManifest: TDigest_Manifest): string;
var
  i, b: Integer;
  f: TFile_Digest;
  sb: TStringBuilder;
begin
  sb := TStringBuilder.Create;
  try
    for i := 0 to AManifest.Count - 1 do
      begin
        f := AManifest[i];
        sb.Append('D|').Append(Escape_Path(f.Rel_Path)).Append('|')
          .Append(IntToStr(f.Size)).Append('|')
          .Append(IntToStr(AManifest.Block_Size)).Append('|')
          .Append(IntToHex(f.File_CRC, 8)).Append('|');
        for b := 0 to f.Block_Count - 1 do
          begin
            if b > 0 then
                sb.Append(',');
            sb.Append(IntToHex(f.Blocks[b].CRC, 8));
          end;
        sb.Append(#10);
      end;
    Result := sb.ToString;
  finally
    sb.Free;
  end;
end;

{ * Splits on '|' only. The path field is percent-encoded, so a '|' inside a
    name can never reach this function. }
procedure Split_Fields(const S: string; var AFields: TStr_Array);
var
  start, i, n: Integer;
begin
  SetLength(AFields, 0);
  n := 0;
  start := 1;
  for i := 1 to Length(S) do
    if S[i] = '|' then
      begin
        SetLength(AFields, n + 1);
        AFields[n] := Copy(S, start, i - start);
        Inc(n);
        start := i + 1;
      end;
  SetLength(AFields, n + 1);
  AFields[n] := Copy(S, start, Length(S));
end;

function Hex32(const S: string): Cardinal;
begin
  Result := Cardinal(StrToInt64Def('$' + Trim(S), 0));
end;

function Manifest_From_Text(const AText: string): TDigest_Manifest;
var
  lines: TStringList;
  i, b, cnt, block_size, blocks: Integer;
  f: TFile_Digest;
  fields: TStr_Array;
  ln, s: string;
  start: Integer;
  sz: Int64;
  left: Int64;
  off: Int64;
begin
  Result := TDigest_Manifest.Create;
  lines := TStringList.Create;
  try
    lines.Text := AText;
    for i := 0 to lines.Count - 1 do
      begin
        ln := Trim(lines[i]);
        if (ln = '') or (Copy(ln, 1, 2) <> 'D|') then
            Continue;
        Split_Fields(ln, fields);
        if Length(fields) < 6 then
            Continue;
        sz := StrToInt64Def(fields[2], 0);
        block_size := StrToIntDef(fields[3], CDigest_Block_Size);
        if block_size < 1 then
            block_size := CDigest_Block_Size;
        Result.Block_Size := block_size;
        f := Result.Add_File(Unescape_Path(fields[1]), sz);
        f.File_CRC := Hex32(fields[4]);

        cnt := 0;
        start := 1;
        if fields[5] <> '' then
          for b := 1 to Length(fields[5]) do
            if (fields[5][b] = ',') or (b = Length(fields[5])) then
              begin
                if b = Length(fields[5]) then
                    s := Copy(fields[5], start, b - start + 1)
                else
                    s := Copy(fields[5], start, b - start);
                SetLength(f.Blocks, cnt + 1);
                f.Blocks[cnt].CRC := Hex32(s);
                f.Blocks[cnt].Size := 0;
                f.Blocks[cnt].Offset := 0;
                Inc(cnt);
                start := b + 1;
              end;

        { Re-derive the block geometry from size and block size; the wire form
          only carries checksums, and both sides must agree on the layout. }
        blocks := 0;
        if sz > 0 then
            blocks := Integer((sz + block_size - 1) div block_size);
        if blocks <> cnt then
            f.Error := 'block count mismatch: header says ' + IntToStr(cnt) +
              ', size implies ' + IntToStr(blocks);
        off := 0;
        left := sz;
        for b := 0 to High(f.Blocks) do
          begin
            f.Blocks[b].Offset := off;
            if left > block_size then
                f.Blocks[b].Size := block_size
            else
                f.Blocks[b].Size := Integer(left);
            Inc(off, f.Blocks[b].Size);
            Dec(left, f.Blocks[b].Size);
          end;
      end;
  finally
    lines.Free;
  end;
end;

function Compare_Manifests(AReference, ACurrent: TDigest_Manifest): TDiff_Report;
var
  i, pos: Integer;
  ref, cur: TFile_Digest;
  map: TStringList;

  function Same_Blocks(A, B: TFile_Digest): Boolean;
  var
    k: Integer;
  begin
    if (A = nil) or (B = nil) then
        Exit(False);
    if (A.Size <> B.Size) or (A.Block_Count <> B.Block_Count) then
        Exit(False);
    for k := 0 to A.Block_Count - 1 do
      if A.Blocks[k].CRC <> B.Blocks[k].CRC then
          Exit(False);
    Result := True;
  end;

begin
  Result.Same := 0;
  Result.Changed := 0;
  Result.Added := 0;
  Result.Removed := 0;
  Result.First_Changed := '';
  Result.First_Added := '';
  Result.First_Removed := '';

  map := TStringList.Create;
  try
    map.Sorted := True;
    map.Duplicates := dupIgnore;
    for i := 0 to AReference.Count - 1 do
        map.AddObject(AReference[i].Rel_Path, AReference[i]);

    for i := 0 to ACurrent.Count - 1 do
      begin
        cur := ACurrent[i];
        { IndexOf is a binary search on the sorted list; a nested loop would
          turn a 20k-file compare into a 400M-iteration stall. }
        pos := map.IndexOf(cur.Rel_Path);
        if pos < 0 then
          begin
            Inc(Result.Added);
            if Result.First_Added = '' then
                Result.First_Added := cur.Rel_Path;
          end
        else
          begin
            ref := TFile_Digest(map.Objects[pos]);
            if Same_Blocks(ref, cur) then
                Inc(Result.Same)
            else
              begin
                Inc(Result.Changed);
                if Result.First_Changed = '' then
                    Result.First_Changed := cur.Rel_Path;
              end;
            map.Objects[pos] := nil;   // mark as visited
          end;
      end;

    for i := 0 to map.Count - 1 do
      if map.Objects[i] <> nil then
        begin
          Inc(Result.Removed);
          if Result.First_Removed = '' then
              Result.First_Removed := map[i];
        end;
  finally
    map.Free;
  end;
end;

end.
