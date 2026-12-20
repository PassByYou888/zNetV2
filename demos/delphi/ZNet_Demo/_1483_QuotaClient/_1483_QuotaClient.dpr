program _1483_QuotaClient;

{ 1483 - console side of the rate-limit pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1482. }

uses
  Vcl.Forms,
  _1483_QuotaClientForm in '_1483_QuotaClientForm.pas' {FormQuotaClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1483';
  Application.CreateForm(TFormQuotaClient, FormQuotaClient);
  Application.Run;
end.