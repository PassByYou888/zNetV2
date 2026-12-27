program _1430_JobServer;

{ Remote job queue, work side: accepts jobs over console commands, runs at most N at once, draws a three-column live board.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1430_JobServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1430_JobServer';
  Application.CreateForm(TFormJobServer, FormJobServer);
  Application.Run;
end.