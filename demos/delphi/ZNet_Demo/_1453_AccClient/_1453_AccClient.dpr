program _1453_AccClient;

{ 1453 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1453_AccClientForm in '_1453_AccClientForm.pas' {FormAccClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1453';
  Application.CreateForm(TFormAccClient, FormAccClient);
  Application.Run;
end.