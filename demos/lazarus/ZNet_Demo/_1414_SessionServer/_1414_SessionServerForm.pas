{$mode delphi}{$H+}
unit _1414_SessionServerForm;

{ 1414 - multi-session router, SERVER side.

  One process, three live sessions. The library exposes no peer enumeration, so
  the demo keeps its own table: each client announces itself on 'demo/hello'
  with a slot number, and every later unicast is addressed to the TPeerIO that
  announced that slot. A bye on 'demo/bye' clears the row again.

  The point of the window is that a single server holds three sessions at once,
  which is what a talk about routing has to show, and that unicast and broadcast
  are two different calls on the same service.

  Port notes (Lazarus/FPC):
  - The twelve row controls were NewLabel/NewButton calls in FormCreate; they are
    FCapSName0..2 / FCapSAddr0..2 / FBtnSlot0..2 / FCapSHit0..2 in the .lfm now.
  - Delphi string helpers (`Split`, `StartsWith`, `Substring`, `Replace`) do not
    exist in the FPC RTL, so the two announcements are parsed by hand below.
  - TPhysicsServer replaces the TPhysicsServer alias, CheckThread became
    CheckThreadSynchronize (FPC CrossSocket backend is broken on this build).
  - ClientWidth/ClientHeight assignments dropped, the .lfm owns the size. }

interface

uses
  SysUtils, Classes, Types,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.UnicodeMixedLib,
  Z.Net.PhysicsIO,
  _1400_Kit;

