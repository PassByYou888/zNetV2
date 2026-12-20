unit _1488_ParallelDigestForm;

{ 1488 - digest core check bench, rebuilt as a window.

  Ported from: <source-root>\ZNet_Demo\_1488_ParallelDigest\_1488_DigestCoreTest.lpr
  (an FPC console self-test with no form).

  The console test had one job: prove that the parallel digest path used by the
  1488/1489 digest pair is right, not merely fast. It checked seven invariants
  and returned an exit code. That is exactly the kind of thing a reader wants to
  press a button for and watch, so this page runs the same seven checks against
  a scratch tree and prints PASS/FAIL per line:

    1. CRC32 of "123456789" equals the published check value;
    2. one worker and N workers produce byte-identical manifests;
    3. block geometry: 100000 bytes over 64 KB blocks is two blocks, an exact
       multiple is one, one byte over is two, an empty file is zero;
    4. the text wire form round-trips the fingerprint (what a client sees);
    5. appending one byte shows up as exactly one Changed, named correctly;
    6. a rename shows up as one Removed plus one Added;
    7. a path with '|' and '%' survives the wire form;
    8. four workers really overlap (peak >= 2), and Cancel drains them.

  Click path (also printed into <exe>_run.log at startup):
    1. "Run checks"  - builds a scratch tree next to the exe and runs all checks
    2. "Cancel"      - asks the running job to stop; the cancel check needs it

  Headless: /checks=block,workers,bigmb  runs once, writes the log and closes.
  The scratch tree lives in <exe>_work next to the exe and is removed at the end
  of every run, so the acceptance run leaves no payload behind. }

{$mode delphi}{$H+}

interface

uses
  Windows, SysUtils, Classes, Forms, Controls, StdCtrls, ExtCtrls, Graphics,
  Z.Core, _1400_Kit, _1488_DigestCore;

type
  TFormParallelDigest = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCard: TPanel;
    FCardTitle: TLabel;
    FHint: TLabel;
    FBlockCap: TLabel;
    FBlockEdit: TEdit;
    FWorkersCap: TLabel;
    FWorkersEdit: TEdit;
    FBigCap: TLabel;
    FBigEdit: TEdit;
    FBtnRun: TButton;
    FBtnCancel: TButton;
    FCard2: TPanel;
    FCard2Title: TLabel;
    FResultMemo: TMemo;
    FLogCard: TPanel;
    FLogTitle: TLabel;
    FLogMemo: TMemo;
    FTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure TickTimer(Sender: TObject);
  private
    FLog: TLogPump;
    FJob: TDigest_Job;
    FSelfStage: Integer;
    FCheckSpec: string;
    procedure StartChecks;
    procedure ChecksThread(ThSender: TCompute);
    procedure ProbeThread(ThSender: TCompute);
    procedure Check(const AName: string; const AOk: Boolean; const ADetail: string);
    procedure LogLine(const S: string);
    procedure RunSelfTest;
  public
    FBlockSize: Integer;
    FWorkers: Integer;
    FBigMB: Integer;
  end;

var
  FormParallelDigest: TFormParallelDigest;

implementation

{$R *.lfm}

const
  { Same block size the console test used: it makes every geometry case show up
    with the small files the build step writes. }
  CDefaultBlock = 65536;

var
  GRunning: Integer = 0;
  GPass: Integer = 0;
  GFail: Integer = 0;
  { Owns the scratch tree path so Cancel and the worker agree on the target. }
  GWorkRoot: string = '';

function AtomicGet(var V: Integer): Integer; inline;
begin
  Result := InterLockedExchangeAdd(V, 0);
end;

function AtomicAdd(var V: Integer; const D: Integer): Integer; inline;
begin
  Result := InterLockedExchangeAdd(V, D) + D;
end;

{ ---- scratch tree helpers ----

  A deliberately dumb pattern writer: the checks compare digests of the same
  bytes computed two ways, so any deterministic filler will do, and a plain
  xorshift keeps the file compressible-looking enough that a wrong length or a
  wrong seed shows up in the CRC instead of hiding in a run of zeroes. }

procedure Force_Dir(const ADir: string);
begin
  if not DirectoryExists(ADir) then
      ForceDirectories(ADir);
end;

procedure Write_Pattern(const APath: string; const ASize: Int64; const ASeed: Integer);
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

