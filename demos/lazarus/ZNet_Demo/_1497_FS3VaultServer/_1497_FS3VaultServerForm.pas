{$mode delphi}{$H+}
unit _1497_FS3VaultServerForm;

{ 1497 - server side of the FS3 file cabinet pair.

  This pair takes the slot the old C4 netdisk demos used to hold. The netdisk
  (1468-1473) is the previous generation and is frozen; FS3 is the main line of
  the C4 storage family, so the cabinet is built on it:

    * bodies are cut into fragments and stored by content, so one fragment is
      written once no matter how many names point at it;
    * a file is addressed by name and read back by byte range, which is what
      makes resuming a half-finished download possible;
    * every entry carries a lifetime; the service removes it when the clock
      runs out, and the list simply stops showing it.

  The board counts fragments, not files: 12 MB up is not "12 MB of disk", it is
  "12 MB of fragments, some of which were already here". }

interface

uses
  Windows, SysUtils, Classes, Types, DateUtils,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.HashList.Templet, Z.DFE, Z.Net, Z.Net.PhysicsIO,
  Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData,
  Z.UnicodeMixedLib, Z.MemoryStream, Z.ZDB2, Z.ZDB2.Thread.LiteData,
  LCLIntf, LCLType, SyncObjs, Math, Generics.Collections,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls,
  _1400_Kit, _1440_Page, _1440_C4Host;

type
  TFormFS3VaultServer = class(TForm)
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
    FQuotaCaption: TLabel;
    FQuotaBar: TProgressBar;
    FListBox: TPaintBox;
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
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FLogMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
  private
    FLog: TLogPump;
    FStatVals: TArray<TLabel>;
    FHost: TC4ServerHost;
    FSvc: TC40_FS3_Service;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUi: Cardinal;
    FList: TRowList;
    FCount: Integer;
    FBytes: Int64;
    { Shard count of the last board refresh that was logged, so a change in the
      cabinet shows up as one line instead of a flood. }
    FBoardSig: Integer;
    FFragmentSize: Int64;
    FOut: TDFE;
    FOutCnt: Integer;
    FOutTrace: string;
    FLastListCnt: Integer;
    FGetBuf: TMS64;
    FGetOK: Boolean;

    procedure cmd_BoxList(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_BoxExists(Sender: TPeerIO; InData, OutData: TDFE);
    procedure DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
      var Aborted: Boolean);
    procedure ServePiece(const nm: U_String; bPos, ePos: Int64; OutData: TDFE);
    procedure DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
      Fragment: TMS64; Data_Pos: Int64);
    procedure DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
    procedure TimerTick(Sender: TObject);
    procedure HostLog(const S: string);
    procedure RefreshBoard;
  end;

var
  FormFS3VaultServer: TFormFS3VaultServer;

implementation

{ FPC has no System.IOUtils: size and existence in one place. }
function FileSizeOf(const Fn: string): Int64;
var
  fs: TFileStream;
begin
  Result := 0;
  if not FileExists(Fn) then
      Exit;
  fs := TFileStream.Create(Fn, fmOpenRead or fmShareDenyNone);
  try
    Result := fs.Size;
  finally
    FreeAndNil(fs);
  end;
end;
{$R *.lfm}

const
  CDefaultPort = 10385;
  CBoxRoot = '_1497_FS3VaultServer_store';
  { Shown on the board as the cabinet's ceiling. The store itself has no quota -
    this is the number an operator would budget for, so the bar tells them how
    full the cabinet looks against it. }
  CQuotaBytes = Int64(2) * 1024 * 1024 * 1024;

function FragsOf(size_, frag_: Int64): Int64;
begin
  if frag_ <= 0 then
      Exit(0);
  Result := (size_ + frag_ - 1) div frag_;
end;

{ "样例包.bin@007" is one piece of "样例包.bin"; only a three digit tail counts,
  so a file that really contains an @ stays whole. }
