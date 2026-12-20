program _1403_FileClient;

{ 1403 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1403_FileClientForm in '_1403_FileClientForm.pas' {FormFileClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1403';
  Application.CreateForm(TFormFileClient, FormFileClient);
  Application.Run;
end.