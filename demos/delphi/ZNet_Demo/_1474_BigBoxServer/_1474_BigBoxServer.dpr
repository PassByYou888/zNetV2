program _1474_BigBoxServer;

{ 1474 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1474_BigBoxServerForm in '_1474_BigBoxServerForm.pas' {FormBigBoxServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1474';
  Application.CreateForm(TFormBigBoxServer, FormBigBoxServer);
  Application.Run;
end.