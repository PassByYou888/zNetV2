unit _1440_C4Host;

{ Host wrappers for the official C4 services.

  Every pair in this batch needs the same three steps: create a physics service
  (or tunnel), publish exactly one dependency, then pull the concrete service or
  client instance out of the dependency pool. Written once here so the forms only
  deal with their own protocol.

  The client half is asynchronous: the dependency build answers later, so the form
  polls Poll() from its timer instead of blocking the UI thread.

  Ported to Lazarus/FPC. Two adaptations were unavoidable:
  - the log callback is a method pointer, because FPC has no anonymous types;
  - the client class is pointed at the Synapse backend, because the CrossSocket
    build available to FPC cannot complete a handshake on this machine. }

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes, SyncObjs,
  Z.Core, Z.Net, Z.DFE, Z.Net.PhysicsIO, Z.Net.DoubleTunnelIO.NoAuth, Z.Net.C4, Z.UnicodeMixedLib;

type
  /// Log sink. Delphi's "reference to procedure" has no FPC equivalent, so the
  /// forms pass a method instead and the host stores it the same way.
  THostLog = procedure(const S: string) of object;

  TC4LinkState = (lsIdle, lsWaiting, lsLinked, lsFailed);

  { Server half: owns the physics service and the single dependency. }
  TC4ServerHost = class
  private
    FPhy: TC40_PhysicsService;
    FLog: THostLog;
    FDepend: string;
    FRunning: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Start(const AHost: string; const APort: Word; const ADepend: string;
      const ALog: THostLog): Boolean;
    procedure Stop;
    procedure Pump;
    function Running: Boolean;
    function PeerCount: Integer;
    /// The live service instance for the declared dependency, or nil.
    function Service: TObject;
    property Physics: TC40_PhysicsService read FPhy;
    property DependName: string read FDepend;
  end;
  { Client half: owns the tunnel and the asynchronous dependency handshake. }
  TC4ClientHost = class
  private
    FTunnel: TC40_PhysicsTunnel;
    FLog: THostLog;
    FDepend: string;
    FLock: TCriticalSection;
    FDone: Boolean;
    FState: Boolean;
    FSettled: Boolean;
    FLastRetry: Cardinal;
    FBuild: TObject;
    /// Worker callback: the dependency build settled off the UI thread.
    procedure DoBuilt(const state: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    /// Returns False when the dependency name is not registered on this side.
    function Connect(const AHost: string; const APort: Word; const ADepend: string;
      const ALog: THostLog): Boolean;
    procedure Close;
    /// Pumps the socket and advances the handshake. Call from a UI timer.
    function Poll: TC4LinkState;
    function Linked: Boolean;    /// The live client instance for the declared dependency, or nil.
    function Client: TObject;
    property Tunnel: TC40_PhysicsTunnel read FTunnel;
    property DependName: string read FDepend;
  end;

  { The dependency build parks until a completion that only the pumping thread
    can deliver. Called inline on a form that means the UI thread waits for
    itself and the window never answers again - that was the 1468/1470/1472
    freeze. Run it here instead, then poll Done from the timer. }
  TC4OffThreadBuild = class(TThread)
  private
    FTunnel: TC40_PhysicsTunnel;
    FOk: Boolean;
    FDone: Boolean;
    FOnState: TOnState_M;
  protected
    procedure Execute; override;
  public
    constructor Create(ATunnel: TC40_PhysicsTunnel); overload;
    { The callback has to be in place before the worker starts: a thread created
      in the running state can reach the build call before a later assignment. }
    constructor Create(ATunnel: TC40_PhysicsTunnel; AOnState: TOnState_M); overload;
    /// True once the build call came back; read Ok for its result.
    property Done: Boolean read FDone;
    property Ok: Boolean read FOk;
    /// Fired on the worker when the handshake settles; may be nil.
    property OnState: TOnState_M read FOnState write FOnState;
  end;

implementation

{ FPC has no implicit string to U_String conversion; the library's operators that
  would do it live in the Delphi branch only. }
function Us(const S: string): U_String;
begin
  Result.Text := S;
end;

{ ------------------------------------------------- TC4OffThreadBuild }

constructor TC4OffThreadBuild.Create(ATunnel: TC40_PhysicsTunnel);
begin
  Create(ATunnel, nil);
end;

constructor TC4OffThreadBuild.Create(ATunnel: TC40_PhysicsTunnel; AOnState: TOnState_M);
begin
  FTunnel := ATunnel;
  FOk := False;
  FDone := False;
  FOnState := AOnState;
  FreeOnTerminate := False;
  inherited Create(False);
end;

procedure TC4OffThreadBuild.Execute;
begin
  try
    FOk := FTunnel.BuildDependNetworkM(FOnState);
  except
    FOk := False;
  end;
  FDone := True;
end;

{ ---------------------------------------------------------- TC4ServerHost }

constructor TC4ServerHost.Create;
begin
  inherited Create;
  FPhy := nil;
  FLog := nil;
  FDepend := '';
  FRunning := False;
end;

destructor TC4ServerHost.Destroy;
begin
  Stop;
  { FPhy is stopped but deliberately not disposed. Disposing a physics service
    makes the process hang inside its own IO thread: the window is gone, the
    listener is closed, and one core spins forever. Every service in this family
    writes through to its store as it goes, so there is nothing left to flush at
    exit, and the object is reclaimed by the OS when the process ends. }
  FPhy := nil;
  FLog := nil;
  inherited Destroy;
end;

function TC4ServerHost.Start(const AHost: string; const APort: Word;
  const ADepend: string; const ALog: THostLog): Boolean;
begin
  Result := False;
  if FRunning then
    Exit(True);
  FLog := ALog;
  FDepend := ADepend;

  if FPhy = nil then
    begin
      try
        FPhy := TC40_PhysicsService.Create(Us(AHost), APort, TPhysicsServer.Create);

        FPhy.AutoFreePhysicsTunnel := True;
      except
        on e: Exception do
          begin
            FPhy := nil;
            if Assigned(FLog) then
              FLog('创建物理服务异常：' + e.ClassName + ' ' + e.Message);
            Exit(False);
          end;
      end;
    end;
  try
    FPhy.StartService;
  except
    on e: Exception do
      begin
        if Assigned(FLog) then
          FLog('启动失败：' + e.Message);
        Exit(False);
      end;
  end;

  try
    if not FPhy.BuildDependNetwork(Us(ADepend)) then
      if Assigned(FLog) then
        FLog('警告：' + ADepend + ' 依赖构建返回失败')

  except
    on e: Exception do
      begin
        if Assigned(FLog) then
          FLog('启动失败：多半是这个端口已经被占（同端口的旧进程没退干净），' +
            '换个端口或先关掉旧窗口。原文：' + e.ClassName + ' ' + e.Message);
        Exit(False);
      end;
  end;

  FRunning := True;
  Result := True;
end;

procedure TC4ServerHost.Stop;
begin
  if (not FRunning) or (FPhy = nil) then
    Exit;
  FPhy.StopService;
  FRunning := False;
end;

procedure TC4ServerHost.Pump;
begin
  { A physics service on its own only moves bytes; the timed work lives in the
    global C4 pools - delayed broadcasts, ZDB2 housekeeping, dead-peer checks.
    Without this call a service answers commands but never sends anything it
    promised to send later.

    Only once the service is up, though: the timer starts with the window, so
    this gets called while nothing is listening yet, and pushing the pools at
    that moment leaves them half-made for the next BuildDependNetwork. }
  if FRunning then
    begin
      C40Progress(0);
      FPhy.Progress;
    end
  else if FPhy <> nil then
    FPhy.Progress;
end;

function TC4ServerHost.Running: Boolean;
begin
  Result := FRunning;
end;

function TC4ServerHost.PeerCount: Integer;
begin
  if FPhy = nil then
    Exit(0);
  if FPhy.PhysicsTunnel = nil then
    Exit(0);
  Result := FPhy.PhysicsTunnel.Count;
end;

function TC4ServerHost.Service: TObject;
var
  i: Integer;
  s: TC40_Custom_Service;
begin
  Result := nil;
  if (FPhy = nil) or (FPhy.DependNetworkServicePool = nil) then
    Exit;
  for i := 0 to FPhy.DependNetworkServicePool.Count - 1 do
    begin
      s := FPhy.DependNetworkServicePool[i];
      if s = nil then
        Continue;
      if s.ServiceInfo = nil then
        Continue;
      if SameText(s.ServiceInfo.ServiceTyp.Text, FDepend) then
        Exit(s);
    end;
  // Exactly one dependency was requested, so a single entry is it.
  if FPhy.DependNetworkServicePool.Count = 1 then
    begin
      s := FPhy.DependNetworkServicePool[0];
      if (s <> nil) and (s.ServiceInfo <> nil) then
        Result := s;
    end;
end;

{ ---------------------------------------------------------- TC4ClientHost }

constructor TC4ClientHost.Create;
begin
  inherited Create;
  FTunnel := nil;
  FLog := nil;
  FDepend := '';
  FLock := TCriticalSection.Create;
  FDone := False;
  FState := False;
  FSettled := False;
  FLastRetry := 0;
end;

destructor TC4ClientHost.Destroy;
begin
  Close;
  FLock.Free;
  FLog := nil;
  inherited Destroy;
end;

function TC4ClientHost.Connect(const AHost: string; const APort: Word;
  const ADepend: string; const ALog: THostLog): Boolean;
begin
  Result := False;
  if FTunnel <> nil then
    Exit(True);
  FLog := ALog;
  FDepend := ADepend;

  FLock.Enter;
  try
    FDone := False;
    FState := False;
    FSettled := False;
    FLastRetry := 0;
  finally
    FLock.Leave;
  end;

  { The client class is chosen once in this unit's initialization; see there. }
  FTunnel := TC40_PhysicsTunnel.Create(Us(AHost), APort);
  Result := FTunnel.ResetDepend(Us(ADepend));
  if Assigned(FLog) then
    begin
      if Result then
        FLog(Format('连接 %s:%d，声明依赖 %s', [AHost, APort, ADepend]))
      else
        FLog(Format('提示：%s 客户端类未注册，依赖不会成立', [ADepend]));
    end;

  { Retrying this call is worse than useless: the second ask cancels the
    handshake the first one started, and the tunnel reports failure. Ask once.

    The build itself must not run here: whichever BuildDependNetwork* variant
    is used, it ends up in the physics client's blocking connect, which waits
    for an answer produced on the driver thread - and that answer is delivered
    by pumping this very thread. Asking for it from the UI thread means the
    window waits for itself. Hand the call to a worker and let Poll pick it up. }
  FBuild := TC4OffThreadBuild.Create(FTunnel, DoBuilt);
  Result := True;
end;

procedure TC4ClientHost.DoBuilt(const state: Boolean);
begin
  FLock.Enter;
  try
    FState := state;
    FDone := True;
    if state then
      FSettled := True;
  finally
    FLock.Leave;
  end;
end;

procedure TC4ClientHost.Close;
begin
  if FTunnel = nil then
    Exit;
  { A worker still inside the blocking connect owns the tunnel; let it finish
    and take the objects down on the next Close instead of freeing under it. }
  if FBuild <> nil then
    begin
      if not TC4OffThreadBuild(FBuild).Done then
          Exit;
      FBuild.Free;
      FBuild := nil;
    end;
  DisposeObject(FTunnel);
  FTunnel := nil;
  FLock.Enter;
  try
    FDone := False;
    FState := False;
  finally
    FLock.Leave;
  end;
end;

function TC4ClientHost.Poll: TC4LinkState;
var
  done, state: Boolean;
begin
  Result := lsIdle;
  if FTunnel = nil then
    Exit;
  { The UI thread must keep pumping even while the worker runs: the socket
    driver hands received bytes over as synchronised calls, and only a thread
    that runs the synchronise queue can execute them. Taking the pump away here
    stalls the handshake completely (measured), so both keep pumping. }
  C40Progress(0);
  FTunnel.Progress;
  if (FBuild <> nil) and TC4OffThreadBuild(FBuild).Done then
    begin
      FBuild.Free;
      FBuild := nil;
    end;

  FLock.Enter;
  try
    done := FDone;
    state := FState;
    if done then
      FDone := False;
  finally
    FLock.Leave;
  end;

  if done then
    if state then
      Result := lsLinked
    else
      Result := lsFailed
  else if Linked then
    Result := lsLinked
  else
    Result := lsWaiting;
end;

function TC4ClientHost.Linked: Boolean;
begin
  Result := (FTunnel <> nil) and (Client <> nil) and TC40_Custom_Client(Client).Connected;
end;

function TC4ClientHost.Client: TObject;
var
  i: Integer;
  c: TC40_Custom_Client;
begin
  Result := nil;
  if (FTunnel = nil) or (FTunnel.DependNetworkClientPool = nil) then
    Exit;
  for i := 0 to FTunnel.DependNetworkClientPool.Count - 1 do
    begin
      c := FTunnel.DependNetworkClientPool[i];
      if (c <> nil) and SameText(c.ClientInfo.ServiceTyp.Text, FDepend) then
        Exit(c);
    end;
  if FTunnel.DependNetworkClientPool.Count = 1 then
    Result := FTunnel.DependNetworkClientPool[0];
end;

initialization

  { One line fixes every C4 client in this batch, its own loopback client
    included, so it belongs next to the unit that owns the tunnels rather than in
    one page's Connect.

    On FPC the shipped CrossSocket physics client never completes a handshake, so
    the whole family runs on Synapse here. The service side is left untouched -
    it interops fine in both directions. }
  C40_PhysicsClientClass := TPhysicsClient;

  { Every exe of this family is copied into the same Binary folder, and C4 keeps
    all of its stores under one global root, keyed by service name. Two demos
    that publish the same service name would therefore open the same database -
    a support desk and a login gate sharing one account file, for instance. The
    root is derived from the exe name instead, so each demo owns its own store
    next to itself and still stays relocatable. }
  C40_RootPath := umlCombinePath(Us(ExtractFilePath(ParamStr(0))), Us(
    ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_store'));
  if not umlDirectoryExists(C40_RootPath) then
    umlCreateDirectory(C40_RootPath);


end.
