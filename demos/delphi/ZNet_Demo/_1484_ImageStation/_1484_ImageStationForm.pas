unit _1484_ImageStationForm;

{ 1484 - image station, SERVER side.  Partner: 1485.

  Every pair so far has been about "one thing": a queue, a quota, a log.  This
  one is about a *fleet* doing one thing at a time - handing a disk image to
  many downloaders without re-serving the same bytes to everybody.

  Three pieces from the C4 line-up are what make it work, and each is visible
  in the UI rather than buried:

    c4-vm    the service itself is a TC40_NoAuth_VM_Service, i.e. a P2PVM
             double-tunnel wrapped as Start/Stop.  No PhysicsServer assembly
             in this file at all.
    p2pvm    downloaders register which blocks they already hold; a later
             downloader asks "who has block N" and pulls it from a peer
             instead of from here.  The station only coordinates.
    stableio downloaders keep a stable session to their peers, so a peer that
             blinks off the network resumes the transfer instead of failing.

  The images are *generated*, not stored: block N of image X is a deterministic
  stream, so both sides can compute it and a CRC list is enough to prove the
  bytes survived the trip.  That keeps the demo honest (real CRCs, real bytes
  on disk, real resumption) without shipping 24 MB of test data.

  Contract with 1485, one stream command 'Image', first field is the kind:

    0 list      - images: name, title, blocks, block size
    1 meta      - one image: name, blocks, block size, CRC of every block
    2 block     - name + index; answers 1 then 64 KiB, or 0 when out of range
    3 register  - peer name, addr, port, "have" ranges; answers 1
    4 whohas    - image, index, asker name; answers count then addr/port/name
    5 ping      - clock, peer count, blocks served
    6 stats     - peers, blocks out, bytes out, how many whohas questions }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.DateUtils,
  System.SyncObjs, System.Math, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net,
  Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4.VM,
  Z.UnicodeMixedLib, Z.MemoryStream,
  _1400_Kit, _1440_Page;

const
  CDefaultPort = 10420;
  CBlockSize = 65536;
  CMaxBlockCount = 256;
  CPeerIdleSec = 120;

