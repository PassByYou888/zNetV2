program _1475_BigBoxClient;

{ 1475 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1475_BigBoxClientForm in '_1475_BigBoxClientForm.pas' {FormBigBoxClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1475';
  Application.CreateForm(TFormBigBoxClient, FormBigBoxClient);
  Application.Run;
end.