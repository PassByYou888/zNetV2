program _1442_RandServer;

{ 1442 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1442_RandServerForm in '_1442_RandServerForm.pas' {FormRandServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1442';
  Application.CreateForm(TFormRandServer, FormRandServer);
  Application.Run;
end.