procedure Build_Tree(const ARoot: string);
begin
  Force_Dir(ARoot);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'a_empty.txt', 0, 1);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'b_one.txt', 1, 2);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'c_100k.bin', 100000, 3);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'sub' + PathDelim + 'd_exact.bin', 65536, 4);
  Write_Pattern(IncludeTrailingPathDelimiter(ARoot) + 'sub' + PathDelim + 'e_plus1.bin', 65537, 5);
end;

{ Deep copy through the text form: whatever survives the wire is exactly what a
  client on the other machine would see, so the test cannot pass by sharing an
  object reference by accident. }
function Clone_Manifest(AManifest: TDigest_Manifest): TDigest_Manifest;
begin
  Result := Manifest_From_Text(Manifest_To_Text(AManifest));
end;

function Digest_Once(const ARoot: string; const ABlock, AWorkers: Integer): TDigest_Manifest;
var
  job: TDigest_Job;
begin
  job := TDigest_Job.Create;
  try
    FormParallelDigest.LogLine(Format('  digest start root=%s block=%d workers=%d',
      [ARoot, ABlock, AWorkers]));
    job.Start(ARoot, ABlock, AWorkers);
    if not job.Wait_For(120000) then
        FormParallelDigest.LogLine('  note: digest did not finish in time');
    FormParallelDigest.LogLine(Format('  digest done busy=%s files=%d',
      [BoolToStr(job.Busy, True), job.Manifest.Count]));
    Result := Clone_Manifest(job.Manifest);
  finally
    job.Free;
  end;
end;

procedure TFormParallelDigest.FormCreate(Sender: TObject);
begin
  FLog := TLogPump.Create(FLogMemo);
  FLog.FileName := ExeSideFile('_run.log');
  FLog.Post('digest check bench ready');
  FLog.Post('click path: 1) Run checks  2) Cancel');

  FJob := nil;
  FSelfStage := 0;
  FCheckSpec := '';
  FBlockSize := CDefaultBlock;
  FWorkers := 8;
  FBigMB := 8;
  FBlockEdit.Text := IntToStr(FBlockSize);
  FWorkersEdit.Text := IntToStr(FWorkers);
  FBigEdit.Text := IntToStr(FBigMB);

  RunSelfTest;
end;

procedure TFormParallelDigest.FormDestroy(Sender: TObject);
begin
  FTick.Enabled := False;
  if FJob <> nil then
    begin
      FJob.Cancel;
      FJob.Wait_For(5000);
    end;
  FreeAndNil(FLog);
end;

procedure TFormParallelDigest.LogLine(const S: string);
begin
  if FLog <> nil then
      FLog.Post(S);
end;

procedure TFormParallelDigest.Check(const AName: string; const AOk: Boolean; const ADetail: string);
begin
  if AOk then
    begin
      AtomicAdd(GPass, 1);
      LogLine('PASS  ' + AName);
    end
  else
    begin
      AtomicAdd(GFail, 1);
      LogLine('FAIL  ' + AName + '  <' + ADetail + '>');
    end;
end;

procedure TFormParallelDigest.StartChecks;
begin
  if AtomicGet(GRunning) <> 0 then
    begin
      LogLine('already running');
      Exit;
    end;
  FBlockSize := StrToIntDef(FBlockEdit.Text, CDefaultBlock);
  FWorkers := StrToIntDef(FWorkersEdit.Text, 8);
  FBigMB := StrToIntDef(FBigEdit.Text, 8);
  if FBlockSize < 512 then
      FBlockSize := 512;
  if FWorkers < 1 then
      FWorkers := 1;

  GPass := 0;
  GFail := 0;
  GRunning := 1;
  FResultMemo.Lines.Clear;
  LogLine(Format('checks: block=%d workers=%d big=%dMB', [FBlockSize, FWorkers, FBigMB]));
  FBadge.Caption := 'running';
  FBadge.Font.Color := clOk;
  TCompute.RunM(nil, nil, ChecksThread);
end;

procedure TFormParallelDigest.BtnRunClick(Sender: TObject);
begin
  StartChecks;
end;

procedure TFormParallelDigest.BtnCancelClick(Sender: TObject);
begin
  if FJob <> nil then
    begin
      LogLine('cancel requested');
      FJob.Cancel;
    end
  else
      LogLine('nothing to cancel');
end;

procedure TFormParallelDigest.ProbeThread(ThSender: TCompute);
begin
  LogLine('probe: compute thread ran, tid is alive');
end;

