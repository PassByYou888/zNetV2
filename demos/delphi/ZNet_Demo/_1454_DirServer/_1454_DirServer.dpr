program _1454_DirServer;

{ 1454 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1454_DirServerForm in '_1454_DirServerForm.pas' {FormDirServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1454';
  Application.CreateForm(TFormDirServer, FormDirServer);
  Application.Run;
end.