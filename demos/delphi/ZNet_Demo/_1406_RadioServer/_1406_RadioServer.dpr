program _1406_RadioServer;

{ 1406 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1406_RadioServerForm in '_1406_RadioServerForm.pas' {FormRadioServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1406';
  Application.CreateForm(TFormRadioServer, FormRadioServer);
  Application.Run;
end.