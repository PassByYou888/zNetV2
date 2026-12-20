program _1402_FileServer;

{ 1402 - server side of the pair.

  Standalone executable: start it from V:\Binary, no command line arguments.
  The matching partner is the other half of the pair; the form unit documents
  the port numbers and the exact click order. }

uses
  Vcl.Forms,
  _1402_FileServerForm in '_1402_FileServerForm.pas' {FormFileServer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '1402';
  Application.CreateForm(TFormFileServer, FormFileServer);
  Application.Run;
end.