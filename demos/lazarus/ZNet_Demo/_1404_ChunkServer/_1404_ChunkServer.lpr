program _1404_ChunkServer;

{ 1404 - big-stream fragment monitor, server executable.

  Start the listener, then run 1405. Every big stream the client sends arrives
  here fragment by fragment, and the counter on screen is the number of real
  callbacks, not an estimate.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  'demo/chunk' big-stream command, Synapse transport (see _PORT_STATUS.md for
  why not the FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1404_ChunkServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 大流分片监视台 · 服务端';
  Application.CreateForm(TFormChunkServer, FormChunkServer);
  Application.Run;
end.
