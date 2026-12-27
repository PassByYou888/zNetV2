program _1410_BenchServer;

{ 1410 - latency bench, server executable.

  Pair with 1411. Start the listener; the 'bench/ping' console command echoes
  the text straight back and does nothing else, so the round trip the client
  measures is the transport, not the demo.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  command name, Synapse transport. }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1410_BenchServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 延迟压测台 · 服务端';
  Application.CreateForm(TFormBenchServer, FormBenchServer);
  Application.Run;
end.
