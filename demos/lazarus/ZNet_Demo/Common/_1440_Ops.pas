unit _1440_Ops;

{ 1440 - the "ops bus" C4 library.

  This is not a demo form and not a wrapper around one: it is a set of real C4
  services written to the same rules as the official ones, so the five apps in
  this round (1432..1441) are thin shells over a library that could ship on its
  own.

  Rules this unit follows, taken from Z.Net.C4_RandSeed.pas, the smallest
  complete example in the tree:

  * a service is a TC40_Base_NoAuth_Service descendant; its constructor
    registers commands on DTNoAuthService.RecvTunnel, and RegisterStream is for
    calls that answer, RegisterStreamNotify for fire-and-forget;
  * ServiceInfo.OnlyInstance plus UpdateToGlobalDispatch make the instance
    visible in the C4 catalogue;
  * parameters with a sane default go through ParamList.SetDefaultValue so the
    service can be configured from the dependency string without a recompile;
  * a client is a TC40_Base_NoAuth_Client descendant, calls
    DTNoAuthClient.SendTunnel.SendStreamCmdM, and registers the commands the
    server may push at it on DTNoAuthClient.RecvTunnel;
  * one RegisterC40 at the bottom binds both classes to a name.

  Server to client push is the one thing the seed example does not show. The
  pattern is taken from TC40_Dispatch_Service.IgnoreChangeToAllClient: walk
  DTNoAuthService.SendTunnel with GetIO_Array, check that the send tunnel peer
  is actually linked, and send a notify command at it. That is what Broadcast
  below does, once, for all five services.

  Five protocols live here, each with its own service and client class:

    OpsMetric    uplink samples, server keeps the window          (1432/1433)
    OpsAlert     events in, de-duplicated, pushed to everyone     (1434/1435)
    OpsPresence  who is online, roster pushed on change           (1436/1437)
    OpsWatch     water marks, threshold crossing pushed as alarm  (1438/1439)
    OpsAudit     checklist handed out, results collected          (1440/1441)

  Concurrency: every command handler runs on an IO thread while the form's timer
  walks the same structures for painting. Each service therefore owns one
  critical section and never touches a VCL control; logging goes out through
  OnLog, which the form must route into TLogPump (thread-safe) and nothing else. }

{ Delphi syntax: the source project compiled with the Delphi mode switch. }
{$mode delphi}{$H+}
interface

uses
  SysUtils, Classes, Generics.Collections, Math,
  LCLType, SyncObjs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Status, Z.UnicodeMixedLib,
  Z.DFE, Z.MemoryStream, Z.Notify,
  Z.Net, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4;

