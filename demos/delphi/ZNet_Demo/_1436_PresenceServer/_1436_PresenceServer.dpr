program _1436_PresenceServer;

{ 1436 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1436_PresenceServerForm in '_1436_PresenceServerForm.pas' {FormPresenceServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1436';
  Application.CreateForm(TFormPresenceServer, FormPresenceServer);
  Application.Run;
end.