type
  TFormSessionServer = class(TForm)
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
    FCardSessBox: TPanel;
    FCardSessAccent: TShape;
    FCardSessTitle: TLabel;
    FCardSessBody: TPanel;
    FCapSName0: TLabel;
    FCapSAddr0: TLabel;
    FBtnSlot0: TButton;
    FCapSHit0: TLabel;
    FCapSName1: TLabel;
    FCapSAddr1: TLabel;
    FBtnSlot1: TButton;
    FCapSHit1: TLabel;
    FCapSName2: TLabel;
    FCapSAddr2: TLabel;
    FBtnSlot2: TButton;
    FCapSHit2: TLabel;
    FEdMsg: TEdit;
    FBtnCast: TButton;
    FCapCast: TLabel;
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
    procedure BtnSlotClick(Sender: TObject);
    procedure BtnCastClick(Sender: TObject);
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

    /// Handles onto the three session rows the .lfm declares.
    FCapSName: array[0..2] of TLabel;
    FCapSAddr: array[0..2] of TLabel;
    FCapSHit: array[0..2] of TLabel;
    FBtnSlot: array[0..2] of TButton;

    FLock: TCriticalSection;
    FSlotPeer: array[0..2] of TPeerIO;
    FSlotName: array[0..2] of string;
    FSlotAddr: array[0..2] of string;
    FSlotLast: array[0..2] of string;
    FSlotHits: array[0..2] of Integer;
    FBroadcasts: Integer;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshSlots;

    procedure TimerTick(Sender: TObject);

    procedure SrvHello(Sender: TPeerIO; InData: string);
    procedure SrvBye(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormSessionServer: TFormSessionServer;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CSessH = 262;
  CStatusH = 32;
  CDefaultPort = 10020;
  CRowH = 46;

/// Walk the '|' separated announcement and pick the two named fields. Written
/// out by hand because FPC has neither Split nor StartsWith nor Substring.
procedure ParseHello(const S, NameKey, SlotKey: string;
  out AName: string; out ASlot: Integer);
var
  rest, seg, key, val: string;
  p: Integer;
begin
  AName := '';
  ASlot := -1;
  rest := S;
  while rest <> '' do
    begin
      p := Pos('|', rest);
      if p = 0 then
        begin
          seg := rest;
          rest := '';
        end
      else
        begin
          seg := Copy(rest, 1, p - 1);
          rest := Copy(rest, p + 1, MaxInt);
        end;
      key := Copy(seg, 1, Length(NameKey));
      if SameText(key, NameKey) then
        AName := Copy(seg, Length(NameKey) + 1, MaxInt)
      else if SameText(key, SlotKey) then
        begin
          val := Copy(seg, Length(SlotKey) + 1, MaxInt);
          ASlot := StrToIntDef(val, -1);
        end;
    end;
end;

procedure TFormSessionServer.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  Caption := 'ZNet 多会话定向台 · 服务端（1414）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 740;

  FCapSName[0] := FCapSName0; FCapSName[1] := FCapSName1; FCapSName[2] := FCapSName2;
  FCapSAddr[0] := FCapSAddr0; FCapSAddr[1] := FCapSAddr1; FCapSAddr[2] := FCapSAddr2;
  FCapSHit[0] := FCapSHit0; FCapSHit[1] := FCapSHit1; FCapSHit[2] := FCapSHit2;
  FBtnSlot[0] := FBtnSlot0; FBtnSlot[1] := FBtnSlot1; FBtnSlot[2] := FBtnSlot2;

  FLock := TCriticalSection.Create;
  for i := 0 to 2 do
    begin
      FSlotPeer[i] := nil;
      FSlotName[i] := '会话－';
      FSlotAddr[i] := '未登记';
      FSlotHits[i] := 0;
      FSlotLast[i] := '还没向它单发过';
    end;

  FSrv := TPhysicsServer.Create;
  FSrv.RegisterConsoleNotify('demo/hello').OnExecute := SrvHello;
  FSrv.RegisterConsoleNotify('demo/bye').OnExecute := SrvBye;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('服务端已就绪：demo/hello 已注册，等待三条会话逐个报到。');
end;

procedure TFormSessionServer.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  if FSrv <> nil then
    begin
      if FRunning then
        FSrv.StopService;
      { not disposed on purpose: DisposeObject on a physics service hangs the process on exit }
      FSrv := nil;
    end;
  FreeAndNil(FLock);
end;

procedure TFormSessionServer.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormSessionServer.DoLayout;
var
  W, H, y, cw: Integer;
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
  FHint.Width := FCardListenBody.ClientWidth - FHint.Left - 4;
  Inc(y, CListenH + CGap);

  FCardSessBox.SetBounds(CMargin, y, cw, CSessH);
  FitCardPanel(FCardSessBox, FCardSessBody);
  FCapCast.Width := FCardSessBody.ClientWidth - 640;
  Inc(y, CSessH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormSessionServer.RefreshSlots;
var
  i: Integer;
  names: array[0..2] of string;
  addrs: array[0..2] of string;
  lasts: array[0..2] of string;
  hits: array[0..2] of Integer;
  cast: Integer;
  alive: array[0..2] of Boolean;
begin
  FLock.Enter;
  try
    for i := 0 to 2 do
      begin
        names[i] := FSlotName[i];
        addrs[i] := FSlotAddr[i];
        lasts[i] := FSlotLast[i];
        hits[i] := FSlotHits[i];
        alive[i] := FSlotPeer[i] <> nil;
      end;
    cast := FBroadcasts;
  finally
    FLock.Leave;
  end;

  for i := 0 to 2 do
    begin
      FCapSName[i].Caption := names[i];
      FCapSAddr[i].Caption := addrs[i];
      FCapSHit[i].Caption := lasts[i];
      FBtnSlot[i].Enabled := FRunning and alive[i];
      if alive[i] then
        FCapSName[i].Font.Color := clOk
      else
        FCapSName[i].Font.Color := clInkFaint;
      if hits[i] > 0 then
        FCapSAddr[i].Caption := Format('%s · 已单发 %d 次', [addrs[i], hits[i]]);
    end;
  FCapCast.Caption := Format('广播已发出 %d 次', [cast]);
  FBtnCast.Enabled := FRunning;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormSessionServer.TimerTick(Sender: TObject);
var
  nowTick: Cardinal;
begin
  if FSrv <> nil then
    begin
      FSrv.Progress;
      { Both queues: unicast and broadcast answers travel through synchronize. }
      CheckThreadSynchronize(10);
    end;
  FLog.Drain;
  nowTick := GetTickCount;
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshSlots;
    end;
end;

procedure TFormSessionServer.BtnStartClick(Sender: TObject);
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
  FDot.Brush.Color := clOk;
  FDot.Pen.Color := clOk;
  FState.Caption := Format('监听中 %s:%d', [Trim(FEdHost.Text), port]);
  FState.Font.Color := clOk;
  FLog.Post(Format('已开始监听 %s:%d', [Trim(FEdHost.Text), port]));
  RefreshSlots;
end;

procedure TFormSessionServer.BtnStopClick(Sender: TObject);
begin
  if not FRunning then
    Exit;
  FSrv.StopService;
  FRunning := False;
  FDot.Brush.Color := clIdle;
  FDot.Pen.Color := clIdle;
  FState.Caption := '已停止';
  FState.Font.Color := clInkSoft;
  FLog.Post('监听已停止');
  RefreshSlots;
end;

procedure TFormSessionServer.BtnSlotClick(Sender: TObject);
var
  i: Integer;
  peer: TPeerIO;
  msg, who: string;
begin
  i := TButton(Sender).Tag;
  FLock.Enter;
  try
    peer := FSlotPeer[i];
    who := FSlotName[i];
  finally
    FLock.Leave;
  end;
  if peer = nil then
    begin
      FLog.Post(Format('%s 还没有报到，无法单发', [who]));
      Exit;
    end;
  msg := Trim(FEdMsg.Text);
  if msg = '' then
    msg := '（空消息）';

  FSrv.SendConsoleNotifyCmd(peer, 'demo/unicast', Format('slot=%d|text=%s', [i, msg]));

  FLock.Enter;
  try
    Inc(FSlotHits[i]);
    FSlotLast[i] := Format('%s 只发给 %s：%s', [FmtClock, FSlotName[i], msg]);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('单播 → %s：%s', [who, msg]));
end;

procedure TFormSessionServer.BtnCastClick(Sender: TObject);
var
  msg: string;
begin
  if not FRunning then
    Exit;
  msg := Trim(FEdMsg.Text);
  if msg = '' then
    msg := '（空消息）';
  FSrv.BroadcastConsoleNotifyCmd('demo/broadcast', msg);
  FLock.Enter;
  try
    Inc(FBroadcasts);
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('广播 → 全部会话：%s', [msg]));
end;

