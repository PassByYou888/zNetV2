program _1429_C4NatClient;

{ 1429 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1429_C4NatClientForm in '_1429_C4NatClientForm.pas' {FormC4NatClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1429';
  Application.CreateForm(TFormC4NatClient, FormC4NatClient);
  Application.Run;
end.