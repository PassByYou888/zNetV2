program _1447_AliasClient;

{ 1447 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1447_AliasClientForm in '_1447_AliasClientForm.pas' {FormAliasClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1447';
  Application.CreateForm(TFormAliasClient, FormAliasClient);
  Application.Run;
end.