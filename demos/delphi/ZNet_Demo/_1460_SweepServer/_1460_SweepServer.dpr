program _1460_SweepServer;

{ 1460 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1460_SweepServerForm in '_1460_SweepServerForm.pas' {FormSweepServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1460';
  Application.CreateForm(TFormSweepServer, FormSweepServer);
  Application.Run;
end.