procedure TFormSessionServer.SrvHello(Sender: TPeerIO; InData: string);
var
  slot, i, taken: Integer;
  name, ip: string;
  crowded: Boolean;
begin
  if Sender = nil then
    Exit;
  ParseHello(InData, 'name=', 'slot=', name, slot);
  if name = '' then
    name := '匿名会话';
  ip := Sender.GetPeerIP;

  FLock.Enter;
  try
    // A declared slot is a hint, not an order: if that row already holds a
    // different peer the newcomer takes the first free row instead. Overwriting
    // silently used to make a row show one nickname while its peer pointer
    // belonged to somebody else, so the log said "会话 C 还没有报到" next to a
    // table row reading "3 · 会话 C 已登记".
    taken := -1;
    crowded := False;
    if (slot >= 0) and (slot <= 2) then
      if (FSlotPeer[slot] = nil) or (FSlotPeer[slot] = Sender) then
        taken := slot;
    if taken < 0 then
      for i := 0 to 2 do
        if FSlotPeer[i] = nil then
          begin
            taken := i;
            Break;
          end
        else if FSlotPeer[i] = Sender then
          begin
            taken := i;
            Break;
          end;
    if taken >= 0 then
      begin
        FSlotPeer[taken] := Sender;
        // Row number comes from the row, never from the client's wish.
        FSlotName[taken] := Format('%d · %s', [taken + 1, name]);
        FSlotAddr[taken] := ip;
        FSlotLast[taken] := '已登记，可以单发';
      end
    else
      // Post after the lock drops: the pump writes to disk.
      crowded := True;
  finally
    FLock.Leave;
  end;
  FLog.Post(Format('会话报到：%s（%s）', [name, ip]));
end;

procedure TFormSessionServer.SrvBye(Sender: TPeerIO; InData: string);
var
  slot, i, cleared: Integer;
  gone, val: string;
begin
  // InData is 'slot=N'; StripPrefix keeps the parse honest without a string
  // helper the RTL does not have.
  val := InData;
  if SameText(Copy(val, 1, 5), 'slot=') then
    val := Copy(val, 6, MaxInt);
  slot := StrToIntDef(val, -1);
  gone := '';
  cleared := -1;
  FLock.Enter;
  try
    // Only clear the row if it really is the peer that said goodbye.
    if (slot >= 0) and (slot <= 2) and (FSlotPeer[slot] = Sender) then
      begin
        gone := FSlotName[slot];
        FSlotPeer[slot] := nil;
        FSlotName[slot] := Format('%d · 会话－', [slot + 1]);
        FSlotAddr[slot] := '已离开';
        FSlotLast[slot] := '已主动告别，行已清空';
        cleared := slot;
      end;
    // Fallback: match by identity anywhere in the table.
    if cleared < 0 then
      for i := 0 to 2 do
        if FSlotPeer[i] = Sender then
          begin
            gone := FSlotName[i];
            FSlotPeer[i] := nil;
            FSlotName[i] := Format('%d · 会话－', [i + 1]);
            FSlotAddr[i] := '已离开';
            FSlotLast[i] := '已主动告别，行已清空';
            cleared := i;
            Break;
          end;
  finally
    FLock.Leave;
  end;
  if cleared >= 0 then
    FLog.Post(Format('%s 主动告别，已从会话表移除', [gone]));
end;

end.

