program _1422_C4Server;

{ 1422 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1422_C4ServerForm in '_1422_C4ServerForm.pas' {FormC4Server};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1422';
  Application.CreateForm(TFormC4Server, FormC4Server);
  Application.Run;
end.