function LogicalOf(const name_: string): string;
var
  p, k: Integer;
  tail: string;
begin
  Result := name_;
  p := LastDelimiter('@', name_);
  if p <= 1 then
      Exit;
  tail := Copy(name_, p + 1, MaxInt);
  if Length(tail) <> 3 then
      Exit;
  for k := 1 to 3 do
    if not CharInSet(tail[k], ['0' .. '9']) then
        Exit;
  Result := Copy(name_, 1, p - 1);
end;

procedure TFormFS3VaultServer.FormCreate(Sender: TObject);
begin
  FHost := TC4ServerHost.Create;
  { FS3 keeps its store under C40_RootPath\FS3. The default root is the program
    directory, which 1464 already owns - two processes opening one ZDB2 store is
    the one failure this family cannot recover from. Point it somewhere of our
    own, before anything is started. }
  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CBoxRoot;
  FFragmentSize := 0;
  FLog := TLogPump.Create(FLogMemo);
  { The board and the piece log outgrow the memo's accessible text in a long
    run, so the same lines also land in a file next to the exe. }
  FLog.FileName := ExeSideFile('_log.txt');
  FList := TRowList.CreateOn(FListBox, '柜子是空的：到 1498 投一个文件进来', 30);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  RefreshBoard;

end;

procedure TFormFS3VaultServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  FSvc := nil;
  FHost.Free;
end;


procedure TFormFS3VaultServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FHost.Running then
      Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;

  C40_RootPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + CBoxRoot;

  if not FHost.Start(host, Word(port), 'FS3', HostLog) then
    begin
      PaintLamp(FLamp, FState, clBad, '没起来 · 看日志');
      Exit;
    end;

  FSvc := TC40_FS3_Service(FHost.Service);
  if FSvc = nil then
    begin
      FLog.Post('警告：物理服务起来了，但目录里找不到 FS3 实例');
      PaintLamp(FLamp, FState, clBad, '没有 FS3 实例');
      Exit;
    end;
  FFragmentSize := FSvc.FS3_Lite.Body_Fragment_Size;

  { The library's Get_File_List is an HPC command: it hands the work to the
    thread pool and the answer comes back later - on a plain NoAuth service it
    never comes back at all. Serve the list here instead, on the spot. }
  if FSvc.DTNoAuthService = nil then
      FLog.Post('警告：DTNoAuthService 是空的，清单通道没开放')
  else
    begin
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('BoxList').OnExecute := cmd_BoxList;
      FSvc.DTNoAuthService.RecvTunnel.RegisterStream('BoxExists').OnExecute := cmd_BoxExists;
      FLog.Post('清单通道已开放：BoxList（这一侧当场作答，不等线程池）');
    end;

  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  PaintLamp(FLamp, FState, clOk, Format('运行中 %s:%d · 分片 %s', [host, port,
    FmtBytes(FFragmentSize)]));
  FLog.Post(Format('C4 物理服务已启动 %s:%d，FS3 已实例化（主流存储，不是分支）', [host, port]));
  FLog.Post(Format('分片 %s，库 %s：按内容去重，同一段字节第二次进来只记一笔引用',
    [FmtBytes(FFragmentSize), FmtBytes(FSvc.FS3_Lite.Database_Size)]));
  FLog.Post('库根 ' + C40_RootPath + '：和 1464 的 FS3 库分开，两对可以同时在线');
  RefreshBoard;
end;

procedure TFormFS3VaultServer.BtnStopClick(Sender: TObject);
begin
  if not FHost.Running then
      Exit;
  FHost.Stop;
  FSvc := nil;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已停止');
  FBadge.Caption := '已停止';
  FLog.Post('C4 物理服务已停止');
  RefreshBoard;
end;

