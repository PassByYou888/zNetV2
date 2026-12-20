program _1431_JobClient;

{ 1431 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1431_JobClientForm in '_1431_JobClientForm.pas' {FormJobClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1431';
  Application.CreateForm(TFormJobClient, FormJobClient);
  Application.Run;
end.