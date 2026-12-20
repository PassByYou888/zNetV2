program _1450_LogServer;

{ 1450 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1450_LogServerForm in '_1450_LogServerForm.pas' {FormLogServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1450';
  Application.CreateForm(TFormLogServer, FormLogServer);
  Application.Run;
end.