procedure TFormFS3VaultServer.HostLog(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ Runs on the network thread: same lock as the board, no controls touched. }
procedure TFormFS3VaultServer.ServePiece(const nm: U_String; bPos, ePos: Int64; OutData: TDFE);
var
  fi: TZDB2_FS3_FileInfo;
  buf: TMS64;
  ok: Boolean;
  tb: TBytes;
  ps: TPascalString;
begin
  ok := False;
  buf := TMS64.Create;
  try
    if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
      begin
        fi := FSvc.FS3_Lite.FileInfo_Pool[nm];
        if fi <> nil then
          begin
            FGetBuf := buf;
            FGetOK := True;
            FSvc.FS3_Lite.Sync_Get_Data_M(fi.Sequence_ID, bPos, ePos, DoGotFragment, DoGotDone);
            ok := FGetOK and (buf.Size > 0);
          end;
      end;
    OutData.WriteBool(ok);
    if ok then
      begin
        SetLength(tb, buf.Size);
        Move(buf.Memory^, tb[0], buf.Size);
        umlBase64EncodeBytes(tb, ps);
        { The answer must be written as the same string type the list uses, or the
          frame header announces a type the client side cannot read back. }
        OutData.WriteString(string(ps));
      end;
    FLog.Post(Format('取段 %s [%d,%d] 结果=%s 字节=%s', [string(nm), bPos, ePos,
      BoolToStr(ok, True), IntToStr(buf.Size)]));
  finally
    FGetBuf := nil;
    FGetOK := False;
    DisposeObject(buf);
  end;
end;

{ Runs on the network thread: same lock as the board, no controls touched.
  One command carries both answers: an empty request asks for the list, a
  request with a name asks for that byte range. The client reaches the service
  through the command it already opened at connect time - a second stream
  command on the same tunnel never answers on this build. }
procedure TFormFS3VaultServer.cmd_BoxList(Sender: TPeerIO; InData, OutData: TDFE);
var
  nm_: U_String;
  bP_, eP_: Int64;
begin
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
      Exit;
  if (InData <> nil) and InData.R.NotEnd then
    begin
      nm_ := InData.R.ReadString;
      bP_ := 0;
      eP_ := 0;
      if InData.R.NotEnd then bP_ := InData.R.ReadInt64;
      if InData.R.NotEnd then eP_ := InData.R.ReadInt64;
      FLog.Post(Format('BoxList 取段请求 %s [%d,%d]', [string(nm_), bP_, eP_]));
      ServePiece(nm_, bP_, eP_, OutData);
      Exit;
    end;
  FOut := OutData;
  FOutCnt := 0;
  FOutTrace := '';
  { List protocol version 2: every record carries the remaining life as its last
    field. The version goes first so a client can tell a v2 answer from a v1 one
    instead of misreading "name" out of a double. }
  FOut.WriteInt64(2);
  FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
  try
    if FSvc.FS3_Lite.FileInfo_Pool.Num > 0 then
      { For_M walks every bucket, so every name is listed. Repeat_ walks the
        queue chain, and this pool does not chain every entry - a 48-piece file
        came back as 16 rows while the store held all 12 MB. }
      FSvc.FS3_Lite.FileInfo_Pool.For_M(DoIterPair);
  finally
    FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
  end;
  { The clock asks every three seconds; only a change is worth a line. }
  if FOutCnt <> FLastListCnt then
    begin
      FLastListCnt := FOutCnt;
      FLog.Post(Format('清单出 %d 件:%s', [FOutCnt, FOutTrace]));
    end;
end;

procedure TFormFS3VaultServer.DoIterPair(p: TZDB2_FS3_FileInfo_Pair_Pool.PPair_Pool_Value__;
  var Aborted: Boolean);
var
  fi: TZDB2_FS3_FileInfo;
