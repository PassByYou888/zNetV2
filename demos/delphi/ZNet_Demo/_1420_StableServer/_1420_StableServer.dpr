program _1420_StableServer;

{ 1420 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1420_StableServerForm in '_1420_StableServerForm.pas' {FormStableServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1420';
  Application.CreateForm(TFormStableServer, FormStableServer);
  Application.Run;
end.