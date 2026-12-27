program _1480_JobQueueServer;

{ 1480 JobQueue server: jobs are claimed, run and reported; state survives restarts as FS3 blocks.

  Ported from Delphi VCL to Lazarus/FPC. The transport classes are the Synapse
  variants: the FPC CrossSocket backend of this library build cannot complete a
  handshake (see _PORT_STATUS.md). }

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, _1480_JobQueueServerForm;
{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '_1480_JobQueueServer';
  Application.CreateForm(TFormJobQueueServer, FormJobQueueServer);
  Application.Run;
end.