program _1467_FastCopyClient;

{ 1467 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1467_FastCopyClientForm in '_1467_FastCopyClientForm.pas' {FormFastCopyClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1467';
  Application.CreateForm(TFormFastCopyClient, FormFastCopyClient);
  Application.Run;
end.