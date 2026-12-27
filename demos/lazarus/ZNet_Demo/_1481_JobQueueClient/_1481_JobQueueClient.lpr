program _1481_JobQueueClient;

{ 1481 JobQueue client: submit jobs, claim, finish, and watch the board.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1481_JobQueueClientForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1481_JobQueueClient';
  Application.CreateForm(TFormJobQueueClient, FormJobQueueClient);
  Application.Run;
end.