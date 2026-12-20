program _1461_SweepClient;

{ 1461 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1461_SweepClientForm in '_1461_SweepClientForm.pas' {FormSweepClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1461';
  Application.CreateForm(TFormSweepClient, FormSweepClient);
  Application.Run;
end.