program _1446_AliasServer;

{ 1446 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1446_AliasServerForm in '_1446_AliasServerForm.pas' {FormAliasServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1446';
  Application.CreateForm(TFormAliasServer, FormAliasServer);
  Application.Run;
end.