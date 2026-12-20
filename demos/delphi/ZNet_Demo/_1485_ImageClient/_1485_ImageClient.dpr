program _1485_ImageClient;

{ 1485 - console side of the rate-limit pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1482. }

uses
  Vcl.Forms,
  _1485_ImageClientForm in '_1485_ImageClientForm.pas' {FormImageClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1485';
  Application.CreateForm(TFormImageClient, FormImageClient);
  Application.Run;
end.