program _1448_KVServer;

{ 1448 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1448_KVServerForm in '_1448_KVServerForm.pas' {FormKVServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1448';
  Application.CreateForm(TFormKVServer, FormKVServer);
  Application.Run;
end.