program _1462_SweepStaffServer;

{ 1462 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1462_SweepStaffServerForm in '_1462_SweepStaffServerForm.pas' {FormSweepStaffServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1462';
  Application.CreateForm(TFormSweepStaffServer, FormSweepStaffServer);
  Application.Run;
end.