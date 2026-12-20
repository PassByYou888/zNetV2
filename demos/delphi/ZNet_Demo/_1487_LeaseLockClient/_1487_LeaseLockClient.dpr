program _1487_LeaseLockClient;

{ 1487 - client side of the lease lock pair.

  Standalone executable: start it from V:\Binary.  The matching partner is
  1486; the form unit documents the port (10430), the click order and the
  unattended switches used to run several contenders at once. }

uses
  Vcl.Forms,
  _1487_LeaseLockClientForm in '_1487_LeaseLockClientForm.pas' {FormLeaseLockClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1487';
  Application.CreateForm(TFormLeaseLockClient, FormLeaseLockClient);
  Application.Run;
end.
