program _1431_JobClient;

{ Remote job queue, dispatch side: submits jobs, polls the board and cancels work with its own three-column drawing.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1431_JobClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1431_JobClient';
  Application.CreateForm(TFormJobClient, FormJobClient);
  Application.Run;
end.