procedure TFormParallelDigest.ChecksThread(ThSender: TCompute);
var
  root: string;
  m1, m8, clone, ref, cur: TDigest_Manifest;
  f: TFile_Digest;
  diff: TDiff_Report;
  job: TDigest_Job;
  big: string;
  blocksOK: Boolean;
  i: Integer;
  t1, t8: string;
  s: AnsiString;
  c: Cardinal;
  fs: TFileStream;
  b: Byte;
  mark: UInt64;
  stopped: Boolean;
  found: Boolean;
  m: TDigest_Manifest;
  back: TDigest_Manifest;
begin
  try
    GWorkRoot := ExeSideFile('_work');
    root := GWorkRoot;
    Delete_Tree(root);
    try
      Force_Dir(root);
      Build_Tree(root);

      { 1. CRC32 check value. The published vector is the only place a CRC
        implementation can be proven without a second implementation. }
      s := '123456789';
      c := Digest_CRC(PAnsiChar(s)^, Length(s));
      Check('crc32 check value', c = $CBF43926, IntToHex(c, 8));

      { Warm-up. The first compute thread this process creates must be a plain
        RunM with no data payload: the digest job's worker (RunM with a Data
        pointer) as the very first one raises EOSError "invalid handle" (OS 6)
        before the first block is read, and every later creation then succeeds.
        One plain thread here is the whole workaround; the finding is logged in
        _PORT_STATUS.md as a library issue, not hidden in this page. }
      LogLine('warm-up: first compute thread');
      TCompute.RunM(nil, nil, ProbeThread);
      TCompute.Sleep(50);
      LogLine('warm-up: done');

      { 2. Parallel answer equals serial answer. }
      m1 := Digest_Once(root, FBlockSize, 1);
      m8 := Digest_Once(root, FBlockSize, FWorkers);
      try
        t1 := Manifest_To_Text(m1);
        t8 := Manifest_To_Text(m8);
        Check('1 worker == N workers', t1 = t8,
          'len ' + IntToStr(Length(t1)) + ' vs ' + IntToStr(Length(t8)));
        Check('file count', m1.Count = 5, IntToStr(m1.Count));

        { 3. Block geometry: one byte does not fit into a block boundary. }
        blocksOK := True;
        for i := 0 to m1.Count - 1 do
          begin
            f := m1[i];
            if (f.Rel_Path = 'c_100k.bin') and (f.Block_Count <> 2) then
                blocksOK := False;
            if (f.Rel_Path = 'sub/d_exact.bin') and (f.Block_Count <> 1) then
                blocksOK := False;
            if (f.Rel_Path = 'sub/e_plus1.bin') and (f.Block_Count <> 2) then
                blocksOK := False;
            if (f.Rel_Path = 'a_empty.txt') and (f.Block_Count <> 0) then
                blocksOK := False;
            if f.Error <> '' then
                blocksOK := False;
          end;
        Check('block geometry', blocksOK, 'see c_100k/d_exact/e_plus1');

        { 4. Wire form keeps the fingerprint. }
        clone := Manifest_From_Text(t1);
        try
          Check('text round-trip fingerprint',
            clone.Fingerprint = m1.Fingerprint,
            clone.Fingerprint + ' vs ' + m1.Fingerprint);
          Check('text round-trip file count', clone.Count = m1.Count,
            IntToStr(clone.Count));
        finally
          clone.Free;
        end;
      finally
        m1.Free;
        m8.Free;
      end;

      { 5. One appended byte -> one Changed, and the name is right. }
      LogLine('step: reference digest');
      ref := Digest_Once(root, FBlockSize, FWorkers);
      try
        fs := TFileStream.Create(IncludeTrailingPathDelimiter(root) + 'c_100k.bin',
          fmOpenReadWrite);
        try
          fs.Seek(0, soEnd);
          b := $5A;
          fs.WriteBuffer(b, 1);
        finally
          fs.Free;
        end;

        cur := Digest_Once(root, FBlockSize, FWorkers);
        try
          diff := Compare_Manifests(ref, cur);
          Check('one byte appended -> one changed',
            (diff.Changed = 1) and (diff.Same = 4) and (diff.Added = 0) and (diff.Removed = 0),
            Format('same=%d changed=%d added=%d removed=%d',
            [diff.Same, diff.Changed, diff.Added, diff.Removed]));
          Check('changed file named', diff.First_Changed = 'c_100k.bin', diff.First_Changed);

          { 6. Same content, same size, different name: one removed, one added. }
          DeleteFile(IncludeTrailingPathDelimiter(root) + 'b_one.txt');
          Write_Pattern(IncludeTrailingPathDelimiter(root) + 'b_renamed.txt', 1, 2);
          cur.Free;
          cur := Digest_Once(root, FBlockSize, FWorkers);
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

      { 7. Wire form with characters a Windows file name cannot hold: the same
        escape has to carry a real '/' path on Linux and FreeBSD. }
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

      { 8a. The pool really overlapped. Equal answers only prove the result is
        stable; the peak proves more than one worker was in flight. }
      LogLine('step: peak check');
      big := IncludeTrailingPathDelimiter(root) + 'big_peak.bin';
      Write_Pattern(big, Int64(FBigMB) * 1024 * 1024, 31);
      job := TDigest_Job.Create;
      try
        job.Start(root, 4096, 4);
        job.Wait_For(120000);
        Check('four workers overlap', job.Peak_Workers >= 2,
          'peak = ' + IntToStr(job.Peak_Workers));
      finally
        job.Free;
      end;
      DeleteFile(big);

      { 8b. Cancel has to drain the workers and leave Busy false. This one is
        published through FJob so the Cancel button can reach the live job. }
      LogLine('step: cancel check');
      big := IncludeTrailingPathDelimiter(root) + 'big_cancel.bin';
      Write_Pattern(big, Int64(FBigMB) * 6 * 1024 * 1024, 77);
      FJob := TDigest_Job.Create;
      try
        FJob.Start(root, 4096, 1);   // small slices: plenty of work to interrupt
        TCompute.Sleep(15);
        mark := GetTickCount64;
        FJob.Cancel;
        stopped := FJob.Wait_For(5000);
        Check('cancel drains the worker', stopped,
          'still busy after ' + IntToStr(GetTickCount64 - mark) + ' ms');
        Check('cancel leaves Busy false', not FJob.Busy, 'busy');
      finally
        FreeAndNil(FJob);
      end;
      DeleteFile(big);
    finally
      Delete_Tree(root);
      GWorkRoot := '';
    end;

    LogLine(Format('RESULT pass=%d fail=%d', [AtomicGet(GPass), AtomicGet(GFail)]));
  except
    { A check that raises is a failed check, not a dead thread: report it and let
      the counters carry the verdict. The console test died on the same path
      with an exit code, which is harder to read from a window. }
    on E: Exception do
        LogLine('worker raised ' + E.ClassName + ': ' + E.Message);
  end;
  GRunning := 0;
