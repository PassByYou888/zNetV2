program _1452_AccServer;

{ 1452 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1452_AccServerForm in '_1452_AccServerForm.pas' {FormAccServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1452';
  Application.CreateForm(TFormAccServer, FormAccServer);
  Application.Run;
end.