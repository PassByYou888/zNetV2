unit _1408_CodecServerForm;

{ 1408 - structured field codec bench, SERVER side.

  A stream command carries a TDFE: a self describing frame list where each
  field keeps its own type tag. This side reads the fields in order, prints the
  type it actually saw and echoes a small receipt, so the audience can watch a
  structured payload arrive without a single line of text parsing.

  Three message shapes are accepted, told apart by the first field:
    order   订单号 / 数量 / 金额 / 已付款
    sensor  设备名 / 温度 / 采样时间戳
    note    标题 / 正文 / 字数
  Reading by type is the point: a client that writes the fields in a different
  order gets a different answer, because nothing here guesses. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
  _1400_Kit;

type
  TFormCodecServer = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardListenBox: TPanel;
    FCardListenAccent: TShape;
    FCardListenTitle: TLabel;
    FCardListenBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnStart: TButton;
    FBtnStop: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardLastBox: TPanel;
    FCardLastAccent: TShape;
    FCardLastTitle: TLabel;
    FCardLastBody: TPanel;
    FCapKind: TLabel;
    FCapSummary: TLabel;
    FCardCountBox: TPanel;
    FCardCountAccent: TShape;
    FCardCountTitle: TLabel;
    FCardCountBody: TPanel;
    FCapC1: TLabel;
    FCapC2: TLabel;
    FCapC3: TLabel;
    FValC1: TLabel;
    FValC2: TLabel;
    FValC3: TLabel;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FSrv: TPhysicsServer;
    FTimer: TTimer;
    FRunning: Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FCmds: Integer;
    FBytesIn: Int64;
    FBytesOut: Int64;



    FCapFieldKey: array[0..3] of TLabel;
    FCapFieldType: array[0..3] of TLabel;
    FCapFieldVal: array[0..3] of TLabel;


    FLog: TLogPump;


    FLock: TCriticalSection;
    FSeq: Integer;
    FUiSeq: Integer;
    FKindText: string;
    FRowKey: array[0..3] of string;
    FRowType: array[0..3] of string;
    FRowVal: array[0..3] of string;
    FSummaryText: string;

    procedure DoLayout;
    procedure RefreshCounters;
    procedure RefreshReceipt;
    procedure StoreReceipt(const AKind: string;
      const AKeys, ATypes, AVals: array of string; const ASummary: string);

    procedure TimerTick(Sender: TObject);

    procedure SrvDfe(Sender: TPeerIO; InData, OutData: TDFE);
  public
  end;

var
  FormCodecServer: TFormCodecServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  // 152, not 138: the hint line sits at y=82 and needs room to breathe at the
  // bottom of the body strip, otherwise the last line of text is clipped.
  CListenH = 152;
  // 252, not 226: four field rows plus the summary line do not fit in 226 once
  // the card body is measured from the title strip, and the summary was being
  // sliced by the card border.
  CLastH = 252;
  CCountH = 112;
  CStatusH = 32;
  CListenPort = 9960;

procedure TFormCodecServer.FormCreate(Sender: TObject);
var
  i, y: Integer;
begin
  Caption := 'ZNet 结构化字段编解码台 · 服务端（1408）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 800;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 700;




  // ---- last receipt
  y := 32;
  for i := 0 to 3 do
    begin
      FCapFieldKey[i] := NewLabel(Self, FCardLastBody, '', 12, clInkFaint);
      FCapFieldKey[i].AutoSize := False;
      FCapFieldKey[i].SetBounds(0, y + 4, 96, 20);

      FCapFieldType[i] := NewLabel(Self, FCardLastBody, '', 11, clIdle);
      FCapFieldType[i].AutoSize := False;
      FCapFieldType[i].SetBounds(100, y + 5, 90, 18);

      FCapFieldVal[i] := NewLabel(Self, FCardLastBody, '', 12, clInk);
      FCapFieldVal[i].AutoSize := False;
      FCapFieldVal[i].SetBounds(196, y + 4, 620, 20);
      Inc(y, 34);
    end;
  // The summary is a full sentence: wrap it and let DoLayout stretch the width,
  // otherwise the tail is cut off at the card border.
  FCapSummary.SetBounds(0, y + 4, 780, 36);




  FLock := TCriticalSection.Create;
  FKindText := '等待报文';
  FSummaryText := '';

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterStream('demo/dfe').OnExecute := SrvDfe;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪，等待启动监听。');
end;

procedure TFormCodecServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  FreeAndNil(FLock);
  if FSrv <> nil then
    begin
      if FRunning then
        begin
          FSrv.StopService;
          FRunning := False;
        end;
      { Verified safe by D:\Temp\probe\DisposeProbe.exe (~200 ms idle, ~218 ms
        with a peer). The old "it hangs" note was wrong; leaking left IO threads
        running past VCL teardown. }
      DisposeObject(FSrv);
      FSrv := nil;
    end;
end;

procedure TFormCodecServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormCodecServer.DoLayout;
var
  W, H, y, cw, i, colW: Integer;
  caps, vals: array[0..2] of TLabel;
begin
  if not FUiReady then
    Exit;
  if (FHeader = nil) or (FCardLogBox = nil) then
    Exit;
  W := ClientWidth;
  H := ClientHeight;

  FHeader.SetBounds(0, 0, W, CHeaderH);
  FBadge.Left := W - 24 - FBadge.Width;

  y := CHeaderH + CGap;
  cw := W - 2 * CMargin;

  FCardListenBox.SetBounds(CMargin, y, cw, CListenH);
  FitCardPanel(FCardListenBox, FCardListenBody);
  Inc(y, CListenH + CGap);

  FCardLastBox.SetBounds(CMargin, y, cw, CLastH);
  FitCardPanel(FCardLastBox, FCardLastBody);
  for i := 0 to 3 do
    FCapFieldVal[i].Width := FCardLastBody.ClientWidth - 196;
  FCapSummary.Width := FCardLastBody.ClientWidth;
  Inc(y, CLastH + CGap);

  FCardCountBox.SetBounds(CMargin, y, cw, CCountH);
  FitCardPanel(FCardCountBox, FCardCountBody);
  caps[0] := FCapC1; caps[1] := FCapC2; caps[2] := FCapC3;
  vals[0] := FValC1; vals[1] := FValC2; vals[2] := FValC3;
  colW := (cw - 40) div 3;
  for i := 0 to 2 do
    begin
      caps[i].SetBounds(i * colW, 6, colW - 8, 18);
      vals[i].SetBounds(i * colW, 26, colW - 8, 32);
    end;
  Inc(y, CCountH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormCodecServer.StoreReceipt(const AKind: string;
  const AKeys, ATypes, AVals: array of string; const ASummary: string);
var
  i: Integer;
begin
  // Runs on an IO thread, so it only fills the staging fields; the timer puts
  // them on screen. Touching a TLabel here would be a cross-thread VCL call.
  FLock.Enter;
  try
    FKindText := AKind;
    for i := 0 to 3 do
      begin
        if i < Length(AKeys) then
          begin
            FRowKey[i] := AKeys[i];
            FRowType[i] := ATypes[i];
            FRowVal[i] := AVals[i];
          end
        else
          begin
            FRowKey[i] := '';
            FRowType[i] := '';
            FRowVal[i] := '';
          end;
      end;
    FSummaryText := ASummary;
    TInterlocked.Increment(FSeq);
  finally
    FLock.Leave;
  end;
end;

procedure TFormCodecServer.RefreshReceipt;
var
  seq, i: Integer;
  kind, summary: string;
  keys, types, vals: array[0..3] of string;
begin
  seq := TInterlocked.CompareExchange(FSeq, 0, 0);
  if seq = FUiSeq then
    Exit;
  FUiSeq := seq;

  FLock.Enter;
  try
    kind := FKindText;
    summary := FSummaryText;
    for i := 0 to 3 do
      begin
        keys[i] := FRowKey[i];
        types[i] := FRowType[i];
        vals[i] := FRowVal[i];
      end;
  finally
    FLock.Leave;
  end;

  FCapKind.Caption := kind;
  for i := 0 to 3 do
    begin
      FCapFieldKey[i].Caption := keys[i];
      FCapFieldType[i].Caption := types[i];
      FCapFieldVal[i].Caption := vals[i];
    end;
  FCapSummary.Caption := summary;
end;

procedure TFormCodecServer.RefreshCounters;
begin
  FValC1.Caption := IntToStr(TInterlocked.CompareExchange(FCmds, 0, 0));
  FValC2.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesIn, 0, 0));
  FValC3.Caption := FmtBytes(TInterlocked.CompareExchange(FBytesOut, 0, 0));
  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
  RefreshReceipt;