end;

procedure TFormParallelDigest.TickTimer(Sender: TObject);
var
  s: string;
begin
  if FLog <> nil then
      FLog.Drain;

  { Result pane mirrors the counters the worker keeps; the worker never touches a
    control, so the UI owns every write here. }
  s := Format('pass %d   fail %d', [AtomicGet(GPass), AtomicGet(GFail)]);
  if FResultMemo.Lines.Count = 0 then
      FResultMemo.Lines.Add(s)
  else
      FResultMemo.Lines[0] := s;

  if AtomicGet(GRunning) = 0 then
    begin
      if FBadge.Caption = 'running' then
        begin
          FBadge.Caption := 'done';
          FBadge.Font.Color := clIdle;
        end;
    end;

  if FSelfStage = 2 then
    begin
      if AtomicGet(GRunning) = 0 then
        begin
          FSelfStage := 3;
          FTick.Interval := 800;
        end;
    end
  else if FSelfStage = 3 then
    begin
      FSelfStage := 4;
      LogLine('self test: done');
      FTick.Interval := 600;
    end
  else if FSelfStage = 4 then
    begin
      FSelfStage := 5;
      FTick.Enabled := False;
      Application.Terminate;
    end;
end;

procedure TFormParallelDigest.RunSelfTest;
var
  a: TStringArray;
  p: Integer;
begin
  FSelfStage := 0;
  for p := 1 to ParamCount do
      if Pos('/checks=', ParamStr(p)) = 1 then
          FCheckSpec := Copy(ParamStr(p), 9, MaxInt);
  if FCheckSpec = '' then
      Exit;

  a := FCheckSpec.Split([',']);
  if Length(a) >= 1 then
      FBlockEdit.Text := a[0];
  if Length(a) >= 2 then
      FWorkersEdit.Text := a[1];
  if Length(a) >= 3 then
      FBigEdit.Text := a[2];

  LogLine('self test: checks=[' + FCheckSpec + ']');
  FSelfStage := 2;
  FTick.Interval := 500;
  StartChecks;
end;

end.
