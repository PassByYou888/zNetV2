program _1414_SessionServer;

{ 1414 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1414_SessionServerForm in '_1414_SessionServerForm.pas' {FormSessionServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1414';
  Application.CreateForm(TFormSessionServer, FormSessionServer);
  Application.Run;
end.