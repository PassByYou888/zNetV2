program _1425_PoolClient;

{ 1425 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1425_PoolClientForm in '_1425_PoolClientForm.pas' {FormPoolClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1425';
  Application.CreateForm(TFormPoolClient, FormPoolClient);
  Application.Run;
end.