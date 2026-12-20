program _1466_FastCopyServer;

{ 1466 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1466_FastCopyServerForm in '_1466_FastCopyServerForm.pas' {FormFastCopyServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1466';
  Application.CreateForm(TFormFastCopyServer, FormFastCopyServer);
  Application.Run;
end.