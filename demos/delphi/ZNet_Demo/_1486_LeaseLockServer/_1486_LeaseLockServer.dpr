program _1486_LeaseLockServer;

{ 1486 - server side of the lease lock pair.

  Standalone executable: run it from V:\Binary, no command line arguments.
  The matching partner is 1487; the form unit documents the port (10430) and
  the exact click order. }

uses
  Vcl.Forms,
  _1486_LeaseLockServerForm in '_1486_LeaseLockServerForm.pas' {FormLeaseLockServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1486';
  Application.CreateForm(TFormLeaseLockServer, FormLeaseLockServer);
  Application.Run;
end.