end;

procedure TFormCodecServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      CheckThread;
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 200 then
    begin
      FLastUiTick := nowTick;
      RefreshCounters;
    end;
end;

procedure TFormCodecServer.BtnStartClick(Sender: TObject);
var
  port: Integer;
begin
  if FRunning then
    Exit;
  // Refuse an unreadable port instead of silently binding 9960 while the box
  // still shows the typo.
  if not TryStrToInt(Trim(FEdPort.Text), port) then
    begin
      FState.Caption := '端口要填 1~65535 的数字';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if (port <= 0) or (port > 65535) then
    begin
      FState.Caption := '端口超出 1~65535';
      FState.Font.Color := clBad;
      FEdPort.SetFocus;
      FEdPort.SelectAll;
      Exit;
    end;
  if Trim(FEdHost.Text) = '' then
    begin
      FState.Caption := '主机不能为空，本机演示填 127.0.0.1';
      FState.Font.Color := clBad;
      FEdHost.SetFocus;
      Exit;
    end;
  if not FSrv.StartService(Trim(FEdHost.Text), Word(port)) then
    begin
      FDot.Brush.Color := clBad;
      FDot.Pen.Color := clBad;
      FState.Caption := Format('监听失败，端口 %d 可能被占用', [port]);
      FState.Font.Color := clBad;
      FLog.Post(Format('监听失败：端口 %d 无法绑定', [port]));
      Exit;
    end;
  FRunning := True;
  // The row must show that the state changed: buttons swapped, inputs frozen.
  FEdHost.Text := Trim(FEdHost.Text);
  FEdPort.Text := IntToStr(port);
  FEdHost.Enabled := False;
  FEdPort.Enabled := False;
  FBtnStart.Enabled := False;
  FBtnStop.Enabled := True;
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d，等待结构化报文', [Trim(FEdHost.Text), port]));
end;

