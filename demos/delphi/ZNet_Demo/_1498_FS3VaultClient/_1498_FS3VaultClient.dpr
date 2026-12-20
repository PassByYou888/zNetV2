program _1498_FS3VaultClient;

{ 1498 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1498_FS3VaultClientForm in '_1498_FS3VaultClientForm.pas' {FormFS3VaultClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1498';
  Application.CreateForm(TFormFS3VaultClient, FormFS3VaultClient);
  Application.Run;
end.