{$mode delphi}{$H+}
unit _1479_ConfigHubClientForm;

{ 1479 - client side of the config-hub pair.

  This is the "operator" window: it shows what the fleet is actually running,
  lets you edit a working copy, publish it as a new version, and put an older
  version back. The subtle part is that "publish" sends the WHOLE table - a
  config centre never sends diffs and hopes the other side merges them; the
  server replaces its state with what it received and stamps a new version.

  Two kinds of refresh are visible on purpose:

    * the subscription poll (kind 4) asks only for the version number, every
      1.5 s - cheap enough to run forever;
    * the full pull (kind 0) happens only when the number moved, or when the
      operator asks for it.

  If the local table has unpublished edits, an incoming version is announced
  but never silently applied: overwriting someone's half-finished change is
  how config centres lose trust. }

interface

uses
  SysUtils, Classes, Types, Math, DateUtils, Generics.Collections,
  Z.Core, Z.PascalStrings, Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.Net.C4_FS3, Z.Net.C4_FS3.ZDB2.LiteData, Z.UnicodeMixedLib, Z.MemoryStream, _1400_Kit, _1440_Page, _1440_C4Host,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls;

type
  TVerRec = record
    Ver: Integer;
    Time_: string;
    Note: string;
    Keys: Integer;
    Bytes: Int64;
  end;

  TFormConfigHubClient = class(TForm)
    FEdHost: TEdit;
    FEdPort: TEdit;
    FBtnConnect: TButton;
    FBtnClose: TButton;
    FLamp: TShape;
    FState: TLabel;
    FHint: TLabel;
    FEdKey: TEdit;
    FEdValue: TEdit;
    FBtnPut: TButton;
    FBtnDel: TButton;
    FEdNote: TEdit;
    FBtnPublish: TButton;
    FBtnReload: TButton;
    FEditHint: TLabel;
    FEdRollVer: TEdit;
    FBtnRollback: TButton;
    FHistHint: TLabel;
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
    FCard2Ctl1: TLabel;
    FCard2Ctl3: TLabel;
    FCard2Ctl7: TLabel;
    FCard3: TPanel;
    FCard3Accent: TShape;
    FCard3Title: TLabel;
    FCard3Body: TPanel;
    FBoardBox: TPaintBox;
    FCard4: TPanel;
    FCard4Accent: TShape;
    FCard4Title: TLabel;
    FCard4Body: TPanel;
    FHistViewBox: TPaintBox;
    FCard4Ctl1: TLabel;
    FCard5: TPanel;
    FCard5Accent: TShape;
    FCard5Title: TLabel;
    FCard5Body: TPanel;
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
    FCard6: TPanel;
    FCard6Accent: TShape;
    FCard6Title: TLabel;
    FCard6Body: TPanel;
    FLogMemo: TMemo;
    FLog: TLogPump;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure BtnPutClick(Sender: TObject);
    procedure BtnDelClick(Sender: TObject);
    procedure BtnPublishClick(Sender: TObject);
    procedure BtnReloadClick(Sender: TObject);
    procedure BtnRollbackClick(Sender: TObject);
  private
    FStatVals: TArray<TLabel>;
    FLink: TC4ClientHost;
    FCli: TC40_FS3_Client;
    FShown: Boolean;
    FClosing: Boolean;
    FTimer: TTimer;
    FLastUi: Cardinal;
    FBusy: Boolean;
    FBusyAt: Cardinal;
    FPollAt: Cardinal;
    FLinkDownAt: Cardinal;
    FLoaded: Boolean;
    FPendingHist: Boolean;
    FDirty: Boolean;
    FNoCliLogged: Boolean;
    FLock: TCriticalSection;



    FBoard: TRowList;
    FHistView: TRowList;


    FVer: Integer;
    FNote: string;
    FTime: string;
    FKv: TStringList;
    FLocal: TStringList;
    FDocDirty: Boolean;
    FHist: TList<TVerRec>;
    FPubN: Integer;
    FPollN: Integer;
    FLastShownVer: Integer;
    FPendingGet: Boolean;
    FPendingPublish: Boolean;
    FPendingRollback: Boolean;
    FRollVer: Integer;

    procedure TimerTick(Sender: TObject);
    procedure PostText(const S: string);
    procedure AskPing;
    procedure AskGet;
    procedure AskHist;
    procedure SendPublish;
    procedure SendRollback(ver_: Integer);
    procedure RefreshView;

    procedure OnPing(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnGot(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnPublished(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnRolled(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnHist(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData, Result_: TDFE);
    procedure OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
  end;

var
  FormConfigHubClient: TFormConfigHubClient;

implementation

{$R *.lfm}

{ FPC has no implicit string to U_String conversion, so each unit that talks to
  the library keeps one local helper instead of the Delphi class operators. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;
const
  CDefaultPort = 10390;
  CShowRows = 60;

{ ---- life --------------------------------------------------------------- }

procedure TFormConfigHubClient.FormCreate(Sender: TObject);
begin
  FLink := TC4ClientHost.Create;
  FLock := TCriticalSection.Create;
  FKv := TStringList.Create;
  FKv.NameValueSeparator := '=';
  FLocal := TStringList.Create;
  FLocal.NameValueSeparator := '=';
  FHist := TList<TVerRec>.Create;
  FVer := 0;
  FLastShownVer := -1;
  Font.Name := '微软雅黑';
  Font.Size := 10;
  FLog := TLogPump.Create(FLogMemo);
  FBoard := TRowList.CreateOn(FBoardBox, '还没有配置：连上 1478 后点「重新拉取」或直接发布一版', 26);
  FHistView := TRowList.CreateOn(FHistViewBox, '还没有历史版本', 26);
  FStatVals := [FStatVal1, FStatVal2, FStatVal3, FStatVal4, FStatVal5];
  FHistViewBox.SetBounds(0, 0, 1000, 120);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
  PostText('准备好：先起 1478 服务端，再点这里的「连接」');
  RefreshView;
end;

procedure TFormConfigHubClient.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if FTimer <> nil then
      FTimer.Enabled := False;
  if FLink <> nil then
      FLink.Close;
  FCli := nil;
  FLock.Free;
  FKv.Free;
  FLocal.Free;
  FHist.Free;
  FLink.Free;
end;


procedure TFormConfigHubClient.PostText(const S: string);
begin
  if (not FClosing) and (FLog <> nil) then
      FLog.Post(S);
end;

{ ---- connection --------------------------------------------------------- }

procedure TFormConfigHubClient.BtnConnectClick(Sender: TObject);
var
  port: Integer;
  host: string;
begin
  if FShown then
      Exit;
  if FLink.Linked then
    begin
      FCli := TC40_FS3_Client(FLink.Client);
      FShown := True;
      FBtnConnect.Enabled := False;
      FBtnClose.Enabled := True;
      PaintLamp(FLamp, FState, clOk, '已连上');
      FPollAt := 0;
      FPendingGet := True;
      Exit;
    end;
  host := Trim(FEdHost.Text);
  port := StrToIntDef(Trim(FEdPort.Text), CDefaultPort);
  if (port <= 0) or (port > 65535) then
    begin
      PaintLamp(FLamp, FState, clBad, '端口不合法');
      Exit;
    end;
  FCli := nil;
  FBtnConnect.Enabled := False;
  PaintLamp(FLamp, FState, clWarn, '连接中…');
  if not FLink.Connect(host, Word(port), 'FS3', PostText) then
    begin
      FBtnConnect.Enabled := True;
      PaintLamp(FLamp, FState, clBad, '连不上 · 看日志');
      Exit;
    end;
  FBadge.Caption := '连接中 ' + host + ':' + IntToStr(port);
end;

procedure TFormConfigHubClient.BtnCloseClick(Sender: TObject);
begin
  FLink.Close;
  FCli := nil;
  FShown := False;
  FBusy := False;
  FBtnConnect.Enabled := True;
  FBtnClose.Enabled := False;
  PaintLamp(FLamp, FState, clIdle, '已断开');
  FBadge.Caption := '未连接';
  PostText('已断开；服务端和库都不受影响，重连后按版本号接着看');
end;

{ ---- editing ------------------------------------------------------------ }

{ Validate a key once, so the server never has to guess: a config key may not
  be empty, may not contain '=' (that is the separator) and may not contain
  tab / CR / LF (those are the block format's line and field separators). }
function KeyOK(const k: string): Boolean;
begin
  Result := (k <> '') and (Pos('=', k) = 0) and (Pos(#9, k) = 0) and
    (Pos(#13, k) = 0) and (Pos(#10, k) = 0);
end;

procedure TFormConfigHubClient.BtnPutClick(Sender: TObject);
var
  k_, v_: string;
  i: Integer;
begin
  k_ := Trim(FEdKey.Text);
  v_ := Trim(FEdValue.Text);
  if not KeyOK(k_) then
    begin
      PostText('键不合法：不能为空，也不能含 = 或制表符');
      Exit;
    end;
  FLock.Enter;
  try
    i := FLocal.IndexOfName(k_);
    if i >= 0 then
      begin
        FLocal.ValueFromIndex[i] := v_;
        PostText(Format('改了本地表里的 %s（还没发布）', [k_]));
      end
    else
      begin
        FLocal.Values[k_] := v_;
        PostText(Format('往本地表加了 %s = %s（还没发布）', [k_, v_]));
      end;
    FDocDirty := True;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  RefreshView;
end;

procedure TFormConfigHubClient.BtnDelClick(Sender: TObject);
var
  k_: string;
  i: Integer;
begin
  k_ := Trim(FEdKey.Text);
  if k_ = '' then
    begin
      PostText('要删哪个键？先把键名填上');
      Exit;
    end;
  FLock.Enter;
  try
    i := FLocal.IndexOfName(k_);
    if i < 0 then
      begin
        PostText('本地表里没有这个键：' + k_);
        Exit;
      end;
    FLocal.Delete(i);
    FDocDirty := True;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  PostText('从本地表删掉了 ' + k_ + '（还没发布）');
  RefreshView;
end;

{ ---- requests ----------------------------------------------------------- }

procedure TFormConfigHubClient.AskPing;
var
  d: TDFE;
begin
  if (FCli = nil) or (not FShown) or FBusy then
      Exit;
  if FCli.DTNoAuthClient = nil then
    begin
      if not FNoCliLogged then
        begin
          FNoCliLogged := True;
          PostText('客户端还行：DTNoAuthClient 是空的，命令发不出去');
        end;
      Exit;
    end;
  d := TDFE.Create;
  d.WriteInteger(4);
  FBusy := True;
  FBusyAt := GetTickCount;
  Inc(FPollN);
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('CfgHub', d, nil, nil, OnPing, OnFail);
  DisposeObject(d);
end;

procedure TFormConfigHubClient.AskGet;
var
  d: TDFE;
begin
  if (FCli = nil) or (not FShown) or FBusy then
      Exit;
  if FCli.DTNoAuthClient = nil then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(0);
  FBusy := True;
  FBusyAt := GetTickCount;
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('CfgHub', d, nil, nil, OnGot, OnFail);
  DisposeObject(d);
end;

procedure TFormConfigHubClient.AskHist;
var
  d: TDFE;
begin
  if (FCli = nil) or (not FShown) or FBusy then
      Exit;
  if FCli.DTNoAuthClient = nil then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(2);
  FBusy := True;
  FBusyAt := GetTickCount;
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('CfgHub', d, nil, nil, OnHist, OnFail);
  DisposeObject(d);
end;

procedure TFormConfigHubClient.SendPublish;
var
  d: TDFE;
  i, cnt: Integer;
  note_: string;
  kvs: TStringList;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  note_ := Trim(FEdNote.Text);
  if note_ = '' then
      note_ := '手动发布';
  kvs := TStringList.Create;
  kvs.NameValueSeparator := '=';
  FLock.Enter;
  try
    kvs.Assign(FLocal);
  finally
    FLock.Leave;
  end;
  d := TDFE.Create;
  d.WriteInteger(1);
  d.WriteString(note_);
  d.WriteInteger(kvs.Count);
  for i := 0 to kvs.Count - 1 do
    begin
      d.WriteString(kvs.Names[i]);
      d.WriteString(kvs.ValueFromIndex[i]);
    end;
  cnt := kvs.Count;
  kvs.Free;
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('发布中（%d 个键，备注：%s）…', [cnt, note_]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('CfgHub', d, nil, nil, OnPublished, OnFail);
  DisposeObject(d);
end;

procedure TFormConfigHubClient.SendRollback(ver_: Integer);
var
  d: TDFE;
begin
  if (FCli = nil) or (FCli.DTNoAuthClient = nil) then
      Exit;
  d := TDFE.Create;
  d.WriteInteger(3);
  d.WriteInteger(ver_);
  FBusy := True;
  FBusyAt := GetTickCount;
  PostText(Format('回滚到 v%d：让服务端把那一版的内容发成新版本…', [ver_]));
  FCli.DTNoAuthClient.SendTunnel.SendStreamCmdM('CfgHub', d, nil, nil, OnRolled, OnFail);
  DisposeObject(d);
end;

procedure TFormConfigHubClient.BtnPublishClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  FLock.Enter;
  try
    if FLocal.Count = 0 then
      begin
        PostText('本地表是空的：先「重新拉取」或写入几个键');
        Exit;
      end;
  finally
    FLock.Leave;
  end;
  if FBusy then
    begin
      FPendingPublish := True;
      PostText('发布先排队：等这一问回来就发');
      Exit;
    end;
  SendPublish;
end;

procedure TFormConfigHubClient.BtnReloadClick(Sender: TObject);
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  FLock.Enter;
  try
    FDocDirty := False;
  finally
    FLock.Leave;
  end;
  FPendingGet := True;
  PostText('丢掉本地改动，重新从服务端拉全表');
end;

procedure TFormConfigHubClient.BtnRollbackClick(Sender: TObject);
var
  v: Integer;
begin
  if not FShown then
    begin
      PostText('还没连上：先点「连接」');
      Exit;
    end;
  v := StrToIntDef(Trim(FEdRollVer.Text), -1);
  if v < 1 then
    begin
      PostText('要回滚到哪一版？在「回滚到版本」里填个正整数');
      Exit;
    end;
  if FBusy then
    begin
      FPendingRollback := True;
      FRollVer := v;
      PostText(Format('回滚到 v%d 先排队：等这一问回来就发', [v]));
      Exit;
    end;
  SendRollback(v);
end;

{ ---- answers ------------------------------------------------------------ }

procedure TFormConfigHubClient.OnPing(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  v: Integer;
begin
  v := -1;
  if Result_ <> nil then
    begin
      try
        v := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if v < 0 then
      Exit;
  FLock.Enter;
  try
    if v <> FVer then
      begin
        if FDocDirty then
          begin
            { Someone published while we were editing: tell, do not overwrite. }
            FDirty := True;
            if FVer > 0 then
                PostText(Format('服务端已经到 v%d（本地还有未发布的改动，没覆盖你的表）', [v]));
            FVer := v;
            Exit;
          end;
        FPendingGet := True;
      end
    else if not FLoaded then
        FPendingGet := True;
  finally
    FLock.Leave;
  end;
end;

procedure TFormConfigHubClient.OnGot(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  v, cnt, i: Integer;
  note_, tm, k_, v_: string;
  got: TStringList;
  changed: Boolean;
begin
  v := 0;
  cnt := 0;
  note_ := '';
  tm := '';
  got := TStringList.Create;
  got.NameValueSeparator := '=';
  try
    if Result_ <> nil then
      begin
        try
          v := Result_.R.ReadInteger;
          note_ := string(Result_.R.ReadString);
          tm := string(Result_.R.ReadString);
          cnt := Result_.R.ReadInteger;
          if cnt < 0 then cnt := 0;
          for i := 0 to cnt - 1 do
            begin
              if not Result_.R.NotEnd then
                  Break;
              k_ := string(Result_.R.ReadString);
              v_ := string(Result_.R.ReadString);
              if KeyOK(k_) then
                  got.Values[k_] := v_;
            end;
        except
          on E: Exception do
              PostText('回包读不动：' + E.Message);
        end;
      end;
    changed := False;
    FLock.Enter;
    try
      changed := (v <> FVer) or (got.Count <> FKv.Count);
      FVer := v;
      FNote := note_;
      FTime := tm;
      FKv.Assign(got);
      if not FDocDirty then
          FLocal.Assign(got);
      FDirty := True;
    finally
      FLock.Leave;
    end;
    FLoaded := True;
    FPendingHist := True;
    if changed then
        PostText(Format('拉回 v%d：%d 个键（%s）', [v, got.Count, note_]));
  finally
    got.Free;
  end;
  FBusy := False;
end;

procedure TFormConfigHubClient.OnPublished(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  v, cnt: Integer;
begin
  v := -1;
  cnt := 0;
  if Result_ <> nil then
    begin
      try
        v := Result_.R.ReadInteger;
        cnt := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if v <= 0 then
    begin
      PostText('发布没成功：看 1478 的日志区');
      Exit;
    end;
  FLock.Enter;
  try
    FVer := v;
    FKv.Assign(FLocal);
    FDocDirty := False;
    FDirty := True;
    Inc(FPubN);
  finally
    FLock.Leave;
  end;
  PostText(Format('已发布 v%d：%d 个键（服务端已落盘）', [v, cnt]));
  FPendingGet := True;
  FPendingHist := True;
end;

procedure TFormConfigHubClient.OnRolled(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  v, cnt: Integer;
begin
  v := -1;
  cnt := 0;
  if Result_ <> nil then
    begin
      try
        v := Result_.R.ReadInteger;
        cnt := Result_.R.ReadInteger;
      except
        on E: Exception do
            PostText('回包读不动：' + E.Message);
      end;
    end;
  FBusy := False;
  if v <= 0 then
    begin
      PostText('回滚没成功：那一版可能不在库里，看 1478 的日志区');
      Exit;
    end;
  FLock.Enter;
  try
    FVer := v;
    FDocDirty := False;
    FDirty := True;
  finally
    FLock.Leave;
  end;
  PostText(Format('回滚完成：内容来自旧版，现在也是 v%d（%d 个键）', [v, cnt]));
  FPendingGet := True;
  FPendingHist := True;
end;

procedure TFormConfigHubClient.OnHist(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData, Result_: TDFE);
var
  cnt, i, k: Integer;
  r: TVerRec;
begin
  FBusy := False;
  if Result_ = nil then
      Exit;
  cnt := 0;
  FLock.Enter;
  try
    try
      FHist.Clear;
      cnt := Result_.R.ReadInteger;
      if cnt < 0 then cnt := 0;
      for i := 0 to cnt - 1 do
        begin
          if not Result_.R.NotEnd then
              Break;
          r.Ver := Result_.R.ReadInteger;
          r.Time_ := string(Result_.R.ReadString);
          r.Note := string(Result_.R.ReadString);
          r.Keys := Result_.R.ReadInteger;
          r.Bytes := Result_.R.ReadInt64;
          FHist.Add(r);
        end;
      FDirty := True;
    except
      on E: Exception do
          PostText('历史读不动：' + E.Message);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TFormConfigHubClient.OnFail(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData: TDFE);
begin
  FBusy := False;
  PostText('这一问没回：连接断了吗？点「断开」再「连接」试试');
end;

{ ---- clock -------------------------------------------------------------- }

procedure TFormConfigHubClient.TimerTick(Sender: TObject);
var
  dirty: Boolean;
  nowTick: Cardinal;
  needHist: Boolean;
begin
  nowTick := GetTickCount;
  FLog.Drain;
  case FLink.Poll of
    lsLinked:
      if not FShown then
        begin
          FShown := True;
          FCli := TC40_FS3_Client(FLink.Client);
          FBtnConnect.Enabled := False;
          FBtnClose.Enabled := True;
          PaintLamp(FLamp, FState, clOk, '已连上 1478');
          FBadge.Caption := '已连上 ' + FEdHost.Text + ':' + FEdPort.Text;
          PostText('已连上 1478，先探版本号，不急着拉全表');
          FPollAt := 0;
          FPendingGet := True;
        end;
    lsFailed:
      if not FShown then
        begin
          FBtnConnect.Enabled := True;
          PaintLamp(FLamp, FState, clBad, '连不上 · 看日志');
        end;
  end;

  if FShown and (not FLink.Linked) then
    begin
      if FLinkDownAt = 0 then
          FLinkDownAt := nowTick
      else if nowTick - FLinkDownAt > 2500 then
        begin
          FShown := False;
          FBusy := False;
          FBtnConnect.Enabled := True;
          FBtnClose.Enabled := False;
          PaintLamp(FLamp, FState, clIdle, '连接断了');
          PostText('连接断了：点「连接」重来，版本号会重新对一次');
        end;
    end
  else
      FLinkDownAt := 0;

  if FBusy and (nowTick - FBusyAt > 15000) then
    begin
      FBusy := False;
      PostText('一问等太久，放弃并继续');
    end;

  if FShown and (not FBusy) then
    begin
      if FPendingPublish then
        begin
          FPendingPublish := False;
          SendPublish;
        end
      else if FPendingRollback then
        begin
          FPendingRollback := False;
          SendRollback(FRollVer);
        end
      else if FPendingGet then
        begin
          FPendingGet := False;
          AskGet;
        end
      else if FPendingHist then
        begin
          FPendingHist := False;
          AskHist;
        end;
    end;

  if FShown and (not FBusy) and (nowTick - FPollAt >= 1500) then
    begin
      FPollAt := nowTick;
      AskPing;
    end;

  if nowTick - FLastUi >= 350 then
    begin
      FLastUi := nowTick;
      FLock.Enter;
      try
        dirty := FDirty;
        FDirty := False;
      finally
        FLock.Leave;
      end;
      if dirty then
          RefreshView;
    end;
end;

{ ---- painting ----------------------------------------------------------- }

procedure TFormConfigHubClient.RefreshView;
var
  rows: TArray<TRowItem>;
  hrows: TArray<TRowItem>;
  i, n: Integer;
  localCopy: TStringList;
  histCopy: TList<TVerRec>;
  rec: TVerRec;
  v: Integer;
  cnt: Integer;
  histN: Integer;
  pubN, pollN: Integer;
  note_: string;
  dirtyDoc: Boolean;
begin
  localCopy := TStringList.Create;
  localCopy.NameValueSeparator := '=';
  histCopy := TList<TVerRec>.Create;
  FLock.Enter;
  try
    localCopy.Assign(FLocal);
    for i := 0 to FHist.Count - 1 do
        histCopy.Add(FHist[i]);
    v := FVer;
    cnt := FLocal.Count;
    histN := FHist.Count;
    pubN := FPubN;
    pollN := FPollN;
    note_ := FNote;
    dirtyDoc := FDocDirty;
  finally
    FLock.Leave;
  end;

  SetLength(rows, localCopy.Count);
  for i := 0 to localCopy.Count - 1 do
    begin
      rows[i].Text := localCopy[i];
      if dirtyDoc then
        begin
          rows[i].Text := '* ' + rows[i].Text;
          rows[i].Color := clWarn;
        end
      else
          rows[i].Color := clInk;
    end;

  SetLength(hrows, histCopy.Count);
  for i := 0 to histCopy.Count - 1 do
    begin
      { The server already sends history newest-first; flipping it here again
        used to put v1 on top and hide the version just published. }
      rec := histCopy[i];
      hrows[i].Text := Format('v%d  %s  %s  %d 键  %d 字节',
        [rec.Ver, rec.Time_, rec.Note, rec.Keys, rec.Bytes]);
      if i = 0 then
          hrows[i].Bold := True;
      hrows[i].Color := clInk;
    end;

  if FBoard <> nil then
      FBoard.SetRows(rows);
  if FHistView <> nil then
      FHistView.SetRows(hrows);

  if FStatVals <> nil then
    begin
      FStatVals[0].Caption := 'v' + IntToStr(v);
      FStatVals[1].Caption := IntToStr(cnt);
      FStatVals[2].Caption := IntToStr(histN);
      FStatVals[3].Caption := IntToStr(pubN);
      FStatVals[4].Caption := IntToStr(pollN);
    end;
  begin
      if dirtyDoc then
          FBadge.Caption := Format('v%d · %d 个键 · 本地有改动', [v, cnt])
      else
          FBadge.Caption := Format('v%d · %d 个键', [v, cnt]);
    end;
  FLastShownVer := v;

  localCopy.Free;
  histCopy.Free;
end;

end.
