program _1415_SessionClient;

{ 1415 - multi-session router, client executable.

  Pair with 1414. Three independent clients in one window: connect all three, watch a unicast land in one row and a broadcast in all three.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  command names, Synapse transport (see _PORT_STATUS.md for why not the FPC
  CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1415_SessionClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 多会话定向台 · 客户端';
  Application.CreateForm(TFormSessionClient, FormSessionClient);
  Application.Run;
end.