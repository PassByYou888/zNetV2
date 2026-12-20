program _1435_AlertClient;

{ 1435 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1435_AlertClientForm in '_1435_AlertClientForm.pas' {FormAlertClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1435';
  Application.CreateForm(TFormAlertClient, FormAlertClient);
  Application.Run;
end.