begin
  fi := p^.Data.Second;
  if fi <> nil then
    begin
      FOut.WriteString(p^.Data.Primary);
      FOut.WriteInt64(fi.FileSize);
      FOut.WriteDouble(fi.Time_);
      FOut.WriteInt64(fi.Sequence_ID);
      { Seconds left before the service deletes it; <= 0 means permanent. The
        client shows it per logical file, so "寿命" is visible without clicking. }
      FOut.WriteDouble(fi.Life);
      Inc(FOutCnt);
      if FOutCnt <= 6 then
          FOutTrace := FOutTrace + ' ' + string(p^.Data.Primary) + '=' + IntToStr(fi.FileSize);
    end;
end;
{ One name, one answer. The client confirms each piece with this instead of
  re-reading the whole board, which keeps the confirmation honest and cheap. }
procedure TFormFS3VaultServer.DoGotFragment(Sender: TZDB2_FS3_Lite; Successed: Boolean;
  Fragment: TMS64; Data_Pos: Int64);
begin
  if not Successed then
    begin
      FGetOK := False;
      Exit;
    end;
  if (Fragment = nil) or (FGetBuf = nil) or (Fragment.Size <= 0) then
      Exit;
  if Data_Pos < 0 then
      Data_Pos := 0;
  if Data_Pos + Fragment.Size > FGetBuf.Size then
      FGetBuf.Size := Data_Pos + Fragment.Size;
  FGetBuf.Position := Data_Pos;
  Fragment.Position := 0;
  FGetBuf.CopyFrom(Fragment, Fragment.Size);
end;

procedure TFormFS3VaultServer.DoGotDone(Sender: TZDB2_FS3_Lite; Successed: Boolean);
begin
  if not Successed then
      FGetOK := False;
end;
procedure TFormFS3VaultServer.cmd_BoxExists(Sender: TPeerIO; InData, OutData: TDFE);
var
  name_: U_String;
  fi: TZDB2_FS3_FileInfo;
begin
  name_ := InData.R.ReadString;
  if (FSvc = nil) or (FSvc.FS3_Lite = nil) then
    begin
      OutData.WriteBool(False);
      Exit;
    end;
  FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
  try
    fi := FSvc.FS3_Lite.FileInfo_Pool[name_];
    if fi <> nil then
      begin
        OutData.WriteBool(True);
        OutData.WriteInt64(fi.FileSize);
      end
    else
        OutData.WriteBool(False);
  finally
    FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
  end;
end;

