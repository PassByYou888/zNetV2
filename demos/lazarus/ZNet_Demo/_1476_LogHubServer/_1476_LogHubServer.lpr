program _1476_LogHubServer;

{ 1476 LogHub server: many programs push log lines here, the hub keeps one sequence and answers windowed queries.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1476_LogHubServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1476_LogHubServer';
  Application.CreateForm(TFormLogHubServer, FormLogHubServer);
  Application.Run;
end.