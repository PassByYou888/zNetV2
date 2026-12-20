program _1458_GateServer;

{ 1458 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1458_GateServerForm in '_1458_GateServerForm.pas' {FormGateServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1458';
  Application.CreateForm(TFormGateServer, FormGateServer);
  Application.Run;
end.