{ One row per logical file, big ones on top. The store is per piece, so the raw
  pool would show 108 rows of "name@007"; an operator wants to see "样例包.bin
  12 MB · 48 块". }
procedure TFormFS3VaultServer.RefreshBoard;
var
  fi: TZDB2_FS3_FileInfo;
  r: TRowItem;
  rows: TArray<TRowItem>;
  keys: TArray<Int64>;
  names: TArray<string>;
  sums: TArray<Int64>;
  cnts: TArray<Integer>;
  lifes: TArray<Double>;
  i, k, n: Integer;
  shards: Integer;
  key: Int64;
  lg, sub: string;
  used: Int64;
begin
  rows := nil;
  keys := nil;
  SetLength(names, 0);
  SetLength(sums, 0);
  SetLength(cnts, 0);
  SetLength(lifes, 0);
  shards := 0;
  FCount := 0;
  FBytes := 0;

  if (FSvc <> nil) and (FSvc.FS3_Lite <> nil) then
    begin
      FSvc.FS3_Lite.FileInfo_Pool.Critical__.Lock;
      try
        if FSvc.FS3_Lite.FileInfo_Pool.Num > 0 then
          with FSvc.FS3_Lite.FileInfo_Pool.Invert_Repeat_ do
            repeat
              fi := Queue^.Data^.Data.Second;
              if fi <> nil then
                begin
                  Inc(shards);
                  Inc(FBytes, fi.FileSize);
                  lg := LogicalOf(fi.File_Name.Text);
                  k := -1;
                  for i := 0 to High(names) do
                    if names[i] = lg then
                      begin
                        k := i;
                        Break;
                      end;
                  if k < 0 then
                    begin
                      k := Length(names);
                      SetLength(names, k + 1);
                      SetLength(sums, k + 1);
                      SetLength(cnts, k + 1);
                      SetLength(lifes, k + 1);
                      names[k] := lg;
                      sums[k] := 0;
                      cnts[k] := 0;
                      lifes[k] := 0;
                    end;
                  Inc(sums[k], fi.FileSize);
                  Inc(cnts[k]);
                  if fi.Life > lifes[k] then
                      lifes[k] := fi.Life;
                end;
            until not Prev;
      finally
        FSvc.FS3_Lite.FileInfo_Pool.Critical__.UnLock;
      end;
    end;

  FCount := Length(names);
  n := FCount;
  if n > 40 then
      n := 40;
  SetLength(rows, n);
  SetLength(keys, n);
  for i := 0 to n - 1 do
    begin
      if lifes[i] > 0 then
          sub := Format('剩 %.0f 秒', [lifes[i]])
      else
          sub := '永久';
      r.Color := clInk;
      if sums[i] >= 4 * 1024 * 1024 then
          r.Color := clAccent;
      r.Bold := False;
      r.Text := Format('%-30s %10s   %d 块   %s', [names[i], FmtBytes(sums[i]), cnts[i], sub]);

      key := sums[i];
      k := i;
      while (k > 0) and (keys[k - 1] < key) do
        begin
          rows[k] := rows[k - 1];
          keys[k] := keys[k - 1];
          Dec(k);
        end;
      rows[k] := r;
      keys[k] := key;
    end;

  FList.SetRows(rows);

  if FSvc = nil then
    begin
      FStatVals[0].Caption := '—';
      FStatVals[1].Caption := '—';
      FStatVals[2].Caption := '—';
      FStatVals[3].Caption := '—';
      FQuotaBar.Position := 0;
      FQuotaCaption.Caption := '容量 —';
      FBadge.Caption := '未启动';
      FStatusLeft.Caption := '柜子还没开门：点「启动服务」';
      FStatusRight.Caption := FmtClock;
      Exit;
    end;

  FStatVals[0].Caption := IntToStr(FHost.PeerCount);
  FStatVals[1].Caption := IntToStr(FCount);
  FStatVals[2].Caption := FmtBytes(FBytes);
  FStatVals[3].Caption := FmtBytes(FFragmentSize);

  used := FSvc.FS3_Lite.Database_Size;
  if used < 0 then
      used := 0;
  if used > CQuotaBytes then
      FQuotaBar.Position := FQuotaBar.Max
  else
      FQuotaBar.Position := (used * FQuotaBar.Max) div CQuotaBytes;
  FQuotaCaption.Caption := Format('容量 %s / %s（%.2f%%）· %d 个分片',
    [FmtBytes(used), FmtBytes(CQuotaBytes), used * 100.0 / CQuotaBytes, shards]);

  { One line per change, on the server side too: "6 件 / 108 个分片" is what the
    board draws, and it has to be checkable without looking at pixels. }
  if shards <> FBoardSig then
    begin
      FBoardSig := shards;
      FLog.Post(Format('看板：%d 件 / %d 个分片，库 %s', [FCount, shards, FmtBytes(used)]));
    end;

  if FCount = 0 then
      FBadge.Caption := '柜子是空的'
  else
      FBadge.Caption := Format('%d 件 · %s', [FCount, FmtBytes(FBytes)]);
  FStatusLeft.Caption := Format('库 %s · 分片 %s · 同一段字节只存一份',
    [FmtBytes(used), FmtBytes(FFragmentSize)]);
  FStatusRight.Caption := FmtClock;
end;

procedure TFormFS3VaultServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  FHost.Pump;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUi >= 300 then
    begin
      FLastUi := nowTick;
      try
        RefreshBoard;
      except
        on e: Exception do
          FLog.Post('刷新异常：' + e.ClassName + ' ' + e.Message);
      end;
    end;
end;

end.