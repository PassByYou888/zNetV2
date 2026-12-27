program _1417_StreamClient;

{ 1417 - telemetry subscription bench, client executable.

  Pair with 1416. Connect, press push, and three sinusoids go out every 50 ms with no reply at all.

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
  _1417_StreamClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'ZNet 遥测订阅台 · 客户端';
  Application.CreateForm(TFormStreamClient, FormStreamClient);
  Application.Run;
end.