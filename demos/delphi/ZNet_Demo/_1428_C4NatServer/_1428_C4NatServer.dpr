program _1428_C4NatServer;

{ 1428 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1428_C4NatServerForm in '_1428_C4NatServerForm.pas' {FormC4NatServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1428';
  Application.CreateForm(TFormC4NatServer, FormC4NatServer);
  Application.Run;
end.