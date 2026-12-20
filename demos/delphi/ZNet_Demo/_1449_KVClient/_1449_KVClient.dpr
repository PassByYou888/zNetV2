program _1449_KVClient;

{ 1449 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1449_KVClientForm in '_1449_KVClientForm.pas' {FormKVClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1449';
  Application.CreateForm(TFormKVClient, FormKVClient);
  Application.Run;
end.