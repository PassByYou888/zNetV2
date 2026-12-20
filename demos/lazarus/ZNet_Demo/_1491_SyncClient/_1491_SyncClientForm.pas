{$mode delphi}{$H+}
unit _1491_SyncClientForm;

{ 1491 - incremental sync station, target side.  Partner: 1490.

  What this program is for: hold an old copy of a tree, ask 1490 what the
  correct tree looks like, and repair only the blocks whose CRC differs. At the
  end it rescans its own tree and compares fingerprints with the source; the
  verdict is a fact, not an intention.

  Why the transfer is a state machine instead of a blocking call: the C4 client
  delivers replies on this same thread through FVM.Progress, so a block
  provider that waited inside Apply_Patch_Plan would wait forever. The machine
  therefore works in steps - ask a batch of blocks, receive it, hand the file to
  the shared writer, move on - and the window keeps painting while it runs.

  One implementation of the risky part: writing at an offset, CRC-checking
  before the write and fixing the length all live in _1490_PatchCore. This form
  only decides *which* blocks to ask for and *when*.

  Unattended mode:
      _1491_SyncClient.exe /auto=1 /mode=sync|verify /host=127.0.0.1
          /port=10450 /dir=<target tree> /shot=<png>
  /mode=verify only reports; /mode=sync repairs, then verifies, then quits. }

interface

uses
  Windows, SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4.VM,
  Z.UnicodeMixedLib, Z.MemoryStream,
  LCLIntf, LCLType, SyncObjs, Math, Generics.Collections,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1488_DigestCore, _1490_PatchCore, _1400_Kit, _1440_Page;

const
  CDefault_Port    = 10450;
  CDefault_Workers = 4;
  CDefault_Block   = 64 * 1024;
  CMax_Batch       = 256;          // must not exceed the server's limit
  { Extra rounds allowed for the blocks a server failed to serve. Two is enough
    to ride out a concurrent rescan on the server and short enough that a file
    that is really gone is reported instead of hung on. }
  CRetry_Max       = 2;
  BODY_PT          = 12;           // nothing a person reads goes below this

