program _1424_PoolServer;

{ 1424 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1424_PoolServerForm in '_1424_PoolServerForm.pas' {FormPoolServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1424';
  Application.CreateForm(TFormPoolServer, FormPoolServer);
  Application.Run;
end.