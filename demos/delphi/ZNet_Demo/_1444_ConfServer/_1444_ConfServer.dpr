program _1444_ConfServer;

{ 1444 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1444_ConfServerForm in '_1444_ConfServerForm.pas' {FormConfServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1444';
  Application.CreateForm(TFormConfServer, FormConfServer);
  Application.Run;
end.