program _1432_MetricServer;

{ 1432 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1432_MetricServerForm in '_1432_MetricServerForm.pas' {FormMetricServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1432';
  Application.CreateForm(TFormMetricServer, FormMetricServer);
  Application.Run;
end.