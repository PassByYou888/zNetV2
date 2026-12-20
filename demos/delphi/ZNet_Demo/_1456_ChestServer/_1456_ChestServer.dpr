program _1456_ChestServer;

{ 1456 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1456_ChestServerForm in '_1456_ChestServerForm.pas' {FormChestServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1456';
  Application.CreateForm(TFormChestServer, FormChestServer);
  Application.Run;
end.