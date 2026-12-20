program _1490_JobProbe;

{ Diagnostic probe for TDigest_Job (the 1488 core the 1490 server relies on).

  Why this exists: the 1490 server logged "scan started" and then never logged
  "scan finished" on a 6-file, 12-block tree, so its manifest was never
  published and the client got "no manifest yet". Before touching either the
  form or the library, this probe isolates the question: does a job with the
  same tree, block size and worker count ever reach Busy = False?

  Usage:
      _1490_JobProbe.exe <root> [workers] [block_size] [timeout_ms]

  Exit codes: 0 = job finished, 1 = job still busy at the deadline,
              2 = job refused to start. }

{$IFDEF FPC}
{$MODE DELPHI}
{$ENDIF FPC}

uses
  SysUtils, DateUtils, Z.Core, _1488_DigestCore;

var
  Root: string;
  Workers, Block, Timeout_Ms: Integer;
  Job: TDigest_Job;
  Tick: TDateTime;
  p: TDigest_Progress;
  spin: Integer;
begin
  Root := ParamStr(1);
  if Root = '' then
      Root := '.';
  Workers := StrToIntDef(ParamStr(2), 4);
  Block := StrToIntDef(ParamStr(3), 65536);
  Timeout_Ms := StrToIntDef(ParamStr(4), 15000);

  if not DirectoryExists(Root) then
    begin
      WriteLn('root not found: ', Root);
      Halt(2);
    end;

  WriteLn(Format('probe: root=%s workers=%d block=%d timeout=%d ms',
    [Root, Workers, Block, Timeout_Ms]));

  Job := TDigest_Job.Create;
  try
    Tick := Now;
    if not Job.Start(Root, Block, Workers) then
      begin
        WriteLn('start refused: ', Job.Last_Error);
        Halt(2);
      end;
    WriteLn(Format('started; manifest has %d file(s), %d block(s)',
      [Job.Manifest.Count, Job.Manifest.Total_Blocks]));

    spin := 0;
    while Job.Busy do
      begin
        p := Job.Progress;
        WriteLn(Format('  busy  %5d ms  files=%d  blocks=%d/%d  bytes=%d/%d',
          [MilliSecondsBetween(Now, Tick), p.Files_Total, p.Blocks_Done,
          p.Blocks_Total, p.Bytes_Done, p.Bytes_Total]));
        Sleep(250);
        Inc(spin);
        if MilliSecondsBetween(Now, Tick) > Timeout_Ms then
          begin
            WriteLn('STILL BUSY after the deadline; workers did not all report done');
            Halt(1);
          end;
      end;

    WriteLn(Format('finished in %d ms; %d file(s), %d block(s), %d bytes, fp %s',
      [MilliSecondsBetween(Now, Tick), Job.Manifest.Count, Job.Manifest.Total_Blocks,
      Job.Manifest.Total_Bytes, Job.Manifest.Fingerprint]));
    WriteLn('RESULT finished');
    Halt(0);
  finally
    Job.Free;
  end;
end.
