unit _1415_SessionClientForm;

{ 1415 - multi-session router, CLIENT side.

  Three TPhysicsClient instances inside one process, three independent sockets,
  one window. Each socket introduces itself with a slot number, so the server
  can aim a message at exactly one of them - and the row that lights up shows
  whether delivery really was targeted. }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Z.Core, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket, Z.UnicodeMixedLib,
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FUiReady: Boolean;
    FCli: array[0..2] of TZNet_Client_CrossSocket;
    FTimer: TTimer;
    FClosing: Boolean;
    FLastUiTick: Cardinal;

    FLinked: array[0..2] of Boolean;
    FStateStr: array[0..2] of string;
    FLastMsg: array[0..2] of string;
    FGot: array[0..2] of Integer;
    FCasts: Integer;
    FPendingDrop: array[0..2] of Boolean;
    FPendingTick: array[0..2] of Cardinal;



    FCapName: array[0..2] of TLabel;
    FCapState: array[0..2] of TLabel;
    FCapMsg: array[0..2] of TLabel;
    FBtnDrop: array[0..2] of TButton;
    FBtnOne: array[0..2] of TButton;

    FLog: TLogPump;


    procedure DoLayout;
    procedure RefreshRows;

    procedure BtnDropClick(Sender: TObject);
    procedure BtnOneClick(Sender: TObject);
    procedure TimerTick(Sender: TObject);

    procedure OnUnicast(Sender: TPeerIO; InData: string);
    procedure OnBroadcast(Sender: TPeerIO; InData: string);
    procedure ConnectOne(const Idx: Integer);
    procedure DisconnectOne(const Idx: Integer);
    procedure FinishDrop(const Idx: Integer);
  public
  end;

const
  CNames: array[0..2] of string = ('会话一', '会话二', '会话三');

var
  FormSessionClient: TFormSessionClient;

implementation

{$R *.dfm}

const
  CMargin = 16;
  CHeaderH = 76;
  CGap = 12;
  CConnH = 152;
  CRowsH = 232;
  CStatusH = 32;
  CDefaultPort = 10020;
  CRowH = 48;

procedure TFormSessionClient.FormCreate(Sender: TObject);
var
  i, y: Integer;
begin
  Caption := 'ZNet 多会话定向台 · 客户端（1415）';
  Color := clPageBg;
  Font.Assign(UiFont(12));
  Position := poScreenCenter;
  ClientWidth := 1120;
  ClientHeight := 800;
  Constraints.MinWidth := 940;
  Constraints.MinHeight := 700;




  for i := 0 to 2 do
    begin
      y := 8 + i * CRowH;
      FCapName[i] := NewLabel(Self, FCardRowsBody, CNames[i], 13, clInk, True);
      FCapName[i].SetBounds(0, y, 110, 22);
      FCapState[i] := NewLabel(Self, FCardRowsBody, '未连接', 11, clInkFaint);
      FCapState[i].SetBounds(120, y + 2, 130, 20);
      FCapMsg[i] := NewLabel(Self, FCardRowsBody, '还没有收到定向消息', 11, clInkSoft);
      FCapMsg[i].AutoSize := False;
      FCapMsg[i].SetBounds(260, y + 2, 470, 20);
      FBtnOne[i] := NewButton(Self, FCardRowsBody, '连这一条', BtnOneClick, True);
      FBtnOne[i].SetBounds(742, y - 5, 120, 34);
      FBtnOne[i].Tag := i;
      FBtnDrop[i] := NewButton(Self, FCardRowsBody, '断开这条', BtnDropClick, False);
      FBtnDrop[i].SetBounds(872, y - 5, 120, 34);
      FBtnDrop[i].Tag := i;
      FBtnDrop[i].Enabled := False;
    end;



  for i := 0 to 2 do
    begin
      FLinked[i] := False;
      FStateStr[i] := '未连接';
      FLastMsg[i] := '还没有收到定向消息';
      FGot[i] := 0;
      FPendingDrop[i] := False;
      FPendingTick[i] := 0;
      FCli[i] := TZNet_Client_CrossSocket.Create;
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
        FCli[i].Disconnect;
        DisposeObject(FCli[i]);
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
  for i := 0 to 2 do
    begin
      FBtnDrop[i].Left := FCardRowsBody.ClientWidth - 120;
      FBtnOne[i].Left := FBtnDrop[i].Left - 130;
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
  CheckThread;
  CheckSynchronize;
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
  FCli[Idx].AsyncConnectP(host, Word(port),
    procedure(const cState: Boolean)
    begin
      FLinked[Idx] := cState;
      if cState then
        begin
          FStateStr[Idx] := Format('已连接 %d', [port]);
          FCli[Idx].SendConsoleNotifyCmd('demo/hello',
            Format('slot=%d|name=%s', [Idx, CNames[Idx]]));
          FLog.Post(Format('%s 已连接，并已向服务端报到', [CNames[Idx]]));
        end
      else
        begin
          FStateStr[Idx] := '连接失败';
          FLog.Post(Format('%s 连接失败', [CNames[Idx]]));
        end;
      RefreshRows;
    end);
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
  seg: TArray<string>;
  i, slot: Integer;
  text: string;
begin
  slot := -1;
  text := InData;
  seg := InData.Split(['|']);
  for i := 0 to High(seg) do
    begin
      if seg[i].StartsWith('slot=') then
        slot := StrToIntDef(seg[i].Substring(5), -1)
      else if seg[i].StartsWith('text=') then
        text := seg[i].Substring(5);
    end;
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
