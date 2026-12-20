{$mode delphi}{$H+}
unit _1490_SyncServerForm;

{ 1490 - incremental sync station, source side.  Partner: 1491.

  What this program is for: hold one directory tree and serve it block by
  block. A client that already has an older copy of that tree asks for the
  manifest, compares it against what it owns, and then requests only the 64 KB
  blocks whose CRC it does not have. Nothing else crosses the wire.

  Why the server keeps the manifest but not a copy of the bytes: the source
  tree *is* the copy. Every fetch re-reads the file from disk, so a file edited
  after the scan can never hand out bytes that disagree with the advertised CRC
  silently - the client checks every block and refuses a mismatch.

  Wire contract, one command 'Sync', all replies start with the same 8 fields:
      code: Integer        1 ok, 2 refused, 9 error
      msg: string          human text, also carries the first failure reason
      fingerprint: string  manifest id of the current source tree
      text: string         manifest body (only kind 0 fills it)
      files / bytes / blocks: Int64
      block_size: Integer
  kind 0 = manifest, kind 1 = counters, kind 2 = fetch blocks:
      request:   path:string, count:Integer, count x Integer block index
      then:      got:Integer, then per block: index:Integer, size:Integer,
                 bytes as a stream.  Reading order is fixed; a client that
                 stops early leaves the rest unread and gets a desync, which is
                 why both sides are written from this one comment. }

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
  CDefault_Port  = 10450;
  CMax_Batch     = 256;          // blocks per request; keeps one reply under 16 MB
  CMax_Path_Len  = 512;
  BODY_PT        = 12;           // nothing a person reads goes below this

