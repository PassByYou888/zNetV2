{$mode delphi}{$H+}
unit _1415_SessionClientForm;

{ 1415 - multi-session router, CLIENT side.

  Three independent ZNet clients in one process. Connect all three and the
  server has three sessions; unicast arrives at one row only, broadcast at all
  three. Each row can be connected and dropped on its own, which is what makes
  the routing visible.

  Port notes (Lazarus/FPC):
  - The fifteen row controls were created in code by the Delphi original; they
    are FCapName0..2 / FCapState0..2 / FCapMsg0..2 / FBtnOne0..2 / FBtnDrop0..2
    in the .lfm now.
  - AsyncConnectP with an anonymous method becomes AsyncConnectM with the
    parameter overload: Param1 carries the row index, so one named method serves
    all three clients. AsyncConnectP cannot be used at all here - FPC has no
    anonymous methods.
  - `Split` / `StartsWith` / `Substring` do not exist in the FPC RTL; the unicast
    frame is parsed by hand in ParseUnicast.
  - CheckThread plus CheckSynchronize become CheckThreadSynchronize once, outside
    the loop: the three clients share the same synchronize queue.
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
  TFormSessionClient = class(TForm)
    FHeader: TPanel;
    FTitle: TLabel;
    FSubTitle: TLabel;
    FBadge: TLabel;
    FCardConnBox: TPanel;
    FCardConnAccent: TShape;
    FCardConnTitle: TLabel;
    FCardConnBody: TPanel;
    FCapHost: TLabel;
    FEdHost: TEdit;
    FCapPort: TLabel;
    FEdPort: TEdit;
    FBtnAll: TButton;
    FBtnCloseAll: TButton;
    FDot: TShape;
    FState: TLabel;
    FHint: TLabel;
    FCardRowsBox: TPanel;
    FCardRowsAccent: TShape;
    FCardRowsTitle: TLabel;
    FCardRowsBody: TPanel;
    FCapName0: TLabel;
    FCapState0: TLabel;
    FCapMsg0: TLabel;
    FBtnOne0: TButton;
    FBtnDrop0: TButton;
    FCapName1: TLabel;
    FCapState1: TLabel;
    FCapMsg1: TLabel;
    FBtnOne1: TButton;
    FBtnDrop1: TButton;
    FCapName2: TLabel;
    FCapState2: TLabel;
    FCapMsg2: TLabel;
    FBtnOne2: TButton;
    FBtnDrop2: TButton;
    FCardLogBox: TPanel;
    FCardLogAccent: TShape;
    FCardLogTitle: TLabel;
    FCardLogBody: TPanel;
    FMemo: TMemo;
    FStatus: TPanel;
    FStatusLeft: TLabel;
    FStatusRight: TLabel;
    procedure BtnAllClick(Sender: TObject);
    procedure BtnCloseAllClick(Sender: TObject);
    procedure BtnOneClick(Sender: TObject);
    procedure BtnDropClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: array[0..2] of TPhysicsClient;
    FTimer: TTimer;
    FLinked: array[0..2] of Boolean;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FStateStr: array[0..2] of string;
    FLastMsg: array[0..2] of string;
    FGot: array[0..2] of Integer;
    FPendingDrop: array[0..2] of Boolean;
    FPendingTick: array[0..2] of Cardinal;
    FCasts: Integer;

    /// Handles onto the three rows the .lfm declares.
    FCapName: array[0..2] of TLabel;
    FCapState: array[0..2] of TLabel;
    FCapMsg: array[0..2] of TLabel;
    FBtnOne: array[0..2] of TButton;
    FBtnDrop: array[0..2] of TButton;

    FLog: TLogPump;

    procedure DoLayout;
    procedure RefreshRows;

    procedure TimerTick(Sender: TObject);

    procedure ConnectOne(const Idx: Integer);
    procedure DisconnectOne(const Idx: Integer);
    procedure FinishDrop(const Idx: Integer);

    procedure ConnDone(Param1: Pointer; Param2: TObject; const State: Boolean);

    procedure OnUnicast(Sender: TPeerIO; InData: string);
    procedure OnBroadcast(Sender: TPeerIO; InData: string);
  public
  end;

var
  FormSessionClient: TFormSessionClient;

implementation

{$R *.lfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CRowsH = 232;
  CStatusH = 32;
  CDefaultPort = 10020;
  CRowH = 48;
  CNames: array[0..2] of string = ('会话 A', '会话 B', '会话 C');

/// Pull slot= and text= out of a unicast frame by walking the '|' separators.
procedure ParseUnicast(const S: string; out ASlot: Integer; out AText: string);
var
  rest, seg: string;
  p: Integer;
begin
  ASlot := -1;
  AText := S;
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
      if SameText(Copy(seg, 1, 5), 'slot=') then
        ASlot := StrToIntDef(Copy(seg, 6, MaxInt), -1)
      else if SameText(Copy(seg, 1, 5), 'text=') then
        AText := Copy(seg, 6, MaxInt);
    end;
end;

procedure TFormSessionClient.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  Caption := 'ZNet 多会话定向台 · 客户端（1415）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 700;

  FCapName[0] := FCapName0; FCapName[1] := FCapName1; FCapName[2] := FCapName2;
  FCapState[0] := FCapState0; FCapState[1] := FCapState1; FCapState[2] := FCapState2;
  FCapMsg[0] := FCapMsg0; FCapMsg[1] := FCapMsg1; FCapMsg[2] := FCapMsg2;
  FBtnOne[0] := FBtnOne0; FBtnOne[1] := FBtnOne1; FBtnOne[2] := FBtnOne2;
  FBtnDrop[0] := FBtnDrop0; FBtnDrop[1] := FBtnDrop1; FBtnDrop[2] := FBtnDrop2;

  for i := 0 to 2 do
    begin
      FLinked[i] := False;
      FStateStr[i] := '未连接';
      FLastMsg[i] := '还没有收到定向消息';
      FGot[i] := 0;
      FPendingDrop[i] := False;
      FPendingTick[i] := 0;
      FCli[i] := TPhysicsClient.Create;
      FCli[i].RegisterConsoleNotify('demo/unicast').OnExecute := OnUnicast;
      FCli[i].RegisterConsoleNotify('demo/broadcast').OnExecute := OnBroadcast;
    end;
  FCasts := 0;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 30;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;

  FUiReady := True;
  DoLayout;
  FLog := TLogPump.Create(FMemo);
  FLog.Post('客户端已就绪：可一次连三条，也可逐条断/连。');
end;

procedure TFormSessionClient.FormDestroy(Sender: TObject);
var
  i: Integer;
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  FreeAndNil(FLog);
  for i := 0 to 2 do
    if FCli[i] <> nil then
      begin
        if FCli[i].Connected then
          FCli[i].Disconnect;
        { not disposed on purpose: DisposeObject on the client hangs the process on exit }
        FCli[i] := nil;
      end;
end;

procedure TFormSessionClient.FormResize(Sender: TObject);
begin
  DoLayout;
end;

procedure TFormSessionClient.DoLayout;
var
  W, H, y, cw, i: Integer;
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

  FCardConnBox.SetBounds(CMargin, y, cw, CConnH);
  FitCardPanel(FCardConnBox, FCardConnBody);
  FHint.Width := FCardConnBody.ClientWidth - FHint.Left - 4;
  Inc(y, CConnH + CGap);

  FCardRowsBox.SetBounds(CMargin, y, cw, CRowsH);
  FitCardPanel(FCardRowsBox, FCardRowsBody);
  // The two buttons are pinned to the right edge and the message label takes
  // whatever is left, so widening the window lengthens the message, not the gap.
  for i := 0 to 2 do
    begin
      // 6 px of air between the button and the card edge: flush against it the
      // focus ring looked clipped even though the control was inside.
      FBtnDrop[i].Left := FCardRowsBody.ClientWidth - 126;
      FBtnOne[i].Left := FBtnDrop[i].Left - 132;
      FCapMsg[i].Width := FBtnOne[i].Left - 268;
    end;
  Inc(y, CRowsH + CGap);

  FCardLogBox.SetBounds(CMargin, y, cw, H - y - CStatusH - CMargin);
  FitCardPanel(FCardLogBox, FCardLogBody);
  FMemo.SetBounds(0, 0, FCardLogBody.ClientWidth, FCardLogBody.ClientHeight);

  FStatus.SetBounds(0, H - CStatusH, W, CStatusH);
  FStatusRight.Left := W - 16 - FStatusRight.Width;
end;

procedure TFormSessionClient.RefreshRows;
var
  i, up: Integer;
begin
  up := 0;
  for i := 0 to 2 do
    begin
      FCapState[i].Caption := FStateStr[i];
      if FLinked[i] then
        begin
          FCapName[i].Font.Color := clOk;
          FCapState[i].Font.Color := clOk;
          Inc(up);
        end
      else
        begin
          FCapName[i].Font.Color := clInkFaint;
          FCapState[i].Font.Color := clInkFaint;
        end;
      if FGot[i] > 0 then
        FCapMsg[i].Caption := Format('%s（共 %d 条）', [FLastMsg[i], FGot[i]])
      else
        FCapMsg[i].Caption := FLastMsg[i];
      FBtnOne[i].Enabled := (not FLinked[i]) and (not FPendingDrop[i]);
      FBtnDrop[i].Enabled := FLinked[i] and (not FPendingDrop[i]);
    end;

  FBtnCloseAll.Enabled := up > 0;
  FState.Caption := Format('已连接 %d / 3 条会话，广播投递 %d 次（3 条合计）', [up, FCasts]);
  if up = 0 then
    begin
      FDot.Brush.Color := clIdle;
      FDot.Pen.Color := clIdle;
      FState.Font.Color := clInkSoft;
    end
  else if up = 3 then
    begin
      FDot.Brush.Color := clOk;
      FDot.Pen.Color := clOk;
      FState.Font.Color := clOk;
    end
  else
    begin
      FDot.Brush.Color := clWarn;
      FDot.Pen.Color := clWarn;
      FState.Font.Color := clWarn;
    end;

  FStatusRight.Caption := FmtClock;
  FStatusRight.Left := ClientWidth - 16 - FStatusRight.Width;
end;

procedure TFormSessionClient.TimerTick(Sender: TObject);
var
  i: Integer;
  nowTick: Cardinal;
begin
  for i := 0 to 2 do
    if FCli[i] <> nil then
      FCli[i].Progress;
  { One pump for all three queues - the three clients share the same
    synchronize list, so calling it once per client would be wasted work. }
  CheckThreadSynchronize(10);
  FLog.Drain;
  nowTick := GetTickCount;
  for i := 0 to 2 do
    if FPendingDrop[i] and (nowTick >= FPendingTick[i]) then
      FinishDrop(i);
  if nowTick - FLastUiTick >= 150 then
    begin
      FLastUiTick := nowTick;
      RefreshRows;
    end;
end;

procedure TFormSessionClient.ConnDone(Param1: Pointer; Param2: TObject;
  const State: Boolean);
var
  idx: Integer;
begin
  idx := PtrInt(Param1);
  if (idx < 0) or (idx > 2) then
    Exit;
  FLinked[idx] := State;
  if State then
    begin
      FStateStr[idx] := Format('已连接 %d', [StrToIntDef(Trim(FEdPort.Text), CDefaultPort)]);
      FCli[idx].SendConsoleNotifyCmd('demo/hello',
        Format('slot=%d|name=%s', [idx, CNames[idx]]));
      FLog.Post(Format('%s 已连接，并已向服务端报到', [CNames[idx]]));
    end
  else
    begin
      FStateStr[idx] := '连接失败';
      FLog.Post(Format('%s 连接失败', [CNames[idx]]));
    end;
  RefreshRows;
end;

procedure TFormSessionClient.ConnectOne(const Idx: Integer);
var
  host: string;
  port: Integer;
begin
  if (Idx < 0) or (Idx > 2) then
    Exit;
  if FLinked[Idx] then
    Exit;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  FStateStr[Idx] := '连接中 ...';
  RefreshRows;
  { Param1 carries the row index, so one named method answers for all three
    clients - the anonymous capture of the Delphi original has no equivalent. }
  FCli[Idx].AsyncConnectM(host, Word(port), Pointer(PtrInt(Idx)), nil, ConnDone);
end;

procedure TFormSessionClient.DisconnectOne(const Idx: Integer);
begin
  if (Idx < 0) or (Idx > 2) then
    Exit;
  if not FLinked[Idx] then
    Exit;
  if FPendingDrop[Idx] then
    Exit;
  // Say goodbye first: the library gives the server no disconnect callback, so
  // a clean exit has to be announced by the application itself - and the socket
  // must stay open long enough for the frame to leave.
  FCli[Idx].SendConsoleNotifyCmd('demo/bye', Format('slot=%d', [Idx]));
  FPendingDrop[Idx] := True;
  FPendingTick[Idx] := GetTickCount + 220;
  FStateStr[Idx] := '正在告别 ...';
  FLog.Post(Format('%s 已发出告别，稍后关闭连接', [CNames[Idx]]));
  RefreshRows;
end;

procedure TFormSessionClient.FinishDrop(const Idx: Integer);
begin
  FCli[Idx].Disconnect;
  FLinked[Idx] := False;
  FPendingDrop[Idx] := False;
  FStateStr[Idx] := '已断开';
  FLog.Post(Format('%s 已断开', [CNames[Idx]]));
  RefreshRows;
end;

procedure TFormSessionClient.BtnAllClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to 2 do
    if not FLinked[i] then
      ConnectOne(i);
end;

procedure TFormSessionClient.BtnCloseAllClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to 2 do
    if FLinked[i] then
      DisconnectOne(i);
end;

procedure TFormSessionClient.BtnOneClick(Sender: TObject);
begin
  ConnectOne(TButton(Sender).Tag);
end;

procedure TFormSessionClient.BtnDropClick(Sender: TObject);
begin
  DisconnectOne(TButton(Sender).Tag);
end;

procedure TFormSessionClient.OnUnicast(Sender: TPeerIO; InData: string);
var
  slot: Integer;
  text: string;
begin
  ParseUnicast(InData, slot, text);
  if (slot < 0) or (slot > 2) then
    begin
      FLog.Post('收到一条无法定位会话的消息：' + InData);
      Exit;
    end;
  Inc(FGot[slot]);
  FLastMsg[slot] := Format('%s 收到：%s', [FmtClock, text]);
  FLog.Post(Format('%s 收到定向消息：%s', [CNames[slot], text]));
end;

procedure TFormSessionClient.OnBroadcast(Sender: TPeerIO; InData: string);
begin
  Inc(FCasts);
  FLog.Post('收到广播：' + InData);
end;

end.

