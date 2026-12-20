program _1451_LogClient;

{ 1451 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1451_LogClientForm in '_1451_LogClientForm.pas' {FormLogClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1451';
  Application.CreateForm(TFormLogClient, FormLogClient);
  Application.Run;
end.