program _1445_ConfClient;

{ 1445 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1445_ConfClientForm in '_1445_ConfClientForm.pas' {FormConfClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1445';
  Application.CreateForm(TFormConfClient, FormConfClient);
  Application.Run;
end.