unit _1414_SessionServerForm;

{ 1414 - multi-session router, SERVER side.

  One process, three live sessions. The library exposes no peer enumeration, so
  the server keeps its own table: every peer that introduces itself through
  demo/hello is remembered, and from then on the operator can address exactly
  one of them instead of broadcasting to everybody.

  The partner client (1415) opens all three connections inside a single
  process, which is the point: three sessions, one window. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.UnicodeMixedLib,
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

    FLock: TCriticalSection;
    FSlotPeer: array[0..2] of TPeerIO;
    FSlotName: array[0..2] of string;
    FSlotAddr: array[0..2] of string;
    FSlotHits: array[0..2] of Integer;
    FSlotLast: array[0..2] of string;
    FBroadcasts: Integer;



    FCapSName: array[0..2] of TLabel;
    FCapSAddr: array[0..2] of TLabel;
    FBtnSlot: array[0..2] of TButton;
    FCapSHit: array[0..2] of TLabel;

    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshSlots;

    procedure BtnSlotClick(Sender: TObject);
    procedure TimerTick(Sender: TObject);

    procedure SrvHello(Sender: TPeerIO; InData: string);
    procedure SrvBye(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormSessionServer: TFormSessionServer;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CListenH = 152;
  CSessH = 262;
  CStatusH = 32;
  CDefaultPort = 10020;
  CRowH = 46;

procedure TFormSessionServer.FormCreate(Sender: TObject);
var
  i, y: Integer;
begin
  Caption := 'ZNet 多会话定向台 · 服务端（1414）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 840;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 740;




  for i := 0 to 2 do
    begin
      y := 8 + i * CRowH;
      FCapSName[i] := NewLabel(Self, FCardSessBody, '会话－', 13, clInk, True);
      FCapSName[i].SetBounds(0, y, 100, 22);
      FCapSAddr[i] := NewLabel(Self, FCardSessBody, '未登记', 11, clInkFaint);
      FCapSAddr[i].SetBounds(110, y + 2, 210, 20);
      FBtnSlot[i] := NewButton(Self, FCardSessBody, '只发这一个', BtnSlotClick, False);
      FBtnSlot[i].SetBounds(330, y - 5, 130, 34);
      FBtnSlot[i].Tag := i;
      FCapSHit[i] := NewLabel(Self, FCardSessBody, '还没向它单发过', 11, clInkFaint);
      FCapSHit[i].AutoSize := False;
      FCapSHit[i].SetBounds(476, y + 2, 420, 20);
    end;
  FEdMsg.SetBounds(0, 8 + 3 * CRowH, 460, 32);
  FBtnCast.SetBounds(476, 6 + 3 * CRowH, 150, 36);
  FCapCast.SetBounds(640, 14 + 3 * CRowH, 420, 20);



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
        begin
          FSrv.StopService;
          FRunning := False;
        end;
      { Disposal measured safe (D:\Temp\probe\DisposeProbe*.exe, ~200 ms with or
        without a peer); the leak used to keep IO threads alive past teardown. }
      DisposeObject(FSrv);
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
begin
  FLock.Enter;
  try
    for i := 0 to 2 do
      begin
        names[i] := FSlotName[i];
        addrs[i] := FSlotAddr[i];
        lasts[i] := FSlotLast[i];
        hits[i] := FSlotHits[i];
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
      FBtnSlot[i].Enabled := FRunning and (FSlotPeer[i] <> nil);
      if FSlotPeer[i] <> nil then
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
      CheckThread;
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
  // Report an unreadable port instead of quietly binding 10020.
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
  // A running listener must look running: buttons swapped, inputs frozen.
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
  FLog.Post(Format('已开始监听 %s:%d', [Trim(FEdHost.Text), port]));
  RefreshSlots;
end;

procedure TFormSessionServer.BtnStopClick(Sender: TObject);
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
  RefreshSlots;
end;

procedure TFormSessionServer.BtnSlotClick(Sender: TObject);
var
  i: Integer;
  peer: TPeerIO;
  msg: string;
begin
  i := TButton(Sender).Tag;
  FLock.Enter;
  try
    peer := FSlotPeer[i];
  finally
    FLock.Leave;
  end;
  if peer = nil then
    begin
      FLog.Post(Format('%s 还没有报到，无法单发', [FSlotName[i]]));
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
  FLog.Post(Format('单播 → %s：%s', [FSlotName[i], msg]));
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
  seg: TArray<string>;
  slot, i: Integer;
  name, ip: string;
begin
  if Sender = nil then
    Exit;
  slot := -1;
  name := '';
  seg := InData.Split(['|']);
  for i := 0 to High(seg) do
    begin
      if seg[i].StartsWith('slot=') then
        slot := StrToIntDef(seg[i].Substring(5), -1)
      else if seg[i].StartsWith('name=') then
        name := seg[i].Substring(5);
    end;
  if name = '' then
    name := '匿名会话';
  ip := Sender.GetPeerIP;

  FLock.Enter;
  try
    if (slot >= 0) and (slot <= 2) then
      begin
        FSlotPeer[slot] := Sender;
        FSlotName[slot] := Format('%d · %s', [slot + 1, name]);
        FSlotAddr[slot] := ip;
        FSlotLast[slot] := '已登记，可以单发';
      end
    else
      begin
        // No slot declared: park it in the first free row.
        for i := 0 to 2 do
          if FSlotPeer[i] = nil then
            begin
              FSlotPeer[i] := Sender;
              FSlotName[i] := Format('%d · %s', [i + 1, name]);
              FSlotAddr[i] := ip;
              FSlotLast[i] := '已登记，可以单发';
              Break;
            end;
      end;
  finally
    FLock.Leave;
  end;

  FLog.Post(Format('会话报到：%s（%s）', [name, ip]));
end;

procedure TFormSessionServer.SrvBye(Sender: TPeerIO; InData: string);
var
  slot, i, cleared: Integer;
  gone: string;
begin
  slot := StrToIntDef(InData.Replace('slot=', ''), -1);
  if (slot < 0) or (slot > 2) then
    Exit;
  cleared := -1;
  FLock.Enter;
  try
    // Only clear the row if it really is the peer that said goodbye.
    if FSlotPeer[slot] = Sender then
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