type
  TClient_Stage = (csIdle, csManifest, csScan, csScan_After, csFetch, csDone);

  { * One received block, kept in memory until the whole file is here. A file
      is written only when every block of it arrived, which is what makes the
      "write at offset" step safe to repeat after a transient failure. }
  TMem_Block = record
    Index: Integer;
    Data: TBytes;
  end;

  TFormSyncClient = class(TForm)
    FVerdict: TLabel;
    FEd_Host: TEdit;
    FEd_Port: TEdit;
    FBtn_Conn: TButton;
    FBtn_Disc: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEd_Dir: TEdit;
    FEd_Workers: TEdit;
    FEd_Block: TEdit;
    FBtn_Sync: TButton;
    FBtn_Verify: TButton;
    FBtn_Cancel: TButton;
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
    FCard1Ctl9: TLabel;
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FCard2Ctl1: TLabel;
    FCard2Ctl3: TLabel;
    FCard2Ctl5: TLabel;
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
    FStatCap6: TLabel;
    FStatVal6: TLabel;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FResultBox: TPaintBox;
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure Btn_Conn_Click(Sender: TObject);
    procedure Btn_Disc_Click(Sender: TObject);
    procedure Btn_Sync_Click(Sender: TObject);
    procedure Btn_Verify_Click(Sender: TObject);
    procedure Btn_Cancel_Click(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FResult: TRowList;



    FVM: TC40_NoAuth_VM_Client;
    FLinked: Boolean;

    FStage: TClient_Stage;
    FMode_Verify: Boolean;         // only report, never write
    FRef: TDigest_Manifest;        // the tree the server says is correct
    FRef_FP: string;
    FJob: TDigest_Job;             // local scan, nil when idle
    FPlan: TPatch_Plan;
    FFile_Idx: Integer;
    { Block indices of the current file that the cache does not hold yet. A
      counter could not work here: the server is allowed to serve a partial
      batch, and advancing by the served count then skipped the block it left
      out - the hole only showed up as a write failure at the end of the file. }
    FQueue: TArray<Integer>;
    FRetry: Integer;               // retry rounds spent on the current file
    FFails: TStringList;           // one line per file that could not be completed
    FCache: array of TMem_Block;
    FCache_For: string;
    FBytes_Fetched: Int64;
    FBlocks_Fetched: Int64;
    FStarted: TDateTime;

    FPending: Boolean;             // one request in flight
    FSent_At: TDateTime;
    FResend: Integer;

    FLast_Tick: TDateTime;

    FLog_Path: string;
    FAuto: Boolean;
    FShot_Pending: Boolean;
    FShot_At: TDateTime;
    FAuto_Shot: string;

    { A requested run waits for the double tunnel to report Connected. Sending
      the very first command before the handshake completes loses it, which is
      why the earlier acceptance runs always showed "no reply yet, resending".
      The request is remembered instead of dropped. }
    FWant_Run: Boolean;
    FWant_Verify: Boolean;
    FWant_Since: TDateTime;

    { Kept as fields because the row is laid out arithmetically on every
      resize: VCL anchors proved unreliable inside the card body here, the
      buttons simply never moved, so the widths are computed from the card
      width instead of trusted to the anchor engine. }
    FBody_Target: TWinControl;

    procedure Layout_Cards;
    procedure Post(const S: string);
    procedure Post_To_File(const S: string);
    function Get_Switch(const Key: string): string;
    function Work_Dir: string;

    procedure Begin_Run(AVerify_Only, AForce: Boolean);
    procedure Stop_Run;
    procedure Ask_Manifest;
    procedure Start_Local_Scan(AAfter_Sync: Boolean);
    procedure After_Scan;
    procedure Next_File;
    procedure Request_Round;
    procedure Build_Queue_From_Cache(pf: TPatch_File);
    procedure Fail_File(const AReason: string);
    function Cache_Has(AIndex: Integer): Boolean;
    function Cache_Fetch(const ARel_Path: string; ABlock_Index: Integer;
      AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
    procedure Finish_Run(const AVerdict: string; AGood: Boolean);
    procedure On_Reply(Sender: TPeerIO; Result_: TDFE);
    procedure Update_Board;
    procedure Timer_Tick(Sender: TObject);
    procedure Shot_And_Quit;
    procedure Do_Shot_Now;
    procedure Take_Shot(const APath: string);
  public
  end;

var
  FormSyncClient: TFormSyncClient;

implementation

{ FPC has no System.IOUtils: the plain file helpers the demo needs. }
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
{$R *.lfm}

{ ------------------------------------------------------------------ helpers }

procedure TFormSyncClient.Post(const S: string);
begin
  FLog.Post(S);
  Post_To_File(S);
end;

procedure TFormSyncClient.Post_To_File(const S: string);
var
  fn: string;
begin
  try
    fn := FLog_Path;
    if fn = '' then
        fn := ExeSideFile('_log.txt');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S + sLineBreak);
  except
  end;
end;

function TFormSyncClient.Get_Switch(const Key: string): string;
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

function TFormSyncClient.Work_Dir: string;
begin
  Result := Trim(FEd_Dir.Text);
  if Result = '' then
      Result := ExtractFilePath(ParamStr(0));
end;

{ --------------------------------------------------------------------- link }

procedure TFormSyncClient.Btn_Conn_Click(Sender: TObject);
var
  port: Integer;
begin
  if FLinked then
      Exit;
  port := StrToIntDef(Trim(FEd_Port.Text), CDefault_Port);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  { FPC's CrossSocket backend cannot handshake (defect #1): name Synapse before the
    C4 client is built, otherwise Progress raises EAccessViolation on every tick. }
  C40_PhysicsClientClass := TPhysicsClient;
  FVM := TC40_NoAuth_VM_Client.Create('');
  { No auto-reconnect: after the first good handshake the P2PVM client keeps
    retrying from Progress, and on FPC that retry is the blocking Synapse
    connect - losing the peer would freeze the window for seconds per tick
    (defect #10). Reconnect stays on the button. }
  FVM.Client.AutomatedConnection := False;
  try
    FVM.Connect(Trim(FEd_Host.Text), IntToStr(port), '');
  except
    on e: Exception do
      begin
        Post('connect failed: ' + e.Message);
        DisposeObject(FVM);
        FVM := nil;
        FState.Caption := '连接失败';
        FState.Font.Color := clBad;
        Exit;
      end;
  end;

  FLinked := True;
  FBtn_Conn.Enabled := False;
  FBtn_Disc.Enabled := True;
  FLamp.Brush.Color := clWarn;
  FLamp.Pen.Color := clWarn;
  FState.Caption := Format('已连接 %s:%d', [Trim(FEd_Host.Text), port]);
  FState.Font.Color := clWarn;
  Post(Format('linked to %s:%d', [Trim(FEd_Host.Text), port]));
end;

procedure TFormSyncClient.Btn_Disc_Click(Sender: TObject);
begin
  if not FLinked then
      Exit;
  Stop_Run;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
  FLinked := False;
  FBtn_Conn.Enabled := True;
  FBtn_Disc.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '未连接';
  FState.Font.Color := clInkSoft;
  Post('disconnected');
end;

{ ---------------------------------------------------------------------- run }

procedure TFormSyncClient.Begin_Run(AVerify_Only, AForce: Boolean);
begin
  if not FLinked then
    begin
      Post('run refused: not linked');
      Finish_Run('还没连接：先点「连接」', False);
      Exit;
    end;
  if (not AForce) and ((FVM = nil) or (not FVM.Connected)) then
    begin
      { Remember the request; the timer fires it once the link is really up.
        AForce is the timer's escape hatch and must NOT re-queue here, otherwise
        an unready link turns into an endless 8-second ping-pong that never
        sends anything - which is exactly what the first version did. }
      FWant_Run := True;
      FWant_Verify := AVerify_Only;
      FWant_Since := Now;
      Post('run queued: waiting for the tunnel to come up');
      Exit;
    end;
  if not DirectoryExists(Work_Dir) then
    begin
      Post('run refused: no such directory ' + Work_Dir);
      Finish_Run('目标目录不存在：' + Work_Dir, False);
      Exit;
    end;
  if (FStage <> csIdle) and (FStage <> csDone) then
    begin
      Post('run refused: a run is already in progress');
      Exit;
    end;

  { A finished run leaves csDone; clear its leftovers so the same window can run
    again without being restarted. }
  if FJob <> nil then
    begin
      if FJob.Busy then
          FJob.Cancel;
      FreeAndNil(FJob);
    end;

  FMode_Verify := AVerify_Only;
  FStarted := Now;
  FBytes_Fetched := 0;
  FBlocks_Fetched := 0;
  FFile_Idx := 0;
  FRetry := 0;
  SetLength(FQueue, 0);
  if FFails <> nil then
      FFails.Clear;
  FResend := 0;
  FPending := False;
  FreeAndNil(FPlan);
  FreeAndNil(FRef);
  SetLength(FCache, 0);
  FStage := csManifest;

  if FMode_Verify then
      Post('run started: verify only')
  else
      Post('run started: sync and verify');
  Ask_Manifest;
end;

procedure TFormSyncClient.Stop_Run;
begin
  if FJob <> nil then
    begin
      if FJob.Busy then
        begin
          FJob.Cancel;
          FJob.Wait_For(3000);
        end;
      FreeAndNil(FJob);
    end;
  FreeAndNil(FPlan);
  FStage := csIdle;
  FPending := False;
end;

procedure TFormSyncClient.Btn_Sync_Click(Sender: TObject);
begin
  Begin_Run(False, False);
end;

procedure TFormSyncClient.Btn_Verify_Click(Sender: TObject);
begin
  Begin_Run(True, False);
end;

procedure TFormSyncClient.Btn_Cancel_Click(Sender: TObject);
begin
  FWant_Run := False;
  if FStage = csIdle then
      Exit;
  Post('cancel requested by the user');
  Stop_Run;
  Finish_Run('已取消', False);
end;

procedure TFormSyncClient.Ask_Manifest;
var
  d: TDFE;
begin
  if FVM = nil then
    begin
      Finish_Run('连接已断开', False);
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(0);
  try
    FPending := True;
    FSent_At := Now;
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Sync', d, On_Reply);
  except
    on e: Exception do
      begin
        FPending := False;
        Post('manifest request failed: ' + e.Message);
        Finish_Run('请求清单失败：' + e.Message, False);
      end;
  end;
end;

procedure TFormSyncClient.Start_Local_Scan(AAfter_Sync: Boolean);
var
  workers, block: Integer;
begin
  FreeAndNil(FJob);
  FJob := TDigest_Job.Create;
  workers := StrToIntDef(Trim(FEd_Workers.Text), CDefault_Workers);
  { The block size comes from the source manifest, not from the edit box. Two
    trees hashed with different block sizes produce different block CRCs and
    different fingerprints, so a local scan with the UI's number would show a
    full transfer and then "verification failed" on data that is identical. }
  if (FRef <> nil) and (FRef.Block_Size > 0) then
    begin
      block := FRef.Block_Size;
      FEd_Block.Text := IntToStr(block);
    end
  else
      block := StrToIntDef(Trim(FEd_Block.Text), CDefault_Block);
  if not FJob.Start(Work_Dir, block, workers) then
    begin
      Post('local scan refused: ' + FJob.Last_Error);
      Finish_Run('本地扫描起不来：' + FJob.Last_Error, False);
      Exit;
    end;
  if AAfter_Sync then
      FStage := csScan_After
  else
      FStage := csScan;
  Post(Format('local scan started: %s, %d workers, %d-byte blocks',
    [Work_Dir, workers, block]));
end;

procedure TFormSyncClient.After_Scan;
var
  plan: TPatch_Plan;
begin
  if FRef = nil then
    begin
      Finish_Run('服务端没有给清单', False);
      Exit;
    end;

  plan := Build_Patch_Plan(FRef, FJob.Manifest);
  FreeAndNil(FPlan);
  FPlan := plan;

  Post(Format('plan: same %d, changed %d, new %d, stray %d; %d block(s), %d bytes to pull',
    [plan.Same_Files, plan.Changed_Files, plan.New_Files, plan.Removed_Files,
    plan.Total_Blocks, plan.Total_Bytes]));

  if FMode_Verify then
    begin
      if plan.Empty then
          Finish_Run(Format('已一致：%d 个文件全部命中', [plan.Same_Files]), True)
      else
          Finish_Run(Format('不一致：变了 %d，多了 %d，少了 %d，没动 %d',
            [plan.Changed_Files, plan.New_Files, plan.Removed_Files, plan.Same_Files]), False);
      Exit;
    end;

  if plan.Empty then
    begin
      Finish_Run(Format('无需传输：%d 个文件已经与源一致', [plan.Same_Files]), True);
      Exit;
    end;

  FFile_Idx := 0;
  FStage := csFetch;
  Next_File;
end;

procedure TFormSyncClient.Next_File;
var
  pf: TPatch_File;
  err, root: string;
  blk, byt: Int64;
  i: Integer;
begin
  root := Work_Dir;
  if FPlan = nil then
    begin
      Finish_Run('内部状态丢失', False);
      Exit;
    end;

  while FFile_Idx < FPlan.Count do
    begin
      pf := FPlan[FFile_Idx];
      if pf.Block_Count = 0 then
        begin
          { Only the length differs: no bytes to fetch, the writer still has to
            run so a stale tail is cut. }
          if not Apply_File_Blocks(pf, Work_Dir, nil, err, blk, byt) then
            begin
              Post('write failed: ' + err);
              Finish_Run('写文件失败：' + err, False);
              Exit;
            end;
          Post(Format('%s: size fixed only (%d bytes)', [pf.Rel_Path, pf.Size]));
          Inc(FFile_Idx);
          Continue;
        end;

      SetLength(FCache, 0);
      FCache_For := pf.Rel_Path;
      SetLength(FQueue, pf.Block_Count);
      for i := 0 to pf.Block_Count - 1 do
          FQueue[i] := pf.Blocks[i].Index;
      FRetry := 0;
      Request_Round;
      Exit;
    end;

  { Everything written. Verify for real: rescan the target and compare the whole
    tree against the source fingerprint, not against what we think we wrote. }
  Post('all files written, rescanning the target to prove it');
  Start_Local_Scan(True);
end;

procedure TFormSyncClient.Request_Round;
var
  pf: TPatch_File;
  d: TDFE;
  take, i: Integer;
begin
  pf := FPlan[FFile_Idx];
  take := Length(FQueue);
  if take > CMax_Batch then
      take := CMax_Batch;
  if take = 0 then
    begin
      { Defensive: the caller only asks when the queue is non-empty, but an
        empty batch would be a silent no-op and the run would sit forever. }
      Post('internal: empty block queue, nothing to request');
      Fail_File('内部队列为空');
      Exit;
    end;

  d := TDFE.Create;
  d.WriteInteger(2);
  d.WriteString(pf.Rel_Path);
  d.WriteInteger(take);
  for i := 0 to take - 1 do
      d.WriteInteger(FQueue[i]);
  try
    FPending := True;
    FSent_At := Now;
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Sync', d, On_Reply);
  except
    on e: Exception do
      begin
        FPending := False;
        Post('fetch request failed: ' + e.Message);
        Finish_Run('取块请求失败：' + e.Message, False);
      end;
  end;
end;

function TFormSyncClient.Cache_Fetch(const ARel_Path: string; ABlock_Index: Integer;
  AOffset: Int64; ASize: Integer; ABuf: PByte): Boolean;
var
  i: Integer;
begin
  Result := False;
  if ARel_Path <> FCache_For then
      Exit;
  for i := 0 to Length(FCache) - 1 do
    if FCache[i].Index = ABlock_Index then
      begin
        if Length(FCache[i].Data) <> ASize then
            Exit;
        Move(FCache[i].Data[0], ABuf^, ASize);
        Exit(True);
      end;
end;

{ True when the cache holds this block index.

  A linear scan on purpose: a retry can deliver a later block before an earlier
  one, so the cache is not guaranteed to stay sorted and a binary search would
  silently report a block as missing. Cache_Fetch already walks the same list
  per block when the file is written, so this adds no new order of cost. }
function TFormSyncClient.Cache_Has(AIndex: Integer): Boolean;
var
  i: Integer;
begin
  for i := 0 to Length(FCache) - 1 do
    if FCache[i].Index = AIndex then
        Exit(True);
  Result := False;
end;

{ Rebuilds the pending list from what the cache actually holds, so the next
  request asks only for blocks that are genuinely missing.

  The earlier version used a boolean array indexed by block number and sized
  Block_Count. That is wrong: TPatch_File.Block_Count counts the blocks that
  need fetching, not the blocks in the file, so a file whose only two missing
  blocks were numbers 3 and 7 looked like "nothing arrived" and every batch was
  retried until the file was declared a failure. The queue is therefore built
  from the plan's own block indices. }
procedure TFormSyncClient.Build_Queue_From_Cache(pf: TPatch_File);
var
  i: Integer;
begin
  SetLength(FQueue, 0);
  for i := 0 to pf.Block_Count - 1 do
    if not Cache_Has(pf.Blocks[i].Index) then
      begin
        SetLength(FQueue, Length(FQueue) + 1);
        FQueue[High(FQueue)] := pf.Blocks[i].Index;
      end;
end;

{ Gives up on the current file, records why and which blocks are missing, and
  moves on to the next one. Aborting the whole run on the first bad file would
  throw away every file already written, and the honest question after a
  failure is "what does the tree look like now", not "stop". }
procedure TFormSyncClient.Fail_File(const AReason: string);
var
  pf: TPatch_File;
  i: Integer;
  list: string;
begin
  if (FPlan = nil) or (FFile_Idx >= FPlan.Count) then
    begin
      Finish_Run('内部状态丢失：' + AReason, False);
      Exit;
    end;
  pf := FPlan[FFile_Idx];
  list := '';
  for i := 0 to Length(FQueue) - 1 do
    begin
      if i >= 5 then
        begin
          list := list + ',…';
          Break;
        end;
      if list <> '' then
          list := list + ',';
      list := list + IntToStr(FQueue[i]);
    end;
  if list <> '' then
      list := '（缺块 ' + list + '）';
  Post(Format('giving up on %s: %s %s', [pf.Rel_Path, AReason, list]));
  if FFails <> nil then
      FFails.Add(pf.Rel_Path + list);
  Inc(FFile_Idx);
  Next_File;
end;

{ ------------------------------------------------------------------- replies }

procedure TFormSyncClient.On_Reply(Sender: TPeerIO; Result_: TDFE);
var
  code, idx, size, got, i: Integer;
  msg, fp, text: string;
  files, bytes, blocks: Int64;
  block_size: Integer;
  ms: TMS64;
  pf: TPatch_File;
  err, root: string;
  blk, byt: Int64;
begin
  root := Work_Dir;
  if Result_ = nil then
    begin
      Post('no reply from the server');
      Exit;
    end;
  FPending := False;

  { The same eight head fields for every kind, on both sides. Reading a
    different order here is how 1489 reported 31 files as "removed". }
  code := Result_.R.ReadInteger;
  msg := Result_.R.ReadString;
  fp := Result_.R.ReadString;
  text := Result_.R.ReadString;
  files := Result_.R.ReadInt64;
  bytes := Result_.R.ReadInt64;
  blocks := Result_.R.ReadInt64;
  block_size := Result_.R.ReadInteger;

  if code <> 1 then
    begin
      Post(Format('server said code %d: %s', [code, msg]));
      { A refusal in the middle of a fetch usually means the server rescanned
        while the batch was in flight ("file vanished"), so it is worth the same
        retry budget as a short reply. One bad file must not discard the work
        already written for the others. }
      if (FStage = csFetch) and (FPlan <> nil) and (FFile_Idx < FPlan.Count) then
        begin
          if FRetry < CRetry_Max then
            begin
              Inc(FRetry);
              Post(Format('%s: refused, retry %d of %d',
                [FPlan[FFile_Idx].Rel_Path, FRetry, CRetry_Max]));
              Request_Round;
            end
          else
              Fail_File('服务端拒绝：' + msg);
          Exit;
        end;
      Finish_Run('服务端拒绝或报错：' + msg, False);
      Exit;
    end;

  case FStage of
    csManifest:
      begin
        FreeAndNil(FRef);
        FRef := Manifest_From_Text(text);
        FRef_FP := fp;
        Post(Format('manifest: %d files, %d blocks, %d bytes, block %d, fp %s',
          [files, blocks, bytes, block_size, fp]));
        if FRef.Count = 0 then
          begin
            Finish_Run('源清单是空的：先在 1490 上扫描源目录', False);
            Exit;
          end;
        Start_Local_Scan(False);
      end;

    csFetch:
      begin
        if FPlan = nil then
          begin
            Finish_Run('内部状态丢失', False);
            Exit;
          end;
        pf := FPlan[FFile_Idx];

        got := Result_.R.ReadInteger;
        for i := 0 to got - 1 do
          begin
            idx := Result_.R.ReadInteger;
            size := Result_.R.ReadInteger;
            ms := TMS64.Create;
            try
              Result_.R.ReadStream(ms);
              if ms.Size <> size then
                begin
                  Post(Format('bad block size from server: %s #%d said %d, got %d',
                    [pf.Rel_Path, idx, size, ms.Size]));
                  Continue;
                end;
              SetLength(FCache, Length(FCache) + 1);
              FCache[High(FCache)].Index := idx;
              SetLength(FCache[High(FCache)].Data, size);
              if size > 0 then
                begin
                  ms.Position := 0;
                  ms.ReadBuffer(FCache[High(FCache)].Data[0], size);
                end;
            finally
              ms.Free;
            end;
          end;

        Inc(FBlocks_Fetched, got);

        { Rebuild the pending list from what the cache really holds. The server
          may serve a partial batch - it skips an index it cannot read - and the
          old code advanced by the served count, which quietly skipped the block
          that was left out and only failed later at write time. }
        Build_Queue_From_Cache(pf);

        if Length(FQueue) > 0 then
          begin
            if FRetry < CRetry_Max then
              begin
                Inc(FRetry);
                Post(Format('%s: %d of %d block(s) not served, retry %d of %d',
                  [pf.Rel_Path, Length(FQueue), pf.Block_Count, FRetry, CRetry_Max]));
                Request_Round;
                Exit;
              end;
            Fail_File(Format('块取不回，已重试 %d 次', [CRetry_Max]));
            Exit;
          end;

        { Whole file is in memory: hand it to the shared writer, which checks
          every CRC again before touching the disk. }
        if not Apply_File_Blocks(pf, root, Cache_Fetch, err, blk, byt) then
          begin
            Post('write failed: ' + err);
            Finish_Run('写文件失败：' + err, False);
            Exit;
          end;
        Inc(FBytes_Fetched, byt);
        Post(Format('%s: %d block(s), %d bytes written (file %d bytes)',
          [pf.Rel_Path, blk, byt, pf.Size]));
        Inc(FFile_Idx);
        Next_File;
      end;

    csScan_After:
      begin
        { A reply arrived while the final scan was still running: keep it, the
          scan result is what decides. }
      end;
  else
    Post(Format('reply in stage %d ignored', [Ord(FStage)]));
  end;
end;

procedure TFormSyncClient.Finish_Run(const AVerdict: string; AGood: Boolean);
var
  rows: TArray<TRowItem>;
  whole: Int64;
  sent_pct: Double;
  verdict, list: string;
  i: Integer;
begin
  FStage := csDone;

  { A file that never got its blocks outranks whatever the rescan concluded:
    calling a run "passed" while a file was skipped is the exact lie this
    project keeps trying not to tell. }
  verdict := AVerdict;
  if (FFails <> nil) and (FFails.Count > 0) then
    begin
      AGood := False;
      verdict := Format('部分完成：%d 个文件没补上（明细见下）；%s',
        [FFails.Count, AVerdict]);
      list := '';
      for i := 0 to FFails.Count - 1 do
        begin
          if i >= 2 then
            begin
              list := list + '；…';
              Break;
            end;
          if list <> '' then
              list := list + '；';
          list := list + FFails[i];
        end;
    end
  else
      list := '';

  if FVerdict <> nil then
    begin
      FVerdict.Caption := verdict;
      if AGood then
          FVerdict.Font.Color := clOk
      else
          FVerdict.Font.Color := clBad;
    end;

  SetLength(rows, 3);
  if AGood then
      rows[0].Color := clInk
  else
      rows[0].Color := clBad;
  rows[0].Bold := True;

  if FPlan <> nil then
    begin
      rows[0].Text := Format('   计划：新增 %d，修改 %d，多余未删 %d，已一致 %d',
        [FPlan.New_Files, FPlan.Changed_Files, FPlan.Removed_Files, FPlan.Same_Files]);
      whole := 0;
      if FRef <> nil then
          whole := FRef.Total_Bytes;
      sent_pct := 0;
      if whole > 0 then
          sent_pct := 100.0 * FBytes_Fetched / whole;
      { "取回" and "写入" are reported separately on purpose: a failed file can
        fetch a block and write nothing, and a single number made that read like
        a contradiction ("1 block / 0 bytes"). }
      rows[1].Text := Format('   实际取回 %d 块、写入 %d 字节，占源树 %d 字节的 %.2f%%（省下 %.2f%%）',
        [FBlocks_Fetched, FBytes_Fetched, whole, sent_pct, 100.0 - sent_pct]);
      rows[1].Color := clInk;
      rows[1].Bold := False;
      if list <> '' then
        begin
          rows[2].Text := '   未补齐：' + list;
          rows[2].Color := clBad;
        end
      else
        begin
          rows[2].Text := '   规则：只取 CRC 对不上的块；多余文件只计数、不删除；写完必重扫一遍自证';
          rows[2].Color := clInkFaint;
        end;
      rows[2].Bold := False;
    end
  else
    begin
      rows[1].Text := '   还没有拿到清单';
      rows[1].Color := clInkFaint;
      rows[2].Text := '';
    end;
  if FResult <> nil then
      FResult.SetRows(rows);

  Post('run finished: ' + verdict);
  if FAuto then
      Shot_And_Quit;
end;

{ --------------------------------------------------------------------- board }

procedure TFormSyncClient.Update_Board;
var
  p: TDigest_Progress;
  sec: Double;
begin
  if FLinked then
      FBadge.Caption := '已连接 ' + Trim(FEd_Host.Text) + ':' + Trim(FEd_Port.Text)
  else
      FBadge.Caption := '未连接';

  if FJob <> nil then
    begin
      p := FJob.Progress;
      FStatVals[0].Caption := IntToStr(p.Files_Total);
      FStatVals[1].Caption := Format('%d / %d', [p.Blocks_Done, p.Blocks_Total]);
    end;

  if FPlan <> nil then
    begin
      { "done" must not count a file we gave up on: printing 2/2 next to
        "1 个文件没补上" reads like a contradiction. FFile_Idx counts attempts. }
      FStatVals[2].Caption := Format('%d/%d', [FFile_Idx - FFails.Count, FPlan.Count]);
      FStatVals[3].Caption := IntToStr(FBlocks_Fetched);
      FStatVals[4].Caption := IntToStr(FBytes_Fetched div 1024);
    end;

  { FStarted is only meaningful once a run has been started. Before the first
    run it is still 0, and (Now - 0) is the whole TDateTime epoch: the counter
    used to print ~3.9e9 and then push the label out of its cell (measured as
    right=72 in the layout audit). Show the same placeholder as the other
    columns instead. }
  if FStarted > 0 then
    begin
      sec := (Now - FStarted) * SecsPerDay;
      FStatVals[5].Caption := Format('%.1f', [sec]);
    end
  else
      FStatVals[5].Caption := '—';

  { Column widths follow the digits shown; without this the byte counter grows
    from 0 to six digits after the row was measured and prints on top of the
    neighbour. Fit_Rows only re-measures, it does not touch the card geometry. }
end;

procedure TFormSyncClient.Timer_Tick(Sender: TObject);
var
  plan2: TPatch_Plan;
  ready: Boolean;
begin
  if FVM <> nil then
      FVM.Progress;
  FLog.Drain;

  { One gate for every way a run can start: manual click, or unattended. The
    first command may only go out on a link the client itself reports as up.
    The 8 s escape hatch matters more than it looks: if Connected never flips
    (a server that accepts the socket but never completes the tunnel), waiting
    forever would be a hang, while starting anyway still leaves the resend
    logic and a clear log line. }
  if FWant_Run and FLinked and ((FStage = csIdle) or (FStage = csDone)) then
    begin
      ready := (FVM <> nil) and FVM.Connected;
      if ready or (MilliSecondsBetween(Now, FWant_Since) > 8000) then
        begin
          FWant_Run := False;
          if ready then
              Post('tunnel is up, starting the run')
          else
              Post('tunnel never reported up after 8 s, starting anyway');
          Begin_Run(FWant_Verify, not ready);
        end;
    end;

  if FShot_Pending and (Now >= FShot_At) then
    begin
      FShot_Pending := False;
      FLog.Drain;
      Repaint;
      Application.ProcessMessages;
      Do_Shot_Now;
      Exit;
    end;

  { 2.5 s is long enough for a healthy local round trip and short enough that
    a dropped first command does not make the demo look hung. }
  if FPending and (MilliSecondsBetween(Now, FSent_At) > 2500) then
    begin
      if FResend < 3 then
        begin
          Inc(FResend);
          Post(Format('no reply yet, resending (%d of 3)', [FResend]));
          if FStage = csManifest then
              Ask_Manifest
          else if FStage = csFetch then
              Request_Round;
        end
      else
        begin
          FPending := False;
          Finish_Run('服务端一直没有回话：检查端口和 1490 是否在跑', False);
        end;
      Exit;
    end;

  if FJob <> nil then
    begin
      if FJob.Busy then
        begin
          if MilliSecondsBetween(Now, FLast_Tick) > 150 then
            begin
              FLast_Tick := Now;
              Update_Board;
            end;
          Exit;
        end;

      if FStage = csScan then
        begin
          Post(Format('local scan done: %d files, %d blocks, fp %s',
            [FJob.Manifest.Count, FJob.Manifest.Total_Blocks,
            FJob.Manifest.Fingerprint]));
          After_Scan;
          Exit;
        end
      else if FStage = csScan_After then
        begin
          { The verdict must not be the whole-tree fingerprint comparison: a
            target that holds files the source never had keeps a different
            fingerprint by design, because nothing is ever deleted. What proves
            the sync is a second plan against the same reference - it has to be
            empty, with every referenced file counted as identical. The
            target-only files are reported, not treated as a failure. }
          plan2 := Build_Patch_Plan(FRef, FJob.Manifest);
          try
            if (plan2.Count = 0) and (plan2.Same_Files = FRef.Count) then
                Finish_Run(Format('校验通过：源清单 %d 个文件逐块一致（指纹 %s；本地另有 %d 个多余文件，按设计不删除）',
                  [FRef.Count, FRef_FP, plan2.Removed_Files]), True)
            else
                Finish_Run(Format('校验失败：还有 %d 个文件需要补，已一致 %d / %d',
                  [plan2.Count, plan2.Same_Files, FRef.Count]), False);
          finally
            plan2.Free;
          end;
          Exit;
        end;
    end;

  Update_Board;
end;

{ --------------------------------------------------------------------- shots }

procedure TFormSyncClient.Take_Shot(const APath: string);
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

procedure TFormSyncClient.Shot_And_Quit;
begin
  { Defer the shot by one timer tick: capturing inside the reply callback
    photographs the window before the verdict text is painted, which is how
    1489 produced a picture of the previous state. }
  if FAuto_Shot <> '' then
    begin
      FShot_At := IncMilliSecond(Now, 900);
      FShot_Pending := True;
    end
  else
    begin
      Post('unattended run finished, closing');
      Application.Terminate;
    end;
end;

procedure TFormSyncClient.Do_Shot_Now;
begin
  try
    Take_Shot(FAuto_Shot);
  except
    on e: Exception do
        Post('screenshot failed: ' + e.Message);
  end;
  Post('unattended run finished, closing');
  Application.Terminate;
end;

{ ------------------------------------------------------------------------ ui }

procedure TFormSyncClient.FormCreate(Sender: TObject);
var
  timer: TTimer;
  s: string;
  p: Integer;
  w: Integer;
  h: Integer;
begin
  FStage := csIdle;
  FLog_Path := '';
  FFails := TStringList.Create;
  FLog := TLogPump.Create(FLogMemo);
  FResult := TRowList.CreateOn(FResultBox, '', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5, FStatVal6];
  Layout_Cards;
  timer := TTimer.Create(Self);
  timer.Interval := 120;
  timer.OnTimer := Timer_Tick;
  timer.Enabled := True;
  Post('ready: 连接 → 选目标目录 → 增量同步');
  s := Get_Switch('host');
  if s <> '' then
      FEd_Host.Text := s;
  s := Get_Switch('port');
  if s <> '' then
      FEd_Port.Text := s;
  s := Get_Switch('dir');
  if s <> '' then
      FEd_Dir.Text := s;
  s := Get_Switch('workers');
  if s <> '' then
      FEd_Workers.Text := s;
  s := Get_Switch('block');
  if s <> '' then
      FEd_Block.Text := s;
  FAuto_Shot := Get_Switch('shot');
  s := Get_Switch('size');
  if s <> '' then
    begin
      p := Pos('x', LowerCase(s));
  if p > 1 then
        begin
          w := StrToIntDef(Copy(s, 1, p - 1), 0);
  h := StrToIntDef(Copy(s, p + 1, MaxInt), 0);
  if (w >= 640) and (h >= 480) then
            begin
              Width := w;
  Height := h;
  Layout_Cards;
  end;
  end;
  end;
  if LowerCase(Get_Switch('mode')) = 'verify' then
      FMode_Verify := True
  else
      FMode_Verify := False;
  if Get_Switch('auto') = '1' then
    begin
      FAuto := True;
  if FAuto_Shot <> '' then
          FLog_Path := ChangeFileExt(FAuto_Shot, '.log')
      else
          FLog_Path := ExeSideFile('_auto.log');
  if FMode_Verify then
          Post('unattended mode: verify only, connect, run, quit')
      else
          Post('unattended mode: sync and verify, connect, run, quit');
  if Get_Switch('size') <> '' then
        begin
          Post(Format('geometry after /size: form %dx%d',
            [ClientWidth, ClientHeight]));
  Post(Format('geometry: host %d,%d %dx%d | dir %d,%d %dx%d',
            [FEd_Host.Left, FEd_Host.Top, FEd_Host.Width, FEd_Host.Height,
            FEd_Dir.Left, FEd_Dir.Top, FEd_Dir.Width, FEd_Dir.Height]));
  Post(Format('geometry: sync %d..%d verify %d..%d cancel %d..%d (parent width %d)',
            [FBtn_Sync.Left, FBtn_Sync.Left + FBtn_Sync.Width,
            FBtn_Verify.Left, FBtn_Verify.Left + FBtn_Verify.Width,
            FBtn_Cancel.Left, FBtn_Cancel.Left + FBtn_Cancel.Width,
            FBtn_Sync.Parent.ClientWidth]));
  end;
  Btn_Conn_Click(nil);
  FWant_Run := True;
  FWant_Verify := FMode_Verify;
  FWant_Since := Now;
  end;
  { Same fix as 1490: /dir= must survive, so only seed an empty field. }
  if Trim(FEd_Dir.Text) = '' then
      FEd_Dir.Text := ExtractFilePath(ParamStr(0));
  if Trim(FEd_Block.Text) = '' then
      FEd_Block.Text := IntToStr(CDefault_Block);
end;

procedure TFormSyncClient.FormDestroy(Sender: TObject);
begin
  Stop_Run;
  FreeAndNil(FRef);
  FreeAndNil(FFails);
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
end;

{ Packs the target-directory row from the right edge inwards and lets the
  directory edit absorb whatever is left. Doing it by arithmetic instead of
  TAnchors is deliberate: at the time these controls were created the card body
  still had its design width, anchors recorded a zero delta and the whole
  right-hand cluster stayed nailed to its design Left, which pushed all three
  buttons out of a 1040-wide window. Numbers from the live card width cannot
  drift like that. }
procedure TFormSyncClient.Layout_Cards;
var
  W, right: Integer;
begin
  if FBody_Target <> nil then
    begin
      W := FBody_Target.ClientWidth;

      { rightmost first: cancel, verify, sync }
      right := W - 4;
      FBtn_Cancel.Left := right - FBtn_Cancel.Width;
      right := FBtn_Cancel.Left - 8;
      FBtn_Verify.Left := right - FBtn_Verify.Width;
      right := FBtn_Verify.Left - 8;
      FBtn_Sync.Left := right - FBtn_Sync.Width;
      right := FBtn_Sync.Left - 16;

      { block size box: the caption above it is a separate label positioned by
        the .dfm, so only the edit itself is packed here }
      FEd_Block.Left := right - FEd_Block.Width;
      right := FEd_Block.Left - 12;

      FEd_Workers.Left := right - FEd_Workers.Width;
      right := FEd_Workers.Left - 16;

      { the flexible one: never narrower than something a path can be read in }
      FEd_Dir.Width := right;
      if FEd_Dir.Width < 160 then
          FEd_Dir.Width := 160;
    end;

  if (FVerdict <> nil) and (FVerdict.Parent <> nil) then
      FVerdict.Width := FVerdict.Parent.ClientWidth - 8;
end;


end.