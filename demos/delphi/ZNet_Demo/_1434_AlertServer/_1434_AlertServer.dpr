program _1434_AlertServer;

{ 1434 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1434_AlertServerForm in '_1434_AlertServerForm.pas' {FormAlertServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1434';
  Application.CreateForm(TFormAlertServer, FormAlertServer);
  Application.Run;
end.