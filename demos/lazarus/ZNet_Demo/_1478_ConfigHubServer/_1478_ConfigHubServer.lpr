program _1478_ConfigHubServer;

{ 1478 ConfigHub server: every publish is a full snapshot block, rollback writes a new version.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1478_ConfigHubServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1478_ConfigHubServer';
  Application.CreateForm(TFormConfigHubServer, FormConfigHubServer);
  Application.Run;
end.