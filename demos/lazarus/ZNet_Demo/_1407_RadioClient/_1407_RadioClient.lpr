program _1407_RadioClient;

{ 1407 - broadcast bench, client executable.

  Start 1406, then run this window - several copies of it are the interesting
  case. Each copy announces itself on connect, so the server roster fills up
  without any further clicks; every broadcast the server sends is then appended
  to the receive list here.

  Lazarus / LCL build of the Delphi original: same form, same ZNet client, same
  'demo/hello' and 'demo/broadcast' notifications, Synapse transport (see
  _PORT_STATUS.md for why not the FPC CrossSocket backend). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF UNIX}
  Interfaces, // pulls in the LCL widgetset for this platform
  Forms,
  _1407_RadioClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 广播台 · 客户端';
  Application.CreateForm(TFormRadioClient, FormRadioClient);
  Application.Run;
end.