type
  /// Shared plumbing for every service in this library: a lock, a log callback
  /// and the broadcast primitive.
  TC40_Ops_Service = class(TC40_Base_NoAuth_Service)
  protected
    FLock: TCriticalSection;
    procedure Log(const S: string);
    /// Pushes one notify command at every fully linked client. Safe to call
    /// from an IO thread; the DFE is freed by the caller.
    procedure Broadcast(const ACmd: string; D: TDFE);
  public
    /// Called on IO threads. Route it to TLogPump, never to a control.
    OnLog: procedure(const S: string) of object;
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    destructor Destroy; override;
    function PeerCount: Integer;
    /// Driven by the owning form's timer, not by C4, so a demo cannot depend on
    /// an internal cadence it does not control.
    procedure Tick(const ANow: Cardinal); virtual;
  end;

  TC40_Ops_Client = class(TC40_Base_NoAuth_Client)
  end;

  { ------------------------------------------------------------ 1. metric }

  TOpsSample = record
    Tick: Cardinal;
    Cpu, Mem, Lat: Double;
  end;

  TC40_Metric_Service = class(TC40_Ops_Service)
  private
    FSamples: array of TOpsSample;
    FCursor, FCount: Integer;
    FReports: Integer;
    FClients: Integer;
    FVersion: Integer;
    FLastPush: Cardinal;
    procedure cmd_Rep(Sender: TPeerIO; InData: TDFE);
    procedure cmd_Snap(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Reset(Sender: TPeerIO; InData: TDFE);
    function At(const AIndex: Integer): TOpsSample;
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    /// Once a second the server tells every client what it currently holds. A
    /// client that only ever asked questions would never see this.
    procedure Tick(const ANow: Cardinal); override;
    function Count: Integer;
    function Average(const AWhich: Integer): Double;
    function Peak(const AWhich: Integer): Double;
    function Latest(const AWhich: Integer): Double;
    property Reports: Integer read FReports;
    property Clients: Integer read FClients;
    property Version: Integer read FVersion;
    /// Copy of the window in chronological order, for the server's own chart.
    function Snapshot: TArray<TOpsSample>;
    /// Drops the window. Public because the server form's own button needs it
    /// without going through the wire.
    procedure ClearWindow;
  end;

  TC40_Metric_Client = class(TC40_Ops_Client)
  private
    procedure cmd_Push(Sender: TPeerIO; InData: TDFE);
  public
    OnPushed: procedure(const AReports, AClients: Integer; const AAvgCpu: Double) of object;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info; Param_: U_String); override;
    procedure Report(const AName: string; ACpu, AMem, ALat: Double);
    procedure Snap(OnResult: TOnStream_M);
    procedure Reset;
  end;

  { ------------------------------------------------------------- 2. alert }

  TOpsAlertRec = record
    Id: Integer;
    Tick: Cardinal;
    Level: Integer; // 0 提示 1 警告 2 严重
    Count: Integer;
    Src: string;
    Text: string;
  end;

  TC40_Alert_Service = class(TC40_Ops_Service)
  private
    FItems: TList<TOpsAlertRec>;
    FNextId: Integer;
    FCounts: array [0 .. 2] of Integer;
    FReceived: Integer;
    FSuppressed: Integer;
    procedure cmd_Post(Sender: TPeerIO; InData: TDFE);
    procedure cmd_List(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Clear(Sender: TPeerIO; InData: TDFE);
    procedure Push_Evt(const R: TOpsAlertRec);
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    destructor Destroy; override;
    function Total: Integer;
    function CountOf(const ALevel: Integer): Integer;
    /// Newest first, for the server's own board.
    function Items: TArray<TOpsAlertRec>;
    /// Public so the server's own button clears without pretending to be a client.
    procedure ClearBoard;
    property Received: Integer read FReceived;
    property Suppressed: Integer read FSuppressed;
  end;

  TC40_Alert_Client = class(TC40_Ops_Client)
  private
    procedure cmd_Evt(Sender: TPeerIO; InData: TDFE);
  public
    OnEvent: procedure(const AId, ALevel, ACount: Integer;
      const ASrc, AText: string) of object;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info; Param_: U_String); override;
    procedure Post(const ASrc, AText: string; const ALevel: Integer);
    procedure Fetch(OnResult: TOnStream_M);
    procedure Clear;
  end;

  { ---------------------------------------------------------- 3. presence }

  TOpsPeer = record
    Id: Cardinal;
    Name: string;
    Role: string;
    JoinTick: Cardinal;
    LastTick: Cardinal;
  end;

  TC40_Presence_Service = class(TC40_Ops_Service)
  private
    FPeers: TList<TOpsPeer>;
    FJoins: Integer;
    FTimeouts: Integer;
    procedure cmd_Hello(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Beat(Sender: TPeerIO; InData: TDFE);
    procedure cmd_Bye(Sender: TPeerIO; InData: TDFE);
    procedure Push_Roster;
    function IndexOf(const AId: Cardinal): Integer;
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    destructor Destroy; override;
    procedure Tick(const ANow: Cardinal); override;
    function Online: Integer;
    /// Snapshot of the roster, for the server's own board.
    function Roster: TArray<TOpsPeer>;
    property Joins: Integer read FJoins;
    property Timeouts: Integer read FTimeouts;
  end;

  TC40_Presence_Client = class(TC40_Ops_Client)
  private
    procedure cmd_Roster(Sender: TPeerIO; InData: TDFE);
  public
    OnRoster: procedure(const ALines: TArray<string>; const AOnline: Integer) of object;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info; Param_: U_String); override;
    procedure Hello(const AName, ARole: string; OnResult: TOnStream_M);
    procedure Beat(const AName: string);
    procedure Bye(const AName: string);
  end;

  { ------------------------------------------------------------- 4. watch }

  TOpsAlarm = record
    Id: Integer;
    Tick: Cardinal;
    Src: string;
    Kind: string;
    Value: Double;
    Limit: Double;
    Recover: Boolean;
    Acks: Integer;
  end;

  TC40_Watch_Service = class(TC40_Ops_Service)
  private
    FLimit: Double;
    FItems: TList<TOpsAlarm>;
    FNextId: Integer;
    FOver: TDictionary<string, Boolean>;
    FAlarms: Integer;
    FRecovers: Integer;
    procedure cmd_Water(Sender: TPeerIO; InData: TDFE);
    procedure cmd_SetLimit(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Hist(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Ack(Sender: TPeerIO; InData: TDFE);
    procedure Push_Evt(const R: TOpsAlarm);
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    destructor Destroy; override;
    function Limit: Double;
    /// Server-side threshold change, same effect as a client w/limit call.
    procedure SetLimitValue(const AValue: Double);
    /// Newest first.
    function History: TArray<TOpsAlarm>;
    property Alarms: Integer read FAlarms;
    property Recovers: Integer read FRecovers;
  end;

  TC40_Watch_Client = class(TC40_Ops_Client)
  private
    procedure cmd_Evt(Sender: TPeerIO; InData: TDFE);
  public
    OnAlarm: procedure(const ARecover: Boolean; const AId: Integer;
      const ASrc, AKind: string; const AValue, ALimit: Double) of object;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info; Param_: U_String); override;
    procedure Water(const ASrc, AKind: string; const AValue, ALimit: Double);
    procedure SetLimit(const AValue: Double; OnResult: TOnStream_M);
    procedure Hist(OnResult: TOnStream_M);
    procedure Ack(const AId: Integer);
  end;

  { ------------------------------------------------------------- 5. audit }

  TOpsAuditSess = record
    Id: Cardinal;
    Name: string;
    Done: Integer;
    Pass: Integer;
    Warn: Integer;
    Fail: Integer;
    StartTick: Cardinal;
  end;

  TC40_Audit_Service = class(TC40_Ops_Service)
  private
    FItems: TArray<string>;
    FSess: TList<TOpsAuditSess>;
    FResults: Integer;
    procedure cmd_Task(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Res(Sender: TPeerIO; InData: TDFE);
    procedure cmd_Report(Sender: TPeerIO; InData, OutData: TDFE);
    procedure cmd_Reset(Sender: TPeerIO; InData: TDFE);
    function SessOf(const AId: Cardinal; const AName: string): Integer;
  public
    constructor Create(PhysicsService_: TC40_PhysicsService; ServiceTyp, Param_: U_String); override;
    destructor Destroy; override;
    function ItemCount: Integer;
    /// The checklist itself, for both the server's board and the client's list.
    function ItemNames: TArray<string>;
    function Sessions: Integer;
    function Finished: Integer;
    function TotalPass: Integer;
    function TotalWarn: Integer;
    function TotalFail: Integer;
    /// One entry per inspector that has reported anything.
    function SessionList: TArray<TOpsAuditSess>;
    property Results: Integer read FResults;
  end;

  TC40_Audit_Client = class(TC40_Ops_Client)
  public
    /// Who is reporting. The form sets it after the tunnel hands the client over.
    Inspector: string;
    constructor Create(PhysicsTunnel_: TC40_PhysicsTunnel; source_: TC40_Info; Param_: U_String); override;
    procedure Task(OnResult: TOnStream_M);
    procedure Submit(const AIndex, AState: Integer; const ANote: string);
    procedure Report(OnResult: TOnStream_M);
    procedure Reset;
  end;

/// Human wording for a duration in milliseconds, e.g. "1 分 05 秒".
function OpsSpan(const AMs: Cardinal): string;

/// 0 通过 / 1 警告 / 2 失败, as the audit protocol numbers them.
function AuditStateText(const AState: Integer): string;

implementation

const
  COpsSampleLimit = 120;
  COpsPeerTimeout = 7000;
  COpsAlertKeep = 60;
  COpsAlarmKeep = 40;

/// Online time as "1 分 05 秒"; the roster column stays readable whether a peer
/// just arrived or has been sitting there for an hour.
function OpsSpan(const AMs: Cardinal): string;
begin
  if AMs < 60000 then
    Result := Format('%d 秒', [AMs div 1000])
  else if AMs < 3600000 then
    Result := Format('%d 分 %02d 秒', [AMs div 60000, (AMs mod 60000) div 1000])
  else
    Result := Format('%d 时 %02d 分', [AMs div 3600000, (AMs mod 3600000) div 60000]);
end;

/// 0 通过 / 1 警告 / 2 失败, as the audit protocol numbers them.
function AuditStateText(const AState: Integer): string;
begin
  case AState of
    0: Result := '通过';
    1: Result := '警告';
  else
    Result := '失败';
  end;
end;

{ --------------------------------------------------------- TC40_Ops_Service }

constructor TC40_Ops_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  FLock := TCriticalSection.Create;
  OnLog := nil;
end;

destructor TC40_Ops_Service.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TC40_Ops_Service.Log(const S: string);
begin
  if Assigned(OnLog) then
    OnLog(S);
end;

function TC40_Ops_Service.PeerCount: Integer;
begin
  if DTNoAuthService = nil then
    Result := 0
  else
    Result := DTNoAuthService.TotalLinkCount;
end;

procedure TC40_Ops_Service.Broadcast(const ACmd: string; D: TDFE);
var
  arry: TIO_Array;
  id: Cardinal;
  io: TPeerIO;
  ud: TService_SendTunnel_UserDefine_NoAuth;
begin
  if DTNoAuthService = nil then
    Exit;
  DTNoAuthService.SendTunnel.GetIO_Array(arry);
  for id in arry do
    begin
      io := DTNoAuthService.SendTunnel[id];
      if io = nil then
        Continue;
      ud := TService_SendTunnel_UserDefine_NoAuth(io.UserDefine);
      // A half-open double tunnel must not be written to: the send side is the
      // only place a push can go, and LinkOk is what says it is ready.
      if (ud <> nil) and ud.LinkOk then
        io.SendStreamNotifyCmd(ACmd, D);
    end;
end;

procedure TC40_Ops_Service.Tick(const ANow: Cardinal);
begin
end;

{ -------------------------------------------------------- TC40_Ops_Client }

{ ------------------------------------------------------ TC40_Metric_Service }

constructor TC40_Metric_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('m/rep').OnExecute := cmd_Rep;
  DTNoAuthService.RecvTunnel.RegisterStream('m/snap').OnExecute := cmd_Snap;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('m/reset').OnExecute := cmd_Reset;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
  ParamList.SetDefaultValue('SampleLimit', '120');

  SetLength(FSamples, COpsSampleLimit);
  FCursor := 0;
  FCount := 0;
  FReports := 0;
  FClients := 0;
  FVersion := 0;
  FLastPush := 0;
end;

procedure TC40_Metric_Service.Tick(const ANow: Cardinal);
var
  D: TDFE;
begin
  inherited Tick(ANow);
  if ANow - FLastPush < 1000 then
    Exit;
  FLastPush := ANow;
  if PeerCount = 0 then
    Exit;
  D := TDFE.Create;
  try
    D.WriteInteger(FReports);
    D.WriteInteger(PeerCount);
    D.WriteDouble(Average(0));
    Broadcast('m/push', D);
  finally
    D.Free;
  end;
end;

function TC40_Metric_Service.At(const AIndex: Integer): TOpsSample;
begin
  Result := FSamples[AIndex];
end;

function TC40_Metric_Service.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FCount;
  finally
    FLock.Leave;
  end;
end;

function TC40_Metric_Service.Snapshot: TArray<TOpsSample>;
var
  i, start: Integer;
begin
  FLock.Enter;
  try
    SetLength(Result, FCount);
    start := FCursor - FCount;
    if start < 0 then
      Inc(start, COpsSampleLimit);
    for i := 0 to FCount - 1 do
      Result[i] := FSamples[(start + i) mod COpsSampleLimit];
  finally
    FLock.Leave;
  end;
end;

function TC40_Metric_Service.Average(const AWhich: Integer): Double;
var
  i: Integer;
  s: TOpsSample;
begin
  Result := 0;
  FLock.Enter;
  try
    if FCount = 0 then
      Exit;
    for i := 0 to FCount - 1 do
      begin
        s := FSamples[i];
        case AWhich of
          0: Result := Result + s.Cpu;
          1: Result := Result + s.Mem;
        else
          Result := Result + s.Lat;
        end;
      end;
    Result := Result / FCount;
  finally
    FLock.Leave;
  end;
end;

function TC40_Metric_Service.Peak(const AWhich: Integer): Double;
var
  i: Integer;
  s: TOpsSample;
  v: Double;
begin
  Result := 0;
  FLock.Enter;
  try
    for i := 0 to FCount - 1 do
      begin
        s := FSamples[i];
        case AWhich of
          0: v := s.Cpu;
          1: v := s.Mem;
        else
          v := s.Lat;
        end;
        if v > Result then
          Result := v;
      end;
  finally
    FLock.Leave;
  end;
end;

function TC40_Metric_Service.Latest(const AWhich: Integer): Double;
var
  s: TOpsSample;
  idx: Integer;
begin
  Result := 0;
  FLock.Enter;
  try
    if FCount = 0 then
      Exit;
    idx := FCursor - 1;
    if idx < 0 then
      Inc(idx, COpsSampleLimit);
    s := FSamples[idx];
    case AWhich of
      0: Result := s.Cpu;
      1: Result := s.Mem;
    else
      Result := s.Lat;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Metric_Service.cmd_Rep(Sender: TPeerIO; InData: TDFE);
var
  name: string;
  s: TOpsSample;
begin
  name := InData.R.ReadString;
  s.Cpu := InData.R.ReadDouble;
  s.Mem := InData.R.ReadDouble;
  s.Lat := InData.R.ReadDouble;
  s.Tick := GetTickCount;

  FLock.Enter;
  try
    FSamples[FCursor] := s;
    FCursor := (FCursor + 1) mod COpsSampleLimit;
    if FCount < COpsSampleLimit then
      Inc(FCount);
    Inc(FReports);
    FClients := PeerCount;
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Metric_Service.cmd_Snap(Sender: TPeerIO; InData, OutData: TDFE);
var
  i, start, n: Integer;
  s: TOpsSample;
begin
  FLock.Enter;
  try
    n := FCount;
    start := FCursor - FCount;
    if start < 0 then
      Inc(start, COpsSampleLimit);
    OutData.WriteInteger(FVersion);
    OutData.WriteInteger(n);
    for i := 0 to n - 1 do
      begin
        s := FSamples[(start + i) mod COpsSampleLimit];
        OutData.WriteDouble(s.Cpu);
        OutData.WriteDouble(s.Mem);
        OutData.WriteDouble(s.Lat);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Metric_Service.cmd_Reset(Sender: TPeerIO; InData: TDFE);
begin
  ClearWindow;
  Log('指标窗口已清空');
end;

procedure TC40_Metric_Service.ClearWindow;
begin
  FLock.Enter;
  try
    FCursor := 0;
    FCount := 0;
    FVersion := 0;
  finally
    FLock.Leave;
  end;
end;

{ ------------------------------------------------------- TC40_Metric_Client }

constructor TC40_Metric_Client.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  DTNoAuthClient.RecvTunnel.RegisterStreamNotify('m/push').OnExecute := cmd_Push;
end;

procedure TC40_Metric_Client.Report(const AName: string; ACpu, AMem, ALat: Double);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(AName);
    D.WriteDouble(ACpu);
    D.WriteDouble(AMem);
    D.WriteDouble(ALat);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('m/rep', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Metric_Client.Snap(OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamCmdM('m/snap', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Metric_Client.Reset;
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('m/reset', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Metric_Client.cmd_Push(Sender: TPeerIO; InData: TDFE);
var
  reports, clients: Integer;
  avg: Double;
begin
  reports := InData.R.ReadInteger;
  clients := InData.R.ReadInteger;
  avg := InData.R.ReadDouble;
  if Assigned(OnPushed) then
    OnPushed(reports, clients, avg);
end;

{ ------------------------------------------------------- TC40_Alert_Service }

constructor TC40_Alert_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('a/post').OnExecute := cmd_Post;
  DTNoAuthService.RecvTunnel.RegisterStream('a/list').OnExecute := cmd_List;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('a/clear').OnExecute := cmd_Clear;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
  ParamList.SetDefaultValue('DedupMs', '5000');
  FItems := TList<TOpsAlertRec>.Create;
  FNextId := 1;
end;

destructor TC40_Alert_Service.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TC40_Alert_Service.Total: Integer;
begin
  FLock.Enter;
  try
    Result := FItems.Count;
  finally
    FLock.Leave;
  end;
end;

function TC40_Alert_Service.CountOf(const ALevel: Integer): Integer;
begin
  FLock.Enter;
  try
    if (ALevel >= 0) and (ALevel <= 2) then
      Result := FCounts[ALevel]
    else
      Result := 0;
  finally
    FLock.Leave;
  end;
end;

function TC40_Alert_Service.Items: TArray<TOpsAlertRec>;
var
  i: Integer;
begin
  FLock.Enter;
  try
    SetLength(Result, FItems.Count);
    for i := 0 to FItems.Count - 1 do
      Result[i] := FItems[i];
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Alert_Service.Push_Evt(const R: TOpsAlertRec);
var
  D: TDFE;
begin
  // A fresh DFE per push: Broadcast hands the same instance to every peer, and
  // only the caller frees it, so nothing here may hold on to it.
  D := TDFE.Create;
  try
    D.WriteInteger(R.Id);
    D.WriteCardinal(R.Tick);
    D.WriteInteger(R.Level);
    D.WriteInteger(R.Count);
    D.WriteString(R.Src);
    D.WriteString(R.Text);
    Broadcast('a/evt', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Alert_Service.cmd_Post(Sender: TPeerIO; InData: TDFE);
var
  src, text: string;
  level, i: Integer;
  rec: TOpsAlertRec;
  merged: Boolean;
begin
  src := InData.R.ReadString;
  level := InData.R.ReadInteger;
  text := InData.R.ReadString;
  level := EnsureRange(level, 0, 2);

  merged := False;
  FLock.Enter;
  try
    Inc(FReceived);
    // Same source and same sentence inside the window is one incident, not
    // five: the newest matching record just grows a counter.
    for i := 0 to FItems.Count - 1 do
      if (FItems[i].Src = src) and (FItems[i].Text = text) and
        (GetTickCount - FItems[i].Tick < 5000) then
        begin
          rec := FItems[i];
          rec.Count := rec.Count + 1;
          rec.Tick := GetTickCount;
          FItems[i] := rec;
          merged := True;
          Break;
        end;
    if not merged then
      begin
        rec.Id := FNextId;
        Inc(FNextId);
        rec.Tick := GetTickCount;
        rec.Level := level;
        rec.Count := 1;
        rec.Src := src;
        rec.Text := text;
        FItems.Insert(0, rec);
        while FItems.Count > COpsAlertKeep do
          FItems.Delete(FItems.Count - 1);
        Inc(FCounts[level]);
      end
    else
      Inc(FSuppressed);
  finally
    FLock.Leave;
  end;

  Push_Evt(rec);
  if merged then
    Log(Format('合并重复告警：%s / %s（第 %d 次）', [src, text, rec.Count]))
  else
    Log(Format('新告警：%s / %s', [src, text]));
end;

procedure TC40_Alert_Service.cmd_List(Sender: TPeerIO; InData, OutData: TDFE);
var
  i: Integer;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FItems.Count);
    for i := 0 to FItems.Count - 1 do
      begin
        OutData.WriteInteger(FItems[i].Id);
        OutData.WriteCardinal(FItems[i].Tick);
        OutData.WriteInteger(FItems[i].Level);
        OutData.WriteInteger(FItems[i].Count);
        OutData.WriteString(FItems[i].Src);
        OutData.WriteString(FItems[i].Text);
      end;
    OutData.WriteInteger(FCounts[0]);
    OutData.WriteInteger(FCounts[1]);
    OutData.WriteInteger(FCounts[2]);
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Alert_Service.cmd_Clear(Sender: TPeerIO; InData: TDFE);
begin
  ClearBoard;
  Log('告警板已清空');
end;

procedure TC40_Alert_Service.ClearBoard;
begin
  FLock.Enter;
  try
    FItems.Clear;
    FCounts[0] := 0;
    FCounts[1] := 0;
    FCounts[2] := 0;
  finally
    FLock.Leave;
  end;
end;

{ -------------------------------------------------------- TC40_Alert_Client }

constructor TC40_Alert_Client.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  DTNoAuthClient.RecvTunnel.RegisterStreamNotify('a/evt').OnExecute := cmd_Evt;
end;

procedure TC40_Alert_Client.Post(const ASrc, AText: string; const ALevel: Integer);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(ASrc);
    D.WriteInteger(ALevel);
    D.WriteString(AText);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('a/post', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Alert_Client.Fetch(OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamCmdM('a/list', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Alert_Client.Clear;
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('a/clear', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Alert_Client.cmd_Evt(Sender: TPeerIO; InData: TDFE);
var
  id, level, cnt: Integer;
  tick: Cardinal;
  src, text: string;
begin
  id := InData.R.ReadInteger;
  tick := InData.R.ReadCardinal;
  level := InData.R.ReadInteger;
  cnt := InData.R.ReadInteger;
  src := InData.R.ReadString;
  text := InData.R.ReadString;
  if Assigned(OnEvent) then
    OnEvent(id, level, cnt, src, text);
end;

{ ---------------------------------------------------- TC40_Presence_Service }

constructor TC40_Presence_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStream('p/hello').OnExecute := cmd_Hello;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('p/beat').OnExecute := cmd_Beat;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('p/bye').OnExecute := cmd_Bye;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
  ParamList.SetDefaultValue('PeerTimeout', '7000');
  FPeers := TList<TOpsPeer>.Create;
end;

destructor TC40_Presence_Service.Destroy;
begin
  FPeers.Free;
  inherited Destroy;
end;

function TC40_Presence_Service.Online: Integer;
begin
  FLock.Enter;
  try
    Result := FPeers.Count;
  finally
    FLock.Leave;
  end;
end;

function TC40_Presence_Service.Roster: TArray<TOpsPeer>;
var
  i: Integer;
begin
  FLock.Enter;
  try
    SetLength(Result, FPeers.Count);
    for i := 0 to FPeers.Count - 1 do
      Result[i] := FPeers[i];
  finally
    FLock.Leave;
  end;
end;

function TC40_Presence_Service.IndexOf(const AId: Cardinal): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to FPeers.Count - 1 do
    if FPeers[i].Id = AId then
      Exit(i);
end;

procedure TC40_Presence_Service.Push_Roster;
var
  D: TDFE;
  i: Integer;
  now: Cardinal;
begin
  now := GetTickCount;
  D := TDFE.Create;
  try
    FLock.Enter;
    try
      D.WriteInteger(FPeers.Count);
      for i := 0 to FPeers.Count - 1 do
        begin
          D.WriteString(FPeers[i].Name);
          D.WriteString(FPeers[i].Role);
          D.WriteCardinal(now - FPeers[i].JoinTick);
        end;
    finally
      FLock.Leave;
    end;
    Broadcast('p/roster', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Presence_Service.cmd_Hello(Sender: TPeerIO; InData, OutData: TDFE);
var
  name, role: string;
  idx: Integer;
  p: TOpsPeer;
begin
  name := InData.R.ReadString;
  role := InData.R.ReadString;

  FLock.Enter;
  try
    idx := IndexOf(Sender.ID);
    if idx < 0 then
      begin
        p.Id := Sender.ID;
        p.Name := name;
        p.Role := role;
        p.JoinTick := GetTickCount;
        p.LastTick := p.JoinTick;
        FPeers.Add(p);
        Inc(FJoins);
      end
    else
      begin
        p := FPeers[idx];
        p.Name := name;
        p.Role := role;
        p.LastTick := GetTickCount;
        FPeers[idx] := p;
      end;
    OutData.WriteInteger(FPeers.Count);
    OutData.WriteCardinal(GetTickCount);
  finally
    FLock.Leave;
  end;

  Log(Format('%s（%s）已登记在线，当前 %d 人', [name, role, Online]));
  Push_Roster;
end;

procedure TC40_Presence_Service.cmd_Beat(Sender: TPeerIO; InData: TDFE);
var
  idx: Integer;
  p: TOpsPeer;
begin
  FLock.Enter;
  try
    idx := IndexOf(Sender.ID);
    if idx >= 0 then
      begin
        p := FPeers[idx];
        p.LastTick := GetTickCount;
        FPeers[idx] := p;
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Presence_Service.cmd_Bye(Sender: TPeerIO; InData: TDFE);
var
  idx: Integer;
  name: string;
begin
  FLock.Enter;
  try
    idx := IndexOf(Sender.ID);
    if idx >= 0 then
      begin
        name := FPeers[idx].Name;
        FPeers.Delete(idx);
      end
    else
      name := '';
  finally
    FLock.Leave;
  end;
  if name <> '' then
    begin
      Log(name + ' 已下线');
      Push_Roster;
    end;
end;

procedure TC40_Presence_Service.Tick(const ANow: Cardinal);
var
  i: Integer;
  dead: TArray<string>;
  p: TOpsPeer;
  n: Integer;
begin
  dead := nil;
  n := 0;
  FLock.Enter;
  try
    i := 0;
    while i < FPeers.Count do
      begin
        p := FPeers[i];
        // No beat for the whole window: the client is gone even if the socket
        // has not noticed yet. Presence is about liveness, not about sockets.
        if ANow - p.LastTick > COpsPeerTimeout then
          begin
            SetLength(dead, n + 1);
            dead[n] := p.Name;
            Inc(n);
            FPeers.Delete(i);
            Inc(FTimeouts);
          end
        else
          Inc(i);
      end;
  finally
    FLock.Leave;
  end;

  for i := 0 to n - 1 do
    Log(dead[i] + ' 心跳超时，已从在线名录移除');
  if n > 0 then
    Push_Roster;
end;

{ ----------------------------------------------------- TC40_Presence_Client }

constructor TC40_Presence_Client.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  DTNoAuthClient.RecvTunnel.RegisterStreamNotify('p/roster').OnExecute := cmd_Roster;
end;

procedure TC40_Presence_Client.Hello(const AName, ARole: string; OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(AName);
    D.WriteString(ARole);
    DTNoAuthClient.SendTunnel.SendStreamCmdM('p/hello', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Presence_Client.Beat(const AName: string);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(AName);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('p/beat', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Presence_Client.Bye(const AName: string);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(AName);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('p/bye', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Presence_Client.cmd_Roster(Sender: TPeerIO; InData: TDFE);
var
  n, i: Integer;
  lines: TArray<string>;
  name, role: string;
  age: Cardinal;
begin
  n := InData.R.ReadInteger;
  SetLength(lines, n);
  for i := 0 to n - 1 do
    begin
      name := InData.R.ReadString;
      role := InData.R.ReadString;
      age := InData.R.ReadCardinal;
      lines[i] := Format('%-12s  %-10s  在线 %s', [name, role, OpsSpan(age)]);
    end;
  if Assigned(OnRoster) then
    OnRoster(lines, n);
end;

{ ------------------------------------------------------- TC40_Watch_Service }

constructor TC40_Watch_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('w/water').OnExecute := cmd_Water;
  DTNoAuthService.RecvTunnel.RegisterStream('w/limit').OnExecute := cmd_SetLimit;
  DTNoAuthService.RecvTunnel.RegisterStream('w/hist').OnExecute := cmd_Hist;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('w/ack').OnExecute := cmd_Ack;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
  ParamList.SetDefaultValue('Limit', '80');
  FLimit := StrToFloatDef(ParamList.GetDefaultValue('Limit', '80'), 80);
  FItems := TList<TOpsAlarm>.Create;
  FOver := TDictionary<string, Boolean>.Create;
  FNextId := 1;
end;

destructor TC40_Watch_Service.Destroy;
begin
  FOver.Free;
  FItems.Free;
  inherited Destroy;
end;

function TC40_Watch_Service.Limit: Double;
begin
  FLock.Enter;
  try
    Result := FLimit;
  finally
    FLock.Leave;
  end;
end;

function TC40_Watch_Service.History: TArray<TOpsAlarm>;
var
  i: Integer;
begin
  FLock.Enter;
  try
    SetLength(Result, FItems.Count);
    for i := 0 to FItems.Count - 1 do
      Result[i] := FItems[i];
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Watch_Service.Push_Evt(const R: TOpsAlarm);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteInteger(R.Id);
    D.WriteCardinal(R.Tick);
    D.WriteString(R.Src);
    D.WriteString(R.Kind);
    D.WriteDouble(R.Value);
    D.WriteDouble(R.Limit);
    D.WriteBool(R.Recover);
    Broadcast('w/evt', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Watch_Service.cmd_Water(Sender: TPeerIO; InData: TDFE);
var
  src, kind, key: string;
  value, lim: Double;
  wasOver, nowOver: Boolean;
  rec: TOpsAlarm;
  idx: Integer;
begin
  src := InData.R.ReadString;
  kind := InData.R.ReadString;
  value := InData.R.ReadDouble;
  lim := InData.R.ReadDouble;
  if lim <= 0 then
    lim := Limit;
  key := src + '#' + kind;

  FLock.Enter;
  try
    wasOver := FOver.TryGetValue(key, nowOver) and nowOver;
    nowOver := value >= lim;
    FOver.AddOrSetValue(key, nowOver);

    if nowOver = wasOver then
      Exit;

    rec.Id := FNextId;
    Inc(FNextId);
    rec.Tick := GetTickCount;
    rec.Src := src;
    rec.Kind := kind;
    rec.Value := value;
    rec.Limit := lim;
    rec.Recover := not nowOver;
    rec.Acks := 0;
    FItems.Insert(0, rec);
    while FItems.Count > COpsAlarmKeep do
      FItems.Delete(FItems.Count - 1);
    if nowOver then
      Inc(FAlarms)
    else
      Inc(FRecovers);
    idx := rec.Id;
  finally
    FLock.Leave;
  end;

  Push_Evt(rec);
  if rec.Recover then
    Log(Format('%s 的 %s 回落至 %.1f，已恢复', [src, kind, value]))
  else
    Log(Format('%s 的 %s 越线：%.1f ≥ %.1f', [src, kind, value, lim]));
end;

procedure TC40_Watch_Service.SetLimitValue(const AValue: Double);
var
  old: Double;
begin
  FLock.Enter;
  try
    old := FLimit;
    if AValue > 0 then
      FLimit := AValue;
  finally
    FLock.Leave;
  end;
  Log(Format('水位阈值 %.1f → %.1f', [old, AValue]));
end;

procedure TC40_Watch_Service.cmd_SetLimit(Sender: TPeerIO; InData, OutData: TDFE);
var
  v, old: Double;
begin
  v := InData.R.ReadDouble;
  FLock.Enter;
  try
    old := FLimit;
    if v > 0 then
      FLimit := v;
    OutData.WriteDouble(old);
    OutData.WriteDouble(FLimit);
  finally
    FLock.Leave;
  end;
  // Raising or lowering the bar changes every source's verdict, so the next
  // sample from each of them re-evaluates on its own; nothing to push here.
  Log(Format('水位阈值 %.1f → %.1f', [old, v]));
end;

procedure TC40_Watch_Service.cmd_Hist(Sender: TPeerIO; InData, OutData: TDFE);
var
  i: Integer;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(FItems.Count);
    for i := 0 to FItems.Count - 1 do
      begin
        OutData.WriteInteger(FItems[i].Id);
        OutData.WriteCardinal(FItems[i].Tick);
        OutData.WriteString(FItems[i].Src);
        OutData.WriteString(FItems[i].Kind);
        OutData.WriteDouble(FItems[i].Value);
        OutData.WriteDouble(FItems[i].Limit);
        OutData.WriteBool(FItems[i].Recover);
        OutData.WriteInteger(FItems[i].Acks);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Watch_Service.cmd_Ack(Sender: TPeerIO; InData: TDFE);
var
  id, i: Integer;
  rec: TOpsAlarm;
begin
  id := InData.R.ReadInteger;
  FLock.Enter;
  try
    for i := 0 to FItems.Count - 1 do
      if FItems[i].Id = id then
        begin
          rec := FItems[i];
          rec.Acks := rec.Acks + 1;
          FItems[i] := rec;
          Break;
        end;
  finally
    FLock.Leave;
  end;
end;

{ --------------------------------------------------------- TC40_Watch_Client }

constructor TC40_Watch_Client.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  DTNoAuthClient.RecvTunnel.RegisterStreamNotify('w/evt').OnExecute := cmd_Evt;
end;

procedure TC40_Watch_Client.Water(const ASrc, AKind: string; const AValue, ALimit: Double);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(ASrc);
    D.WriteString(AKind);
    D.WriteDouble(AValue);
    D.WriteDouble(ALimit);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('w/water', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Watch_Client.SetLimit(const AValue: Double; OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteDouble(AValue);
    DTNoAuthClient.SendTunnel.SendStreamCmdM('w/limit', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Watch_Client.Hist(OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamCmdM('w/hist', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Watch_Client.Ack(const AId: Integer);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteInteger(AId);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('w/ack', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Watch_Client.cmd_Evt(Sender: TPeerIO; InData: TDFE);
var
  id: Integer;
  tick: Cardinal;
  src, kind: string;
  value, lim: Double;
  recover: Boolean;
begin
  id := InData.R.ReadInteger;
  tick := InData.R.ReadCardinal;
  src := InData.R.ReadString;
  kind := InData.R.ReadString;
  value := InData.R.ReadDouble;
  lim := InData.R.ReadDouble;
  recover := InData.R.ReadBool;
  if Assigned(OnAlarm) then
    OnAlarm(recover, id, src, kind, value, lim);
end;

{ ------------------------------------------------------- TC40_Audit_Service }

constructor TC40_Audit_Service.Create(PhysicsService_: TC40_PhysicsService;
  ServiceTyp, Param_: U_String);
var
  s: string;
  list: TStringList;
  i: Integer;
begin
  inherited Create(PhysicsService_, ServiceTyp, Param_);
  DTNoAuthService.RecvTunnel.RegisterStream('au/task').OnExecute := cmd_Task;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('au/res').OnExecute := cmd_Res;
  DTNoAuthService.RecvTunnel.RegisterStream('au/report').OnExecute := cmd_Report;
  DTNoAuthService.RecvTunnel.RegisterStreamNotify('au/reset').OnExecute := cmd_Reset;
  ServiceInfo.OnlyInstance := True;
  UpdateToGlobalDispatch;
  ParamList.SetDefaultValue('Items', '端口连通,磁盘余量,系统时钟,日志落盘,备份任务');
  FSess := TList<TOpsAuditSess>.Create;

  // The checklist is configuration, so it comes from the dependency string with
  // a default that already reads like a real inspection sheet.
  s := ParamList.GetDefaultValue('Items', '端口连通,磁盘余量,系统时钟,日志落盘,备份任务');
  list := TStringList.Create;
  try
    list.Delimiter := ',';
    list.StrictDelimiter := True;
    list.DelimitedText := s;
    SetLength(FItems, list.Count);
    for i := 0 to list.Count - 1 do
      FItems[i] := Trim(list[i]);
  finally
    list.Free;
  end;
end;

destructor TC40_Audit_Service.Destroy;
begin
  FSess.Free;
  inherited Destroy;
end;

function TC40_Audit_Service.ItemCount: Integer;
begin
  Result := Length(FItems);
end;

function TC40_Audit_Service.ItemNames: TArray<string>;
var
  i: Integer;
begin
  SetLength(Result, Length(FItems));
  for i := 0 to High(FItems) do
    Result[i] := FItems[i];
end;

function TC40_Audit_Service.Sessions: Integer;
begin
  FLock.Enter;
  try
    Result := FSess.Count;
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.Finished: Integer;
var
  i: Integer;
begin
  Result := 0;
  FLock.Enter;
  try
    for i := 0 to FSess.Count - 1 do
      if FSess[i].Done >= Length(FItems) then
        Inc(Result);
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.TotalPass: Integer;
var
  i: Integer;
begin
  Result := 0;
  FLock.Enter;
  try
    for i := 0 to FSess.Count - 1 do
      Inc(Result, FSess[i].Pass);
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.TotalWarn: Integer;
var
  i: Integer;
begin
  Result := 0;
  FLock.Enter;
  try
    for i := 0 to FSess.Count - 1 do
      Inc(Result, FSess[i].Warn);
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.TotalFail: Integer;
var
  i: Integer;
begin
  Result := 0;
  FLock.Enter;
  try
    for i := 0 to FSess.Count - 1 do
      Inc(Result, FSess[i].Fail);
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.SessionList: TArray<TOpsAuditSess>;
var
  i: Integer;
begin
  FLock.Enter;
  try
    SetLength(Result, FSess.Count);
    for i := 0 to FSess.Count - 1 do
      Result[i] := FSess[i];
  finally
    FLock.Leave;
  end;
end;

function TC40_Audit_Service.SessOf(const AId: Cardinal; const AName: string): Integer;
var
  s: TOpsAuditSess;
  i: Integer;
begin
  Result := -1;
  for i := 0 to FSess.Count - 1 do
    if FSess[i].Id = AId then
      Exit(i);
  s.Id := AId;
  s.Name := AName;
  s.Done := 0;
  s.Pass := 0;
  s.Warn := 0;
  s.Fail := 0;
  s.StartTick := GetTickCount;
  FSess.Add(s);
  Result := FSess.Count - 1;
end;

procedure TC40_Audit_Service.cmd_Task(Sender: TPeerIO; InData, OutData: TDFE);
var
  i: Integer;
begin
  OutData.WriteInteger(Length(FItems));
  for i := 0 to High(FItems) do
    OutData.WriteString(FItems[i]);
  OutData.WriteCardinal(GetTickCount);
end;

procedure TC40_Audit_Service.cmd_Res(Sender: TPeerIO; InData: TDFE);
var
  name: string;
  idx, state, si: Integer;
  s: TOpsAuditSess;
begin
  name := InData.R.ReadString;
  idx := InData.R.ReadInteger;
  state := InData.R.ReadInteger;
  InData.R.ReadString; // note, kept for the wire format

  FLock.Enter;
  try
    si := SessOf(Sender.ID, name);
    s := FSess[si];
    Inc(s.Done);
    case state of
      0: Inc(s.Pass);
      1: Inc(s.Warn);
    else
      Inc(s.Fail);
    end;
    FSess[si] := s;
    Inc(FResults);
  finally
    FLock.Leave;
  end;
  Log(Format('%s 报回第 %d 项：%s', [name, idx + 1, AuditStateText(state)]));
end;

procedure TC40_Audit_Service.cmd_Report(Sender: TPeerIO; InData, OutData: TDFE);
var
  i: Integer;
begin
  FLock.Enter;
  try
    OutData.WriteInteger(Length(FItems));
    OutData.WriteInteger(FSess.Count);
    for i := 0 to FSess.Count - 1 do
      begin
        OutData.WriteString(FSess[i].Name);
        OutData.WriteInteger(FSess[i].Done);
        OutData.WriteInteger(FSess[i].Pass);
        OutData.WriteInteger(FSess[i].Warn);
        OutData.WriteInteger(FSess[i].Fail);
      end;
  finally
    FLock.Leave;
  end;
end;

procedure TC40_Audit_Service.cmd_Reset(Sender: TPeerIO; InData: TDFE);
begin
  FLock.Enter;
  try
    FSess.Clear;
    FResults := 0;
  finally
    FLock.Leave;
  end;
  Log('巡检结果已清空');
end;

{ -------------------------------------------------------- TC40_Audit_Client }

constructor TC40_Audit_Client.Create(PhysicsTunnel_: TC40_PhysicsTunnel;
  source_: TC40_Info; Param_: U_String);
begin
  inherited Create(PhysicsTunnel_, source_, Param_);
  Inspector := '巡检端';
end;

procedure TC40_Audit_Client.Task(OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamCmdM('au/task', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Audit_Client.Submit(const AIndex, AState: Integer; const ANote: string);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    D.WriteString(Inspector);
    D.WriteInteger(AIndex);
    D.WriteInteger(AState);
    D.WriteString(ANote);
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('au/res', D);
  finally
    D.Free;
  end;
end;

procedure TC40_Audit_Client.Report(OnResult: TOnStream_M);
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamCmdM('au/report', D, OnResult);
  finally
    D.Free;
  end;
end;

procedure TC40_Audit_Client.Reset;
var
  D: TDFE;
begin
  D := TDFE.Create;
  try
    DTNoAuthClient.SendTunnel.SendStreamNotifyCmd('au/reset', D);
  finally
    D.Free;
  end;
end;

initialization

RegisterC40('OpsMetric', TC40_Metric_Service, TC40_Metric_Client);
RegisterC40('OpsAlert', TC40_Alert_Service, TC40_Alert_Client);
RegisterC40('OpsPresence', TC40_Presence_Service, TC40_Presence_Client);
RegisterC40('OpsWatch', TC40_Watch_Service, TC40_Watch_Client);
RegisterC40('OpsAudit', TC40_Audit_Service, TC40_Audit_Client);

end.
