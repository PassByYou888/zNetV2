program _1421_StableClient;

{ 1421 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1421_StableClientForm in '_1421_StableClientForm.pas' {FormStableClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1421';
  Application.CreateForm(TFormStableClient, FormStableClient);
  Application.Run;
end.