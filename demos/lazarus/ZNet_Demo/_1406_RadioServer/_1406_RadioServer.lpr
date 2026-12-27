program _1406_RadioServer;

{ 1406 - broadcast bench, server executable.

  Start the listener, then run one or more copies of 1407. Each client reports
  itself with a hello notification; the roster on screen lists who spoke, not
  just how many sockets are open. The cast button then pushes one notification
  to every connected peer in a single call.

  Lazarus / LCL build of the Delphi original: same form, same ZNet server, same
  'demo/hello' and 'demo/broadcast' notifications, Synapse transport (see
  _PORT_STATUS.md for why not the FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1406_RadioServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 广播台 · 服务端';
  Application.CreateForm(TFormRadioServer, FormRadioServer);
  Application.Run;
end.

