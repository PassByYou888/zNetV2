program _1459_GateClient;

{ 1459 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1459_GateClientForm in '_1459_GateClientForm.pas' {FormGateClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1459';
  Application.CreateForm(TFormGateClient, FormGateClient);
  Application.Run;
end.