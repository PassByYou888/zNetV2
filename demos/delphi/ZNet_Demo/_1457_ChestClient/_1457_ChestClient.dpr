program _1457_ChestClient;

{ 1457 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1457_ChestClientForm in '_1457_ChestClientForm.pas' {FormChestClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1457';
  Application.CreateForm(TFormChestClient, FormChestClient);
  Application.Run;
end.