program _1410_BenchServer;

{ 1410 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1410_BenchServerForm in '_1410_BenchServerForm.pas' {FormBenchServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1410';
  Application.CreateForm(TFormBenchServer, FormBenchServer);
  Application.Run;
end.