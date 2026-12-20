program _1418_PushServer;

{ 1418 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1418_PushServerForm in '_1418_PushServerForm.pas' {FormPushServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1418';
  Application.CreateForm(TFormPushServer, FormPushServer);
  Application.Run;
end.