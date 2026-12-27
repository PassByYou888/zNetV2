program _1416_StreamServer;

{ 1416 - telemetry subscription bench, server executable.

  Pair with 1417. Start the listener, then let the client push frames: the counters show frames, bytes, rate and the last decoded frame. The pause checkbox stops the counting, not the transport.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  command names, Synapse transport (see _PORT_STATUS.md for why not the FPC
  CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1416_StreamServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 遥测订阅台 · 服务端';
  Application.CreateForm(TFormStreamServer, FormStreamServer);
  Application.Run;
end.