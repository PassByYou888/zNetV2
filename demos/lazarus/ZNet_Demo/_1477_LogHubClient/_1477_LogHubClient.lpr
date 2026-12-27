program _1477_LogHubClient;

{ 1477 LogHub client: cursored incremental log viewer.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1477_LogHubClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1477_LogHubClient';
  Application.CreateForm(TFormLogHubClient, FormLogHubClient);
  Application.Run;
end.