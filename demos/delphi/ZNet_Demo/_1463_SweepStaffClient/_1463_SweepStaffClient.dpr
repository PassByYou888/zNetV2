program _1463_SweepStaffClient;

{ 1463 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1463_SweepStaffClientForm in '_1463_SweepStaffClientForm.pas' {FormSweepStaffClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1463';
  Application.CreateForm(TFormSweepStaffClient, FormSweepStaffClient);
  Application.Run;
end.