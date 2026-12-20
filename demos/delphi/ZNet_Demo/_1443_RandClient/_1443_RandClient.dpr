program _1443_RandClient;

{ 1443 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1443_RandClientForm in '_1443_RandClientForm.pas' {FormRandClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1443';
  Application.CreateForm(TFormRandClient, FormRandClient);
  Application.Run;
end.