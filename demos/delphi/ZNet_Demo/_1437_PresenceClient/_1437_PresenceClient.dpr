program _1437_PresenceClient;

{ 1437 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1437_PresenceClientForm in '_1437_PresenceClientForm.pas' {FormPresenceClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1437';
  Application.CreateForm(TFormPresenceClient, FormPresenceClient);
  Application.Run;
end.