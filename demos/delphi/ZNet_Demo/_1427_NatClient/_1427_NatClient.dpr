program _1427_NatClient;

{ 1427 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1427_NatClientForm in '_1427_NatClientForm.pas' {FormNatClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1427';
  Application.CreateForm(TFormNatClient, FormNatClient);
  Application.Run;
end.