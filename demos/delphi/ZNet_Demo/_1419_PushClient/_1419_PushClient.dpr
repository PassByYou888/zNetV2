program _1419_PushClient;

{ 1419 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1419_PushClientForm in '_1419_PushClientForm.pas' {FormPushClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1419';
  Application.CreateForm(TFormPushClient, FormPushClient);
  Application.Run;
end.