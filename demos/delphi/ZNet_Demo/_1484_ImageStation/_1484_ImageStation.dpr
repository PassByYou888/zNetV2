program _1484_ImageStation;

{ 1484 - server side of the metrics pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is 1483; the form unit documents the port and the
  exact click order. }

uses
  Vcl.Forms,
  _1484_ImageStationForm in '_1484_ImageStationForm.pas' {FormImageStation};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1484';
  Application.CreateForm(TFormImageStation, FormImageStation);
  Application.Run;
end.
