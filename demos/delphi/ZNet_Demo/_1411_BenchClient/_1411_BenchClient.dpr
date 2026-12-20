program _1411_BenchClient;

{ 1411 - client side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1411_BenchClientForm in '_1411_BenchClientForm.pas' {FormBenchClient};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1411';
  Application.CreateForm(TFormBenchClient, FormBenchClient);
  Application.Run;
end.