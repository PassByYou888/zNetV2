program _1479_ConfigHubClient;

{ 1479 ConfigHub client: edit the fleet table, publish a snapshot, roll back by version.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1479_ConfigHubClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1479_ConfigHubClient';
  Application.CreateForm(TFormConfigHubClient, FormConfigHubClient);
  Application.Run;
end.