type
  TImageDef = class
    Name: string;
    Title: string;
    Blocks: Integer;
    BlockSize: Integer;
    CRC: array of Cardinal;
  end;

  TPeerRec = class
    Name: string;
    Addr: string;
    Port: Integer;
    Have: string;
    HaveCount: Integer;
    LastSeen: TDateTime;
    Pulled: Integer;
  end;

  TFormImageStation = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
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
    FCard2: TPanel;
    FCard2Accent: TShape;
    FCard2Title: TLabel;
    FCard2Body: TPanel;
    FImgViewBox: TPaintBox;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FPeerViewBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FStatGrid: TGridPanel;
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
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FVM: TC40_NoAuth_VM_Service;
    FTimer: TTimer;
    FImgView: TRowList;
    FPeerView: TRowList;
    FLock: TCriticalSection;
    FImages: TObjectList<TImageDef>;
    FPeers: TObjectDictionary<string, TPeerRec>;
    FBlockBuf: array[0..CBlockSize - 1] of Byte;
    FBlockMS: TMS64;
    FRunning: Boolean;
    FStartedAt: TDateTime;
    FBlocksOut: Int64;
    FBytesOut: Int64;
    FWhoHasAsk: Integer;
    FRegisterCount: Integer;
    FLastBoard: Cardinal;
    FShownSig: string;

    procedure TimerTick(Sender: TObject);
    procedure cmd_Image(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoList(OutData: TDFE);
    procedure DoMeta(InData, OutData: TDFE);
    procedure DoBlock(InData, OutData: TDFE);
    procedure DoRegister(InData, OutData: TDFE);
    procedure DoWhoHas(InData, OutData: TDFE);
    procedure DoPing(OutData: TDFE);
    procedure DoStats(OutData: TDFE);
    function FindImage(const nm: string): TImageDef;
    procedure BuildImages;
    procedure RefreshBoard(Force: Boolean);
    procedure ExpirePeers;
  public
  end;

var
  FormImageStation: TFormImageStation;

implementation

{$R *.dfm}

const
  CRoot = '_1484_ImageStation_store';

{ Deterministic block bytes: same name + index must give the same 64 KiB on
  both sides, otherwise a CRC check would be meaningless.  The first 16 bytes
  carry a readable signature so a mixed-up block is obvious even by eye. }
procedure MakeBlock(const nm: string; idx: Integer; p: PByte);
var
  seed, h: Cardinal;
  i: Integer;
  q: PCardinal;
  tag: PByte;
begin
  h := 2166136261;
  for i := 1 to Length(nm) do
      h := (h xor Cardinal(Ord(nm[i]))) * 16777619;
  seed := h xor (Cardinal(idx) * 2654435761);
  if seed = 0 then
      seed := 1;

  q := PCardinal(p);
  for i := 0 to (CBlockSize div 4) - 1 do
    begin
      seed := seed xor (seed shl 13);
      seed := seed xor (seed shr 17);
      seed := seed xor (seed shl 5);
      q^ := seed;
      Inc(q);
    end;

  FillChar(p^, 16, 0);
  p[0] := Ord('Z');
  p[1] := Ord('I');
  p[2] := Ord('M');
  p[3] := Ord('G');
  tag := p;
  Inc(tag, 4);
  PCardinal(tag)^ := h;
  Inc(tag, 4);
  PCardinal(tag)^ := Cardinal(idx);
  Inc(tag, 4);
  PCardinal(tag)^ := umlCRC32(p, 12);
end;

function HaveContains(const have: string; idx: Integer): Boolean;
var
  parts: TStringList;
  i: Integer;
  seg: string;
  dash: Integer;
  a, b: Integer;
begin
  Result := False;
  if have = '' then
      Exit;
  parts := TStringList.Create;
  try
    parts.Delimiter := ',';
    parts.StrictDelimiter := True;
    parts.DelimitedText := have;
    for i := 0 to parts.Count - 1 do
      begin
        seg := Trim(parts[i]);
        if seg = '' then
            Continue;
        dash := Pos('-', seg);
        if dash > 0 then
          begin
            a := StrToIntDef(Copy(seg, 1, dash - 1), -1);
            b := StrToIntDef(Copy(seg, dash + 1, Length(seg)), -1);
            if (a >= 0) and (b >= a) and (idx >= a) and (idx <= b) then
                Exit(True);
          end
        else
          begin
            a := StrToIntDef(seg, -1);
            if a = idx then
                Exit(True);
          end;
      end;
  finally
    parts.Free;
  end;
end;

function HaveCountOf(const have: string): Integer;
var
  parts: TStringList;
  i: Integer;
  seg: string;
  dash: Integer;
  a, b: Integer;
begin
  Result := 0;
  if have = '' then
      Exit;
  parts := TStringList.Create;
  try
    parts.Delimiter := ',';
    parts.StrictDelimiter := True;
    parts.DelimitedText := have;
    for i := 0 to parts.Count - 1 do
      begin
        seg := Trim(parts[i]);
        if seg = '' then
            Continue;
        dash := Pos('-', seg);
        if dash > 0 then
          begin
            a := StrToIntDef(Copy(seg, 1, dash - 1), -1);
            b := StrToIntDef(Copy(seg, dash + 1, Length(seg)), -1);
            if (a >= 0) and (b >= a) then
                Inc(Result, b - a + 1);
          end
        else if StrToIntDef(seg, -1) >= 0 then
            Inc(Result);
      end;
  finally
    parts.Free;
  end;
end;

procedure TFormImageStation.FormCreate(Sender: TObject);
begin
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CRoot;
  FLock := TCriticalSection.Create;
  FImages := TObjectList<TImageDef>.Create(True);
  FPeers := TObjectDictionary<string, TPeerRec>.Create([doOwnsValues]);
  FBlockMS := TMS64.Create;
  FShownSig := '';
  FLog := TLogPump.Create(FLogMemo);
  FImgView := TRowList.CreateOn(FImgViewBox, '正在准备镜像目录…', 26);
  FPeerView := TRowList.CreateOn(FPeerViewBox, '还没有下载端登记', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  BuildImages;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard(True);

end;

procedure TFormImageStation.FormDestroy(Sender: TObject);
begin
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FVM <> nil then
    begin
      FVM.StopService;
      DisposeObject(FVM);
      FVM := nil;
    end;
  FreeAndNil(FPeers);
  FreeAndNil(FImages);
  FreeAndNil(FLock);
end;


procedure TFormImageStation.BuildImages;
var
  img: TImageDef;
  i: Integer;
  p: PByte;
  t0: Cardinal;
begin
  GetMem(p, CBlockSize);
  try
    img := TImageDef.Create;
    img.Name := 'edge-ubuntu-24.04.img';
    img.Title := '边缘节点 Ubuntu 24.04 系统盘';
    img.Blocks := 128;
    img.BlockSize := CBlockSize;
    SetLength(img.CRC, img.Blocks);
    for i := 0 to img.Blocks - 1 do
      begin
        MakeBlock(img.Name, i, p);
        img.CRC[i] := umlCRC32(p, CBlockSize);
      end;
    FImages.Add(img);

    img := TImageDef.Create;
    img.Name := 'edge-win11-ltsc.img';
    img.Title := '测试机 Windows 11 LTSC 系统盘';
    img.Blocks := 128;
    img.BlockSize := CBlockSize;
    SetLength(img.CRC, img.Blocks);
    for i := 0 to img.Blocks - 1 do
      begin
        MakeBlock(img.Name, i, p);
        img.CRC[i] := umlCRC32(p, CBlockSize);
      end;
    FImages.Add(img);

    img := TImageDef.Create;
    img.Name := 'edge-alpine-3.21.img';
    img.Title := '容器宿主 Alpine 3.21 精简盘';
    img.Blocks := 32;
    img.BlockSize := CBlockSize;
    SetLength(img.CRC, img.Blocks);
    for i := 0 to img.Blocks - 1 do
      begin
        MakeBlock(img.Name, i, p);
        img.CRC[i] := umlCRC32(p, CBlockSize);
      end;
    FImages.Add(img);
  finally
    FreeMem(p);
  end;

  FLog.Post(Format('镜像目录就绪：%d 个镜像、%d 块，每块 %s',
    [FImages.Count, 128 + 128 + 32, FmtBytes(CBlockSize)]));
end;

function TFormImageStation.FindImage(const nm: string): TImageDef;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FImages.Count - 1 do
      if SameText(FImages[i].Name, nm) then
          Exit(FImages[i]);
end;

procedure TFormImageStation.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
      Exit;
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口不合法';
      FState.Font.Color := clBad;
      Exit;
    end;

  { c4-vm: the whole service is one object.  No physics server, no tunnel
    wiring - the VM class owns both and hands back a DT service to register
    commands on. }
  FVM := TC40_NoAuth_VM_Service.Create('');
  FVM.DTNoAuth.RecvTunnel.RegisterStream('Image').OnExecute := cmd_Image;
  FVM.DTNoAuth.RecvTunnel.SyncOnResult := True;
  FVM.DTNoAuth.SendTunnel.SyncOnResult := True;

  try
    FVM.StartService(Trim(FEdHost.Text), Trim(FEdPort.Text), '');
  except
    on e: Exception do
      begin
        FState.Caption := Format('启动失败：%s', [e.Message]);
        FState.Font.Color := clBad;
        FLog.Post('启动失败：' + e.Message);
        DisposeObject(FVM);
        FVM := nil;
        Exit;
      end;
  end;

  FRunning := True;
  FStartedAt := Now;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FLamp.Brush.Color := clOk;
  FLamp.Pen.Color := clOk;
  FState.Caption := Format('运行中 %s:%s', [Trim(FEdHost.Text), Trim(FEdPort.Text)]);
  FState.Font.Color := clOk;
  FLog.Post(Format('VM 服务已启动 %s:%s，命令 Image 已挂上（P2PVM 双隧道）',
    [Trim(FEdHost.Text), Trim(FEdPort.Text)]));
end;

procedure TFormImageStation.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
      Exit;
  if FVM <> nil then
    begin
      FVM.StopService;
      DisposeObject(FVM);
      FVM := nil;
    end;
  FRunning := False;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FLamp.Brush.Color := clIdle;
  FLamp.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('服务已停止');
end;

procedure TFormImageStation.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if (FVM <> nil) and FRunning then
      FVM.Progress;
  FLog.Drain;

  nowTick := GetTickCount;
  if nowTick - FLastBoard >= 600 then
    begin
      FLastBoard := nowTick;
      ExpirePeers;
      RefreshBoard(False);
    end;
end;

procedure TFormImageStation.ExpirePeers;
var
  dead: TList<string>;
  pr: TPair<string, TPeerRec>;
begin
  dead := TList<string>.Create;
  try
    FLock.Enter;
    try
      for pr in FPeers do
          if (Now - pr.Value.LastSeen) * SecsPerDay > CPeerIdleSec then
              dead.Add(pr.Key);
      for var k in dead do
          FPeers.Remove(k);
    finally
      FLock.Leave;
    end;
    if dead.Count > 0 then
        FLog.Post(Format('%d 个下载端超过 %d 秒没消息，从名单上摘掉',
          [dead.Count, CPeerIdleSec]));
  finally
    dead.Free;
  end;
end;

procedure TFormImageStation.cmd_Image(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind: Integer;
begin
  if InData = nil then
      Exit;
  kind := InData.R.ReadInteger;
  case kind of
    0: DoList(OutData);
    1: DoMeta(InData, OutData);
    2: DoBlock(InData, OutData);
    3: DoRegister(InData, OutData);
    4: DoWhoHas(InData, OutData);
    5: DoPing(OutData);
    6: DoStats(OutData);
  else
    OutData.WriteInteger(-1);
  end;
end;

procedure TFormImageStation.DoList(OutData: TDFE);
var
  i: Integer;
  img: TImageDef;
begin
  OutData.WriteInteger(FImages.Count);
  for i := 0 to FImages.Count - 1 do
    begin
      img := FImages[i];
      OutData.WriteString(img.Name);
      OutData.WriteString(img.Title);
      OutData.WriteInteger(img.Blocks);
      OutData.WriteInteger(img.BlockSize);
    end;
end;

procedure TFormImageStation.DoMeta(InData, OutData: TDFE);
var
  nm: string;
  img: TImageDef;
  i: Integer;
begin
  nm := string(InData.R.ReadString);
  img := FindImage(nm);
  if img = nil then
    begin
      OutData.WriteInteger(0);
      Exit;
    end;
  OutData.WriteInteger(1);
  OutData.WriteString(img.Name);
  OutData.WriteInteger(img.Blocks);
  OutData.WriteInteger(img.BlockSize);
  for i := 0 to img.Blocks - 1 do
      OutData.WriteInteger(Integer(img.CRC[i]));
end;

procedure TFormImageStation.DoBlock(InData, OutData: TDFE);
var
  nm: string;
  idx: Integer;
  img: TImageDef;
begin
  nm := string(InData.R.ReadString);
  idx := InData.R.ReadInteger;
  img := FindImage(nm);
  if (img = nil) or (idx < 0) or (idx >= img.Blocks) then
    begin
      OutData.WriteInteger(0);
      Exit;
    end;

  FLock.Enter;
  try
    MakeBlock(img.Name, idx, @FBlockBuf[0]);
    FBlockMS.Clear;
    FBlockMS.WriteBuffer(FBlockBuf[0], CBlockSize);
    OutData.WriteInteger(1);
    OutData.WriteStream(FBlockMS, 0, CBlockSize);
  finally
    FLock.Leave;
  end;
  TInterlocked.Increment(FBlocksOut);
  TInterlocked.Add(FBytesOut, CBlockSize);
end;

procedure TFormImageStation.DoRegister(InData, OutData: TDFE);
var
  nm, addr, have: string;
  port: Integer;
  rec: TPeerRec;
  fresh: Boolean;
begin
  nm := Trim(string(InData.R.ReadString));
  addr := string(InData.R.ReadString);
  port := InData.R.ReadInteger;
  have := string(InData.R.ReadString);
  if nm = '' then
    begin
      OutData.WriteInteger(0);
      Exit;
    end;

  FLock.Enter;
  try
    fresh := not FPeers.TryGetValue(nm, rec);
    if fresh then
      begin
        rec := TPeerRec.Create;
        rec.Name := nm;
        FPeers.Add(nm, rec);
      end;
    rec.Addr := addr;
    rec.Port := port;
    rec.Have := have;
    rec.HaveCount := HaveCountOf(have);
    rec.LastSeen := Now;
  finally
    FLock.Leave;
  end;

  TInterlocked.Increment(FRegisterCount);
  if fresh then
      FLog.Post(Format('下载端上线：%s（%s:%d，已有 %d 块）', [nm, addr, port, rec.HaveCount]))
  else
      FLog.Post(Format('登记更新：%s（%s:%d，已有 %d 块）', [nm, addr, port, rec.HaveCount]));
  OutData.WriteInteger(1);
end;

procedure TFormImageStation.DoWhoHas(InData, OutData: TDFE);
var
  nm: string;
  idx: Integer;
  asker: string;
  hits: TList<TPeerRec>;
  pr: TPair<string, TPeerRec>;
  i: Integer;
begin
  nm := string(InData.R.ReadString);
  idx := InData.R.ReadInteger;
  asker := string(InData.R.ReadString);

  TInterlocked.Increment(FWhoHasAsk);
  hits := TList<TPeerRec>.Create;
  try
    FLock.Enter;
    try
      for pr in FPeers do
          if (pr.Key <> asker) and HaveContains(pr.Value.Have, idx) then
              hits.Add(pr.Value);
    finally
      FLock.Leave;
    end;

    OutData.WriteInteger(hits.Count);
    for i := 0 to hits.Count - 1 do
      begin
        OutData.WriteString(hits[i].Addr);
        OutData.WriteInteger(hits[i].Port);
        OutData.WriteString(hits[i].Name);
        Inc(hits[i].Pulled);
      end;
  finally
    hits.Free;
  end;
end;

procedure TFormImageStation.DoPing(OutData: TDFE);
begin
  OutData.WriteString(FormatDateTime('hh:nn:ss', Now));
  OutData.WriteInteger(FPeers.Count);
  OutData.WriteInt64(FBlocksOut);
end;

procedure TFormImageStation.DoStats(OutData: TDFE);
begin
  OutData.WriteInteger(FPeers.Count);
  OutData.WriteInt64(FBlocksOut);
  OutData.WriteInt64(FBytesOut);
  OutData.WriteInteger(FWhoHasAsk);
  if FRunning then
      OutData.WriteInt64(Round((Now - FStartedAt) * SecsPerDay))
  else
      OutData.WriteInt64(0);
  OutData.WriteInteger(CBlockSize);
end;

procedure TFormImageStation.RefreshBoard(Force: Boolean);
var
  sig: string;
  i: Integer;
  img: TImageDef;
  pr: TPair<string, TPeerRec>;
  peerLines: TList<string>;
  up: Int64;
  rows, prows: TArray<TRowItem>;
begin
  peerLines := TList<string>.Create;
  try
    FLock.Enter;
    try
      for pr in FPeers do
          peerLines.Add(Format('%-12s  %s:%-5d  已有 %3d 块  被拿 %3d 次  最后 %s',
            [pr.Value.Name, pr.Value.Addr, pr.Value.Port, pr.Value.HaveCount,
             pr.Value.Pulled, FormatDateTime('hh:nn:ss', pr.Value.LastSeen)]));
    finally
      FLock.Leave;
    end;
    peerLines.Sort;

    sig := Format('%d|', [peerLines.Count]);
    for i := 0 to peerLines.Count - 1 do
        sig := sig + peerLines[i] + ';';
    if (not Force) and (sig = FShownSig) then
        Exit;
    FShownSig := sig;

    SetLength(rows, FImages.Count);
    for i := 0 to FImages.Count - 1 do
      begin
        img := FImages[i];
        rows[i].Text := Format('%-24s  %8s  %3d 块   %s',
          [img.Name, FmtBytes(Int64(img.Blocks) * img.BlockSize), img.Blocks, img.Title]);
        rows[i].Color := clInk;
        rows[i].Bold := i = 0;
      end;
    FImgView.SetRows(rows);

    SetLength(prows, peerLines.Count);
    for i := 0 to peerLines.Count - 1 do
      begin
        prows[i].Text := peerLines[i];
        prows[i].Color := clInk;
        prows[i].Bold := False;
      end;
    FPeerView.SetRows(prows);

    FStatVals[0].Caption := IntToStr(FPeers.Count);
    FStatVals[1].Caption := IntToStr(FBlocksOut);
    FStatVals[2].Caption := FmtBytes(FBytesOut);
    FStatVals[3].Caption := IntToStr(FWhoHasAsk);
    if FRunning then
      begin
        up := Round((Now - FStartedAt) * SecsPerDay);
        FStatVals[4].Caption := Format('%d 分 %d 秒', [up div 60, up mod 60]);
      end
    else
        FStatVals[4].Caption := '－';
  finally
    peerLines.Free;
  end;
end;

end.
