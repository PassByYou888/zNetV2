program _1433_MetricClient;

{ 1433 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1433_MetricClientForm in '_1433_MetricClientForm.pas' {FormMetricClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1433';
  Application.CreateForm(TFormMetricClient, FormMetricClient);
  Application.Run;
end.