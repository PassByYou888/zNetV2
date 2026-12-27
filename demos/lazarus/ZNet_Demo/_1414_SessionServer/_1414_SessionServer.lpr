program _1414_SessionServer;

{ 1414 - multi-session router, server executable.

  Pair with 1415. Start the listener; each client announces itself on demo/hello with a slot number, and the server can then address one session or all of them.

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
  _1414_SessionServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 多会话定向台 · 服务端';
  Application.CreateForm(TFormSessionServer, FormSessionServer);
  Application.Run;
end.