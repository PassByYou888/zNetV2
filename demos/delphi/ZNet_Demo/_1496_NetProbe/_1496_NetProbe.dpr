program _1496_NetProbe;

{ 1496 - loopback probe: one physics server plus one physics client inside the
  same process, no C4 and no window. It only answers one question - after the
  cipher handshake, can a plain stream command still travel both ways?

  Renamed from NetProbe.dpr so the file, the directory and the project file all
  carry the same _1496_ prefix. A console program, so there is no form here.

  The run is self terminating: it talks for about 24 seconds, prints the byte
  counters of both halves and exits. The exit code is 0 when the pair reached
  "remote inited", 1 when the listen socket could not be opened. }
{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, System.IOUtils,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.UnicodeMixedLib, Z.Status,
  Z.ListEngine, Z.DFE, Z.Net, Z.Net.PhysicsIO, Z.Net.Client.CrossSocket;

type
  TProbe = class
  public
    procedure OnServerExec(Sender: TPeerIO; InData, OutData: TDFE);
    procedure OnClientResult(Sender: TPeerIO; Result_: TDFE);
    procedure OnClientFailed(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
      SendData: TDFE);
  end;

var
  Srv: TPhysicsServer;
  Cli: TZNet_Client_CrossSocket;
  Probe: TProbe;
  Sent: Boolean;
  Start: Cardinal;
  NextBeat: Cardinal;
  PingCount: Integer;

{ Every line goes to the console and to <exe>_run.log next to the program, the
  same exit artifact the windowed demos leave behind. Resolved from ParamStr(0)
  so the folder can be copied anywhere. }
function RunLogPath: string;
begin
  Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)),
    TPath.GetFileNameWithoutExtension(ParamStr(0)) + '_run.log');
end;

procedure Log(const S: string);
var
  line_: string;
begin
  line_ := FormatDateTime('hh:nn:ss.zzz', Now) + ' ' + S;
  WriteLn(line_);
  Flush(Output);
  try
      TFile.AppendAllText(RunLogPath, line_ + sLineBreak, TEncoding.UTF8);
  except
  end;
end;

procedure TProbe.OnServerExec(Sender: TPeerIO; InData, OutData: TDFE);
begin
  Log('srv-exec');
  OutData.WriteString('pong');
end;

procedure TProbe.OnClientResult(Sender: TPeerIO; Result_: TDFE);
var
  s: string;
begin
  s := '';
  try
    if Result_ <> nil then
        s := Result_.Reader.ReadString;
  except
    on e: Exception do
      s := '<raise ' + e.ClassName + '>';
  end;
  Log('cli-result ' + s);
end;

function MakeProbeData: TDFE;
begin
  Result := TDFE.Create;
  Result.WriteString('hi');
end;

procedure TProbe.OnClientFailed(Sender: TPeerIO; Param1: Pointer; Param2: TObject;
  SendData: TDFE);
begin
  Log('cli-failed');
end;

begin
  { Z.Core defaults to its own "soft" synchronize queue (see
    Core_Thread_Soft_Synchronize in Z.Define.inc). With that on, bytes handed
    over by the socket driver only reach the tunnel when the soft main thread is
    inside Check_Soft_Thread_Synchronize. A plain EXE should use the RTL queue
    instead - that is why the flag is switched off before any IO thread exists. }
  Main_Thread_Soft_Synchronize := False;

  { One file per run: drop the previous one so a stale log cannot be mistaken
    for the current result. }
  try
    if TFile.Exists(RunLogPath) then
        TFile.Delete(RunLogPath);
  except
  end;

  Probe := TProbe.Create;
  Srv := TPhysicsServer.Create;
  Srv.RegisterStream('probe').OnExecute := Probe.OnServerExec;
  if not Srv.StartService('127.0.0.1', 10341) then
    begin
      Log('listen failed');
      Halt(1);
    end;
  Log('listening on 10341');

  Cli := TZNet_Client_CrossSocket.Create;
  { The server half accepts inside its own Progress pass, so a blocking connect
    here would dead-lock against a listener nobody is serving yet. }
  Cli.AsyncConnect('127.0.0.1', 10341);
  Log('async connect started');

  Sent := False;
  PingCount := 0;
  Start := GetTimeTick;
  NextBeat := GetTimeTick;

  while GetTimeTick - Start < 24000 do
    begin
      try
          Srv.Progress;
      except
      end;
      try
          Cli.Progress;
      except
      end;
      { The CrossSocket driver hands received bytes over through the RTL
        synchronize queue; without draining it the socket is read but nothing
        ever reaches the tunnel. }
      CheckSynchronize;

      if (not Sent) and Cli.RemoteInited then
        begin
          Sent := True;
          Log('remote inited, sending first probe');
          Cli.SendStreamCmdM('probe', MakeProbeData, Probe.OnClientResult);
        end
      else if Sent and (GetTimeTick - NextBeat > 4000) and (PingCount < 5) then
        begin
          NextBeat := GetTimeTick;
          Inc(PingCount);
          Log(Format('beat %d rx=%d tx=%d exec=%d', [PingCount,
            Cli.Statistics[stReceiveSize],
            Cli.Statistics[stSendSize],
            Cli.Statistics[stExecStream]]));
          Cli.SendStreamCmdM('probe', MakeProbeData, Probe.OnClientResult);
        end;

      Sleep(10);
    end;

  Log(Format('final client rx=%d tx=%d exec=%d | server rx=%d tx=%d exec=%d',
    [Cli.Statistics[stReceiveSize], Cli.Statistics[stSendSize], Cli.Statistics[stExecStream],
    Srv.Statistics[stReceiveSize], Srv.Statistics[stSendSize], Srv.Statistics[stExecStream]]));

  { Both halves own IO threads. Without releasing them the program returns from
    this block and then hangs as a zombie that keeps burning CPU - measured:
    still alive 3 minutes after "end" was printed. Free the client first (it
    talks to the server), then the server, and give the drivers a moment to
    join their threads before the RTL finalization runs. }
  try
      Cli.Disconnect;
  except
  end;
  Sleep(300);
  FreeAndNil(Cli);
  FreeAndNil(Srv);
  FreeAndNil(Probe);
  Sleep(300);

  Log('end');
end.


