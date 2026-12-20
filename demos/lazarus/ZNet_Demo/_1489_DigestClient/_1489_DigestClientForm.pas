{$mode delphi}{$H+}
unit _1489_DigestClientForm;

{ 1489 - digest station client.  Partner: 1488.

  What this program is for: pick a directory, hash it in parallel blocks and
  publish the resulting manifest to 1488; later, scan the same tree again and
  let the server tell you whether anything moved. That is the whole "did my
  backup survive" question, answered without moving the bytes.

  Hashing runs on the Z thread pool through _1488_DigestCore (TCompute), not on
  the UI thread, so the window stays responsive while 64 KB blocks are read.

  Unattended mode - one line, no clicking:
      _1489_DigestClient.exe /host=127.0.0.1 /port=10440 /name=t1 ^
          /dir=<folder> /workers=4 /block=65536 /auto [/shot=<png>]
  /auto publishes, then immediately re-scans and verifies, then optionally
  saves a screenshot of itself and exits. Everything a UI acceptance run needs
  happens without a human at the mouse. }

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
  CDefault_Port    = 10440;
  CDefault_Workers = 4;
  CDefault_Block   = 64 * 1024;

type
  TScan_Mode = (smPublish, smVerify);

  TFormDigestClient = class(TForm)
    FVerdict: TLabel;
    FEd_Host: TEdit;
    FEd_Port: TEdit;
    FEd_Name: TEdit;
    FBtn_Conn: TButton;
    FBtn_Disc: TButton;
    FLamp: TShape;
    FState: TLabel;
    FEd_Dir: TEdit;
    FEd_Workers: TEdit;
    FEd_Block: TEdit;
    FBtn_Scan: TButton;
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
    FCard1Ctl5: TLabel;
    FCard1Ctl11: TLabel;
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
    procedure Btn_Scan_Click(Sender: TObject);
    procedure Btn_Verify_Click(Sender: TObject);
    procedure Btn_Cancel_Click(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FResult: TRowList;



    FVM: TC40_NoAuth_VM_Client;
    FLinked: Boolean;

    FJob: TDigest_Job;
    FMode: TScan_Mode;
    FJob_Handled: Boolean;
    FScan_Started: TDateTime;
    FLast_Tick: TDateTime;

    FAuto: Boolean;
    FAuto_Shot: string;
    FAuto_Stage: Integer;      // 1 = published, 2 = verified
    FLog_Path: string;
    FLast_Sig: string;
    FAuto_Start_At: TDateTime;
    FAuto_First: TScan_Mode;
    { A command sent right after the handshake can be dropped before the
      tunnels are actually up. The 1487 client hid that by asking again every
      few hundred ms; here one ask is a whole scan, so resend deliberately and
      say so in the log instead of guessing why nothing came back. }
    FPending: Boolean;
    FPending_Mode: TScan_Mode;
    FPending_Text: string;
    FSent_At: TDateTime;
    FResend: Integer;
    FShot_Pending: Boolean;
    FShot_At: TDateTime;

    procedure Post(const S: string);
    procedure Post_To_File(const S: string);
    function Get_Switch(const Key: string): string;
    function My_Name: string;
    function Host_Tag: string;
    function Work_Dir: string;
    procedure Begin_Scan(AMode: TScan_Mode);
    procedure Stop_Job;
    function Manifest_Text: string;
    procedure Send_Manifest(AMode: TScan_Mode; const AText: string);
    procedure On_Reply(Sender: TPeerIO; Result_: TDFE);
    procedure Update_Progress;
    procedure Show_Verdict(const AText: string; AGood: Boolean);
    procedure Timer_Tick(Sender: TObject);
    procedure Shot_And_Quit;
    procedure Take_Shot(const APath: string);
    procedure Do_Shot_Now;
  public
  end;

var
  FormDigestClient: TFormDigestClient;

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

procedure TFormDigestClient.Post(const S: string);
begin
  FLog.Post(S);
  Post_To_File(S);
end;

procedure TFormDigestClient.Post_To_File(const S: string);
var
  fn: string;
begin
  try
    fn := FLog_Path;
    if fn = '' then
        fn := ExeSideFile('_' + My_Name + '.log');
    AppendLineUtf8(fn, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + S + sLineBreak);
  except
  end;
end;

function TFormDigestClient.Get_Switch(const Key: string): string;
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

function TFormDigestClient.My_Name: string;
begin
  Result := Trim(FEd_Name.Text);
  if Result = '' then
      Result := 'client';
end;

function TFormDigestClient.Host_Tag: string;
begin
  { The machine name is what the server shows next to a manifest, so an operator
    can tell "t1 from the laptop" apart from "t1 from the NAS box". }
  Result := GetEnvironmentVariable('COMPUTERNAME');
  if Result = '' then
      Result := My_Name;
end;

function TFormDigestClient.Work_Dir: string;
begin
  Result := Trim(FEd_Dir.Text);
  if Result = '' then
      Result := ExtractFilePath(ParamStr(0));
end;

{ --------------------------------------------------------------------- link }

procedure TFormDigestClient.Btn_Conn_Click(Sender: TObject);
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

  { The FPC CrossSocket backend cannot complete a handshake (see _PORT_STATUS.md,
    defect #1), and C4 would happily build its client on it. Name Synapse here. }
  C40_PhysicsClientClass := TPhysicsClient;
  FVM := TC40_NoAuth_VM_Client.Create('');
  { No auto-reconnect: a P2PVM client that has been linked once retries on its
    own from Progress, and that retry runs the blocking Synapse connect - a peer
    that goes away would then stall the UI thread for seconds on every tick
    (defect #10). The Connect button is the reconnect path. }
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
  Post(Format('linked to %s:%d as "%s"', [Trim(FEd_Host.Text), port, My_Name]));
end;

procedure TFormDigestClient.Btn_Disc_Click(Sender: TObject);
begin
  if not FLinked then
      Exit;
  Stop_Job;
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

{ --------------------------------------------------------------------- scan }

procedure TFormDigestClient.Begin_Scan(AMode: TScan_Mode);
var
  dir: string;
  workers, block: Integer;
begin
  if not FLinked then
    begin
      Show_Verdict('还没连接：先点「连接」', False);
      Post('scan refused: not linked');
      Exit;
    end;
  if (FJob <> nil) and FJob.Busy then
    begin
      Post('scan refused: the previous scan is still running');
      Exit;
    end;

  dir := Work_Dir;
  if not DirectoryExists(dir) then
    begin
      Show_Verdict('目录不存在：' + dir, False);
      Post('scan refused: no such directory ' + dir);
      Exit;
    end;

  workers := StrToIntDef(Trim(FEd_Workers.Text), CDefault_Workers);
  block := StrToIntDef(Trim(FEd_Block.Text), CDefault_Block);

  Stop_Job;
  FJob := TDigest_Job.Create;
  FMode := AMode;
  FJob_Handled := False;
  FScan_Started := Now;
  FLast_Sig := '';
  FResend := 0;

  if not FJob.Start(dir, block, workers) then
    begin
      Show_Verdict('扫描起不来：' + FJob.Last_Error, False);
      Post('scan failed to start: ' + FJob.Last_Error);
      Exit;
    end;

  if AMode = smPublish then
      Post(Format('scan started (publish): %s, %d workers, %d-byte blocks',
        [dir, workers, block]))
  else
      Post(Format('scan started (verify): %s, %d workers, %d-byte blocks',
        [dir, workers, block]));
  Show_Verdict('扫描中…', True);
  Update_Progress;
end;

procedure TFormDigestClient.Btn_Scan_Click(Sender: TObject);
begin
  Begin_Scan(smPublish);
end;

procedure TFormDigestClient.Btn_Verify_Click(Sender: TObject);
begin
  Begin_Scan(smVerify);
end;

procedure TFormDigestClient.Stop_Job;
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

procedure TFormDigestClient.Btn_Cancel_Click(Sender: TObject);
begin
  if (FJob <> nil) and FJob.Busy then
    begin
      FJob.Cancel;
      Post('cancel requested by the user');
      Show_Verdict('已取消', False);
    end;
end;

function TFormDigestClient.Manifest_Text: string;
begin
  if FJob = nil then
      Result := ''
  else
      Result := Manifest_To_Text(FJob.Manifest);
end;

procedure TFormDigestClient.Send_Manifest(AMode: TScan_Mode; const AText: string);
var
  d: TDFE;
begin
  if FVM = nil then
    begin
      Post('cannot send: not linked');
      Exit;
    end;

  d := TDFE.Create;
  if AMode = smPublish then
      d.WriteInteger(0)
  else
      d.WriteInteger(2);
  d.WriteString(My_Name);
  d.WriteString(Work_Dir);
  d.WriteString(Host_Tag);
  d.WriteInteger(StrToIntDef(Trim(FEd_Block.Text), CDefault_Block));
  d.WriteString(AText);

  try
    FPending := True;
    FPending_Mode := AMode;
    FPending_Text := AText;
    FSent_At := Now;
    FVM.DTNoAuthClient.SendTunnel.SendStreamCmdM('Digest', d, On_Reply);
  except
    on e: Exception do
      begin
        FPending := False;
        Post('send failed: ' + e.Message);
      end;
  end;
end;

procedure TFormDigestClient.On_Reply(Sender: TPeerIO; Result_: TDFE);
var
  code: Integer;
  msg, nm, fp, text: string;
  files, bytes, blocks: Int64;
  version, same, changed, added, removed: Integer;
  rows: TArray<TRowItem>;
begin
  if Result_ = nil then
    begin
      Post('no reply from the server');
      Exit;
    end;

  FPending := False;

  { Same thirteen fields the server wrote, in the same order. Reading fewer is
    how the previous round printed a garbage number as a holder name. }
  code := Result_.R.ReadInteger;
  msg := Result_.R.ReadString;
  nm := Result_.R.ReadString;
  fp := Result_.R.ReadString;
  text := Result_.R.ReadString;
  files := Result_.R.ReadInt64;
  bytes := Result_.R.ReadInt64;
  blocks := Result_.R.ReadInt64;
  version := Result_.R.ReadInteger;
  same := Result_.R.ReadInteger;
  changed := Result_.R.ReadInteger;
  added := Result_.R.ReadInteger;
  removed := Result_.R.ReadInteger;

  if code = 9 then
    begin
      Show_Verdict('服务端报错：' + msg, False);
      Post('server error: ' + msg);
      if FAuto then
          Shot_And_Quit;
      Exit;
    end;
  if code = 2 then
    begin
      Show_Verdict('服务端拒收：' + msg, False);
      Post('server refused: ' + msg);
      if FAuto then
          Shot_And_Quit;
      Exit;
    end;
  if code = 3 then
    begin
      Show_Verdict('服务端没有这份清单：先「扫描并发布」', False);
      Post('server has no manifest "' + nm + '": publish first');
      if FAuto then
          Shot_And_Quit;
      Exit;
    end;

  if FMode = smPublish then
    begin
      SetLength(rows, 2);
      rows[0].Text := Format('已发布  %s  v%d', [nm, version]);
      rows[0].Color := clOk;
      rows[0].Bold := True;
      rows[1].Text := Format('   %d 个文件 / %d 字节 / %d 块   指纹 %s', [files, bytes, blocks, fp]);
      rows[1].Color := clInk;
      rows[1].Bold := False;
      FResult.SetRows(rows);
      Show_Verdict('发布成功：' + msg, True);
      Post(Format('published "%s" v%d: %d files, %d bytes, %d blocks, fp %s',
        [nm, version, files, bytes, blocks, fp]));
      if FAuto and (FAuto_First = smPublish) then
        begin
          FAuto_Stage := 1;
          { Second pass on purpose: without a re-scan "verify" would only prove
            the server can echo what it stored. }
          Begin_Scan(smVerify);
        end
      else if FAuto then
          begin
            FAuto_Stage := 2;
            Shot_And_Quit;
          end;
    end
  else
    begin
      if (changed + added + removed) = 0 then
        begin
          SetLength(rows, 2);
          rows[0].Text := Format('完全一致：%d 个文件全部命中', [same]);
          rows[0].Color := clOk;
          rows[0].Bold := True;
          rows[1].Text := Format('   参考指纹 %s  v%d', [fp, version]);
          rows[1].Color := clInk;
          rows[1].Bold := False;
          Show_Verdict('校验通过：目录树没有变化', True);
          Post(Format('verify "%s": identical, %d files, fp %s', [nm, same, fp]));
        end
      else
        begin
          SetLength(rows, 2);
          rows[0].Text := Format('有漂移：变了 %d，多了 %d，少了 %d，没动 %d',
            [changed, added, removed, same]);
          rows[0].Color := clBad;
          rows[0].Bold := True;
          rows[1].Text := '   先看这里：' + msg;
          rows[1].Color := clInk;
          rows[1].Bold := False;
          Show_Verdict('校验不通过：目录树和参考副本不一样', False);
          Post(Format('verify "%s": changed %d, added %d, removed %d, same %d',
            [nm, changed, added, removed, same]));
        end;
      FResult.SetRows(rows);
      if FAuto then
        begin
          FAuto_Stage := 2;
          Shot_And_Quit;
        end;
    end;
end;

procedure TFormDigestClient.Update_Progress;
var
  p: TDigest_Progress;
  sec: Double;
begin
  if FJob = nil then
      Exit;
  p := FJob.Progress;
  FStatVals[0].Caption := Format('%d', [p.Files_Total]);
  FStatVals[1].Caption := Format('%d / %d', [p.Blocks_Done, p.Blocks_Total]);
  FStatVals[2].Caption := Format('%d / %d', [p.Bytes_Done, p.Bytes_Total]);
  FStatVals[3].Caption := Format('%d', [FJob.Peak_Workers]);
  sec := (Now - FScan_Started) * SecsPerDay;
  FStatVals[4].Caption := Format('%.2f 秒', [sec]);
end;

procedure TFormDigestClient.Show_Verdict(const AText: string; AGood: Boolean);
begin
  if FVerdict = nil then
      Exit;
  FVerdict.Caption := AText;
  if AGood then
      FVerdict.Font.Color := clOk
  else
      FVerdict.Font.Color := clBad;
end;

procedure TFormDigestClient.Timer_Tick(Sender: TObject);
var
  sig: string;
begin
  if FVM <> nil then
      FVM.Progress;
  FLog.Drain;

  if FLinked then
      FBadge.Caption := '已连接 ' + Trim(FEd_Host.Text) + ':' + Trim(FEd_Port.Text)
  else
      FBadge.Caption := '未连接';

  if FShot_Pending and (Now >= FShot_At) then
    begin
      FShot_Pending := False;
      FLog.Drain;
      Repaint;
      Application.ProcessMessages;
      Do_Shot_Now;
      Exit;
    end;

  if FAuto and FLinked and (FAuto_Stage = 0) and (Now >= FAuto_Start_At) then
    begin
      FAuto_Stage := 1;
      Begin_Scan(FAuto_First);
    end;

  if FJob = nil then
      Exit;

  if FPending and (MilliSecondsBetween(Now, FSent_At) > 4000) then
    begin
      if FResend < 3 then
        begin
          Inc(FResend);
          Post(Format('no reply yet, resending (%d of 3)', [FResend]));
          Send_Manifest(FPending_Mode, FPending_Text);
        end
      else
        begin
          FPending := False;
          Show_Verdict('服务端一直没有回话：检查端口和 1488 是否在跑', False);
          Post('giving up: no reply after 3 resends');
          if FAuto then
              Shot_And_Quit;
        end;
      Exit;
    end;

  if FPending then
      Exit;

  if FJob.Busy then
    begin
      if MilliSecondsBetween(Now, FLast_Tick) > 120 then
        begin
          FLast_Tick := Now;
          Update_Progress;
        end;
      Exit;
    end;

  if FJob_Handled then
      Exit;
  FJob_Handled := True;
  Update_Progress;

  sig := FJob.Manifest.Fingerprint;
  if sig = FLast_Sig then
      Exit;
  FLast_Sig := sig;

  Post(Format('scan finished in %.2f s: %d files, %d blocks, %d bytes, peak %d workers, fp %s',
    [(Now - FScan_Started) * SecsPerDay, FJob.Manifest.Count, FJob.Manifest.Total_Blocks,
    FJob.Manifest.Total_Bytes, FJob.Peak_Workers, sig]));

  Send_Manifest(FMode, Manifest_Text);
end;

{ ------------------------------------------------------------------- shots }

procedure TFormDigestClient.Take_Shot(const APath: string);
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

procedure TFormDigestClient.Shot_And_Quit;
begin
  { Unattended runs must clean up after themselves: a screenshot on disk and a
    process that is gone, so the next run starts from a known state.

    The shot is deferred by one timer tick on purpose. Capturing inside the
    reply callback photographed the window before the verdict text was painted,
    which produced a picture of the previous state - useless as evidence. }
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

procedure TFormDigestClient.Do_Shot_Now;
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

{ ---------------------------------------------------------------------- ui }

procedure TFormDigestClient.FormCreate(Sender: TObject);
var
  timer: TTimer;
  s: string;
begin
  FLog_Path := '';
  FLog := TLogPump.Create(FLogMemo);
  FResult := TRowList.CreateOn(FResultBox, '', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  timer := TTimer.Create(Self);
  timer.Interval := 120;
  timer.OnTimer := Timer_Tick;
  timer.Enabled := True;
  Post('ready: 连接 → 扫描并发布 → 重新校验');
  s := Get_Switch('host');
  if s <> '' then
      FEd_Host.Text := s;
  s := Get_Switch('port');
  if s <> '' then
      FEd_Port.Text := s;
  s := Get_Switch('name');
  if s <> '' then
      FEd_Name.Text := s;
  s := Get_Switch('dir');
  if s <> '' then
      FEd_Dir.Text := s;
  s := Get_Switch('workers');
  if s <> '' then
      FEd_Workers.Text := s;
  s := Get_Switch('block');
  if s <> '' then
      FEd_Block.Text := s;
  s := Get_Switch('shot');
  if s <> '' then
      FAuto_Shot := s;
  if Get_Switch('auto') = '1' then
    begin
      FAuto := True;
  if LowerCase(Get_Switch('mode')) = 'verify' then
          FAuto_First := smVerify
      else
          FAuto_First := smPublish;
  FLog_Path := ExeSideFile('_' + My_Name + '.log');
  if FAuto_First = smPublish then
          Post('unattended mode: connect, publish, verify, then quit')
      else
          Post('unattended mode: connect, verify against the stored copy, then quit');
  Btn_Conn_Click(nil);
  FAuto_Start_At := IncMilliSecond(Now, 1500);
  end;
  { Same fix as 1490/1491: seed an empty field, never overwrite the command
    line. These two assignments used to sit after the switch parsing, so /dir=
    and /block= were silently thrown away and every unattended run scanned this
    exe's own folder instead of the tree it was told to scan. }
  if Trim(FEd_Dir.Text) = '' then
      FEd_Dir.Text := ExtractFilePath(ParamStr(0));
  if Trim(FEd_Block.Text) = '' then
      FEd_Block.Text := IntToStr(CDefault_Block);
end;

procedure TFormDigestClient.FormDestroy(Sender: TObject);
begin
  Stop_Job;
  if FVM <> nil then
    begin
      DisposeObject(FVM);
      FVM := nil;
    end;
end;


end.