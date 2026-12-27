program _1405_ChunkClient;

{ 1405 - big-stream sender, client executable.

  Pair with 1404. Connect, then hand 256 KB, 768 KB or 1.5 MB to the transport.
  This side only reports the handover; the real per-fragment progress is the
  bar in the 1404 window.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  'demo/chunk' big-stream command, Synapse transport (see _PORT_STATUS.md for
  why not the FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1405_ChunkClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 大流分片监视台 · 客户端';
  Application.CreateForm(TFormChunkClient, FormChunkClient);
  Application.Run;
end.
