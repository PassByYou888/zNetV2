program _1411_BenchClient;

{ 1411 - latency bench, client executable.

  Pair with 1410. Connect, choose a request count (200 is the default), press
  run. Requests go out one at a time and the reply chain reports P50/P90/P99
  when the last one lands. Reset aborts a run in flight.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  'bench/ping' command, Synapse transport. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1411_BenchClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 延迟压测台 · 客户端';
  Application.CreateForm(TFormBenchClient, FormBenchClient);
  Application.Run;
end.
