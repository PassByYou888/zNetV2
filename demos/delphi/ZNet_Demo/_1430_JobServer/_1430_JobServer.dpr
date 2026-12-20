program _1430_JobServer;

{ 1430 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1430_JobServerForm in '_1430_JobServerForm.pas' {FormJobServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1430';
  Application.CreateForm(TFormJobServer, FormJobServer);
  Application.Run;
end.