type
  TFormSyncServer = class(TForm)
    FEd_Host: TEdit;
    FEd_Port: TEdit;
    FBtn_Start: TButton;
    FBtn_Stop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEd_Dir: TEdit;
    FEd_Workers: TEdit;
    FEd_Block: TEdit;
    FBtn_Scan: TButton;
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
    FStatGrid1: TPanel;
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
    FStatGrid2: TPanel;
    FStatCap6: TLabel;
    FStatVal6: TLabel;
    FStatCap7: TLabel;
    FStatVal7: TLabel;
    FStatCap8: TLabel;
    FStatVal8: TLabel;
    FStatCap9: TLabel;
    FStatVal9: TLabel;
    FStatCap10: TLabel;
    FStatVal10: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FViewBox: TPaintBox;
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure Btn_Start_Click(Sender: TObject);
    procedure Btn_Stop_Click(Sender: TObject);
    procedure Btn_Scan_Click(Sender: TObject);
    procedure Btn_Cancel_Click(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FView: TRowList;


    { The source row is packed arithmetically from the live card width on every
      resize. TAnchors looked right but never moved anything inside these card
      bodies, so at 1040 wide the scan/cancel buttons sat outside the card. }
    FBody_Source: TWinControl;

    FVM: TC40_NoAuth_VM_Service;
    FRunning: Boolean;
    FStarted_At: TDateTime;

    FLock: TCriticalSection;
    FJob: TDigest_Job;             // scan in progress, nil when idle
    FManifest: TDigest_Manifest;   // owned; swapped only under FLock
    FScanned_At: TDateTime;
    FJob_Handled: Boolean;
    FScan_Tick: TDateTime;

    FServes: Int64;                // fetch requests served
    FBlocks_Served: Int64;
    FBytes_Served: Int64;
    FRefused: Int64;
    FErrors: Int64;
    FScans: Integer;
    FLast_Refresh: TDateTime;
    FShown_FP: string;

    FLog_Path: string;
    FAuto: Boolean;
    FAuto_Start_At: TDateTime;
    FAuto_Shot: string;
    FAuto_Shot_At: TDateTime;
    FAuto_Quit: Boolean;
    FShot_Done: Boolean;

    procedure Post(const S: string);
    procedure Post_To_File(const S: string);
    function Get_Switch(const Key: string): string;

    procedure Start_Scan;
    procedure Stop_Scan;

    procedure Reply_Head(OutData: TDFE; ACode: Integer; const AMsg: string;
      const AFP, AText: string; AFiles, ABytes, ABlocks: Int64; ABlock_Size: Integer);
    procedure cmd_Sync(Sender: TPeerIO; InData, OutData: TDFE);
    procedure Do_Manifest(OutData: TDFE);
    procedure Do_Counters(OutData: TDFE);
    procedure Do_Blocks(InData: TDFE; OutData: TDFE);

    procedure Refresh_Board(AForce: Boolean);
    procedure Layout_Cards;
    procedure Timer_Tick(Sender: TObject);

    procedure Take_Shot(const APath: string);
    procedure Auto_Shot_And_Quit;
  public
  end;

var
  FormSyncServer: TFormSyncServer;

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

procedure TFormSyncServer.Post(const S: string);
begin
  FLog.Post(S);
  Post_To_File(S);
end;

procedure TFormSyncServer.Post_To_File(const S: string);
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

function TFormSyncServer.Get_Switch(const Key: string): string;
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

{ --------------------------------------------------------------------- scan }

procedure TFormSyncServer.Start_Scan;
var
  workers, block: Integer;
begin
  if (FJob <> nil) and FJob.Busy then
      Exit;
  Stop_Scan;
  FJob := TDigest_Job.Create;
  FJob_Handled := False;
  FScan_Tick := Now;
  workers := StrToIntDef(Trim(FEd_Workers.Text), 4);
  block := StrToIntDef(Trim(FEd_Block.Text), CDigest_Block_Size);
  if not FJob.Start(Trim(FEd_Dir.Text), block, workers) then
    begin
      Post('scan refused: ' + FJob.Last_Error);
      FreeAndNil(FJob);
      Exit;
    end;
  Inc(FScans);
  Post(Format('scan started: %s, %d workers, %d-byte blocks',
    [Trim(FEd_Dir.Text), workers, block]));
end;

procedure TFormSyncServer.Stop_Scan;
begin
  if FJob = nil then
      Exit;
  if FJob.Busy then
    begin
      FJob.Cancel;
      FJob.Wait_For(3000);
    end;
  FreeAndNil(FJob);
end;

procedure TFormSyncServer.Btn_Scan_Click(Sender: TObject);
begin
  Start_Scan;
end;

procedure TFormSyncServer.Btn_Cancel_Click(Sender: TObject);
begin
  if (FJob <> nil) and FJob.Busy then
    begin
      FJob.Cancel;
      Post('cancel requested');
    end;
end;

{ ------------------------------------------------------------------- replies }

procedure TFormSyncServer.Reply_Head(OutData: TDFE; ACode: Integer; const AMsg: string;
  const AFP, AText: string; AFiles, ABytes, ABlocks: Int64; ABlock_Size: Integer);
begin
  OutData.WriteInteger(ACode);
  OutData.WriteString(AMsg);
  OutData.WriteString(AFP);
  OutData.WriteString(AText);
  OutData.WriteInt64(AFiles);
  OutData.WriteInt64(ABytes);
  OutData.WriteInt64(ABlocks);
  OutData.WriteInteger(ABlock_Size);
end;

procedure TFormSyncServer.cmd_Sync(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  try
    case kind of
      0: Do_Manifest(OutData);
      1: Do_Counters(OutData);
      2: Do_Blocks(InData, OutData);
      else
        begin
          Inc(FRefused);
          Reply_Head(OutData, 9, 'unknown kind ' + IntToStr(kind), '', '', 0, 0, 0, 0);
          Post(Format('refused: unknown kind %d', [kind]));
        end;
    end;
  except
    on e: Exception do
      begin
        Inc(FErrors);
        Reply_Head(OutData, 9, 'server error: ' + e.Message, '', '', 0, 0, 0, 0);
        Post('handler error: ' + e.Message);
      end;
  end;
end;

procedure TFormSyncServer.Do_Manifest(OutData: TDFE);
var
  text, fp: string;
  n, b: Int64;
  bs: Integer;
  man: TDigest_Manifest;
begin
  FLock.Enter;
  try
    man := FManifest;
    if man = nil then
      begin
        Reply_Head(OutData, 2, 'no manifest yet: scan the source folder first',
          '', '', 0, 0, 0, 0);
        Exit;
      end;
    { Serialise inside the lock: a scan finishing mid-way would otherwise let
      the text and the counters describe two different trees. }
    text := Manifest_To_Text(man);
    fp := man.Fingerprint;
    bs := man.Block_Size;
    n := man.Count;
    b := man.Total_Bytes;
    Reply_Head(OutData, 1, Format('%d files ready', [n]), fp, text, n, b, man.Total_Blocks, bs);
  finally
    FLock.Leave;
  end;
end;

procedure TFormSyncServer.Do_Counters(OutData: TDFE);
var
  fp: string;
  n, b: Int64;
  bs: Integer;
  man: TDigest_Manifest;
begin
  FLock.Enter;
  try
    man := FManifest;
    if man = nil then
      begin
        Reply_Head(OutData, 2, 'no manifest yet', '', '', 0, 0, 0, 0);
        Exit;
      end;
    fp := man.Fingerprint;
    bs := man.Block_Size;
    n := man.Count;
    b := man.Total_Bytes;
  finally
    FLock.Leave;
  end;
  Reply_Head(OutData, 1,
    Format('served %d requests, %d blocks, %d bytes; refused %d',
      [FServes, FBlocks_Served, FBytes_Served, FRefused]),
    fp, '', n, b, 0, bs);
end;

procedure TFormSyncServer.Do_Blocks(InData: TDFE; OutData: TDFE);
var
  rel: string;
  count, i, k, idx, served: Integer;
  man: TDigest_Manifest;
  fd: TFile_Digest;
  found: Boolean;
  path: string;
  fs: TFileStream;
  buf: PByte;
  buf_size: Integer;
  m64: TMS64;
  bs: Integer;
  fp: string;
  n, bytes: Int64;
  want: array of Integer;        // validated indices, in request order
  offs, sizes: array of Int64;

  { Rejects '..' only as a whole segment: "a..b.txt" is a legal file name, while
    "a/../../x" is an escape attempt. }
  function Path_Is_Safe(const S: string): Boolean;
  var
    seg, i2: Integer;
    cur: string;
  begin
    Result := False;
    if (S = '') or (Length(S) > CMax_Path_Len) then
        Exit;
    if (Pos(':', S) > 0) or (S[1] = '/') or (S[1] = '\') then
        Exit;
    cur := '';
    for i2 := 1 to Length(S) + 1 do
      begin
        if (i2 > Length(S)) or (S[i2] = '/') or (S[i2] = '\') then
          begin
            if (cur = '') or (cur = '.') or (cur = '..') then
                Exit;
            cur := '';
          end
        else
            cur := cur + S[i2];
      end;
    Result := True;
  end;

begin
  rel := InData.R.ReadString;
  count := InData.R.ReadInteger;

  { Anything that could leave the root is refused here. A sync server that can
    be talked into reading "<root>\..\..\windows\system32" is not a demo bug,
    it is a backdoor. }
  if (count < 0) or (count > CMax_Batch) or (not Path_Is_Safe(rel)) then
    begin
      Inc(FRefused);
      Reply_Head(OutData, 2, 'bad block request', '', '', 0, 0, 0, 0);
      Post(Format('refused: bad request path="%s" count=%d', [rel, count]));
      Exit;
    end;

  SetLength(want, 0);
  SetLength(offs, 0);
  SetLength(sizes, 0);

  { Read the requested indices before writing anything: the reply needs the real
    served count up front, and a stream cannot go back and patch a number. }
  for i := 0 to count - 1 do
    begin
      idx := InData.R.ReadInteger;
      SetLength(want, Length(want) + 1);
      want[High(want)] := idx;
    end;

  fd := nil;
  FLock.Enter;
  try
    man := FManifest;
    if man = nil then
      begin
        Inc(FRefused);
        Reply_Head(OutData, 2, 'no manifest yet', '', '', 0, 0, 0, 0);
        Exit;
      end;
    fp := man.Fingerprint;
    bs := man.Block_Size;
    n := man.Count;
    bytes := man.Total_Bytes;
    found := False;
    for i := 0 to man.Count - 1 do
      if man[i].Rel_Path = rel then
        begin
          fd := man[i];
          found := True;
          Break;
        end;
    { Copy the geometry while the lock is held. The manifest object can be freed
      by a scan that finishes mid-request, so holding a pointer to it here and
      reading it later would be a use-after-free. }
    if found then
      begin
        SetLength(offs, fd.Block_Count);
        SetLength(sizes, fd.Block_Count);
        for k := 0 to fd.Block_Count - 1 do
          begin
            offs[k] := fd.Blocks[k].Offset;
            sizes[k] := fd.Blocks[k].Size;
          end;
      end;
    if found then
        served := fd.Block_Count
    else
        served := 0;
  finally
    FLock.Leave;
  end;

  if not found then
    begin
      Inc(FRefused);
      Reply_Head(OutData, 2, 'no such file: ' + rel, fp, '', n, bytes, 0, bs);
      Post('refused: unknown path ' + rel);
      Exit;
    end;

  path := IncludeTrailingPathDelimiter(Trim(FEd_Dir.Text)) +
    StringReplace(rel, '/', PathDelim, [rfReplaceAll]);
  if not FileExists(path) then
    begin
      Inc(FRefused);
      Reply_Head(OutData, 2, 'file vanished from disk: ' + rel, fp, '', n, bytes, 0, bs);
      Post('refused: file missing on disk ' + rel);
      Exit;
    end;

  { Count what can actually be served, so the header tells the truth. }
  fs := TFileStream.Create(path, fmOpenRead or fmShareDenyWrite);
  try
    served := 0;
    for i := 0 to Length(want) - 1 do
      begin
        idx := want[i];
        if (idx < 0) or (idx >= Length(offs)) then
            Continue;
        if offs[idx] + sizes[idx] > fs.Size then
            Continue;
        Inc(served);
      end;

    buf_size := bs;
    if buf_size <= 0 then
        buf_size := CDigest_Block_Size;
    GetMem(buf, buf_size);
    try
      Reply_Head(OutData, 1, Format('%s: %d of %d block(s)', [rel, served, Length(want)]),
        fp, '', n, bytes, Length(offs), bs);
      OutData.WriteInteger(served);
      for i := 0 to Length(want) - 1 do
        begin
          idx := want[i];
          if (idx < 0) or (idx >= Length(offs)) then
              Continue;
          if offs[idx] + sizes[idx] > fs.Size then
              Continue;
          if sizes[idx] > buf_size then
            begin
              { A block larger than the advertised block size means the file was
                replaced by something bigger; skip rather than overrun the
                buffer. The client sees a short reply and rescans. }
              Post(Format('%s: block %d is %d bytes, larger than %d - skipped',
                [rel, idx, sizes[idx], buf_size]));
              Continue;
            end;
          fs.Position := offs[idx];
          if fs.Read(buf^, sizes[idx]) <> sizes[idx] then
              Continue;
          m64 := TMS64.Create;
          try
            m64.WriteBuffer(buf^, sizes[idx]);
            OutData.WriteInteger(idx);
            OutData.WriteInteger(sizes[idx]);
            OutData.WriteStream(m64, 0, sizes[idx]);
          finally
            m64.Free;
          end;
          Inc(FBlocks_Served);
          Inc(FBytes_Served, sizes[idx]);
        end;
    finally
      FreeMem(buf);
    end;
  finally
    fs.Free;
  end;

  Inc(FServes);
  Post(Format('%s: asked %d block(s), served %d', [rel, Length(want), served]));
end;
{ --------------------------------------------------------------------- board }

procedure TFormSyncServer.Refresh_Board(AForce: Boolean);
var
  man: TDigest_Manifest;
  fp: string;
  i, n: Integer;
  rows: TArray<TRowItem>;
  s: string;
  ok: Boolean;
begin
  FLock.Enter;
  try
    man := FManifest;
    if man <> nil then
        fp := man.Fingerprint
    else
        fp := '';
    ok := man <> nil;
  finally
    FLock.Leave;
  end;

  if FRunning then
      FBadge.Caption := '服务在 0.0.0.0:' + FEd_Port.Text
  else
      FBadge.Caption := '未启动';

  if FRunning then
      FStatVals[5].Caption := Format('%d 秒', [SecondsBetween(Now, FStarted_At)])
  else
      FStatVals[5].Caption := '－';
  FStatVals[6].Caption := IntToStr(FServes);
  FStatVals[7].Caption := IntToStr(FBlocks_Served);
  FStatVals[8].Caption := IntToStr(FBytes_Served);
  FStatVals[9].Caption := IntToStr(FRefused + FErrors);
  { Column widths follow the digits actually shown, so a counter that grows
    past its neighbours has to trigger a re-measure right here. }

  if (not AForce) and (fp = FShown_FP) then
      Exit;
  FShown_FP := fp;

  if not ok then
    begin
      SetLength(rows, 1);
      rows[0].Text := '还没有扫描过源目录';
      rows[0].Color := clInkFaint;
      rows[0].Bold := False;
      FView.SetRows(rows);
      Exit;
    end;

  FLock.Enter;
  try
    n := man.Count;
    if n > 40 then
        n := 40;
    SetLength(rows, n);
    for i := 0 to n - 1 do
      begin
        s := man[i].Rel_Path;
        while Length(s) < 34 do
            s := s + ' ';
        rows[i].Text := Format('%s %10d 字节  块 %3d', [s, man[i].Size, man[i].Block_Count]);
        rows[i].Color := clInk;
        rows[i].Bold := False;
      end;
    if man.Count > n then
      begin
        SetLength(rows, n + 1);
        rows[n].Text := Format('…… 还有 %d 个文件没列出', [man.Count - n]);
        rows[n].Color := clInkFaint;
        rows[n].Bold := False;
      end;
    FStatVals[0].Caption := IntToStr(man.Count);
    FStatVals[1].Caption := IntToStr(man.Total_Blocks);
    FStatVals[2].Caption := IntToStr(man.Total_Bytes);
    FStatVals[3].Caption := IntToStr(man.Block_Size);
    FStatVals[4].Caption := FormatDateTime('hh:nn:ss', FScanned_At);
  finally
    FLock.Leave;
  end;
  FView.SetRows(rows);
end;

procedure TFormSyncServer.Timer_Tick(Sender: TObject);
var
  man: TDigest_Manifest;
  sig: string;
begin
  if (FVM <> nil) and FRunning then
      FVM.Progress;
  FLog.Drain;

  if FJob <> nil then
    begin
      if FJob.Busy then
        begin
          if MilliSecondsBetween(Now, FLast_Refresh) > 150 then
            begin
              FLast_Refresh := Now;
              FStatVals[0].Caption := IntToStr(FJob.Progress.Files_Total);
              FStatVals[1].Caption := Format('%d / %d', [FJob.Progress.Blocks_Done,
                FJob.Progress.Blocks_Total]);
            end;
        end
      else
        begin
          if not FJob_Handled then
            begin
              FJob_Handled := True;
              sig := FJob.Manifest.Fingerprint;
              { Copy into a detached manifest: the job object is freed right
                after this, and readers on the transport thread must never see
                a half-destroyed list. }
              man := Manifest_From_Text(Manifest_To_Text(FJob.Manifest));
              FLock.Enter;
              try
                FreeAndNil(FManifest);
                FManifest := man;
                FScanned_At := Now;
              finally
                FLock.Leave;
              end;
              Post(Format('scan finished in %.2f s: %d files, %d blocks, %d bytes, peak %d workers, fp %s',
                [(Now - FScan_Tick) * SecsPerDay, man.Count, man.Total_Blocks,
                man.Total_Bytes, FJob.Peak_Workers, sig]));
              FShown_FP := '';
              Stop_Scan;
            end;
        end;
    end;

  if MilliSecondsBetween(Now, FLast_Refresh) > 400 then
    begin
      FLast_Refresh := Now;
      Refresh_Board(False);
    end;

  if not FAuto then
      Exit;
  if (not FRunning) and (Now >= FAuto_Start_At) then
    begin
      Btn_Start_Click(nil);
      Post('unattended: service started on its own');
    end;
  if (FManifest = nil) and (FJob = nil) and (Now >= FAuto_Start_At) and FRunning then
      Start_Scan;
  if (FAuto_Shot <> '') and (not FShot_Done) and (Now >= FAuto_Shot_At) then
    begin
      FShot_Done := True;
      Auto_Shot_And_Quit;
    end;
end;

{ ------------------------------------------------------------------ service }

procedure TFormSyncServer.Btn_Start_Click(Sender: TObject);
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
  FVM.DTNoAuth.RecvTunnel.RegisterStream('Sync').OnExecute := cmd_Sync;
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
  FState.Caption := Format('运行中 0.0.0.0:%d', [port]);
  FState.Font.Color := clOk;
  Post(Format('VM service up on %s:%d, command "Sync" registered',
    [Trim(FEd_Host.Text), port]));
end;

procedure TFormSyncServer.Btn_Stop_Click(Sender: TObject);
begin
  if not FRunning then
      Exit;
  try
    FVM.StopService;
  except
  end;
  DisposeObject(FVM);
  FVM := nil;
  FRunning := False;
  FBtn_Start.Enabled := True;
  FBtn_Stop.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '未启动';
  FState.Font.Color := clInkSoft;
  Post('service stopped');
end;

{ --------------------------------------------------------------------- shots }

procedure TFormSyncServer.Take_Shot(const APath: string);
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

procedure TFormSyncServer.Auto_Shot_And_Quit;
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
      Post('unattended run finished, closing');
      Application.Terminate;
    end;
end;

{ ------------------------------------------------------------------------ ui }

procedure TFormSyncServer.FormCreate(Sender: TObject);
var
  timer: TTimer;
  s: string;
  after_s: Integer;
  p: Integer;
  w: Integer;
  h: Integer;
begin
  FLog_Path := ExeSideFile('_log.txt');
  FLock := TCriticalSection.Create;
  FManifest := nil;
  FScanned_At := 0;
  FLog := TLogPump.Create(FLogMemo);
  FView := TRowList.CreateOn(FViewBox, '还没有扫描过源目录', 24);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5, FStatVal6, FStatVal7, FStatVal8, FStatVal9, FStatVal10];
  Layout_Cards;
  timer := TTimer.Create(Self);
  timer.Interval := 150;
  timer.OnTimer := Timer_Tick;
  timer.Enabled := True;
  Post('ready: 启动服务 → 扫描源目录，然后把 1491 指过来');
  s := Get_Switch('dir');
  if s <> '' then
      FEd_Dir.Text := s;
  s := Get_Switch('port');
  if s <> '' then
      FEd_Port.Text := s;
  s := Get_Switch('host');
  if s <> '' then
      FEd_Host.Text := s;
  FAuto_Shot := Get_Switch('shot');
  FAuto_Quit := Get_Switch('quit') = '1';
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
  Post(Format('geometry after /size: form %dx%d', [ClientWidth, ClientHeight]));
  Post(Format('geometry: scan %d..%d cancel %d..%d (card width %d)',
                [FBtn_Scan.Left, FBtn_Scan.Left + FBtn_Scan.Width,
                FBtn_Cancel.Left, FBtn_Cancel.Left + FBtn_Cancel.Width,
                FBody_Source.ClientWidth]));
  end;
  end;
  end;
  if (Get_Switch('auto') = '1') or (FAuto_Shot <> '') then
    begin
      FAuto := True;
  after_s := StrToIntDef(Get_Switch('after'), 20);
  FAuto_Start_At := IncMilliSecond(Now, 800);
  FAuto_Shot_At := IncSecond(Now, after_s);
  Post(Format('unattended: start in 0.8 s, scan right after, screenshot in %d s', [after_s]));
  end;
  { Seed only what the command line did not: this line used to overwrite /dir=,
    so every unattended run scanned the exe folder instead of the tree asked for. }
  if Trim(FEd_Dir.Text) = '' then
      FEd_Dir.Text := ExtractFilePath(ParamStr(0));
  if Trim(FEd_Block.Text) = '' then
      FEd_Block.Text := IntToStr(CDigest_Block_Size);
end;

procedure TFormSyncServer.FormDestroy(Sender: TObject);
begin
  Stop_Scan;
  if FRunning then
      Btn_Stop_Click(nil);
  FLock.Enter;
  try
    FreeAndNil(FManifest);
  finally
    FLock.Leave;
  end;
  FLock.Free;
end;

{ Packs the source-directory row from the right edge inwards; the directory
  edit takes the remaining width. Arithmetic beats anchors here for the same
  reason as on the client: the buttons must never leave the card. }
procedure TFormSyncServer.Layout_Cards;
var
  W, right: Integer;
begin
  if FBody_Source <> nil then
    begin
      W := FBody_Source.ClientWidth;

      right := W - 4;
      FBtn_Cancel.Left := right - FBtn_Cancel.Width;
      right := FBtn_Cancel.Left - 8;
      FBtn_Scan.Left := right - FBtn_Scan.Width;
      right := FBtn_Scan.Left - 16;

      FEd_Block.Left := right - FEd_Block.Width;
      right := FEd_Block.Left - 12;

      FEd_Workers.Left := right - FEd_Workers.Width;
      right := FEd_Workers.Left - 16;

      FEd_Dir.Width := right;
      if FEd_Dir.Width < 160 then
          FEd_Dir.Width := 160;
    end;
end;


end.