procedure TFormCodecServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FEdHost.Enabled := True;
  FEdPort.Enabled := True;
  FBtnStart.Enabled := True;
  FBtnStop.Enabled := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
end;

procedure TFormCodecServer.SrvDfe(Sender: TPeerIO; InData, OutData: TDFE);
var
  kind, s1, s2: string;
  i64: Int64;
  d: Double;
  b: Boolean;
  keys, types, vals: array[0..3] of string;
  Size0: Int64;
  n, fields: Integer;

  procedure ClearRows;
  var
    k: Integer;
  begin
    for k := 0 to 3 do
      begin
        keys[k] := '';
        types[k] := '';
        vals[k] := '';
      end;
  end;

  procedure PutRow(const AIdx: Integer; const AKey, AType, AVal: string);
  begin
    if AIdx > 3 then
      Exit;
    keys[AIdx] := AKey;
    types[AIdx] := AType;
    vals[AIdx] := AVal;
  end;

begin
  ClearRows;
  // Count is the number of remaining frames, not a byte count: it starts at 5
  // for an order frame and drops by one per Read. To report real payload bytes
  // ask the frame to re-encode itself, which is the exact wire size.
  Size0 := InData.ComputeEncodeSize;
  fields := 0;
  kind := '';
  if InData.Count > 0 then
    kind := InData.Reader.ReadString;
  Inc(fields);
  TInterlocked.Add(FBytesIn, Size0);

  if kind = 'order' then
    begin
      s1 := ''; i64 := 0; d := 0; b := False;
      if InData.Count > 0 then s1 := InData.Reader.ReadString;
      if InData.Count > 0 then i64 := InData.Reader.ReadInt64;
      if InData.Count > 0 then d := InData.Reader.ReadDouble;
      if InData.Count > 0 then b := InData.Reader.ReadBool;
      Inc(fields, 4);
      PutRow(0, '订单号', 'string', s1);
      PutRow(1, '数量', 'int64', IntToStr(i64));
      PutRow(2, '金额', 'double', Format('%.2f', [d]));
      PutRow(3, '已付款', 'bool', BoolToStr(b, True));
      StoreReceipt('订单报文', keys, types, vals,
        Format('按声明顺序读出 5 个字段，共 %s；类型全部由帧标签决定，没有任何文本解析。',
          [FmtBytes(Size0)]));
      FLog.Post(Format('订单报文：%s × %d，金额 %.2f', [s1, i64, d]));
    end
  else if kind = 'sensor' then
    begin
      s1 := ''; d := 0; i64 := 0;
      if InData.Count > 0 then s1 := InData.Reader.ReadString;
      if InData.Count > 0 then d := InData.Reader.ReadDouble;
      if InData.Count > 0 then i64 := InData.Reader.ReadInt64;
      Inc(fields, 3);
      PutRow(0, '设备名', 'string', s1);
      PutRow(1, '温度', 'double', Format('%.3f 摄氏度', [d]));
      PutRow(2, '采样时间戳', 'int64', IntToStr(i64));
      StoreReceipt('传感器报文', keys, types, vals,
        Format('3 个字段，共 %s；double 保留 3 位小数输出，原始值未被四舍五入改写。',
          [FmtBytes(Size0)]));
      FLog.Post(Format('传感器报文：%s，%.3f', [s1, d]));
    end
  else if kind = 'note' then
    begin
      s1 := ''; s2 := ''; i64 := 0;
      if InData.Count > 0 then s1 := InData.Reader.ReadString;
      if InData.Count > 0 then s2 := InData.Reader.ReadString;
      if InData.Count > 0 then i64 := InData.Reader.ReadInt64;
      Inc(fields, 3);
      PutRow(0, '标题', 'string', s1);
      PutRow(1, '正文', 'string', s2);
      PutRow(2, '字数', 'int64', IntToStr(i64));
      StoreReceipt('记事报文', keys, types, vals,
        Format('3 个字段，共 %s；正文实际长度 %d 字，与声明的字数分离存放。',
          [FmtBytes(Size0), Length(s2)]));
      FLog.Post(Format('记事报文：%s（正文 %d 字）', [s1, Length(s2)]));
    end
  else
    begin
      PutRow(0, '报文类型', 'string', kind);
      StoreReceipt('未知报文', keys, types, vals,
        Format('首字段为 "%s"，不在 order / sensor / note 之内，仅回执类型。', [kind]));
      FLog.Post(Format('未知报文类型：%s', [kind]));
    end;

  TInterlocked.Increment(FCmds);

  OutData.WriteString('收到：' + kind);
  OutData.WriteInt64(fields);
  OutData.WriteString(FmtBytes(Size0));
  TInterlocked.Add(FBytesOut, OutData.ComputeEncodeSize);
end;

end.
