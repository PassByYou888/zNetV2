program _1415_SessionClient;

{ 1415 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1415_SessionClientForm in '_1415_SessionClientForm.pas' {FormSessionClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1415';
  Application.CreateForm(TFormSessionClient, FormSessionClient);
  Application.Run;
end.